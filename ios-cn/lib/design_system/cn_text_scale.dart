import 'package:flutter/material.dart';

/// 系统大字号的平滑上下限。华为等机型把字体开到很大时，首页卡片会被撑爆；
/// 长辈模式仍在页面内部单独放大，不受这里的上限影响。
class CnTextScale {
  CnTextScale._();

  static const double minScaleFactor = 0.9;
  static const double maxScaleFactor = 1.15;

  static TextScaler clamp(TextScaler scaler) {
    return scaler.clamp(
      minScaleFactor: minScaleFactor,
      maxScaleFactor: maxScaleFactor,
    );
  }

  static MediaQueryData apply(MediaQueryData media) {
    return media.copyWith(textScaler: clamp(media.textScaler));
  }

  static Widget wrap({required BuildContext context, required Widget child}) {
    return MediaQuery(
      data: apply(MediaQuery.of(context)),
      child: child,
    );
  }
}
