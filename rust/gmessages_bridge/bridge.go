// Package main exposes a small C-ABI wrapper around go.mau.fi/mautrix-gmessages/pkg/libgm
// so the Rust side of OpenBubbles can drive Google Messages pairing and receive events.
//
// This is a debug-grade prototype: one global session, JSON over C strings, blocking polls.
// Built as a static c-archive via `go build -buildmode=c-archive`.
package main

/*
#include <stdlib.h>
*/
import "C"

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"strings"
	"sync"
	"time"
	"unsafe"

	"github.com/rs/zerolog"
	"go.mau.fi/mautrix-gmessages/pkg/libgm"
	"go.mau.fi/mautrix-gmessages/pkg/libgm/events"
	"go.mau.fi/mautrix-gmessages/pkg/libgm/gmproto"
	"google.golang.org/protobuf/encoding/protojson"
	"google.golang.org/protobuf/proto"
)

// required for c-archive builds; never called.
func main() {}

// ---- global state -----------------------------------------------------------

var (
	stateMu sync.Mutex
	state   *bridgeState
	logger  = zerolog.New(zerolog.ConsoleWriter{Out: os.Stderr, TimeFormat: time.RFC3339}).
		With().Timestamp().Logger().Level(zerolog.InfoLevel)
)

type bridgeState struct {
	client     *libgm.Client
	authData   *libgm.AuthData
	pairQueue  chan map[string]any
	eventQueue chan map[string]any
	pairCancel context.CancelFunc
}

func setState(s *bridgeState) {
	stateMu.Lock()
	defer stateMu.Unlock()
	if state != nil && state.pairCancel != nil {
		state.pairCancel()
	}
	state = s
}

func getState() *bridgeState {
	stateMu.Lock()
	defer stateMu.Unlock()
	return state
}

// ---- helpers ----------------------------------------------------------------

func cString(s string) *C.char { return C.CString(s) }

func jsonOK() *C.char { return cString(`{"ok":true}`) }

func jsonErr(format string, args ...any) *C.char {
	msg := fmt.Sprintf(format, args...)
	b, _ := json.Marshal(map[string]string{"error": msg})
	return cString(string(b))
}

// parseCookies accepts a standard Cookie header value: "K=V; K=V; ...".
func parseCookies(raw string) map[string]string {
	out := make(map[string]string)
	for _, part := range strings.Split(raw, ";") {
		part = strings.TrimSpace(part)
		if part == "" {
			continue
		}
		eq := strings.IndexByte(part, '=')
		if eq < 0 {
			continue
		}
		out[strings.TrimSpace(part[:eq])] = strings.TrimSpace(part[eq+1:])
	}
	return out
}

func protoJSON(msg proto.Message) string {
	data, err := protojson.MarshalOptions{
		UseProtoNames:   true,
		EmitUnpopulated: false,
	}.Marshal(msg)
	if err != nil {
		return fmt.Sprintf("%+v", msg)
	}
	return string(data)
}

