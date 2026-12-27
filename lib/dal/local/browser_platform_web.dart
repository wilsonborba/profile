import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../core/settings.dart';
import 'browser_platform.dart';

String? _readCookieWeb(String name) {
  final String rawCookies = web.document.cookie;
  if (rawCookies.isEmpty) {
    return null;
  }
  for (final String part in rawCookies.split(';')) {
    final int eq = part.indexOf('=');
    if (eq < 0) {
      continue;
    }
    if (part.substring(0, eq).trim() == name) {
      final String value = Uri.decodeComponent(part.substring(eq + 1).trim());
      return value.isEmpty ? null : value;
    }
  }
  return null;
}

void _deleteCookieWeb(String name) {
  final String host = web.window.location.hostname;
  final List<String> parts = host.split('.');
  final Set<String> domains = <String>{
    '',
    if (host.isNotEmpty) 'domain=$host;',
    if (host.isNotEmpty) 'domain=.$host;',
    if (parts.length > 2)
      'domain=.${parts.sublist(parts.length - 2).join('.')};',
    'domain=${ProfileSettings.cookieDomainProd};',
  };
  for (final String domain in domains) {
    web.document.cookie =
        '$name=; ${domain}path=/; expires=Thu, 01 Jan 1970 00:00:00 GMT';
  }
}

String _currentOriginWeb() => web.window.location.origin;

Uri _currentUriWeb() => Uri.parse(web.window.location.href);

Future<void> _redirectToWeb(Uri uri, {bool replace = true}) async {
  if (replace) {
    web.window.location.replace(uri.toString());
  } else {
    web.window.location.assign(uri.toString());
  }
}

void _replaceHistoryPathWeb(String path) {
  web.window.history.replaceState(null, '', path);
}

void _openExternalUriWeb(Uri uri, {bool newTab = true}) {
  if (newTab) {
    web.window.open(uri.toString(), '_blank', 'noopener,noreferrer');
  } else {
    web.window.location.assign(uri.toString());
  }
}

Future<PickedBrowserFile?> _pickAvatarFileWeb() {
  final Completer<PickedBrowserFile?> completer =
      Completer<PickedBrowserFile?>();
  final web.HTMLInputElement input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/png,image/jpeg,image/webp'
    ..multiple = false;

  void finish(PickedBrowserFile? file) {
    if (!completer.isCompleted) {
      completer.complete(file);
    }
  }

  input.onchange = (web.Event _) {
    final web.FileList? files = input.files;
    if (files == null || files.length == 0) {
      finish(null);
      return;
    }
    final web.File? file = files.item(0);
    if (file == null) {
      finish(null);
      return;
    }
    file.arrayBuffer().toDart.then((JSArrayBuffer buffer) {
      finish(
        PickedBrowserFile(
          bytes: buffer.toDart.asUint8List(),
          fileName: file.name,
          contentType: file.type.isEmpty ? null : file.type,
        ),
      );
    }).catchError((Object _) {
      finish(null);
    });
  }.toJS;

  input.oncancel = (web.Event _) {
    finish(null);
  }.toJS;

  input.click();
  return completer.future;
}

Future<Uint8List> _aesCbcEncryptWeb(
  Uint8List keyBytes,
  Uint8List ivBytes,
  Uint8List data,
) async {
  final web.SubtleCrypto subtle = web.window.crypto.subtle;
  final JSAny keyAlgorithm = <String, Object>{'name': 'AES-CBC'}.jsify()!;
  final web.CryptoKey cryptoKey = await subtle
      .importKey(
        'raw',
        keyBytes.toJS,
        keyAlgorithm,
        false,
        <JSString>['encrypt'.toJS].toJS,
      )
      .toDart;
  final JSAny encryptAlgorithm = <String, Object>{
    'name': 'AES-CBC',
    'iv': ivBytes.toJS,
  }.jsify()!;
  final JSAny? encrypted = await subtle
      .encrypt(encryptAlgorithm, cryptoKey, data.toJS)
      .toDart;
  if (encrypted == null) {
    throw StateError('Web Crypto AES-CBC encryption returned null.');
  }
  return (encrypted as JSArrayBuffer).toDart.asUint8List();
}

void _writeStorageWeb(String key, String value) {
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {
    // Storage access can throw in restricted browser contexts.
  }
}

String? _readStorageWeb(String key) {
  try {
    final String? value = web.window.localStorage.getItem(key);
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return value.trim();
  } catch (_) {
    return null;
  }
}

ProfileBrowserPlatform createRuntimeBrowserPlatform() {
  return ProfileBrowserPlatform(
    readCookie: _readCookieWeb,
    deleteCookie: _deleteCookieWeb,
    currentOrigin: _currentOriginWeb,
    currentUri: _currentUriWeb,
    redirectTo: _redirectToWeb,
    replaceHistoryPath: _replaceHistoryPathWeb,
    aesCbcEncrypt: _aesCbcEncryptWeb,
    openExternalUri: _openExternalUriWeb,
    pickAvatarFile: _pickAvatarFileWeb,
    readStorage: _readStorageWeb,
    writeStorage: _writeStorageWeb,
  );
}
