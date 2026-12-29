import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/core/errors/app_result.dart';
import 'package:music_app/core/utils/app_logger.dart';

void main() {
  group('AppResult & AppError', () {
    test('AppSuccess exposes value and folds onSuccess', () {
      const AppResult<int> result = AppSuccess<int>(42);
      expect(result.isSuccess, isTrue);
      expect(result.isFailure, isFalse);
      expect(result.dataOrNull, 42);
      expect(result.errorOrNull, isNull);

      final folded = result.fold(
        onSuccess: (v) => v * 2,
        onFailure: (_) => -1,
      );
      expect(folded, 84);
    });

    test('AppFailure exposes error and marks retryable codes', () {
      const err = AppError(
        code: AppErrorCode.timeout,
        message: 'Timed out',
      );
      const AppResult<String> result = AppFailure<String>(err);

      expect(result.isSuccess, isFalse);
      expect(result.isFailure, isTrue);
      expect(result.dataOrNull, isNull);
      expect(result.errorOrNull, err);
      expect(err.isRetryable, isTrue);

      const nonRetryable = AppError(
        code: AppErrorCode.notFound,
        message: 'Missing',
        statusCode: 404,
      );
      expect(nonRetryable.isRetryable, isFalse);
    });
  });

  group('AppLogger', () {
    test('sanitizeUrl strips query parameters and fragments', () {
      const raw = 'https://example.com/auth/callback?code=secret123#token=abc';
      expect(AppLogger.sanitizeUrl(raw), 'https://example.com/auth/callback');
    });
  });
}
