/// Typed error model for structured failure reporting across services and providers.
enum AppErrorCode {
  network,
  timeout,
  unauthorized,
  notFound,
  rateLimited,
  server,
  parse,
  cancelled,
  unknown,
}

class AppError {
  final AppErrorCode code;
  final String message;
  final Object? cause;
  final StackTrace? stackTrace;
  final int? statusCode;

  const AppError({
    required this.code,
    required this.message,
    this.cause,
    this.stackTrace,
    this.statusCode,
  });

  bool get isRetryable =>
      code == AppErrorCode.network ||
      code == AppErrorCode.timeout ||
      code == AppErrorCode.server ||
      code == AppErrorCode.rateLimited;

  @override
  String toString() =>
      'AppError(code: ${code.name}, status: $statusCode, message: $message)';
}

/// Functional Result wrapper for service boundaries so callers handle
/// success and failure explicitly instead of swallowing exceptions.
sealed class AppResult<T> {
  const AppResult();

  bool get isSuccess => this is AppSuccess<T>;
  bool get isFailure => this is AppFailure<T>;

  T? get dataOrNull => this is AppSuccess<T> ? (this as AppSuccess<T>).value : null;
  AppError? get errorOrNull =>
      this is AppFailure<T> ? (this as AppFailure<T>).error : null;

  R fold<R>({
    required R Function(T value) onSuccess,
    required R Function(AppError error) onFailure,
  }) {
    final self = this;
    if (self is AppSuccess<T>) return onSuccess(self.value);
    return onFailure((self as AppFailure<T>).error);
  }
}

final class AppSuccess<T> extends AppResult<T> {
  final T value;
  const AppSuccess(this.value);
}

final class AppFailure<T> extends AppResult<T> {
  final AppError error;
  const AppFailure(this.error);
}