// serializeEvent shapes libgm events into JSON the Rust side can render directly.
// We keep the schema flat and discriminated by `kind`.
func serializeEvent(evt any) map[string]any {
	out := map[string]any{}
	switch e := evt.(type) {
	case *libgm.WrappedMessage:
		out["kind"] = "message"
		if e.Message != nil {
			out["conversation_id"] = e.Message.GetConversationID()
			out["participant_id"] = e.Message.GetParticipantID()
			out["message_id"] = e.Message.GetMessageID()
			out["timestamp"] = e.Message.GetTimestamp()
			out["is_old"] = e.IsOld
			out["text"] = extractText(e.Message)
		}
		out["raw_b64"] = base64.StdEncoding.EncodeToString(e.Data)
	case *gmproto.Conversation:
		out["kind"] = "conversation"
		out["conversation_id"] = e.GetConversationID()
		out["name"] = e.GetName()
		out["text"] = e.GetName()
		out["proto_json"] = protoJSON(e)
	case *gmproto.Message:
		out["kind"] = "message"
		out["conversation_id"] = e.GetConversationID()
		out["participant_id"] = e.GetParticipantID()
		out["message_id"] = e.GetMessageID()
		out["timestamp"] = e.GetTimestamp()
		out["text"] = extractText(e)
		out["proto_json"] = protoJSON(e)
	case *gmproto.TypingData:
		out["kind"] = "typing"
		out["conversation_id"] = e.GetConversationID()
		if user := e.GetUser(); user != nil {
			out["participant_id"] = user.GetNumber()
		}
		out["text"] = e.GetType().String()
		out["proto_json"] = protoJSON(e)
	case *gmproto.UserAlertEvent:
		out["kind"] = "user_alert"
		out["text"] = e.GetAlertType().String()
		out["proto_json"] = protoJSON(e)
	case *gmproto.AccountChangeOrSomethingEvent:
		out["kind"] = "account_change"
		out["proto_json"] = protoJSON(e)
	case *gmproto.Settings:
		out["kind"] = "settings"
		out["proto_json"] = protoJSON(e)
	case *events.PairSuccessful:
		out["kind"] = "pair_successful"
		out["phone_id"] = e.PhoneID
	case *events.ClientReady:
		out["kind"] = "client_ready"
		out["session_id"] = e.SessionID
		out["conversation_count"] = len(e.Conversations)
	case *events.AuthTokenRefreshed:
		out["kind"] = "auth_token_refreshed"
	case *events.BrowserActive:
		out["kind"] = "browser_active"
		out["session_id"] = e.SessionID
	case *events.GaiaLoggedOut:
		out["kind"] = "gaia_logged_out"
	case *events.NoDataReceived:
		out["kind"] = "no_data_received"
	case *events.ListenRecovered:
		out["kind"] = "listen_recovered"
	case *events.PhoneNotResponding:
		out["kind"] = "phone_not_responding"
	case *events.PhoneRespondingAgain:
		out["kind"] = "phone_responding_again"
	case *events.ListenTemporaryError:
		out["kind"] = "listen_temporary_error"
		out["error"] = e.Error.Error()
	case *events.ListenFatalError:
		out["kind"] = "listen_fatal_error"
		out["error"] = e.Error.Error()
	case *events.PingFailed:
		out["kind"] = "ping_failed"
		out["error"] = fmt.Sprintf("%v", e.Error)
		out["error_count"] = e.ErrorCount
	case *events.HackySetActiveMayFail:
		out["kind"] = "set_active_may_fail"
	case *gmproto.RevokePairData:
		out["kind"] = "pair_revoked"
		out["proto_json"] = protoJSON(e)
	default:
		out["kind"] = "unknown"
		out["debug"] = fmt.Sprintf("%T %+v", evt, evt)
	}
	return out
}

func serializeConversation(conv *gmproto.Conversation) map[string]any {
	if conv == nil {
		return map[string]any{}
	}
	latest := conv.GetLatestMessage()
	participants := conv.GetParticipants()
	serializedParticipants := make([]map[string]any, 0, len(participants))
	for _, participant := range participants {
		serializedParticipants = append(serializedParticipants, serializeParticipant(participant))
	}
	out := map[string]any{
		"kind":                "conversation",
		"conversation_id":     conv.GetConversationID(),
		"name":                conv.GetName(),
		"text":                latest.GetDisplayContent(),
		"latest_text":         latest.GetDisplayContent(),
		"latest_sender":       latest.GetDisplayName(),
		"latest_from_me":      latest.GetFromMe(),
		"latest_message_id":   conv.GetLatestMessageID(),
		"last_timestamp":      conv.GetLastMessageTimestamp(),
		"unread":              conv.GetUnread(),
		"is_group":            conv.GetIsGroupChat(),
		"read_only":           conv.GetReadOnly(),
		"status":              conv.GetStatus().String(),
		"type":                conv.GetType().String(),
		"send_mode":           conv.GetSendMode().String(),
		"default_outgoing_id": conv.GetDefaultOutgoingID(),
		"other_participants":  conv.GetOtherParticipants(),
		"participants":        serializedParticipants,
		"participant_count":   len(participants),
		"pinned":              conv.GetPinned(),
		"group_avatar_url":    conv.GetGroupAvatarURL(),
		"raw_json":            protoJSON(conv),
	}
	if out["name"] == "" {
		out["name"] = latest.GetDisplayName()
	}
	return out
}

