import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:seasons/presentation/pages/library/library_page.dart';

void main() {
  testWidgets('English columns are visible and body-type labels stay hidden', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const LibraryPage()),
        GoRoute(path: '/solar', builder: (context, state) => const Scaffold(body: Text('season page'))),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    for (final title in ['Seasonal Food', 'Light & Sleep', 'Move Outdoors', 'Calm Mind', 'Eastern Seasons']) {
      await tester.scrollUntilVisible(find.text(title), 200);
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Body Types'), findsNothing);
    expect(find.text('Pressure Points'), findsNothing);
    expect(find.textContaining(RegExp(r'[\u3400-\u9fff]')), findsNothing);
  });
}
