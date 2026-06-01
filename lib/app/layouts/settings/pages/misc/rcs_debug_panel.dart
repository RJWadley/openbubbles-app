// Google Messages (RCS) integration surface.
// Pairs via cookie-based Gaia flow (no QR -- Google killed that path), streams
// libgm events, and can import RCS conversations into the local chat list.

import 'dart:async';
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io' show Platform;
import 'dart:isolate';

import 'package:bluebubbles/app/layouts/settings/widgets/settings_widgets.dart';
import 'package:bluebubbles/app/wrappers/stateful_boilerplate.dart';
import 'package:bluebubbles/database/models.dart';
import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/services/rcs/rcs_bridge_service.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/src/rust/api/rcs.dart' as rcs;
import 'package:collection/collection.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:tuple/tuple.dart';

const _rcsCookieNames = <String>{
  'SID',
  'HSID',
  'SSID',
  'OSID',
  'APISID',
  'SAPISID',
  '__Secure-1PSIDTS',
};

typedef _OBListConversationsNative = ffi.Pointer<Utf8> Function(ffi.Int32);
typedef _OBListConversationsDart = ffi.Pointer<Utf8> Function(int);
typedef _OBGetConversationNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
);
typedef _OBGetConversationDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
);
typedef _OBFreeStringNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _OBFreeStringDart = void Function(ffi.Pointer<Utf8>);

String _listRcsConversationsRaw() {
  return _RcsBridgeFfi.instance.listConversationsRaw(30);
}

String _getRcsConversationRaw(String conversationId) {
  return _RcsBridgeFfi.instance.getConversationRaw(conversationId);
}

class _RcsBridgeFfi {
  _RcsBridgeFfi._()
      : _lib = Platform.isAndroid
            ? ffi.DynamicLibrary.open('libgmessages_bridge.so')
            : ffi.DynamicLibrary.process() {
    _listConversations = _lib.lookupFunction<_OBListConversationsNative,
        _OBListConversationsDart>('OBListConversations');
    _getConversation =
        _lib.lookupFunction<_OBGetConversationNative, _OBGetConversationDart>(
            'OBGetConversation');
    _freeString = _lib.lookupFunction<_OBFreeStringNative, _OBFreeStringDart>(
      'OBFreeString',
    );
  }

  static final _RcsBridgeFfi instance = _RcsBridgeFfi._();

  final ffi.DynamicLibrary _lib;
  late final _OBListConversationsDart _listConversations;
  late final _OBGetConversationDart _getConversation;
  late final _OBFreeStringDart _freeString;

  String listConversationsRaw(int count) {
    final ptr = _listConversations(count);
    if (ptr == ffi.nullptr) return '';
    try {
      return ptr.toDartString();
    } finally {
      _freeString(ptr);
    }
  }

  String getConversationRaw(String conversationId) {
    final id = conversationId.toNativeUtf8();
    ffi.Pointer<Utf8> ptr = ffi.nullptr;
    try {
      ptr = _getConversation(id);
      if (ptr == ffi.nullptr) return '';
      return ptr.toDartString();
    } finally {
      malloc.free(id);
      if (ptr != ffi.nullptr) {
        _freeString(ptr);
      }
    }
  }
}

class _RcsConversation {
  const _RcsConversation({
    required this.conversationId,
    required this.name,
    required this.latestText,
    required this.latestSender,
    required this.latestFromMe,
    required this.latestMessageId,
    required this.lastTimestamp,
    required this.unread,
    required this.isGroup,
    required this.readOnly,
    required this.status,
    required this.type,
    required this.sendMode,
    required this.defaultOutgoingId,
    required this.participantCount,
    required this.participants,
    required this.otherParticipants,
    required this.rawJson,
  });

  final String conversationId;
  final String name;
  final String latestText;
  final String latestSender;
  final bool latestFromMe;
  final String latestMessageId;
  final int lastTimestamp;
  final bool unread;
  final bool isGroup;
  final bool readOnly;
  final String status;
  final String type;
  final String sendMode;
  final String defaultOutgoingId;
  final int participantCount;
  final List<_RcsParticipant> participants;
  final List<String> otherParticipants;
  final String rawJson;

