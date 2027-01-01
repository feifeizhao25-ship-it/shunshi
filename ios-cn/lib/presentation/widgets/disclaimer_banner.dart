import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../design_system/t1_widgets.dart';

class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return T1ComplianceBar(
      text: '内容由人工智能生成，仅供养生参考，不构成医疗诊断。',
      onOpen: () => context.push('/privacy-policy'),
    );
  }
}
