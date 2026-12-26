import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../local/browser_platform.dart';

/// Encrypts [plainText] into a standard Fernet token (version `0x80`, 64-bit
/// timestamp, 128-bit IV, AES-128-CBC ciphertext, HMAC-SHA256).
///
/// Matches the `app_context` format decrypted by `auth.asodya.com`.
Future<String> fernetEncrypt(
  String base64UrlKey,
  String plainText, {
  required AesCbcEncryptFn aes,
  DateTime? now,
  Uint8List? iv,
}) async {
  final Uint8List rawKey = base64Url.decode(base64Url.normalize(base64UrlKey));
  if (rawKey.length != 32) {
    throw ArgumentError('A Fernet key must contain exactly 32 decoded bytes.');
  }
  final Uint8List signingKey = Uint8List.fromList(rawKey.sublist(0, 16));
  final Uint8List encryptionKey = Uint8List.fromList(rawKey.sublist(16));
  final Uint8List vector =
      iv ??
      Uint8List.fromList(
        List<int>.generate(16, (_) => Random.secure().nextInt(256)),
      );
  if (vector.length != 16) {
    throw ArgumentError('A Fernet IV must contain exactly 16 bytes.');
  }

  final Uint8List ciphertext = await aes(
    encryptionKey,
    vector,
    Uint8List.fromList(utf8.encode(plainText)),
  );

  final int seconds = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
  // Split into two 32-bit unsigned writes for JavaScript web compatibility.
  final ByteData timestampBytes = ByteData(8)
    ..setUint32(0, seconds ~/ 0x100000000)
    ..setUint32(4, seconds % 0x100000000);

  final List<int> payload = <int>[
    0x80,
    ...timestampBytes.buffer.asUint8List(),
    ...vector,
    ...ciphertext,
  ];
  final List<int> hmac = Hmac(sha256, signingKey).convert(payload).bytes;
  return base64Url.encode(<int>[...payload, ...hmac]);
}
