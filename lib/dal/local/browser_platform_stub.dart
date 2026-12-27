import 'dart:typed_data';

import '../../core/settings.dart';
import 'browser_platform.dart';

ProfileBrowserPlatform createRuntimeBrowserPlatform() {
  return ProfileBrowserPlatform(
    readCookie: (_) => null,
    deleteCookie: (_) {},
    currentOrigin: () => profileSettings.profileBaseUrl,
    currentUri: () => Uri.parse(profileSettings.profileBaseUrl),
    redirectTo: (Uri uri, {bool replace = true}) async {},
    replaceHistoryPath: (_) {},
    aesCbcEncrypt: (Uint8List key, Uint8List iv, Uint8List data) async {
      throw UnsupportedError(
        'Web Crypto AES-CBC is available only in browser runtimes.',
      );
    },
    openExternalUri: (Uri uri, {bool newTab = true}) {},
    pickAvatarFile: () async => null,
    readStorage: (_) => null,
    writeStorage: (String key, String value) {},
  );
}
