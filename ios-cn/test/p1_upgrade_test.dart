import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shunshi/presentation/pages/family/family_page_v2.dart';
import 'package:shunshi/presentation/pages/home/elder_home_text.dart';

import 'family_page_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('长辈模式把文字放大到两倍', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ElderHomeScope(enabled: true, child: _ScaleProbe()),
      ),
    );
    expect(find.text('32.0'), findsOneWidget);
  });

  testWidgets('没有家庭成员时展示中文引导，不出现示例家人', (tester) async {
    final adapter = FamilyAdapter()..members = [];
    await tester.pumpWidget(MaterialApp(home: FamilyPageV2(api: api(adapter))));
    await tester.pumpAndSettle();
    expect(find.textContaining('还没有家庭成员'), findsOneWidget);
    expect(find.text('妈妈'), findsNothing);
    expect(find.textContaining('仅供参考，不构成医疗诊断'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _ScaleProbe extends StatelessWidget {
  const _ScaleProbe();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.textScalerOf(context).scale(16);
    return Text(size.toString());
  }
}