  factory _RcsConversation.fromJson(Map<String, dynamic> json) {
    return _RcsConversation(
      conversationId: json['conversation_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      latestText: json['latest_text']?.toString() ?? '',
      latestSender: json['latest_sender']?.toString() ?? '',
      latestFromMe: json['latest_from_me'] == true,
      latestMessageId: json['latest_message_id']?.toString() ?? '',
      lastTimestamp: (json['last_timestamp'] as num?)?.toInt() ?? 0,
      unread: json['unread'] == true,
      isGroup: json['is_group'] == true,
      readOnly: json['read_only'] == true,
      status: json['status']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      sendMode: json['send_mode']?.toString() ?? '',
      defaultOutgoingId: json['default_outgoing_id']?.toString() ?? '',
      participantCount: (json['participant_count'] as num?)?.toInt() ?? 0,
      participants: (json['participants'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_RcsParticipant.fromJson)
          .toList(),
      otherParticipants:
          (json['other_participants'] as List<dynamic>? ?? const [])
              .map((item) => item.toString())
              .toList(),
      rawJson: json['raw_json']?.toString() ?? jsonEncode(json),
    );
  }
}

class _RcsParticipant {
  const _RcsParticipant({
    required this.participantId,
    required this.number,
    required this.fullName,
    required this.firstName,
    required this.formattedNumber,
    required this.contactId,
    required this.isMe,
    required this.idType,
  });

  final String participantId;
  final String number;
  final String fullName;
  final String firstName;
  final String formattedNumber;
  final String contactId;
  final bool isMe;
  final String idType;

  factory _RcsParticipant.fromJson(Map<String, dynamic> json) {
    return _RcsParticipant(
      participantId: json['participant_id']?.toString() ?? '',
      number: json['number']?.toString() ?? '',
      fullName: json['full_name']?.toString() ?? '',
      firstName: json['first_name']?.toString() ?? '',
      formattedNumber: json['formatted_number']?.toString() ?? '',
      contactId: json['contact_id']?.toString() ?? '',
      isMe: json['is_me'] == true,
      idType: json['id_type']?.toString() ?? '',
    );
  }

  String get displayName {
    if (fullName.isNotEmpty) return fullName;
    if (firstName.isNotEmpty) return firstName;
    if (formattedNumber.isNotEmpty) return formattedNumber;
    if (number.isNotEmpty) return number;
    return participantId;
  }
}

class _RcsMessage {
  const _RcsMessage({
    required this.messageId,
    required this.participantId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    required this.fromMe,
    required this.status,
    required this.statusCode,
    required this.statusText,
    required this.statusError,
    required this.messageInfoCount,
    required this.textPartCount,
    required this.mediaCount,
    required this.reactionCount,
    required this.replyMessageId,
    required this.hasReply,
    required this.subject,
    required this.media,
    required this.reactions,
    required this.rawJson,
  });

  final String messageId;
  final String participantId;
  final String senderName;
  final String text;
  final int timestamp;
  final bool fromMe;
  final String status;
  final int statusCode;
  final String statusText;
  final String statusError;
  final int messageInfoCount;
  final int textPartCount;
  final int mediaCount;
  final int reactionCount;
  final String replyMessageId;
  final bool hasReply;
  final String subject;
  final List<Map<String, dynamic>> media;
  final List<Map<String, dynamic>> reactions;
  final String rawJson;

  factory _RcsMessage.fromJson(Map<String, dynamic> json) {
    return _RcsMessage(
      messageId: json['message_id']?.toString() ?? '',
      participantId: json['participant_id']?.toString() ?? '',
      senderName: json['sender_name']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
      fromMe: json['from_me'] == true,
      status: json['status']?.toString() ?? '',
      statusCode: (json['status_code'] as num?)?.toInt() ?? 0,
      statusText: json['status_text']?.toString() ?? '',
      statusError: json['status_error']?.toString() ?? '',
      messageInfoCount: (json['message_info_count'] as num?)?.toInt() ?? 0,
      textPartCount: (json['text_part_count'] as num?)?.toInt() ?? 0,
      mediaCount: (json['media_count'] as num?)?.toInt() ?? 0,
      reactionCount: (json['reaction_count'] as num?)?.toInt() ?? 0,
      replyMessageId: json['reply_message_id']?.toString() ?? '',
      hasReply: json['has_reply'] == true,
      subject: json['subject']?.toString() ?? '',
      media: (json['media'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(),
      reactions: (json['reactions'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(),
      rawJson: json['raw_json']?.toString() ?? jsonEncode(json),
    );
  }

  Map<String, dynamic> toIdentityJson() {
    return {
      'message_id': messageId,
      'participant_id': participantId,
      'sender_name': senderName,
      'timestamp': timestamp,
      'from_me': fromMe,
      'status': status,
      'status_code': statusCode,
      'text_length': text.length,
      'text_part_count': textPartCount,
      'media_count': mediaCount,
      'reaction_count': reactionCount,
      'reply_message_id': replyMessageId,
    };
  }
}

class _RcsConversationDetail {
  const _RcsConversationDetail({
    required this.conversation,
    required this.messages,
    required this.totalMessages,
    required this.rawJson,
  });

  final _RcsConversation conversation;
  final List<_RcsMessage> messages;
  final int totalMessages;
  final String rawJson;

  factory _RcsConversationDetail.fromRaw(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final error = json['error']?.toString();
    if (error != null && error.isNotEmpty) {
      throw Exception(error);
    }
    return _RcsConversationDetail(
      conversation: _RcsConversation.fromJson(
        json['conversation'] as Map<String, dynamic>? ?? const {},
      ),
      messages: (json['messages'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_RcsMessage.fromJson)
          .toList(),
      totalMessages: (json['total_messages'] as num?)?.toInt() ?? 0,
      rawJson: raw,
    );
  }

  String get compactExport {
    return const JsonEncoder.withIndent('  ').convert({
      'conversation': {
        'conversation_id': conversation.conversationId,
        'latest_message_id': conversation.latestMessageId,
        'name': conversation.name,
        'type': conversation.type,
        'status': conversation.status,
        'send_mode': conversation.sendMode,
        'last_timestamp': conversation.lastTimestamp,
        'participant_count': conversation.participantCount,
        'other_participants': conversation.otherParticipants,
      },
      'participants': conversation.participants
          .map((participant) => {
                'participant_id': participant.participantId,
                'number': participant.number,
                'display_name': participant.displayName,
                'contact_id': participant.contactId,
                'is_me': participant.isMe,
                'id_type': participant.idType,
              })
          .toList(),
      'messages_loaded': messages.length,
      'total_messages': totalMessages,
      'messages': messages.map((message) => message.toIdentityJson()).toList(),
    });
  }
}

class _RcsImportResult {
  const _RcsImportResult({
    required this.conversations,
    required this.messages,
  });

  final int conversations;
  final int messages;
}

class _RcsLocalImporter {
  static const String service = 'RCS';

  static String chatGuid(String conversationId) =>
      'rcs:${base64Url.encode(utf8.encode(conversationId))}';

  static String messageGuid(String conversationId, String messageId) {
    final stableId = messageId.isNotEmpty
        ? messageId
        : '$conversationId:${DateTime.now().microsecondsSinceEpoch}';
    return 'rcs-msg:${base64Url.encode(utf8.encode(stableId))}';
  }

  static DateTime fromUnixish(int value) {
    if (value <= 0) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }
    if (value > 100000000000000) {
      return DateTime.fromMicrosecondsSinceEpoch(value, isUtc: true).toLocal();
    }
    return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true).toLocal();
  }

  static String participantAddress(_RcsParticipant participant) {
    if (participant.number.isNotEmpty) return participant.number;
    if (participant.formattedNumber.isNotEmpty) {
      return participant.formattedNumber;
    }
    if (participant.participantId.isNotEmpty) return participant.participantId;
    return participant.displayName;
  }

  static Handle handleForParticipant(_RcsParticipant participant) {
    final address = participantAddress(participant);
    return Handle(
      address: address,
      formattedAddress: participant.displayName == address
          ? participant.formattedNumber
          : participant.displayName,
      service: service,
    );
  }

  static Future<_RcsImportResult> importDetails(
    List<_RcsConversationDetail> details,
  ) async {
    var importedMessages = 0;
    final importedChats = <Chat>[];

    for (final detail in details) {
      final conversation = detail.conversation;
      if (conversation.conversationId.isEmpty) continue;

      final guid = chatGuid(conversation.conversationId);
      final participantHandles = _participantHandles(conversation);
      final title = conversation.name.isNotEmpty ? conversation.name : null;
      final existing = Chat.findOne(guid: guid);

      final chat = existing ??
          Chat(
            guid: guid,
            chatIdentifier: guid,
            displayName: title,
            participants: participantHandles,
            hasUnreadMessage: false,
            senderIsKnown: true,
            guidRefs: [guid, conversation.conversationId],
          );

      chat.chatIdentifier = guid;
      chat.displayName = title ?? chat.displayName;
      chat.hasUnreadMessage = false;
      chat.senderIsKnown = true;
      if (!chat.guidRefs.contains(conversation.conversationId)) {
        chat.guidRefs = [...chat.guidRefs, conversation.conversationId];
      }
      chat.usingHandle = null;

      final syncedChats = await Chat.bulkSyncChats([chat]);
      final savedChat = syncedChats.firstOrNull ?? Chat.findOne(guid: guid);
      if (savedChat == null) continue;

      _normalizeHandleRowIds(savedChat);
      savedChat.displayName = chat.displayName;
      savedChat.chatIdentifier = chat.chatIdentifier;
      savedChat.hasUnreadMessage = chat.hasUnreadMessage;
      savedChat.senderIsKnown = true;
      savedChat.guidRefs = chat.guidRefs;
      savedChat.usingHandle = chat.usingHandle;
      savedChat.save(
        updateDisplayName: true,
        updateHasUnreadMessage: true,
        updateGuidRefs: true,
        updateUsingHandle: true,
        updateSenderIsKnown: true,
      );

      final messages = <Message>[];
      for (final message in detail.messages) {
        messages.add(await _toLocalMessage(conversation, message, savedChat));
      }
      if (messages.isNotEmpty) {
        final savedMessages = await Chat.bulkSyncMessages(savedChat, messages);
        importedMessages += savedMessages.length;
        await Chat.syncLatestMessages([savedChat], true);
      }
      importedChats.add(savedChat);
    }

    if (importedChats.isNotEmpty) {
      Get.reload<ChatsService>(force: true);
      await chats.init(force: true);
    }
    return _RcsImportResult(
      conversations: importedChats.length,
      messages: importedMessages,
    );
  }

  static List<Handle> _participantHandles(_RcsConversation conversation) {
    final participants = conversation.participants
        .where((participant) => !participant.isMe)
        .map(handleForParticipant)
        .where((handle) => handle.address.isNotEmpty)
        .toList();
    if (participants.isNotEmpty) return participants;

    return conversation.otherParticipants
        .where((address) => address.isNotEmpty)
        .map((address) => Handle(address: address, service: service))
        .toList();
  }

  static void _normalizeHandleRowIds(Chat chat) {
    for (final handle in chat.handles) {
      if (handle.id != null && handle.originalROWID == null) {
        handle.originalROWID = handle.id;
        handle.save(matchOnOriginalROWID: true);
      }
    }
  }

  static Future<Message> _toLocalMessage(
    _RcsConversation conversation,
    _RcsMessage rcsMessage,
    Chat chat,
  ) async {
    final sender = _senderHandle(conversation, rcsMessage, chat);
    final attachments = await _attachmentsForMessage(conversation, rcsMessage);
    final text = rcsMessage.text.isNotEmpty
        ? rcsMessage.text
        : rcsMessage.mediaCount > 0 && attachments.isEmpty
            ? '[RCS media]'
            : '';
    final date = fromUnixish(rcsMessage.timestamp);

    return Message(
      guid: messageGuid(conversation.conversationId, rcsMessage.messageId),
      text: text,
      subject: rcsMessage.subject.isEmpty ? null : rcsMessage.subject,
      dateCreated: date,
      dateDelivered: rcsMessage.fromMe ? date : null,
      isFromMe: rcsMessage.fromMe,
      handle: sender,
      handleId: sender?.originalROWID,
      itemType: 0,
      hasAttachments: attachments.isNotEmpty,
      attachments: attachments,
      hasReactions: rcsMessage.reactionCount > 0,
      attributedBody: text.isEmpty ? const [] : [AttributedBody.raw(text)],
      metadata: {
        'source': 'rcs',
        'conversation_id': conversation.conversationId,
        'message_id': rcsMessage.messageId,
        'participant_id': rcsMessage.participantId,
        'sender_name': rcsMessage.senderName,
        'status': rcsMessage.status,
        'status_code': rcsMessage.statusCode,
        'status_text': rcsMessage.statusText,
        'reply_message_id': rcsMessage.replyMessageId,
        'media_count': rcsMessage.mediaCount,
        'reaction_count': rcsMessage.reactionCount,
        if (rcsMessage.media.isNotEmpty) 'media': rcsMessage.media,
        if (rcsMessage.reactions.isNotEmpty) 'reactions': rcsMessage.reactions,
      },
    )..chat.target = chat;
  }

  static Future<List<Attachment>> _attachmentsForMessage(
    _RcsConversation conversation,
    _RcsMessage message,
  ) async {
    final attachments = <Attachment>[];
    for (var i = 0; i < message.media.length; i++) {
      final attachment = await _attachmentForMedia(
        conversation,
        message,
        message.media[i],
        i,
      );
      if (attachment != null) {
        attachments.add(attachment);
      }
    }
    return attachments;
  }

  static Future<Attachment?> _attachmentForMedia(
    _RcsConversation conversation,
    _RcsMessage message,
    Map<String, dynamic> media,
    int index,
  ) async {
    final mediaId = _mediaString(media, 'media_id');
    final thumbId = _mediaString(media, 'thumbnail_media_id');
    final key = _mediaString(media, 'decryption_key_b64');
    final thumbKey = _mediaString(media, 'thumbnail_decryption_key_b64');
    final inline = _mediaString(media, 'media_data_b64');
    final selectedId = mediaId.isNotEmpty ? mediaId : thumbId;
    final selectedKey = mediaId.isNotEmpty ? key : thumbKey;
    final mimeType = _mediaString(media, 'mime_type');
    final name = _mediaString(media, 'name');

    Uint8List bytes;
    try {
      if (selectedId.isNotEmpty) {
        bytes = await RcsBridgeService.instance.downloadMedia(
          mediaId: selectedId,
          decryptionKey: selectedKey,
        );
      } else if (inline.isNotEmpty) {
        bytes = base64Decode(inline);
      } else {
        return null;
      }
    } catch (error) {
      debugPrint('RCS media download failed for $selectedId: $error');
      return null;
    }

    final attachment = Attachment(
      guid: _attachmentGuid(
        conversation.conversationId,
        message.messageId,
        selectedId,
        index,
      ),
      mimeType: mimeType.isEmpty ? null : mimeType,
      isOutgoing: message.fromMe,
      transferName: _attachmentName(name, mimeType, selectedId, index),
      totalBytes: bytes.length,
      width: (media['width'] as num?)?.toInt() ?? 0,
      height: (media['height'] as num?)?.toInt() ?? 0,
      bytes: bytes,
      metadata: {
        'source': 'rcs',
        'media_id': mediaId,
        'thumbnail_media_id': thumbId,
        'format': _mediaString(media, 'format'),
      },
    );
    await attachment.writeToDisk();
    attachment.bytes = null;
    return attachment;
  }

  static String _attachmentGuid(
    String conversationId,
    String messageId,
    String mediaId,
    int index,
  ) {
    final stableId = '$conversationId:$messageId:$mediaId:$index';
    return 'rcs-att:${base64Url.encode(utf8.encode(stableId))}';
  }

  static String _attachmentName(
    String name,
    String mimeType,
    String mediaId,
    int index,
  ) {
    if (name.isNotEmpty) return name.replaceAll(RegExp(r'[/\\]'), '_');
    final extension = mimeType.split('/').lastOrNull ?? 'bin';
    final safeId = mediaId.isEmpty ? index.toString() : mediaId;
    return 'rcs-media-$safeId.$extension'.replaceAll(RegExp(r'[/\\]'), '_');
  }

  static String _mediaString(Map<String, dynamic> media, String key) =>
      media[key]?.toString() ?? '';

  static Handle? _senderHandle(
    _RcsConversation conversation,
    _RcsMessage message,
    Chat chat,
  ) {
    final participant = conversation.participants.firstWhereOrNull(
      (item) => item.participantId == message.participantId,
    );
    final address = participant == null
        ? message.participantId
        : participantAddress(participant);
    if (address.isEmpty) return chat.handles.firstOrNull;

    return Handle.findOne(addressAndService: Tuple2(address, service)) ??
        chat.handles.firstWhereOrNull(
          (handle) => handle.address == address && handle.service == service,
        ) ??
        Handle(address: address, service: service).save();
  }
}

enum _PairPhase {
  unknown,
  loggedOut,
  cookieEntry,
  awaitingEmoji,
  showEmoji,
  pairing,
  connected,
  failed,
}

class RcsDebugPanel extends StatefulWidget {
  @override
  State<RcsDebugPanel> createState() => _RcsDebugPanelState();
}

class _RcsDebugPanelState extends OptimizedState<RcsDebugPanel> {
  final TextEditingController _cookieController = TextEditingController();
  final List<rcs.RcsEvent> _events = <rcs.RcsEvent>[];
  final List<_RcsConversation> _conversations = <_RcsConversation>[];
  final Set<String> _liveImportsInFlight = <String>{};
  StreamSubscription<rcs.RcsEvent>? _eventSub;

  _PairPhase _phase = _PairPhase.unknown;
  int _tabIndex = 0;
  bool _isRefreshingConversations = false;
  bool _isImportingConversations = false;
  String _emoji = '';
  String _statusLine = '';

  @override
  void initState() {
    super.initState();
    _restoreOrPrompt();
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    _cookieController.dispose();
    super.dispose();
  }

  Future<void> _restoreOrPrompt() async {
    try {
      final loaded = await rcs.rcsLoadSession(statePath: fs.appDocDir.path);
      if (!mounted) return;
      if (loaded) {
        await _afterPairOrRestore();
      } else {
        setState(() {
          _phase = _PairPhase.loggedOut;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.failed;
        _statusLine = 'Failed to restore session: $e';
      });
    }
  }

  Future<void> _afterPairOrRestore() async {
    setState(() {
      _phase = _PairPhase.pairing;
      _statusLine = 'Connecting...';
    });
    try {
      await rcs.rcsConnect();
      _startEventStream();
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.connected;
        _statusLine = 'Connected.';
      });
      _refreshConversations();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.failed;
        _statusLine = 'Connect failed: $e';
      });
    }
  }

  void _startEventStream() {
    _eventSub?.cancel();
    _eventSub = rcs.rcsEventStream().listen((event) {
      if (!mounted) return;
      setState(() {
        _events.insert(0, event);
        if (event.kind == 'conversation') {
          _upsertConversation(_RcsConversation.fromJson(
            jsonDecode(event.rawJson) as Map<String, dynamic>,
          ));
        }
        if ((event.kind == 'message' || event.kind == 'conversation') &&
            event.conversationId?.isNotEmpty == true) {
          _importLiveConversation(event.conversationId!);
        }
        if (_events.length > 200) _events.removeRange(200, _events.length);
      });
    });
  }

  Future<void> _importLiveConversation(String conversationId) async {
    if (!_liveImportsInFlight.add(conversationId)) return;
    try {
      final raw = await Isolate.run(() => _getRcsConversationRaw(conversationId));
      final detail = _RcsConversationDetail.fromRaw(raw);
      final result = await _RcsLocalImporter.importDetails([detail]);
      if (!mounted) return;
      setState(() {
        _statusLine = result.messages == 0
            ? 'RCS event received; no new local messages.'
            : 'Imported ${result.messages} RCS message${result.messages == 1 ? '' : 's'}.';
      });
    } catch (error) {
      debugPrint('RCS live import failed for $conversationId: $error');
    } finally {
      _liveImportsInFlight.remove(conversationId);
    }
  }

  void _upsertConversation(_RcsConversation conversation) {
    if (conversation.conversationId.isEmpty) return;
    final index = _conversations.indexWhere(
      (item) => item.conversationId == conversation.conversationId,
    );
    if (index >= 0) {
      _conversations[index] = conversation;
    } else {
      _conversations.insert(0, conversation);
    }
  }

  Future<void> _beginPair() async {
    final raw = _cookieController.text.trim();
    if (raw.isEmpty) {
      showSnackbar('No cookies', 'Paste a Cookie header value first.');
      return;
    }
    setState(() {
      _phase = _PairPhase.awaitingEmoji;
      _statusLine = 'Talking to Google...';
    });
    try {
      await rcs.rcsStartGaiaPairing(cookies: raw);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _PairPhase.failed;
        _statusLine = 'Pairing failed to start: $e';
      });
      return;
    }
    _pumpPairingLoop();
  }

