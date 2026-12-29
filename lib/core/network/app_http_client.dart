import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../errors/app_result.dart';
import '../utils/app_logger.dart';

/// Shared keep-alive HTTP client with consistent headers, timeouts,
/// transient-error retry with exponential backoff, and typed [AppResult] APIs.
class AppHttpClient {
  AppHttpClient._();

  static final AppHttpClient instance = AppHttpClient._();

  static const Duration defaultTimeout = Duration(seconds: 8);
  static const Map<String, String> defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
    'Accept': 'application/json',
  };

  http.Client _client = http.Client();

  http.Client get rawClient => _client;

  /// Performs a GET request returning a typed [AppResult<http.Response>].
  /// Retries transient failures (network, timeout, 429, 5xx) with backoff.
  Future<AppResult<http.Response>> get(
    Uri uri, {
    Map<String, String>? headers,
    Duration timeout = defaultTimeout,
    int maxRetries = 2,
  }) async {
    final mergedHeaders = <String, String>{...defaultHeaders, ...?headers};
    Object? lastError;
    StackTrace? lastStack;

    for (var attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        final response =
            await _client.get(uri, headers: mergedHeaders).timeout(timeout);

        if (response.statusCode >= 200 && response.statusCode < 300) {
          return AppSuccess(response);
        }

        final code = _codeFromStatus(response.statusCode);
        final err = AppError(
          code: code,
          statusCode: response.statusCode,
          message:
              'HTTP ${response.statusCode} for ${AppLogger.sanitizeUrl(uri.toString())}',
        );

        if (!err.isRetryable || attempt == maxRetries) {
          return AppFailure(err);
        }

        await Future<void>.delayed(_backoffDelay(attempt));
      } on TimeoutException catch (e, st) {
        lastError = e;
        lastStack = st;
        if (attempt == maxRetries) {
          return AppFailure(
            AppError(
              code: AppErrorCode.timeout,
              message:
                  'Request timed out for ${AppLogger.sanitizeUrl(uri.toString())}',
              cause: e,
              stackTrace: st,
            ),
          );
        }
        await Future<void>.delayed(_backoffDelay(attempt));
      } on SocketException catch (e, st) {
        lastError = e;
        lastStack = st;
        if (attempt == maxRetries) {
          return AppFailure(
            AppError(
              code: AppErrorCode.network,
              message:
                  'Network error for ${AppLogger.sanitizeUrl(uri.toString())}',
              cause: e,
              stackTrace: st,
            ),
          );
        }
        await Future<void>.delayed(_backoffDelay(attempt));
      } catch (e, st) {
        return AppFailure(
          AppError(
            code: AppErrorCode.unknown,
            message:
                'Unexpected HTTP error for ${AppLogger.sanitizeUrl(uri.toString())}',
            cause: e,
            stackTrace: st,
          ),
        );
      }
    }

    return AppFailure(
      AppError(
        code: AppErrorCode.network,
        message: 'Request failed after retries',
        cause: lastError,
        stackTrace: lastStack,
      ),
    );
  }

  /// Performs a GET request and decodes the response body as JSON.
  Future<AppResult<dynamic>> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration timeout = defaultTimeout,
    int maxRetries = 2,
  }) async {
    final res = await get(
      uri,
      headers: headers,
      timeout: timeout,
      maxRetries: maxRetries,
    );
    return res.fold(
      onSuccess: (response) {
        try {
          return AppSuccess(json.decode(response.body));
        } catch (e, st) {
          return AppFailure(
            AppError(
              code: AppErrorCode.parse,
              message:
                  'Invalid JSON from ${AppLogger.sanitizeUrl(uri.toString())}',
              cause: e,
              stackTrace: st,
            ),
          );
        }
      },
      onFailure: AppFailure.new,
    );
  }

  /// Closes the underlying socket pool and recreates it if used again later.
  void reset() {
    _client.close();
    _client = http.Client();
  }

  void dispose() {
    _client.close();
  }

  Duration _backoffDelay(int attempt) =>
      Duration(milliseconds: 250 * (1 << attempt));

  AppErrorCode _codeFromStatus(int statusCode) {
    if (statusCode == 401 || statusCode == 403) return AppErrorCode.unauthorized;
    if (statusCode == 404) return AppErrorCode.notFound;
    if (statusCode == 429) return AppErrorCode.rateLimited;
    if (statusCode >= 500) return AppErrorCode.server;
    return AppErrorCode.unknown;
  }
}