func serializeParticipant(participant *gmproto.Participant) map[string]any {
	if participant == nil {
		return map[string]any{}
	}
	id := participant.GetID()
	return map[string]any{
		"id_type":          id.GetType().String(),
		"number":           id.GetNumber(),
		"participant_id":   id.GetParticipantID(),
		"first_name":       participant.GetFirstName(),
		"full_name":        participant.GetFullName(),
		"formatted_number": participant.GetFormattedNumber(),
		"contact_id":       participant.GetContactID(),
		"is_me":            participant.GetIsMe(),
		"is_visible":       participant.GetIsVisible(),
		"avatar_hex_color": participant.GetAvatarHexColor(),
	}
}

func serializeMessage(msg *gmproto.Message) map[string]any {
	if msg == nil {
		return map[string]any{}
	}
	status := msg.GetMessageStatus().GetStatus()
	sender := msg.GetSenderParticipant()
	messageInfo := msg.GetMessageInfo()
	media := serializeMediaParts(messageInfo)
	reactions := serializeReactions(msg.GetReactions())
	reply := msg.GetReplyMessage()
	senderName := sender.GetFullName()
	if senderName == "" {
		senderName = sender.GetFirstName()
	}
	if senderName == "" {
		senderName = sender.GetFormattedNumber()
	}
	return map[string]any{
		"kind":                  "message",
		"conversation_id":       msg.GetConversationID(),
		"message_id":            msg.GetMessageID(),
		"participant_id":        msg.GetParticipantID(),
		"sender_participant":    serializeParticipant(sender),
		"sender_name":           senderName,
		"text":                  extractText(msg),
		"timestamp":             msg.GetTimestamp(),
		"type":                  msg.GetType(),
		"msg_type":              msg.GetMsgType().GetType(),
		"from_me":               sender.GetIsMe() || status < gmproto.MessageStatusType_INCOMING_COMPLETE,
		"status":                status.String(),
		"status_code":           int32(status),
		"status_text":           msg.GetMessageStatus().GetStatusText(),
		"status_error":          msg.GetMessageStatus().GetErrMsg(),
		"message_info_count":    len(messageInfo),
		"text_part_count":       countTextParts(messageInfo),
		"media_count":           len(media),
		"media":                 media,
		"reaction_count":        len(reactions),
		"reactions":             reactions,
		"reply_message_id":      reply.GetMessageID(),
		"reply_conversation_id": reply.GetConversationID(),
		"has_reply":             reply != nil,
		"subject":               msg.GetSubject(),
		"raw_json":              protoJSON(msg),
	}
}

func serializeMediaParts(infos []*gmproto.MessageInfo) []map[string]any {
	media := make([]map[string]any, 0)
	for _, info := range infos {
		if info == nil || info.GetMediaContent() == nil {
			continue
		}
		item := info.GetMediaContent()
		dimensions := item.GetDimensions()
		media = append(media, map[string]any{
			"action_message_id":            info.GetActionMessageID(),
			"format":                       item.GetFormat().String(),
			"media_id":                     item.GetMediaID(),
			"thumbnail_media_id":           item.GetThumbnailMediaID(),
			"name":                         item.GetMediaName(),
			"mime_type":                    item.GetMimeType(),
			"size":                         item.GetSize(),
			"width":                        dimensions.GetWidth(),
			"height":                       dimensions.GetHeight(),
			"has_media_data":               len(item.GetMediaData()) > 0,
			"media_data_b64":               base64.StdEncoding.EncodeToString(item.GetMediaData()),
			"has_decryption_key":           len(item.GetDecryptionKey()) > 0,
			"decryption_key_b64":           base64.StdEncoding.EncodeToString(item.GetDecryptionKey()),
			"has_thumbnail_decryption_key": len(item.GetThumbnailDecryptionKey()) > 0,
			"thumbnail_decryption_key_b64": base64.StdEncoding.EncodeToString(item.GetThumbnailDecryptionKey()),
		})
	}
	return media
}

