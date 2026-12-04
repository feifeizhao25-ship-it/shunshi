// P0-12b: when the welcome flow or the profile wizard is the only page on the stack,
// the top-left back button must not pop the last page (on the emulator that is a black screen).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:seasons/core/theme/app_localizations.dart';
import 'package:seasons/presentation/pages/onboarding/wellness_onboarding_page.dart';
import 'package:seasons/presentation/pages/profile/profile_setup_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(String initial) {
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(path: '/', builder: (_, __) => const WellnessOnboardingPage()),
      GoRoute(path: '/profile-setup', builder: (_, __) => const ProfileSetupPage()),
      GoRoute(
        path: '/from',
        builder: (context, __) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => context.push('/profile-setup'),
              child: const Text('Previous page'),
            ),
          ),
        ),
      ),
    ],
  );
  return MaterialApp.router(
    routerConfig: router,
    locale: const Locale('en'),
    supportedLocales: const [Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      DefaultMaterialLocalizations.delegate,
      DefaultWidgetsLocalizations.delegate,
    ],
  );
}

Finder get _topBack => find.descendant(of: find.byType(AppBar), matching: find.byIcon(Icons.arrow_back_ios_new));

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('welcome screen at the bottom of the stack has no back button', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/'));
    await _settle(tester);
    expect(find.text('SEASONS'), findsOneWidget);
    expect(_topBack, findsNothing);
  });

  testWidgets('back on the second welcome screen returns to the first one', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/'));
    await _settle(tester);
    await tester.tap(find.text('Start'));
    await _settle(tester);
    expect(find.text('SEASONS'), findsNothing);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(WellnessOnboardingPage), findsOneWidget);
    expect(find.text('SEASONS'), findsOneWidget);
  });

  testWidgets('wizard opened with go (bottom of the stack): no back button on step 1', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/profile-setup'));
    await _settle(tester);
    expect(find.text('Enter your nickname'), findsOneWidget);
    expect(_topBack, findsNothing);
  });

  testWidgets('back on wizard step 2 returns to step 1 and the page stays', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/profile-setup'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Ann');
    await tester.tap(find.text('Next'));
    await _settle(tester);
    expect(find.text('Enter your nickname'), findsNothing);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(ProfileSetupPage), findsOneWidget);
    expect(find.text('Enter your nickname'), findsOneWidget);
  });

  testWidgets('pushed from another page: back still returns to it', (tester) async {
    _phone(tester);
    await tester.pumpWidget(_app('/from'));
    await _settle(tester);
    await tester.tap(find.text('Previous page'));
    await _settle(tester);
    expect(find.byType(ProfileSetupPage), findsOneWidget);
    await tester.tap(_topBack);
    await _settle(tester);
    expect(find.byType(ProfileSetupPage), findsNothing);
    expect(find.text('Previous page'), findsOneWidget);
  });
}
