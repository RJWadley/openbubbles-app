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
	"os"
	"strings"
	"sync"
	"time"
	"unsafe"

	"github.com/rs/zerolog"
	"go.mau.fi/mautrix-gmessages/pkg/libgm"
	"go.mau.fi/mautrix-gmessages/pkg/libgm/events"
	"go.mau.fi/mautrix-gmessages/pkg/libgm/gmproto"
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
	case *events.PairSuccessful:
		out["kind"] = "pair_successful"
		out["phone_id"] = e.PhoneID
	case *events.ClientReady:
		out["kind"] = "client_ready"
	case *events.AuthTokenRefreshed:
		out["kind"] = "auth_token_refreshed"
	case *events.GaiaLoggedOut:
		out["kind"] = "gaia_logged_out"
	case *events.NoDataReceived:
		out["kind"] = "no_data_received"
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
	default:
		out["kind"] = "unknown"
		out["debug"] = fmt.Sprintf("%T %+v", evt, evt)
	}
	return out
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
		select {
		case eventQueue <- serializeEvent(evt):
		default:
			logger.Warn().Msg("event queue full, dropping event")
		}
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
		select {
		case eventQueue <- serializeEvent(evt):
		default:
		}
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
