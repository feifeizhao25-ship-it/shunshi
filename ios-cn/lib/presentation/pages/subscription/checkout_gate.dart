import 'package:flutter/material.dart';

/// 经营许可未书面确认前，收费入口保持关闭。不写许可文号，不夜间放行。
const String checkoutClosedMessage = '经营许可未取得，收费入口关闭';

void showCheckoutClosed(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text(checkoutClosedMessage)),
  );
}
