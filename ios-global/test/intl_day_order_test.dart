import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seasons/presentation/pages/home/intl_day_order.dart';

void main() {
  testWidgets('daylight, then a seasonal note, then two minutes', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: IntlDayOrder(seasonNote: 'Keep meals light.')),
    ));
    expect(find.text('Follow local sunrise and sunset. This screen does not invent a clock time.'), findsOneWidget);
    expect(find.text('Keep meals light.'), findsOneWidget);
    expect(find.text('Move Outdoors'), findsOneWidget);
    final daylight = tester.getTopLeft(find.byKey(const Key('intl-order-daylight')));
    final season = tester.getTopLeft(find.byKey(const Key('intl-order-season')));
    final move = tester.getTopLeft(find.byKey(const Key('intl-order-move')));
    expect(daylight.dy < season.dy, isTrue);
    expect(season.dy < move.dy, isTrue);
  });
}
