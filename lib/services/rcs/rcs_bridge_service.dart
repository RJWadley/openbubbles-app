import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/src/rust/api/rcs.dart' as rcs;
import 'package:ffi/ffi.dart';

typedef _OBSendTextMessageNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _OBSendTextMessageDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _OBDownloadMediaNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _OBDownloadMediaDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _OBSendMediaMessageNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _OBSendMediaMessageDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
  ffi.Pointer<Utf8>,
);
typedef _OBFreeStringNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _OBFreeStringDart = void Function(ffi.Pointer<Utf8>);

class RcsBridgeService {
  RcsBridgeService._()
      : _lib = Platform.isAndroid
            ? ffi.DynamicLibrary.open('libgmessages_bridge.so')
            : ffi.DynamicLibrary.process() {
    _sendTextMessage =
        _lib.lookupFunction<_OBSendTextMessageNative, _OBSendTextMessageDart>(
      'OBSendTextMessage',
    );
    _downloadMedia =
        _lib.lookupFunction<_OBDownloadMediaNative, _OBDownloadMediaDart>(
      'OBDownloadMedia',
    );
    _sendMediaMessage = _lib.lookupFunction<_OBSendMediaMessageNative,
        _OBSendMediaMessageDart>('OBSendMediaMessage');
    _freeString = _lib.lookupFunction<_OBFreeStringNative, _OBFreeStringDart>(
      'OBFreeString',
    );
  }

  static final RcsBridgeService instance = RcsBridgeService._();

  final ffi.DynamicLibrary _lib;
  late final _OBSendTextMessageDart _sendTextMessage;
  late final _OBDownloadMediaDart _downloadMedia;
  late final _OBSendMediaMessageDart _sendMediaMessage;
  late final _OBFreeStringDart _freeString;

  Future<void> sendTextMessage({
    required String conversationId,
    required String text,
    required String tmpId,
  }) async {
    await _ensureSession();
    final raw = _sendTextMessageRaw(conversationId, text, tmpId);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    if (decoded['ok'] == true) return;
    throw Exception(decoded['error']?.toString() ?? 'RCS send failed');
  }

  Future<Uint8List> downloadMedia({
    required String mediaId,
    required String decryptionKey,
  }) async {
    await _ensureSession();
    final raw = _downloadMediaRaw(mediaId, decryptionKey);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    if (decoded['ok'] != true) {
      throw Exception(
        decoded['error']?.toString() ?? 'RCS media download failed',
      );
    }
    return base64Decode(decoded['data_b64']?.toString() ?? '');
  }

  Future<void> sendMediaMessage({
    required String conversationId,
    required String path,
    required String mimeType,
    required String fileName,
    required String tmpId,
  }) async {
    await _ensureSession();
    final raw = _sendMediaMessageRaw(
      conversationId,
      path,
      mimeType,
      fileName,
      tmpId,
    );
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    if (decoded['ok'] == true) return;
    throw Exception(
      decoded['error']?.toString() ?? 'RCS media send failed',
    );
  }

  Future<void> _ensureSession() async {
    if (await rcs.rcsHasSession()) return;
    final loaded = await rcs.rcsLoadSession(statePath: fs.appDocDir.path);
    if (!loaded) {
      throw Exception('No saved RCS session');
    }
    await rcs.rcsConnect();
  }

  String _sendTextMessageRaw(String conversationId, String text, String tmpId) {
    final conversationPtr = conversationId.toNativeUtf8();
    final textPtr = text.toNativeUtf8();
    final tmpPtr = tmpId.toNativeUtf8();
    ffi.Pointer<Utf8> resultPtr = ffi.nullptr;
    try {
      resultPtr = _sendTextMessage(conversationPtr, textPtr, tmpPtr);
      if (resultPtr == ffi.nullptr) return '{}';
      return resultPtr.toDartString();
    } finally {
      malloc.free(conversationPtr);
      malloc.free(textPtr);
      malloc.free(tmpPtr);
      if (resultPtr != ffi.nullptr) {
        _freeString(resultPtr);
      }
    }
  }

  String _downloadMediaRaw(String mediaId, String decryptionKey) {
    final mediaPtr = mediaId.toNativeUtf8();
    final keyPtr = decryptionKey.toNativeUtf8();
    ffi.Pointer<Utf8> resultPtr = ffi.nullptr;
    try {
      resultPtr = _downloadMedia(mediaPtr, keyPtr);
      if (resultPtr == ffi.nullptr) return '{}';
      return resultPtr.toDartString();
    } finally {
      malloc.free(mediaPtr);
      malloc.free(keyPtr);
      if (resultPtr != ffi.nullptr) {
        _freeString(resultPtr);
      }
    }
  }

  String _sendMediaMessageRaw(
    String conversationId,
    String path,
    String mimeType,
    String fileName,
    String tmpId,
  ) {
    final conversationPtr = conversationId.toNativeUtf8();
    final pathPtr = path.toNativeUtf8();
    final mimePtr = mimeType.toNativeUtf8();
    final fileNamePtr = fileName.toNativeUtf8();
    final tmpPtr = tmpId.toNativeUtf8();
    ffi.Pointer<Utf8> resultPtr = ffi.nullptr;
    try {
      resultPtr = _sendMediaMessage(
        conversationPtr,
        pathPtr,
        mimePtr,
        fileNamePtr,
        tmpPtr,
      );
      if (resultPtr == ffi.nullptr) return '{}';
      return resultPtr.toDartString();
    } finally {
      malloc.free(conversationPtr);
      malloc.free(pathPtr);
      malloc.free(mimePtr);
      malloc.free(fileNamePtr);
      malloc.free(tmpPtr);
      if (resultPtr != ffi.nullptr) {
        _freeString(resultPtr);
      }
    }
  }
}
