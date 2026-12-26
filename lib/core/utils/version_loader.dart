import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../logs.dart';
import '../settings.dart';

const String _middleDot = '\u00B7';
const Duration _ictOffset = Duration(hours: 7);

final RegExp _forbiddenPrefixPattern = RegExp(
  r'^(release|version|deploy|deployed|updated|build)\b',
  caseSensitive: false,
);

/// Normalizes a release version string for Rule 29 display.
///
/// Strips one optional leading `v` or `V` and rejects empty strings, line
/// breaks, and forbidden prefix labels (`Release`, `Version`, `Deploy`,
/// `Deployed`, `Updated`, `Build`).
String normalizeVersionString(String version) {
  final String trimmed = version.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(version, 'version', 'Version must not be empty.');
  }
  if (trimmed.contains('\n') || trimmed.contains('\r')) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not contain line breaks.',
    );
  }
  if (_forbiddenPrefixPattern.hasMatch(trimmed)) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not include forbidden prefix labels.',
    );
  }
  final String normalized = (trimmed.startsWith('v') || trimmed.startsWith('V'))
      ? trimmed.substring(1).trim()
      : trimmed;
  if (normalized.isEmpty) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must contain a version number after the v prefix.',
    );
  }
  if (_forbiddenPrefixPattern.hasMatch(normalized)) {
    throw ArgumentError.value(
      version,
      'version',
      'Version must not include forbidden prefix labels.',
    );
  }
  return normalized;
}

/// Formats [deployedAt] strictly in ICT (`Asia/Bangkok`, `UTC+07:00`) as
/// `YYYY-MM-DD HH:mm:ss ICT`.
String formatIctTimestamp(DateTime deployedAt) {
  final DateTime ict = deployedAt.toUtc().add(_ictOffset);
  final String year = ict.year.toString().padLeft(4, '0');
  final String month = ict.month.toString().padLeft(2, '0');
  final String day = ict.day.toString().padLeft(2, '0');
  final String hour = ict.hour.toString().padLeft(2, '0');
  final String minute = ict.minute.toString().padLeft(2, '0');
  final String second = ict.second.toString().padLeft(2, '0');
  return '$year-$month-$day $hour:$minute:$second ICT';
}

/// Formats canonical Rule 29 single-line text:
/// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
String formatRule29VersionLine({
  required String version,
  required DateTime deployedAt,
}) {
  final String normalized = normalizeVersionString(version);
  return 'v$normalized $_middleDot ${formatIctTimestamp(deployedAt)}';
}

/// Machine-readable web release metadata parsed from `version.json` (Rule 29).
///
/// Keeps [version], [buildNumber], and [deployedAt] as separate typed fields
/// while exposing [formatSingleLine] for the canonical one-line display.
@immutable
class AppVersionInfo {
  const AppVersionInfo({
    required this.appName,
    required this.version,
    required this.buildNumber,
    required this.packageName,
    required this.deployedAt,
  });

  final String appName;
  final String version;
  final String buildNumber;
  final String packageName;
  final DateTime deployedAt;

  /// Creates an [AppVersionInfo] from compile-time [ProfileSettings] defaults.
  factory AppVersionInfo.fallback([ProfileSettings settings = profileSettings]) {
    final DateTime parsedDate =
        DateTime.tryParse(settings.fallbackDeployedAt) ??
        DateTime.utc(2026, 12, 26, 21, 0, 0);
    return AppVersionInfo(
      appName: ProfileSettings.appSlug,
      version: normalizeVersionString(settings.fallbackVersion),
      buildNumber: settings.fallbackBuildNumber,
      packageName: ProfileSettings.packageName,
      deployedAt: parsedDate,
    );
  }

  /// Parses Flutter's `version.json` schema with Rule 29 `deployed_at`.
  factory AppVersionInfo.fromJson(
    Map<String, dynamic> json, {
    AppVersionInfo? fallback,
  }) {
    final AppVersionInfo base = fallback ?? AppVersionInfo.fallback();
    final String rawVersion = (json['version'] ?? '').toString().trim();
    final String rawBuildNumber = (json['build_number'] ?? '').toString().trim();
    final String rawAppName = (json['app_name'] ?? '').toString().trim();
    final String rawPackageName = (json['package_name'] ?? '').toString().trim();
    final String rawDeployedAt = (json['deployed_at'] ?? '').toString().trim();

    final String resolvedVersion = rawVersion.isNotEmpty
        ? normalizeVersionString(rawVersion)
        : base.version;
    final DateTime resolvedDeployedAt =
        (rawDeployedAt.isNotEmpty ? DateTime.tryParse(rawDeployedAt) : null) ??
        base.deployedAt;

    return AppVersionInfo(
      appName: rawAppName.isNotEmpty ? rawAppName : base.appName,
      version: resolvedVersion,
      buildNumber:
          rawBuildNumber.isNotEmpty ? rawBuildNumber : base.buildNumber,
      packageName:
          rawPackageName.isNotEmpty ? rawPackageName : base.packageName,
      deployedAt: resolvedDeployedAt,
    );
  }

  /// Formats strictly on one line per Rule 29:
  /// `v{version} · YYYY-MM-DD HH:mm:ss ICT`.
  String formatSingleLine() {
    return formatRule29VersionLine(
      version: version,
      deployedAt: deployedAt,
    );
  }

  Map<String, dynamic> toJson() {
    final DateTime ict = deployedAt.toUtc().add(_ictOffset);
    String pad2(int value) => value.toString().padLeft(2, '0');
    final String deployedAtIct =
        '${ict.year.toString().padLeft(4, '0')}-${pad2(ict.month)}-${pad2(ict.day)}'
        'T${pad2(ict.hour)}:${pad2(ict.minute)}:${pad2(ict.second)}+07:00';
    return <String, dynamic>{
      'app_name': appName,
      'version': version,
      'build_number': buildNumber,
      'package_name': packageName,
      'deployed_at': deployedAtIct,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppVersionInfo &&
          runtimeType == other.runtimeType &&
          appName == other.appName &&
          version == other.version &&
          buildNumber == other.buildNumber &&
          packageName == other.packageName &&
          deployedAt.isAtSameMomentAs(other.deployedAt);

  @override
  int get hashCode => Object.hash(
    appName,
    version,
    buildNumber,
    packageName,
    deployedAt.toUtc(),
  );
}

/// Loads `version.json` from the deployment base URL with deterministic fallback.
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
