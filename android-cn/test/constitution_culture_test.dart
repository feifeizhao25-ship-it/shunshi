import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shunshi/presentation/pages/constitution/constitution_test_v2.dart';

void main() {
  testWidgets('体质结果只作文化参考，不写处方和价格', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ConstitutionTestV2(initialResult: {
        'primary_type': '气虚质',
        'scores': {'气虚质': 8, '平和质': 2},
      }),
    ));
    await tester.pump();

    expect(find.textContaining('待审核'), findsWidgets);
    expect(find.textContaining('不是诊疗'), findsWidgets);
    expect(find.textContaining('文化参考'), findsWidgets);
    expect(find.textContaining('黄芪'), findsNothing);
    expect(find.textContaining('活血化瘀'), findsNothing);
    expect(find.textContaining('价格'), findsNothing);
  });
}
