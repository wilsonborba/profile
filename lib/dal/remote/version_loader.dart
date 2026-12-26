import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/version_loader.dart';

/// Remote DAL adapter loading `/version.json` from the deployment base URL
/// with deterministic fallback (Rule 29).
class VersionLoader {
  VersionLoader({
    required http.Client client,
    this.settings = profileSettings,
  }) : _client = client;

  final http.Client _client;
  final ProfileSettings settings;

  /// Fetches `/version.json` relative to [origin] (or [ProfileSettings.profileBaseUrl]).
  ///
  /// Falls back to [AppVersionInfo.fallback] on network or format errors so the
  /// Rule 29 footer label always stays valid.
  Future<AppVersionInfo> load({String? origin}) async {
    final AppVersionInfo fallback = AppVersionInfo.fallback(settings);
    final Uri uri = settings.resolveVersionUri(origin: origin);
    try {
      final http.Response response = await _client
          .get(
            uri,
            headers: const <String, String>{
              'Accept': 'application/json',
              'Cache-Control': 'no-cache',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        logWarning(
          'version.json returned HTTP ${response.statusCode}; using fallback.',
          module: 'version_loader',
        );
        return fallback;
      }
      final Object? decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return fallback;
      }
      return AppVersionInfo.fromJson(decoded, fallback: fallback);
    } catch (err) {
      logDebug(
        'version.json fetch failed ($err); using fallback.',
        module: 'version_loader',
      );
      return fallback;
    }
  }
}
