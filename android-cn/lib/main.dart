import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/l10n/cn_tooltips.dart';
import 'core/router/app_router.dart';
import 'data/storage/storage_manager.dart';
import 'data/services/home_widget_bridge.dart';
import 'data/services/notification_service.dart';
import 'data/services/solar_term_reminder_service.dart';
import 'data/services/today_plan_reminder.dart';
import 'data/services/wechat_pay_client.dart';
import 'design_system/cn_text_scale.dart';
import 'design_system/theme.dart';
import 'presentation/widgets/error_boundary.dart';
import 'presentation/widgets/responsive_frame.dart';
import 'web/readable_web_text.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  enableReadableWebText();

  AppErrorHandler.init();

  await StorageManager.init();
  Future.wait([
    NotificationService().init().then((_) async {
      await TodayPlanReminder().restoreIfEnabled();
      await SolarTermReminderService().restoreIfEnabled();
    }),
    WechatPayClient.initialize(),
    HomeWidgetBridge().syncFromApp(),
  ]).catchError((Object e) {
    debugPrint('Init error: $e');
    return <void>[];
  });

  runApp(const ProviderScope(child: ShunshiApp()));
}

class ShunshiApp extends StatefulWidget {
  const ShunshiApp({super.key});

  @override
  State<ShunshiApp> createState() => _ShunshiAppState();
}

class _ShunshiAppState extends State<ShunshiApp> {
  final _themeNotifier = ThemeNotifier.instance;

  @override
  void initState() {
    super.initState();
    _themeNotifier.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeNotifier,
      builder: (context, _) {
        return MaterialApp.router(
          routerConfig: AppRouter.router,
          title: '暖时禾',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: cnLocalizationsDelegates,
          theme: ShunShiTheme.lightTheme,
          darkTheme: ShunShiTheme.darkTheme,
          themeMode: _themeNotifier.mode,
          builder: (context, child) => CnTextScale.wrap(
            context: context,
            child: ResponsiveFrame(
              routeListenable: AppRouter.router.routerDelegate,
              currentPath: () => AppRouter.router.routerDelegate.currentConfiguration.uri.path,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}
