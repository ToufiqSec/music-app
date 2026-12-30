/// Pure, unit-testable auth guard and build-metadata helpers for Listen Together.
/// Never stores, accepts, or formats raw tokens or secrets.
enum RoomAuthStatus {
  ready,
  signedOut, // LT-AUTH-01
  missingCloudSession, // LT-AUTH-02
  expiredCloudSession, // LT-AUTH-03
}

class RoomAuthDecision {
  final RoomAuthStatus status;
  final String code;
  final String message;

  const RoomAuthDecision({
    required this.status,
    required this.code,
    required this.message,
  });

  bool get isReady => status == RoomAuthStatus.ready;
}

class RoomAuthGuard {
  RoomAuthGuard._();

  static const String codeSignedOut = 'LT-AUTH-01';
  static const String codeMissingCloudSession = 'LT-AUTH-02';
  static const String codeExpiredCloudSession = 'LT-AUTH-03';
  static const String codeBackendMissing = 'LT-DB-404';

  /// Build identity injected at CI build time via --dart-define.
  static const String buildNumber =
      String.fromEnvironment('APP_BUILD_NUMBER', defaultValue: 'local');
  static const String buildSha =
      String.fromEnvironment('APP_BUILD_SHA', defaultValue: 'dev');

  static String get shortBuildSha =>
      buildSha.length > 7 ? buildSha.substring(0, 7) : buildSha;

  static String get buildLabel => 'Build #$buildNumber ($shortBuildSha)';

  /// Evaluates hybrid Firebase + Supabase auth state deterministically.
  /// Never produces generic "session expired" text when signed out or unlinked.
  static RoomAuthDecision evaluate({
    required bool firebaseSignedIn,
    required bool hasSupabaseSession,
    required bool hasSupabaseUser,
    required bool isSupabaseSessionExpiringSoon,
    String? bridgeError,
    String actionLabel = 'create a room',
  }) {
    if (hasSupabaseSession && hasSupabaseUser && !isSupabaseSessionExpiringSoon) {
      return const RoomAuthDecision(
        status: RoomAuthStatus.ready,
        code: 'LT-OK',
        message: '',
      );
    }

    if (!firebaseSignedIn && !hasSupabaseSession) {
      return RoomAuthDecision(
        status: RoomAuthStatus.signedOut,
        code: codeSignedOut,
        message: 'Sign in required to $actionLabel ($codeSignedOut).',
      );
    }

    if (firebaseSignedIn && !hasSupabaseSession) {
      final detail = (bridgeError != null && bridgeError.trim().isNotEmpty)
          ? ' — $bridgeError'
          : '';
      return RoomAuthDecision(
        status: RoomAuthStatus.missingCloudSession,
        code: codeMissingCloudSession,
        message:
            'Account not linked to cloud rooms yet ($codeMissingCloudSession)$detail',
      );
    }

    final detail = (bridgeError != null && bridgeError.trim().isNotEmpty)
        ? ' — $bridgeError'
        : '';
    return RoomAuthDecision(
      status: RoomAuthStatus.expiredCloudSession,
      code: codeExpiredCloudSession,
      message:
          'Cloud sign-in needs refresh ($codeExpiredCloudSession)$detail. Please sign in again.',
    );
  }

  /// Converts raw Supabase Auth bridge errors into safe, actionable hints
  /// without ever exposing JWTs, tokens, or raw client identifiers.
  static String formatBridgeErrorHint(String rawMessage, {Object? statusCode}) {
    final lower = rawMessage.toLowerCase();
    final prefix = statusCode != null ? 'Auth $statusCode: ' : '';
    if (lower.contains('unacceptable audience')) {
      return '${prefix}Google Web Client ID is missing from Supabase Authorized Client IDs.';
    }
    if (lower.contains('nonce')) {
      return '${prefix}Enable "Skip nonce checks" in Supabase Google provider settings.';
    }
    final redacted = rawMessage.replaceAll(RegExp(r'[A-Za-z0-9-_]{20,}'), '<redacted>');
    return '$prefix$redacted';
  }

  /// Detects missing Supabase Listen Together tables/RPCs (PGRST202 / PGRST205).
  static String formatRoomBackendError(Object error) {
    final text = error.toString();
    if (text.contains('PGRST202') ||
        text.contains('PGRST205') ||
        text.contains('schema cache')) {
      return 'Listen Together backend is not set up on Supabase yet ($codeBackendMissing).';
    }
    return text.replaceAll('Exception: ', '');
  }
}