func serializeReactions(reactions []*gmproto.ReactionEntry) []map[string]any {
	serialized := make([]map[string]any, 0, len(reactions))
	for _, reaction := range reactions {
		if reaction == nil {
			continue
		}
		data := reaction.GetData()
		serialized = append(serialized, map[string]any{
			"unicode":         data.GetUnicode(),
			"type":            data.GetType().String(),
			"participant_ids": reaction.GetParticipantIDs(),
		})
	}
	return serialized
}

func getOutgoingParticipant(conv *gmproto.Conversation) (string, *gmproto.SIMPayload) {
	outgoingID := conv.GetDefaultOutgoingID()
	var simPayload *gmproto.SIMPayload
	for _, participant := range conv.GetParticipants() {
		if participant.GetID().GetParticipantID() == outgoingID || participant.GetIsMe() {
			simPayload = participant.GetSimPayload()
			if outgoingID == "" {
				outgoingID = participant.GetID().GetParticipantID()
			}
			break
		}
	}
	return outgoingID, simPayload
}

func sendPayload(client *libgm.Client, conv *gmproto.Conversation, tmp string, infos []*gmproto.MessageInfo) (*gmproto.SendMessageResponse, error) {
	outgoingID, simPayload := getOutgoingParticipant(conv)
	return client.SendMessage(&gmproto.SendMessageRequest{
		ConversationID: conv.GetConversationID(),
		MessagePayload: &gmproto.MessagePayload{
			TmpID:          tmp,
			ConversationID: conv.GetConversationID(),
			ParticipantID:  outgoingID,
			TmpID2:         tmp,
			MessageInfo:    infos,
		},
		SIMPayload: simPayload,
		TmpID:      tmp,
		ForceRCS: conv.GetType() == gmproto.ConversationType_RCS &&
			conv.GetSendMode() == gmproto.ConversationSendMode_SEND_MODE_AUTO,
	})
}

func countTextParts(infos []*gmproto.MessageInfo) int {
	count := 0
	for _, info := range infos {
		if info != nil && info.GetMessageContent() != nil {
			count++
		}
	}
	return count
}

func enqueueEvent(queue chan map[string]any, event map[string]any) {
	select {
	case queue <- event:
	default:
		logger.Warn().Msg("event queue full, dropping event")
	}
}

func enqueueConversationSnapshot(client *libgm.Client, queue chan map[string]any, count int) {
	resp, err := client.ListConversations(count, gmproto.ListConversationsRequest_INBOX)
	if err != nil {
		enqueueEvent(queue, map[string]any{
			"kind":  "conversation_list_error",
			"error": err.Error(),
		})
		return
	}
	enqueueEvent(queue, map[string]any{
		"kind":  "conversation_list_loaded",
		"count": len(resp.GetConversations()),
	})
	for _, conv := range resp.GetConversations() {
		enqueueEvent(queue, serializeConversation(conv))
	}
}

func handleClientEvent(client *libgm.Client, queue chan map[string]any, evt any) {
	enqueueEvent(queue, serializeEvent(evt))
	if _, ok := evt.(*events.ClientReady); ok {
		go enqueueConversationSnapshot(client, queue, 30)
	}
}

func extractText(m *gmproto.Message) string {
	if m == nil {
		return ""
	}
	var parts []string
	for _, info := range m.GetMessageInfo() {
		if info == nil {
			continue
		}
		if mc, ok := info.GetData().(*gmproto.MessageInfo_MessageContent); ok && mc != nil && mc.MessageContent != nil {
			parts = append(parts, mc.MessageContent.GetContent())
		}
	}
	return strings.Join(parts, "\n")
}

// ---- C-exported API ---------------------------------------------------------