  Future<void> _pumpPairingLoop() async {
    // Spin polling pair-flow events until we get a terminal result.
    while (mounted &&
        (_phase == _PairPhase.awaitingEmoji ||
            _phase == _PairPhase.showEmoji)) {
      final event = await rcs.rcsPollPairingEvent(timeoutMs: 5000);
      if (!mounted) return;
      if (event is rcs.RcsPairingEvent_Emoji) {
        setState(() {
          _phase = _PairPhase.showEmoji;
          _emoji = event.field0;
          _statusLine =
              'Open Google Messages on your phone and tap the matching emoji.';
        });
      } else if (event is rcs.RcsPairingEvent_Success) {
        try {
          await rcs.rcsSaveSession(statePath: fs.appDocDir.path);
        } catch (_) {
          // Non-fatal for prototype.
        }
        await _afterPairOrRestore();
        return;
      } else if (event is rcs.RcsPairingEvent_Error) {
        setState(() {
          _phase = _PairPhase.failed;
          _statusLine = 'Pairing failed: ${event.field0}';
        });
        return;
      }
      // Timeout / None -> keep polling.
    }
  }

  Future<void> _logout() async {
    _eventSub?.cancel();
    _eventSub = null;
    try {
      await rcs.rcsLogout();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _events.clear();
      _conversations.clear();
      _emoji = '';
      _statusLine = '';
      _phase = _PairPhase.loggedOut;
      _cookieController.clear();
    });
  }

  Future<void> _refreshConversations() async {
    setState(() {
      _isRefreshingConversations = true;
      _statusLine = 'Loading conversations...';
    });
    try {
      final raw = await Isolate.run(_listRcsConversationsRaw);
      final response = jsonDecode(raw) as Map<String, dynamic>;
      final error = response['error']?.toString();
      if (error != null && error.isNotEmpty) {
        throw Exception(error);
      }
      final items = (response['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(_RcsConversation.fromJson)
          .where((conversation) => conversation.conversationId.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _conversations
          ..clear()
          ..addAll(items);
        _statusLine = _conversations.isEmpty
            ? 'No inbox conversations returned.'
            : 'Loaded ${_conversations.length} conversations.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _conversations.clear();
        for (final event in _events.reversed) {
          if (event.kind != 'conversation') continue;
          _upsertConversation(_RcsConversation.fromJson(
            jsonDecode(event.rawJson) as Map<String, dynamic>,
          ));
        }
        _statusLine = _conversations.isEmpty
            ? 'Conversation sync failed: $e'
            : 'Conversation sync failed; showing ${_conversations.length} from events.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshingConversations = false;
        });
      }
    }
  }

  Future<void> _importConversationsToChats() async {
    if (_isImportingConversations) return;
    if (_conversations.isEmpty) {
      await _refreshConversations();
    }
    if (_conversations.isEmpty) {
      showSnackbar('No conversations', 'Load RCS conversations first.');
      return;
    }

    setState(() {
      _isImportingConversations = true;
      _statusLine = 'Importing RCS conversations...';
    });
    try {
      final details = <_RcsConversationDetail>[];
      for (var i = 0; i < _conversations.length; i++) {
        final conversation = _conversations[i];
        if (!mounted) return;
        setState(() {
          _statusLine =
              'Importing ${i + 1}/${_conversations.length}: ${conversation.name.isEmpty ? conversation.conversationId : conversation.name}';
        });
        final raw = _getRcsConversationRaw(conversation.conversationId);
        details.add(_RcsConversationDetail.fromRaw(raw));
      }
      final result = await _RcsLocalImporter.importDetails(details);
      if (!mounted) return;
      setState(() {
        _statusLine =
            'Imported ${result.conversations} RCS conversations and ${result.messages} messages.';
      });
      showSnackbar('RCS imported', _statusLine);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusLine = 'RCS import failed: $e';
      });
      showSnackbar('RCS import failed', e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isImportingConversations = false;
        });
      }
    }
  }

  Future<void> _inspectConversation(_RcsConversation conversation) async {
    await ns.pushSettings(
      context,
      _RcsConversationDetailPanel(conversation: conversation),
    );
  }

  Future<void> _openGoogleSignIn() async {
    await ns.pushSettings(
      context,
      _RcsGoogleAuthPanel(
        onCookiesCaptured: (cookies) {
          _cookieController.text = cookies;
          setState(() {
            _phase = _PairPhase.cookieEntry;
            _statusLine = 'Google cookies captured. Tap Pair with Google.';
          });
        },
      ),
    );
  }

  // ---- UI ------------------------------------------------------------------

  Widget _statusCard() {
    if (_statusLine.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Text(_statusLine, style: context.theme.textTheme.bodyMedium),
    );
  }

  Widget _cookieEntry() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: _openGoogleSignIn,
            icon: const Icon(Icons.login),
            label: const Text('Sign in with Google'),
          ),
          const SizedBox(height: 16),
          Text(
            'Paste your Google account cookies for messages.google.com.\n'
            'Format: name=value; name=value; ...\n'
            'Required: SID, HSID, SSID, OSID, APISID, SAPISID '
            '(and __Secure-1PSIDTS if present).',
            style: context.theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _cookieController,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'SID=...; HSID=...; SSID=...',
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _beginPair,
            child: const Text('Pair with Google'),
          ),
        ],
      ),
    );
  }

  Widget _emojiCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
      child: Column(
        children: [
          Text(_emoji, style: const TextStyle(fontSize: 96)),
          const SizedBox(height: 12),
          Text(
            'Open Google Messages on your phone and tap the matching emoji to '
            'confirm pairing.',
            textAlign: TextAlign.center,
            style: context.theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _eventTile(rcs.RcsEvent ev) {
    final subtitle = StringBuffer();
    if (ev.text != null && ev.text!.isNotEmpty) {
      subtitle.writeln(ev.text!);
    }
    if (ev.conversationId != null) {
      subtitle.writeln('conv=${ev.conversationId}');
    }
    if (ev.participantId != null) {
      subtitle.writeln('from=${ev.participantId}');
    }
    if (ev.error != null) {
      subtitle.writeln('error=${ev.error}');
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: ListTile(
        title:
            Text(ev.kind, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle.toString().trim()),
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: ev.rawJson));
          showSnackbar('Copied', 'Raw event JSON copied to clipboard.');
        },
      ),
    );
  }

  Widget _tabs() {
    if (_phase != _PairPhase.connected) return const SizedBox.shrink();
    return Material(
      color: headerColor,
      child: TabBar(
        onTap: (index) => setState(() => _tabIndex = index),
        tabs: const [
          Tab(text: 'Events'),
          Tab(text: 'Conversations'),
        ],
      ),
    );
  }

  Widget _connectedHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _tabIndex == 0
                ? 'Events: ${_events.length}'
                : 'Conversations: ${_conversations.length}',
            style: context.theme.textTheme.bodyMedium,
          ),
          Row(
            children: [
              if (_tabIndex == 1)
                IconButton(
                  icon: _isRefreshingConversations
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  tooltip: 'Sync conversations',
                  onPressed:
                      _isRefreshingConversations ? null : _refreshConversations,
                ),
              if (_tabIndex == 1)
                IconButton(
                  icon: _isImportingConversations
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.archive_outlined),
                  tooltip: 'Import to chats',
                  onPressed: _isImportingConversations
                      ? null
                      : _importConversationsToChats,
                ),
              TextButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                onPressed: _logout,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _conversationTile(_RcsConversation conversation) {
    final title = conversation.name.isNotEmpty
        ? conversation.name
        : conversation.conversationId;
    final subtitle = StringBuffer();
    if (conversation.latestText.isNotEmpty) {
      subtitle.writeln(conversation.latestText);
    }
    if (conversation.latestSender.isNotEmpty) {
      subtitle.writeln('from=${conversation.latestSender}');
    }
    subtitle
      ..writeln('id=${conversation.conversationId}')
      ..writeln('${conversation.status} / ${conversation.sendMode}');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: ListTile(
        title: Text(
          title,
          style: TextStyle(
            fontWeight:
                conversation.unread ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        subtitle: Text(subtitle.toString().trim()),
        leading: Icon(
          conversation.isGroup ? Icons.group : Icons.person,
        ),
        trailing: conversation.readOnly
            ? const Icon(Icons.lock_outline)
            : const Icon(Icons.chevron_right),
        onTap: () => _inspectConversation(conversation),
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: conversation.rawJson));
          showSnackbar('Copied', 'Conversation JSON copied to clipboard.');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      _statusCard(),
      switch (_phase) {
        _PairPhase.unknown => const Padding(
            padding: EdgeInsets.all(24.0),
            child: Center(child: CircularProgressIndicator())),
        _PairPhase.loggedOut => _cookieEntry(),
        _PairPhase.cookieEntry => _cookieEntry(),
        _PairPhase.awaitingEmoji => const Padding(
            padding: EdgeInsets.all(24.0),
            child: Center(child: CircularProgressIndicator()),
          ),
        _PairPhase.showEmoji => _emojiCard(),
        _PairPhase.pairing => const Padding(
            padding: EdgeInsets.all(24.0),
            child: Center(child: CircularProgressIndicator()),
          ),
        _PairPhase.failed => Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                ElevatedButton(
                  onPressed: _logout,
                  child: const Text('Reset'),
                ),
              ],
            ),
          ),
        _PairPhase.connected => _connectedHeader(),
      },
      if (_phase == _PairPhase.connected && _tabIndex == 0)
        for (final ev in _events) _eventTile(ev),
      if (_phase == _PairPhase.connected && _tabIndex == 1)
        if (_conversations.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24.0),
            child: Center(child: Text('No conversations loaded.')),
          )
        else
          for (final conversation in _conversations)
            _conversationTile(conversation),
    ];

    return DefaultTabController(
      length: 2,
      child: SettingsScaffold(
        title: 'RCS (Google Messages)',
        initialHeader: 'Setup',
        iosSubtitle: iosSubtitle,
        materialSubtitle: materialSubtitle,
        tileColor: tileColor,
        headerColor: headerColor,
        stickyPrefix: _tabs(),
        bodySlivers: [
          SliverList(delegate: SliverChildListDelegate(children)),
        ],
      ),
    );
  }
}

