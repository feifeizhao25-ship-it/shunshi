import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pages
import '../../presentation/pages/splash/splash_page.dart';
import '../../presentation/pages/onboarding/onboarding_page.dart';
import '../../presentation/pages/onboarding/wellness_onboarding_page.dart';
import '../../presentation/pages/login/login_page.dart';
import '../../presentation/pages/login/register_page.dart';
import '../../presentation/pages/home/ultimate_home_page.dart';
import '../../presentation/pages/home/daily_checkin_page.dart';
import '../../presentation/pages/chat_page.dart';
import '../../presentation/pages/discover/discover_page.dart';
import '../../presentation/pages/solar/solar_term_page_v2.dart';
import '../../presentation/pages/solar/solar_term_detail_page.dart';
import '../../presentation/pages/solar/solar_detail_page.dart';
import '../../presentation/widgets/weather_source_card.dart';
import '../../presentation/pages/profile/profile_page_v2.dart';
import '../../presentation/pages/profile/profile_setup_page.dart';
import '../../presentation/pages/profile/privacy_page.dart';
import '../../presentation/pages/profile/family_invite_page.dart';
import '../../presentation/pages/home/widgets/personal_home_binding.dart';
import '../../presentation/pages/settings/settings_page_v2.dart';
import '../../presentation/pages/settings/plan_usage_page.dart';
import '../../presentation/pages/settings/plan_usage_binding.dart';
import '../../presentation/pages/settings/notification_settings_page.dart';
import '../../presentation/pages/constitution/constitution_test_v2.dart';
import '../../presentation/pages/constitution_report/constitution_report_page_v3.dart';
import '../../presentation/pages/wellness/wellness_category_page.dart';
import '../../presentation/pages/wellness/wellness_home_page.dart';
import '../../presentation/pages/wellness/constitution_page.dart';
import '../../presentation/pages/wellness/boundaries_page.dart';
import '../../presentation/pages/records/records_page_v2.dart';
import '../../presentation/pages/subscription/subscription_page_v2.dart';
import '../../presentation/pages/reflection/reflection_page.dart';
import '../../presentation/pages/achievement/achievement_page_v2.dart';
import '../../presentation/pages/diet/diet_recommend_page.dart';
import '../../presentation/pages/diet/ingredient_scan_page.dart';
import '../../presentation/pages/diet/recipe_detail_page.dart';
import '../../presentation/pages/constitution/constitution_timeline_page.dart';
import '../../presentation/pages/meridian/meridian_detail_page.dart';
import '../../presentation/pages/content/content_detail_page.dart';
import '../../presentation/pages/favorites/favorites_page.dart';
import '../../presentation/pages/search/global_search_page.dart';
import '../../presentation/pages/notifications/notifications_page.dart';
import '../../presentation/pages/feedback/feedback_page.dart' as fb;
import '../../presentation/pages/family/family_page_v2.dart';
import '../../presentation/pages/family/family_member_detail_page.dart';
import '../../presentation/pages/diary/diary_page_v2.dart';
import '../../presentation/pages/diary/diary_report_page.dart';
import '../../presentation/pages/diary/sleep_report_page.dart';
import '../../presentation/pages/sleep/sleep_sanctuary_page.dart';
import '../../presentation/pages/about/about_page.dart';
import '../../presentation/pages/library/wellness_library_page.dart';
import '../../presentation/pages/growth/growth_milestones_page.dart';
import '../../presentation/pages/report/wellness_report_page.dart';
import '../../presentation/pages/solar/annual_solar_review_page.dart';
import '../../presentation/pages/solar/rhythm_archive_page.dart';
import '../../presentation/pages/seasons/seasons_page.dart';
import '../../presentation/pages/meditation/meditation_focus_page.dart';
import '../../presentation/pages/meditation/meditation_library_page.dart';
import '../../presentation/pages/body_type/body_type_essence_page.dart';
import '../../presentation/pages/wellness/mood_page.dart';
import '../../presentation/pages/wellness/tea_page.dart';
import '../../presentation/pages/legal/terms_page.dart';
import '../../presentation/pages/legal/privacy_policy_page.dart';
import '../../presentation/widgets/shell/main_shell.dart';
import '../../presentation/pages/error/error_page.dart';
import '../../presentation/pages/library/shunshi_reference_library.dart';
import '../../presentation/pages/skills/skills_page.dart';
import '../../presentation/pages/diary/wellness_diary_page.dart';
import '../../presentation/pages/solar/solar_term_ai_detail_page.dart';
import '../../presentation/pages/audio/audio_player_page.dart';
import '../../presentation/pages/exercise/exercise_detail_page.dart';

class AppRouter {
  AppRouter._();

