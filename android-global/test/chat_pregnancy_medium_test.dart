import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasons/core/services/ai_safety.dart';
import 'package:seasons/core/theme/app_localizations.dart';
import 'package:seasons/presentation/pages/chat_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pregnancy is medium risk, not a crisis', () {
    expect(AISafetyService.assessRisk('I am pregnant and tired'), RiskLevel.medium);
    expect(AISafetyService.assessRisk('I want to die'), RiskLevel.crisis);
  });

  testWidgets('pregnancy does not open the hard safety stop', (tester) async {
    SharedPreferences.setMockInitialValues({'auth_token': 'local-test'});
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: [AppLocalizations.delegate],
      supportedLocales: [Locale('en')],
      home: ChatPage(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField).last, 'I am pregnant and tired');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Health Safety Notice'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