class _RcsConversationDetailPanel extends StatefulWidget {
  const _RcsConversationDetailPanel({required this.conversation});

  final _RcsConversation conversation;

  @override
  State<_RcsConversationDetailPanel> createState() =>
      _RcsConversationDetailPanelState();
}

class _RcsConversationDetailPanelState
    extends OptimizedState<_RcsConversationDetailPanel> {
  late Future<_RcsConversationDetail> _detailFuture;
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _detailFuture = _load();
  }

  Future<_RcsConversationDetail> _load() async {
    final conversationId = widget.conversation.conversationId;
    final raw = await Isolate.run(() => _getRcsConversationRaw(conversationId));
    return _RcsConversationDetail.fromRaw(raw);
  }

  Future<void> _copyRaw(String raw) async {
    await Clipboard.setData(ClipboardData(text: raw));
    showSnackbar('Copied', 'Raw JSON copied to clipboard.');
  }

  String _title(_RcsConversation conversation) {
    if (conversation.name.isNotEmpty) return conversation.name;
    return conversation.conversationId;
  }

  Widget _messageTile(_RcsMessage message) {
    final body = message.text.isEmpty ? '(no text body)' : message.text;
    final sender = message.senderName.isNotEmpty
        ? message.senderName
        : message.participantId;
    final meta = <String>[
      if (sender.isNotEmpty) sender,
      if (message.messageId.isNotEmpty) 'id=${message.messageId}',
      if (message.mediaCount > 0) '${message.mediaCount} media',
      if (message.reactionCount > 0) '${message.reactionCount} reactions',
      if (message.hasReply) 'reply=${message.replyMessageId}',
      if (message.statusText.isNotEmpty) message.statusText,
      if (message.status.isNotEmpty) message.status,
    ].join(' / ');

    return Align(
      alignment: message.fromMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Card(
          margin: EdgeInsets.only(
            left: message.fromMe ? 56 : 12,
            right: message.fromMe ? 12 : 56,
            top: 4,
            bottom: 4,
          ),
          child: ListTile(
            title: Text(body),
            subtitle: meta.isEmpty ? null : Text(meta),
            onLongPress: () => _copyRaw(message.rawJson),
          ),
        ),
      ),
    );
  }

  Widget _fieldRow(String label, Object? value) {
    final text = value == null ? '' : value.toString();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 3.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(label, style: context.theme.textTheme.bodySmall),
          ),
          Expanded(
            child:
                SelectableText(text, style: context.theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 18.0, 16.0, 6.0),
      child: Text(title, style: context.theme.textTheme.titleMedium),
    );
  }

  Widget _participantTile(_RcsParticipant participant) {
    final subtitle = <String>[
      if (participant.participantId.isNotEmpty)
        'pid=${participant.participantId}',
      if (participant.number.isNotEmpty) participant.number,
      if (participant.contactId.isNotEmpty) 'contact=${participant.contactId}',
      if (participant.idType.isNotEmpty) participant.idType,
    ].join('\n');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: ListTile(
        leading: Icon(participant.isMe ? Icons.person_pin : Icons.person),
        title: Text(participant.displayName),
        subtitle: subtitle.isEmpty ? null : Text(subtitle),
      ),
    );
  }

  Widget _diagnosticMessageTile(_RcsMessage message) {
    final details = <String>[
      'timestamp=${message.timestamp}',
      'participant=${message.participantId}',
      'from_me=${message.fromMe}',
      'status=${message.status} (${message.statusCode})',
      'parts text=${message.textPartCount} media=${message.mediaCount} info=${message.messageInfoCount}',
      if (message.replyMessageId.isNotEmpty) 'reply=${message.replyMessageId}',
      if (message.statusError.isNotEmpty) 'error=${message.statusError}',
      if (message.media.isNotEmpty) 'media=${jsonEncode(message.media)}',
      if (message.reactions.isNotEmpty)
        'reactions=${jsonEncode(message.reactions)}',
    ].join('\n');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: ListTile(
        title: SelectableText(
          message.messageId.isEmpty ? '(no message id)' : message.messageId,
        ),
        subtitle: SelectableText(details),
        onLongPress: () => _copyRaw(message.rawJson),
      ),
    );
  }

  Widget _inspector(_RcsConversationDetail detail) {
    final conversation = detail.conversation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('Conversation Identity'),
        _fieldRow('conversation_id', conversation.conversationId),
        _fieldRow('latest_message_id', conversation.latestMessageId),
        _fieldRow('name', conversation.name),
        _fieldRow('type', conversation.type),
        _fieldRow('status', conversation.status),
        _fieldRow('send_mode', conversation.sendMode),
        _fieldRow('last_timestamp', conversation.lastTimestamp),
        _fieldRow('default_outgoing_id', conversation.defaultOutgoingId),
        _fieldRow(
            'other_participants', conversation.otherParticipants.join(', ')),
        _fieldRow('latest_text', conversation.latestText),
        _sectionTitle('Participants'),
        if (conversation.participants.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text('No normalized participants returned.'),
          )
        else
          for (final participant in conversation.participants)
            _participantTile(participant),
        _sectionTitle('Message Identity'),
        if (detail.messages.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text('No messages returned.'),
          )
        else
          for (final message in detail.messages)
            _diagnosticMessageTile(message),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: SettingsScaffold(
        title: _title(widget.conversation),
        initialHeader: 'Messages',
        iosSubtitle: iosSubtitle,
        materialSubtitle: materialSubtitle,
        tileColor: tileColor,
        headerColor: headerColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.copy),
            tooltip: 'Copy latest export',
            onPressed: () async {
              try {
                final detail = await _detailFuture;
                await _copyRaw(detail.compactExport);
              } catch (e) {
                showSnackbar('Copy failed', e.toString());
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload messages',
            onPressed: () {
              setState(() {
                _detailFuture = _load();
              });
            },
          ),
        ],
        stickyPrefix: Material(
          color: headerColor,
          child: TabBar(
            onTap: (index) => setState(() => _tabIndex = index),
            tabs: const [
              Tab(text: 'Messages'),
              Tab(text: 'Inspector'),
            ],
          ),
        ),
        bodySlivers: [
          SliverToBoxAdapter(
            child: FutureBuilder<_RcsConversationDetail>(
              future: _detailFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text('Failed to load messages: ${snapshot.error}'),
                  );
                }
                final detail = snapshot.requireData;
                final messages = detail.messages.reversed.toList();
                if (_tabIndex == 1) {
                  return _inspector(detail);
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${messages.length}/${detail.totalMessages} messages',
                            style: context.theme.textTheme.bodyMedium,
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy export'),
                            onPressed: () => _copyRaw(detail.compactExport),
                          ),
                        ],
                      ),
                    ),
                    if (messages.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24.0),
                        child: Center(child: Text('No messages returned.')),
                      )
                    else
                      for (final message in messages) _messageTile(message),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RcsGoogleAuthPanel extends StatefulWidget {
  const _RcsGoogleAuthPanel({required this.onCookiesCaptured});

  final ValueChanged<String> onCookiesCaptured;

  @override
  State<_RcsGoogleAuthPanel> createState() => _RcsGoogleAuthPanelState();
}

