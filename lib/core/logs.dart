import 'dart:developer' as developer;

import 'settings.dart';

/// Structured log severity matching Rule 27.
enum ProfileLogLevel {
  debug('DEBUG', 500),
  info('INFO', 800),
  warning('WARNING', 900),
  error('ERROR', 1000);

  const ProfileLogLevel(this.label, this.developerLevel);

  final String label;
  final int developerLevel;
}

/// Optional sink override used in tests or custom host loggers.
typedef ProfileLogSink = void Function(String line, ProfileLogLevel level);

ProfileLogSink? _customSink;

/// Replaces the active log sink for testing. Pass `null` to restore default.
void setProfileLogSink(ProfileLogSink? sink) {
  _customSink = sink;
}

/// Formats a Rule 27 structured log line containing RFC 3339 timestamp, level,
/// application slug, module name, and message.
String formatProfileLogLine({
  required ProfileLogLevel level,
  required String module,
  required String message,
  DateTime? timestamp,
}) {
  final String ts = (timestamp ?? DateTime.now().toUtc()).toIso8601String();
  final String safeModule = module.trim().isEmpty ? 'core' : module.trim();
  return '$ts ${level.label} ${ProfileSettings.appSlug} $safeModule $message';
}

void _emit(
  ProfileLogLevel level,
  String message, {
  required String module,
  Object? errorObject,
  StackTrace? stackTrace,
  bool? developmentModeOverride,
}) {
  final bool isDev = developmentModeOverride ?? profileSettings.developmentMode;
  if (level == ProfileLogLevel.debug && !isDev) {
    return;
  }
  final String line = formatProfileLogLine(
    level: level,
    module: module,
    message: message,
  );
  final ProfileLogSink? sink = _customSink;
  if (sink != null) {
    sink(line, level);
    return;
  }
  developer.log(
    line,
    name: '${ProfileSettings.appSlug}.$module',
    level: level.developerLevel,
    error: errorObject,
    stackTrace: stackTrace,
  );
}

/// Logs a debug message only when development mode is enabled.
void logDebug(
  String message, {
  String module = 'core',
  bool? developmentModeOverride,
}) {
  _emit(
    ProfileLogLevel.debug,
    message,
    module: module,
    developmentModeOverride: developmentModeOverride,
  );
}

/// Logs an informational message.
void logInfo(String message, {String module = 'core'}) {
  _emit(ProfileLogLevel.info, message, module: module);
}

/// Logs a warning message.
void logWarning(String message, {String module = 'core'}) {
  _emit(ProfileLogLevel.warning, message, module: module);
}

/// Logs an error message with optional exception and stack trace.
void logError(
  String message, {
  String module = 'core',
  Object? error,
  StackTrace? stackTrace,
}) {
  _emit(
    ProfileLogLevel.error,
    message,
    module: module,
    errorObject: error,
    stackTrace: stackTrace,
  );
}
