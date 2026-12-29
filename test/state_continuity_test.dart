import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:profile/dal/local/browser_platform.dart';
import 'package:profile/domain/services/profile_controller.dart';

void main() {
  group('AS3.NATIVE.STATE.01 Profile section persistence', () {
    test('persists active section, updates history path, and clears on signOut', () async {
      final Map<String, String> storage = <String, String>{};
      String? lastPath;
      final ProfileBrowserPlatform platform = ProfileBrowserPlatform(
        readCookie: (_) => 'csrf-1',
        deleteCookie: (_) {},
        currentOrigin: () => 'https://profile.asodya.com',
        currentUri: () => Uri.parse('https://profile.asodya.com/'),
        redirectTo: (_, {bool replace = true}) async {},
        replaceHistoryPath: (String path) => lastPath = path,
        aesCbcEncrypt: (_, _, Uint8List data) async => data,
        readStorage: (String key) {
          final String? v = storage[key];
          return (v == null || v.trim().isEmpty) ? null : v.trim();
        },
        writeStorage: (String key, String value) => storage[key] = value,
      );

      final http.Client client = MockClient((_) async => http.Response('{}', 200));
      final ProfileController controller = ProfileController.create(
        httpClient: client,
        platform: platform,
      );

      expect(controller.readSavedSectionId(), isNull);
      controller.persistSection('legal', '/legal');
      expect(controller.readSavedSectionId(), 'legal');
      expect(lastPath, '/legal');

      await controller.signOut(redirectAfterSignOut: false);
      expect(controller.readSavedSectionId(), isNull);
    });
  });
}
