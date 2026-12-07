import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurel/app/theme/aur_theme.dart';
import 'package:aurel/core/app_controller.dart';
import 'package:aurel/core/aurel_api_client.dart';
import 'package:aurel/features/tools/live_interpreter_screen.dart';

void main() {
  test('parses a routed interpreter session with usage', () {
    final session = AurelTranslationSession.fromJson({
      'url': 'wss://livekit.example',
      'token': 'short-lived-token',
      'room': 'aurel_tr_test',
      'identity': 'tx_test_user',
      'session_id': 'ts_test',
      'code': 'ABCD2345',
      'mode': 'solo',
      'status': 'active',
      'role': 'solo',
      'my_language': 'te-IN',
      'peer_language': 'en-IN',
      'target_language': 'en-IN',
      'expires_in': 900,
      'max_segments': 42,
      'usage': {
        'plan': 'free',
        'text_messages_used': 8,
        'text_limit': 50,
        'text_remaining': 42,
      },
    });

    expect(session.sessionId, 'ts_test');
    expect(session.room, 'aurel_tr_test');
    expect(session.myLanguage, 'te-IN');
    expect(session.peerLanguage, 'en-IN');
    expect(session.maxSegments, 42);
    expect(session.usage?.textRemaining, 42);
    expect(session.usage?.textLimit, 50);
  });

  test('rejects a session without a usable token or room', () {
    expect(
      () => AurelTranslationSession.fromJson({
        'url': 'wss://livekit.example',
        'token': '',
        'room': 'aurel_tr_test',
        'session_id': 'ts_test',
      }),
      throwsA(isA<AurelApiException>()),
    );
  });

  testWidgets('interpreter setup exposes one-phone and two-phone modes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final app = AppController(prefs);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppController>.value(
        value: app,
        child: MaterialApp(
          theme: buildAurTheme(Brightness.light),
          home: const LiveInterpreterScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Two voices.'), findsOneWidget);
    expect(find.text('One phone'), findsOneWidget);
    expect(find.text('Two phones'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Start interpreting'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Start interpreting'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