// OBStartGaiaPairing kicks off cookie-based pairing in a goroutine.
// Returns {"ok":true} immediately; consume the result via OBPollPairingEvent.
//
//export OBStartGaiaPairing
func OBStartGaiaPairing(cookies *C.char) *C.char {
	cookieMap := parseCookies(C.GoString(cookies))
	if len(cookieMap) == 0 {
		return jsonErr("no cookies parsed from input")
	}

	auth := libgm.NewAuthData()
	auth.SetCookies(cookieMap)

	pairQueue := make(chan map[string]any, 16)
	eventQueue := make(chan map[string]any, 256)

	client := libgm.NewClient(auth, nil, logger)
	client.SetEventHandler(func(evt any) {
		handleClientEvent(client, eventQueue, evt)
	})

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
	setState(&bridgeState{
		client:     client,
		authData:   auth,
		pairQueue:  pairQueue,
		eventQueue: eventQueue,
		pairCancel: cancel,
	})

	go func() {
		defer cancel()
		err := client.DoGaiaPairing(ctx, func(emoji string) {
			pairQueue <- map[string]any{"type": "emoji", "emoji": emoji}
		})
		if err != nil {
			pairQueue <- map[string]any{"type": "error", "error": err.Error()}
			return
		}
		pairQueue <- map[string]any{"type": "success"}
	}()

	return jsonOK()
}

// OBPollPairingEvent blocks up to timeoutMs for the next pairing-flow event.
// Returns {"type":"emoji"|"success"|"error"|"timeout"|"none", ...}.
//
//export OBPollPairingEvent
func OBPollPairingEvent(timeoutMs C.int) *C.char {
	s := getState()
	if s == nil {
		return cString(`{"type":"none"}`)
	}
	select {
	case ev := <-s.pairQueue:
		b, _ := json.Marshal(ev)
		return cString(string(b))
	case <-time.After(time.Duration(timeoutMs) * time.Millisecond):
		return cString(`{"type":"timeout"}`)
	}
}

// OBPollEvent blocks up to timeoutMs for the next post-pairing event from libgm.
//
//export OBPollEvent
func OBPollEvent(timeoutMs C.int) *C.char {
	s := getState()
	if s == nil {
		return cString(`{"kind":"none"}`)
	}
	select {
	case ev := <-s.eventQueue:
		b, _ := json.Marshal(ev)
		return cString(string(b))
	case <-time.After(time.Duration(timeoutMs) * time.Millisecond):
		return cString(`{"kind":"timeout"}`)
	}
}

// OBListConversations fetches recent inbox conversations.
//
//export OBListConversations
func OBListConversations(count C.int) *C.char {
	s := getState()
	if s == nil || s.client == nil {
		return jsonErr("no active session")
	}
	if count <= 0 {
		count = 30
	}
	resp, err := s.client.ListConversations(int(count), gmproto.ListConversationsRequest_INBOX)
	if err != nil {
		return jsonErr("list conversations: %v", err)
	}
	conversations := resp.GetConversations()
	out := make([]map[string]any, 0, len(conversations))
	for _, conv := range conversations {
		out = append(out, serializeConversation(conv))
	}
	b, _ := json.Marshal(map[string]any{
		"ok":    true,
		"items": out,
	})
	return cString(string(b))
}

// OBGetConversation fetches one full conversation by ID.
//
//export OBGetConversation
func OBGetConversation(conversationID *C.char) *C.char {
	s := getState()
	if s == nil || s.client == nil {
		return jsonErr("no active session")
	}
	id := strings.TrimSpace(C.GoString(conversationID))
	if id == "" {
		return jsonErr("conversation id is empty")
	}
	conv, err := s.client.GetConversation(id)
	if err != nil {
		return jsonErr("get conversation: %v", err)
	}
	msgResp, err := s.client.FetchMessages(id, 50, nil)
	if err != nil {
		return jsonErr("fetch messages: %v", err)
	}
	messages := msgResp.GetMessages()
	serializedMessages := make([]map[string]any, 0, len(messages))
	for _, msg := range messages {
		serializedMessages = append(serializedMessages, serializeMessage(msg))
	}
	b, _ := json.Marshal(map[string]any{
		"ok":             true,
		"conversation":   serializeConversation(conv),
		"messages":       serializedMessages,
		"message_count":  len(serializedMessages),
		"total_messages": msgResp.GetTotalMessages(),
	})
	return cString(string(b))
}

