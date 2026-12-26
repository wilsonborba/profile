import 'dart:typed_data';

import 'browser_platform_stub.dart'
    if (dart.library.js_interop) 'browser_platform_web.dart'
    as impl;

/// AES-128-CBC with PKCS7 padding callback used for Fernet `app_context` tokens.
typedef AesCbcEncryptFn =
    Future<Uint8List> Function(Uint8List key, Uint8List iv, Uint8List data);

/// Platform abstraction for browser cookies, navigation, origin, and Web Crypto.
///
/// The web runtime uses `package:web` (`document.cookie`, `window.location`,
/// `window.history`, `window.crypto.subtle`). Unit tests inject fakes directly.
class ProfileBrowserPlatform {
  const ProfileBrowserPlatform({
    required this.readCookie,
    required this.deleteCookie,
    required this.currentOrigin,
    required this.currentUri,
    required this.redirectTo,
    required this.replaceHistoryPath,
    required this.aesCbcEncrypt,
  });

  final String? Function(String name) readCookie;
  final void Function(String name) deleteCookie;
  final String Function() currentOrigin;
  final Uri Function() currentUri;
  final Future<void> Function(Uri uri, {bool replace}) redirectTo;
  final void Function(String path) replaceHistoryPath;
  final AesCbcEncryptFn aesCbcEncrypt;

  /// Creates the default runtime [ProfileBrowserPlatform] for the active target.
  factory ProfileBrowserPlatform.runtime() => impl.createRuntimeBrowserPlatform();
}
