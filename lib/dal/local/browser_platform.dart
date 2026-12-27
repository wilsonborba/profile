import 'dart:typed_data';

import 'browser_platform_stub.dart'
    if (dart.library.js_interop) 'browser_platform_web.dart'
    as impl;

/// AES-128-CBC with PKCS7 padding callback used for Fernet `app_context` tokens.
typedef AesCbcEncryptFn =
    Future<Uint8List> Function(Uint8List key, Uint8List iv, Uint8List data);

/// Raw file selected from the browser file input dialog.
class PickedBrowserFile {
  PickedBrowserFile({
    required Uint8List bytes,
    required this.fileName,
    this.contentType,
  }) : bytes = Uint8List.fromList(bytes);

  final Uint8List bytes;
  final String fileName;
  final String? contentType;
}

/// Platform abstraction for browser cookies, storage, navigation, external
/// links, file picking, origin, and Web Crypto.
///
/// The web runtime uses `package:web` (`document.cookie`, `window.localStorage`,
/// `window.location`, `window.open`, `window.history`, `window.crypto.subtle`,
/// `HTMLInputElement`). Unit and widget tests inject fakes directly.
class ProfileBrowserPlatform {
  const ProfileBrowserPlatform({
    required this.readCookie,
    required this.deleteCookie,
    required this.currentOrigin,
    required this.currentUri,
    required this.redirectTo,
    required this.replaceHistoryPath,
    required this.aesCbcEncrypt,
    this.openExternalUri = _defaultOpenExternalUri,
    this.pickAvatarFile = _defaultPickAvatarFile,
    this.readStorage = _defaultReadStorage,
    this.writeStorage = _defaultWriteStorage,
  });

  final String? Function(String name) readCookie;
  final void Function(String name) deleteCookie;
  final String Function() currentOrigin;
  final Uri Function() currentUri;
  final Future<void> Function(Uri uri, {bool replace}) redirectTo;
  final void Function(String path) replaceHistoryPath;
  final AesCbcEncryptFn aesCbcEncrypt;
  final void Function(Uri uri, {bool newTab}) openExternalUri;
  final Future<PickedBrowserFile?> Function() pickAvatarFile;
  final String? Function(String key) readStorage;
  final void Function(String key, String value) writeStorage;

  /// Creates the default runtime [ProfileBrowserPlatform] for the active target.
  factory ProfileBrowserPlatform.runtime() => impl.createRuntimeBrowserPlatform();

  static void _defaultOpenExternalUri(Uri uri, {bool newTab = true}) {}

  static Future<PickedBrowserFile?> _defaultPickAvatarFile() async => null;

  static String? _defaultReadStorage(String key) => null;

  static void _defaultWriteStorage(String key, String value) {}
}