// OBDownloadMedia downloads and decrypts one Google Messages media object.
//
//export OBDownloadMedia
func OBDownloadMedia(mediaID *C.char, decryptionKeyB64 *C.char) *C.char {
	s := getState()
	if s == nil || s.client == nil {
		return jsonErr("no active session")
	}
	id := strings.TrimSpace(C.GoString(mediaID))
	keyRaw := strings.TrimSpace(C.GoString(decryptionKeyB64))
	if id == "" {
		return jsonErr("media id is empty")
	}
	var key []byte
	if keyRaw != "" {
		decoded, err := base64.StdEncoding.DecodeString(keyRaw)
		if err != nil {
			return jsonErr("decode media key: %v", err)
		}
		key = decoded
	}
	data, err := s.client.DownloadMedia(id, key)
	if err != nil {
		return jsonErr("download media: %v", err)
	}
	b, _ := json.Marshal(map[string]any{
		"ok":       true,
		"media_id": id,
		"data_b64": base64.StdEncoding.EncodeToString(data),
		"size":     len(data),
	})
	return cString(string(b))
}

// OBSendTextMessage sends a text-only message to an existing conversation.
//
//export OBSendTextMessage
func OBSendTextMessage(conversationID *C.char, text *C.char, tmpID *C.char) *C.char {
	s := getState()
	if s == nil || s.client == nil {
		return jsonErr("no active session")
	}
	id := strings.TrimSpace(C.GoString(conversationID))
	body := C.GoString(text)
	tmp := strings.TrimSpace(C.GoString(tmpID))
	if id == "" {
		return jsonErr("conversation id is empty")
	}
	if strings.TrimSpace(body) == "" {
		return jsonErr("message text is empty")
	}
	if tmp == "" {
		tmp = fmt.Sprintf("openbubbles-%d", time.Now().UnixNano())
	}

	conv, err := s.client.GetConversation(id)
	if err != nil {
		return jsonErr("get conversation: %v", err)
	}

	resp, err := sendPayload(s.client, conv, tmp, []*gmproto.MessageInfo{{
		Data: &gmproto.MessageInfo_MessageContent{MessageContent: &gmproto.MessageContent{
			Content: body,
		}},
	}})
	if err != nil {
		return jsonErr("send message: %v", err)
	}
	status := resp.GetStatus()
	if status != gmproto.SendMessageResponse_SUCCESS {
		return jsonErr("send message status: %s", status.String())
	}
	b, _ := json.Marshal(map[string]any{
		"ok":     true,
		"tmp_id": tmp,
		"status": status.String(),
	})
	return cString(string(b))
}

