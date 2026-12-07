import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aurel/app/app.dart';
import 'package:aurel/core/app_controller.dart';
import 'package:aurel/features/onboarding/splash_screen.dart';

void main() {
  testWidgets('boots through splash into the welcome experience', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppController(prefs),
        child: const AurelApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2400));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.textContaining('Your AI'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
  });
}