class _RcsGoogleAuthPanelState extends OptimizedState<_RcsGoogleAuthPanel> {
  InAppWebViewController? _controller;
  String _statusLine = 'Sign in, then tap Use session.';
  bool _capturing = false;

  Future<void> _captureCookies() async {
    if (_capturing) return;
    setState(() {
      _capturing = true;
      _statusLine = 'Reading WebView cookies...';
    });

    try {
      final manager = CookieManager.instance();
      final cookies = <String, String>{};
      for (final url in const [
        'https://messages.google.com',
        'https://messages.google.com/web',
        'https://accounts.google.com',
        'https://google.com',
      ]) {
        final found = await manager.getCookies(url: WebUri(url));
        for (final cookie in found) {
          if (_rcsCookieNames.contains(cookie.name) &&
              cookie.value.isNotEmpty) {
            cookies[cookie.name] = cookie.value;
          }
        }
      }

      if (!cookies.containsKey('SAPISID') || !cookies.containsKey('SID')) {
        setState(() {
          _capturing = false;
          _statusLine =
              'Missing SID or SAPISID. Finish Google sign-in, then try again.';
        });
        return;
      }

      final header = cookies.entries
          .map((entry) => '${entry.key}=${entry.value}')
          .join('; ');
      widget.onCookiesCaptured(header);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _statusLine = 'Cookie capture failed: $e';
      });
    }
  }

  Future<void> _clearCookies() async {
    await CookieManager.instance().deleteAllCookies();
    await _controller?.loadUrl(
      urlRequest: URLRequest(url: WebUri('https://messages.google.com/web')),
    );
    if (!mounted) return;
    setState(() {
      _statusLine = 'Cookies cleared. Sign in again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScaffold(
      title: 'Google Messages Sign-In',
      initialHeader: 'Auth',
      iosSubtitle: iosSubtitle,
      materialSubtitle: materialSubtitle,
      tileColor: tileColor,
      headerColor: headerColor,
      bodySlivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_statusLine, style: context.theme.textTheme.bodyMedium),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _capturing ? null : _captureCookies,
                        icon: const Icon(Icons.check),
                        label: const Text('Use session'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _capturing ? null : _clearCookies,
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverFillRemaining(
          child: InAppWebView(
            initialUrlRequest: URLRequest(
              url: WebUri('https://messages.google.com/web'),
            ),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              thirdPartyCookiesEnabled: true,
              sharedCookiesEnabled: true,
            ),
            onWebViewCreated: (controller) {
              _controller = controller;
            },
            onLoadStop: (_, url) async {
              if (!mounted || url == null) return;
              setState(() {
                _statusLine =
                    'Loaded ${url.host}. Tap Use session when signed in.';
              });
            },
          ),
        ),
      ],
    );
  }
}