// OBSendMediaMessage uploads and sends one media attachment to an existing conversation.
//
//export OBSendMediaMessage
func OBSendMediaMessage(conversationID *C.char, path *C.char, mimeType *C.char, fileName *C.char, tmpID *C.char) *C.char {
	s := getState()
	if s == nil || s.client == nil {
		return jsonErr("no active session")
	}
	id := strings.TrimSpace(C.GoString(conversationID))
	filePath := strings.TrimSpace(C.GoString(path))
	mime := strings.TrimSpace(C.GoString(mimeType))
	name := strings.TrimSpace(C.GoString(fileName))
	tmp := strings.TrimSpace(C.GoString(tmpID))
	if id == "" {
		return jsonErr("conversation id is empty")
	}
	if filePath == "" {
		return jsonErr("media path is empty")
	}
	if mime == "" {
		mime = "application/octet-stream"
	}
	if name == "" {
		parts := strings.Split(filePath, "/")
		name = parts[len(parts)-1]
	}
	if tmp == "" {
		tmp = fmt.Sprintf("openbubbles-media-%d", time.Now().UnixNano())
	}

	file, err := os.Open(filePath)
	if err != nil {
		return jsonErr("open media: %v", err)
	}
	data, err := io.ReadAll(file)
	_ = file.Close()
	if err != nil {
		return jsonErr("read media: %v", err)
	}
	if len(data) == 0 {
		return jsonErr("media file is empty")
	}

	conv, err := s.client.GetConversation(id)
	if err != nil {
		return jsonErr("get conversation: %v", err)
	}
	media, err := s.client.UploadMedia(data, name, mime)
	if err != nil {
		return jsonErr("upload media: %v", err)
	}
	resp, err := sendPayload(s.client, conv, tmp, []*gmproto.MessageInfo{{
		Data: &gmproto.MessageInfo_MediaContent{MediaContent: media},
	}})
	if err != nil {
		return jsonErr("send media message: %v", err)
	}
	status := resp.GetStatus()
	if status != gmproto.SendMessageResponse_SUCCESS {
		return jsonErr("send media message status: %s", status.String())
	}
	b, _ := json.Marshal(map[string]any{
		"ok":       true,
		"tmp_id":   tmp,
		"status":   status.String(),
		"media_id": media.GetMediaID(),
		"mime":     media.GetMimeType(),
	})
	return cString(string(b))
}

// OBSaveSession serializes AuthData to disk.
//
//export OBSaveSession
func OBSaveSession(path *C.char) *C.char {
	s := getState()
	if s == nil {
		return jsonErr("no active session")
	}
	data, err := json.Marshal(s.authData)
	if err != nil {
		return jsonErr("marshal: %v", err)
	}
	if err := os.WriteFile(C.GoString(path), data, 0o600); err != nil {
		return jsonErr("write: %v", err)
	}
	return jsonOK()
}

// OBLoadSession restores AuthData from disk and constructs a libgm.Client.
// Returns {"ok":true,"loaded":true} if a session was loaded, {"ok":true,"loaded":false}
// if the file does not exist, or an error.
//
//export OBLoadSession
func OBLoadSession(path *C.char) *C.char {
	p := C.GoString(path)
	data, err := os.ReadFile(p)
	if err != nil {
		if os.IsNotExist(err) {
			return cString(`{"ok":true,"loaded":false}`)
		}
		return jsonErr("read: %v", err)
	}
	auth := &libgm.AuthData{}
	if err := json.Unmarshal(data, auth); err != nil {
		return jsonErr("unmarshal: %v", err)
	}

	eventQueue := make(chan map[string]any, 256)
	client := libgm.NewClient(auth, nil, logger)
	client.SetEventHandler(func(evt any) {
		handleClientEvent(client, eventQueue, evt)
	})

	setState(&bridgeState{
		client:     client,
		authData:   auth,
		pairQueue:  make(chan map[string]any, 16),
		eventQueue: eventQueue,
	})
	return cString(`{"ok":true,"loaded":true}`)
}

// OBConnect calls Connect() on the active client (after pairing or restoring a session).
//
//export OBConnect
func OBConnect() *C.char {
	s := getState()
	if s == nil {
		return jsonErr("no active session")
	}
	if err := s.client.Connect(); err != nil {
		return jsonErr("connect: %v", err)
	}
	return jsonOK()
}

// OBHasSession returns 1 if a client+authdata pair is currently loaded.
//
//export OBHasSession
func OBHasSession() C.int {
	if getState() == nil {
		return 0
	}
	return 1
}

// OBLogout clears the active session (does not persist).
//
//export OBLogout
func OBLogout() *C.char {
	s := getState()
	if s == nil {
		return jsonOK()
	}
	if s.client != nil {
		s.client.Disconnect()
	}
	setState(nil)
	return jsonOK()
}

// OBFreeString frees a C string previously returned from this library.
//
//export OBFreeString
func OBFreeString(p *C.char) {
	C.free(unsafe.Pointer(p))
}
