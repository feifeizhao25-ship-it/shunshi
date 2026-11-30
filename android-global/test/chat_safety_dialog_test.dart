import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasons/core/theme/app_localizations.dart';
import 'package:seasons/presentation/pages/chat_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Got it closes only the safety notice and leaves the chat page up', (tester) async {
    SharedPreferences.setMockInitialValues({'auth_token': 'local-test'});
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: const [Locale('en')],
      home: Scaffold(
        body: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => const ChatPage(),
          ),
        ),
        bottomNavigationBar: const BottomNavigationBar(
          items: [
            BottomNavigationBarItem(icon: Icon(Icons.forum_outlined), label: 'Chat'),
          ],
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField).last, 'I have an operation next week');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Health Safety Notice'), findsOneWidget);
    expect(find.textContaining('SEASONS AI cannot replace professional medical diagnosis.'), findsOneWidget);
    expect(find.byType(ChatPage), findsOneWidget);

    await tester.tap(find.byKey(const Key('safety-notice-ack')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Health Safety Notice'), findsNothing);
    expect(find.text('I have an operation next week'), findsOneWidget);
    expect(find.byType(ChatPage), findsOneWidget);
    expect(find.text('Chat'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