  static final _rootNavigatorKey = GlobalKey<NavigatorState>();
  static final _shellNavigatorKey = GlobalKey<NavigatorState>();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    redirect: (context, state) {
      // Splash handles its own redirect logic. `/` is a real route below.
      return null;
    },
    routes: [
      // Browser URL `/` has an empty hash. HashUrlStrategy reports that as `/`
      // and omits the hash again when the location is `/`, so a missing route
      // stays on `https://host/` with an empty hash, and errorBuilder shows the calm card
      // (GoException: no routes for location: /).
      GoRoute(
        path: '/',
        redirect: _redirectCompletedUsersAwayFromWelcome,
        builder: (context, state) => const WellnessOnboardingPage(),
      ),
      GoRoute(path: '/splash', builder: (context, state) => const SplashPage()),
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingPage()),
      GoRoute(path: '/profile-setup', builder: (context, state) => const ProfileSetupPage()),
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterPage()),

      GoRoute(path: '/onboarding-wellness', builder: (context, state) => const WellnessOnboardingPage()),

      // 全屏子页面
      GoRoute(path: '/reflection', builder: (context, state) => const ReflectionPage()),
      GoRoute(path: '/subscription', builder: (context, state) => const SubscriptionPageV2()),
      GoRoute(path: '/membership', builder: (context, state) => const SubscriptionPageV2()),  // 原会员中心页是写死价格（¥199/¥25/¥299 与虚构「首年特惠」）的样板页，统一到真实订阅页
      GoRoute(path: '/content/:id', builder: (context, state) {
        return ContentDetailPage(contentId: state.pathParameters['id']!);
      }),
      GoRoute(path: '/records', builder: (context, state) => const RecordsPageV2()),
      GoRoute(path: '/settings', builder: (context, state) => SettingsPageV2(
        loadPersonalization: PersonalHomeBinding.loadEnabled,
        savePersonalization: PersonalHomeBinding.saveEnabled,
      )),
      GoRoute(path: '/boundaries', builder: (context, state) => const BoundariesPage()),
      GoRoute(path: '/constitution', builder: (context, state) => const ConstitutionPage()),
      GoRoute(path: '/wellness-category/:type', builder: (context, state) {
        return WellnessCategoryPage(type: state.pathParameters['type'] ?? 'food_therapy');
      }),
      GoRoute(path: '/solar-term-detail/:name', builder: (context, state) {
        return SolarTermDetailPage(
          termName: state.pathParameters['name'] ?? '春分',
          season: state.uri.queryParameters['season'],
        );
      }),
      GoRoute(path: '/solar-wellness', builder: (context, state) => const SolarDetailPage()),
      GoRoute(path: '/weather', builder: (context, state) => Scaffold(appBar: AppBar(title: const Text('天气')), body: WeatherBoard(load: fetchLiveWeather))),
      GoRoute(path: '/family', builder: (context, state) => const FamilyPageV2()),
      GoRoute(path: '/food-detail', redirect: (context, state) => '/wellness-category/food_therapy'),
      GoRoute(path: '/exercise-detail', builder: (context, state) => const ExerciseDetailPage()),
      GoRoute(path: '/constitution-test', builder: (context, state) => const ConstitutionTestV2()),
      GoRoute(path: '/diary', builder: (context, state) => const DiaryPageV2()),
      GoRoute(path: '/diary-report', builder: (context, state) => const DiaryReportPage()),
      GoRoute(path: '/sleep-report', builder: (context, state) => const SleepReportPage()),
      GoRoute(path: '/sleep-sanctuary', builder: (context, state) => const SleepSanctuaryPage()),
      GoRoute(path: '/family-home', redirect: (context, state) => '/family'),
      GoRoute(path: '/family-invite', builder: (context, state) => const FamilyInvitePage()),
      GoRoute(path: '/family-member/:id', builder: (context, state) {
        return FamilyMemberDetailPage(memberId: state.pathParameters['id']!);
      }),
      GoRoute(path: '/privacy', builder: (context, state) => const PrivacyPage()),
      GoRoute(path: '/daily-checkin', builder: (context, state) => const DailyCheckinPage()),
      GoRoute(path: '/wellness-dashboard', redirect: (context, state) => '/today'),
      GoRoute(path: '/community', redirect: (context, state) => '/today'),
      GoRoute(path: '/achievement', builder: (context, state) => const AchievementPageV2()),
      GoRoute(path: '/constitution-report', builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return ConstitutionReportPageV3(
          constitutionType: extra?['constitutionType'] as String?,
          scores: extra?['scores'] as Map<String, double>?,
        );
      }),
      GoRoute(path: '/ingredient-scan', builder: (context, state) => const IngredientScanPage()),
      GoRoute(path: '/recipe-detail/:id', builder: (context, state) {
        return RecipeDetailPage(recipeId: state.pathParameters['id'] ?? '');
      }),
      GoRoute(path: '/constitution-timeline', builder: (context, state) => const ConstitutionTimelinePage()),
      GoRoute(path: '/diet-recommend', builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return DietRecommendPage(
          constitutionType: extra?['constitutionType'] as String?,
          season: extra?['season'] as String?,
        );
      }),
      GoRoute(path: '/content-detail', builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return ContentDetailPage(contentId: extra?['contentId'] as String? ?? '');
      }),
      GoRoute(path: '/favorites', builder: (context, state) => const FavoritesPage()),
      GoRoute(path: '/plan-usage', builder: (context, state) => PlanUsagePage(load: PlanUsageBinding.load, onUpgrade: () => context.push('/subscription'))),
      GoRoute(path: '/about', builder: (context, state) => const AboutPage()),
      GoRoute(path: '/library', builder: (context, state) => const WellnessLibraryPage()),
      GoRoute(path: '/growth', builder: (context, state) => const GrowthMilestonesPage()),
      GoRoute(path: '/wellness-report', builder: (context, state) => const WellnessReportPage()),
      GoRoute(path: '/solar-annual-review', builder: (context, state) => const AnnualSolarReviewPage()),
      GoRoute(path: '/solar-rhythm-archive', builder: (context, state) => const RhythmArchivePage()),
      GoRoute(path: '/reference-library', builder: (context, state) => const ShunshiReferenceLibraryPage()),
      GoRoute(path: '/seasons', builder: (context, state) => const SeasonsPage()),
      GoRoute(path: '/meditation', builder: (context, state) => const MeditationLibraryPage()),
      GoRoute(path: '/meditation/focus', builder: (context, state) => const MeditationFocusPage()),
      GoRoute(path: '/body-type-essence', builder: (context, state) => const BodyTypeEssencePage()),
      GoRoute(path: '/mood', builder: (context, state) => const MoodPage()),
      GoRoute(path: '/tea', builder: (context, state) => const TeaPage()),
      GoRoute(path: '/search', builder: (context, state) => const GlobalSearchPage()),
      GoRoute(path: '/feedback', builder: (context, state) => const fb.FeedbackPage()),
      GoRoute(path: '/notifications', builder: (context, state) => const NotificationsPage()),
      GoRoute(path: '/meridian-detail', builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return MeridianDetailPage(meridianId: extra?['meridianId'] as String? ?? '');
      }),
      GoRoute(path: '/discover', builder: (context, state) => const DiscoverPage()),
      GoRoute(path: '/notification-settings', builder: (context, state) => const NotificationSettingsPage()),
      GoRoute(path: '/feedback', builder: (context, state) => const fb.FeedbackPage()),
      GoRoute(path: '/terms-and-conditions', builder: (context, state) => const TermsPage()),
      GoRoute(path: '/privacy-policy', builder: (context, state) => const PrivacyPolicyPage()),

      // 与 android-cn 对齐的国内核心入口，避免双端死链
      GoRoute(path: '/achievements', builder: (context, state) => const AchievementPageV2()),
      GoRoute(path: '/skills', builder: (context, state) => const SkillsPage()),
      GoRoute(path: '/wellness-diary', builder: (context, state) => const WellnessDiaryPage()),
      GoRoute(path: '/solar-ai/:name', builder: (context, state) => SolarTermAIDetailPage(termName: state.pathParameters['name'] ?? '')),
      GoRoute(path: '/constitution-result', redirect: (context, state) => '/constitution'),
      GoRoute(path: '/audio-player', builder: (context, state) => const AudioPlayerPage()),

      // Main Shell — 5 Tab: 聊天/今日/节气/养生/我的
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (context, state, child) => MainShell(currentPath: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/chat', pageBuilder: (context, state) => NoTransitionPage(child: ChatPage(initialDraft: state.uri.queryParameters['draft']))),
          GoRoute(path: '/today', pageBuilder: (context, state) => const NoTransitionPage(child: UltimateHomePage())),
          GoRoute(path: '/solar', pageBuilder: (context, state) => const NoTransitionPage(child: SolarTermPageV2())),
          GoRoute(path: '/wellness', pageBuilder: (context, state) => const NoTransitionPage(child: WellnessHomePage())),
          GoRoute(path: '/profile', pageBuilder: (context, state) => const NoTransitionPage(child: ProfilePageV2())),
          // Legacy
          GoRoute(path: '/home', pageBuilder: (context, state) => const NoTransitionPage(child: UltimateHomePage())),
        ],
      ),
    ],
    errorBuilder: (context, state) => ErrorPage(error: state.error),
  );
}

/// Guests stay on the welcome page. Someone who already finished onboarding
/// should not be sent back through it when `/` is opened again.
Future<String?> _redirectCompletedUsersAwayFromWelcome(BuildContext context, GoRouterState state) async {
  if (state.uri.path != '/') return null;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('onboarding_completed') != true) return null;
  final token = prefs.getString('auth_token');
  if (token == null) return '/login';
  if (prefs.getBool('profile_completed') != true) return '/profile-setup';
  return '/today';
}
