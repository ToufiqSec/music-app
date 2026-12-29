import 'package:flutter/foundation.dart';
import 'log_sanitizer.dart';

enum LogLevel { debug, info, warn, error }

/// Centralized, sanitized logger used across Swarva services and providers.
/// Strips query parameters and auth tokens from URLs via [LogSanitizer].
class AppLogger {
  AppLogger._();

  static void debug(String tag, String message) =>
      _log(LogLevel.debug, tag, message);

  static void info(String tag, String message) =>
      _log(LogLevel.info, tag, message);

  static void warn(String tag, String message, [Object? error]) =>
      _log(LogLevel.warn, tag, message, error: error);

  static void error(
    String tag,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) =>
      _log(LogLevel.error, tag, message, error: error, stackTrace: stackTrace);

  static String sanitizeUrl(String rawUrl) => LogSanitizer.sanitizeUrl(rawUrl);

  static void _log(
    LogLevel level,
    String tag,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (level == LogLevel.debug && !kDebugMode) return;

    final prefix = switch (level) {
      LogLevel.debug => 'DEBUG',
      LogLevel.info => 'INFO',
      LogLevel.warn => 'WARN',
      LogLevel.error => 'ERROR',
    };

    final buffer = StringBuffer('[$prefix][$tag] $message');
    if (error != null) {
      buffer.write(' | error: $error');
    }
    debugPrint(buffer.toString());

    if (kDebugMode && stackTrace != null) {
      debugPrint(stackTrace.toString());
    }
  }
}
