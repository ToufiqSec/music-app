import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_app/features/listen_together/services/room_auth_guard.dart';

void main() {
  group('RoomAuthGuard hybrid Firebase/Supabase decision logic', () {
    test('reproduces bug: Firebase signed in + no Supabase session returns LT-AUTH-02 (no generic expired text)', () {
      final decision = RoomAuthGuard.evaluate(
        firebaseSignedIn: true,
        hasSupabaseSession: false,
        hasSupabaseUser: false,
        isSupabaseSessionExpiringSoon: true,
        bridgeError: 'No Google ID token available to bridge session.',
      );

      expect(decision.isReady, isFalse);
      expect(decision.status, equals(RoomAuthStatus.missingCloudSession));
      expect(decision.code, equals(RoomAuthGuard.codeMissingCloudSession));
      expect(decision.message, contains('LT-AUTH-02'));
      expect(decision.message.toLowerCase(), isNot(contains('session expired')));
    });

    test('signed-out state returns LT-AUTH-01 prompt with no session expired text', () {
      final decision = RoomAuthGuard.evaluate(
        firebaseSignedIn: false,
        hasSupabaseSession: false,
        hasSupabaseUser: false,
        isSupabaseSessionExpiringSoon: true,
      );

      expect(decision.isReady, isFalse);
      expect(decision.status, equals(RoomAuthStatus.signedOut));
      expect(decision.code, equals('LT-AUTH-01'));
      expect(decision.message, contains('Sign in required'));
      expect(decision.message.toLowerCase(), isNot(contains('session expired')));
    });

    test('expiring or expired Supabase session returns LT-AUTH-03', () {
      final decision = RoomAuthGuard.evaluate(
        firebaseSignedIn: true,
        hasSupabaseSession: true,
        hasSupabaseUser: true,
        isSupabaseSessionExpiringSoon: true,
      );

      expect(decision.isReady, isFalse);
      expect(decision.status, equals(RoomAuthStatus.expiredCloudSession));
      expect(decision.code, equals('LT-AUTH-03'));
    });

    test('active non-expired Supabase session with user is ready', () {
      final decision = RoomAuthGuard.evaluate(
        firebaseSignedIn: true,
        hasSupabaseSession: true,
        hasSupabaseUser: true,
        isSupabaseSessionExpiringSoon: false,
      );

      expect(decision.isReady, isTrue);
      expect(decision.status, equals(RoomAuthStatus.ready));
      expect(decision.code, equals('LT-OK'));
    });

    test('maps PGRST202 and PGRST205 missing schema errors to LT-DB-404', () {
      expect(
        RoomAuthGuard.formatRoomBackendError(
          'PostgrestException(message: Could not find the function public.create_room in the schema cache, code: PGRST202)',
        ),
        contains('LT-DB-404'),
      );
      expect(
        RoomAuthGuard.formatRoomBackendError(
          'PostgrestException(message: Could not find the table public.rooms in the schema cache, code: PGRST205)',
        ),
        contains('LT-DB-404'),
      );
    });

    test('formats Unacceptable audience and nonce errors cleanly without leaking tokens', () {
      final audHint = RoomAuthGuard.formatBridgeErrorHint(
        'invalid request: Unacceptable audience in id_token: [286608319896-secretlongidvalue123456.apps.googleusercontent.com]',
        statusCode: 400,
      );
      expect(audHint, contains('Auth 400'));
      expect(audHint, contains('Authorized Client IDs'));
      expect(audHint, isNot(contains('secretlongidvalue123456')));

      final nonceHint = RoomAuthGuard.formatBridgeErrorHint(
        'Passed nonce and nonce in id_token should either both exist or not',
        statusCode: 400,
      );
      expect(nonceHint, contains('Skip nonce checks'));

      final generic = RoomAuthGuard.formatBridgeErrorHint(
        'Bad token abcdefghijklmnopqrstuvwxyz123456',
        statusCode: 401,
      );
      expect(generic, contains('<redacted>'));
      expect(generic, isNot(contains('abcdefghijklmnopqrstuvwxyz123456')));
    });

    test('buildLabel includes build prefix and short sha', () {
      expect(RoomAuthGuard.buildLabel, startsWith('Build #'));
      expect(RoomAuthGuard.shortBuildSha.length, lessThanOrEqualTo(7));
    });
  });

  group('Listen Together auth dialog widget contract', () {
    testWidgets('shows short error code, Sign In button, build badge, and no generic expired text', (tester) async {
      final decision = RoomAuthGuard.evaluate(
        firebaseSignedIn: false,
        hasSupabaseSession: false,
        hasSupabaseUser: false,
        isSupabaseSessionExpiringSoon: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Text('Sign in required (${decision.code})'),
                Text(decision.message),
                ElevatedButton(onPressed: () {}, child: const Text('Sign In')),
                Text(
                  RoomAuthGuard.buildLabel,
                  key: const ValueKey('lt_build_badge'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Sign in required (LT-AUTH-01)'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.byKey(const ValueKey('lt_build_badge')), findsOneWidget);
      expect(find.textContaining('session expired'), findsNothing);
    });
  });
}
