// lib/presentation/pages/profile/profile_setup_page.dart
//
// 用户背景资料填写 — 首次进入 App 时显示

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/shunshi_colors.dart';
import '../../../core/theme/shunshi_spacing.dart';
import '../../../core/theme/shunshi_text_styles.dart';
import '../../../data/network/api_client.dart';
import '../../widgets/signup_source_card.dart';
import '../../widgets/cn_back_button.dart';
import '../../../design_system/t1_widgets.dart';

/// 中医几种生活习惯
const _healthConcernOptions = ['睡眠', '饮食', '走动', '情绪'];

const _constitutionTypes = [
  '平和质',
  '气虚质',
  '阳虚质',
  '阴虚质',
  '痰湿质',
  '湿热质',
  '血瘀质',
  '气郁质',
  '特禀质',
];


class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});

  static Future<bool> isCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('profile_completed') ?? false;
  }

  static Future<void> markCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('profile_completed', true);
  }

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _pageController = PageController();
  int _currentStep = 0;

  // 必填
  final _nicknameController = TextEditingController();
  String _gender = '';
  int _birthYear = 1990;
  String _constitution = '';

  // 选填
  final Set<String> _healthConcerns = {};
  final _bodyDescController = TextEditingController();

  bool _isLoading = false;
  String? _error;

  static const int _currentYear = 2026;

  @override
  void dispose() {
    _nicknameController.dispose();
    _bodyDescController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  bool get _canProceed {
    switch (_currentStep) {
      case 0:
        return _nicknameController.text.trim().isNotEmpty;
      case 1:
        return _gender.isNotEmpty;
      case 2:
        return true; // birth year always has default
      case 3:
        return _constitution.isNotEmpty;
      default:
        return false;
    }
  }

  void _nextStep() {
    if (!_canProceed) {
      // 以前这里静默 return，用户点「完成」没有任何反应（问题 6）。
      final hint = profileSetupMissingHint(_currentStep);
      if (hint != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(hint)));
      }
      return;
    }
    if (_currentStep < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() => _currentStep++);
    } else {
      _submitProfile();
    }
  }

  Future<void> _submitProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final profile = {
      'nickname': _nicknameController.text.trim(),
      'gender': _gender,
      'birth_year': _birthYear,
      'constitution_type': _constitution,
      'health_concerns': _healthConcerns.toList(),
      'body_description': _bodyDescController.text.trim(),
    };

    try {
      final client = ApiClient();
      await client.post('/api/v1/user/profile', data: profile);

      // 保存到本地
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', profile['nickname'] as String);
      await prefs.setString('user_gender', profile['gender'] as String);
      await prefs.setInt('user_birth_year', profile['birth_year'] as int);
      await prefs.setString(
          'user_constitution', profile['constitution_type'] as String);
      await prefs.setStringList(
          'user_health_concerns', _healthConcerns.toList());
      await _syncChosenGoal();
      await ProfileSetupPage.markCompleted();

      if (mounted) {
        context.go('/home');
      }
    } catch (e) {
      // 即使 API 失败也保存本地，不阻塞用户
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', profile['nickname'] as String);
      await prefs.setString('user_gender', profile['gender'] as String);
      await prefs.setInt('user_birth_year', profile['birth_year'] as int);
      await prefs.setString(
          'user_constitution', profile['constitution_type'] as String);
      await prefs.setStringList(
          'user_health_concerns', _healthConcerns.toList());
      await _syncChosenGoal();
      await ProfileSetupPage.markCompleted();
      if (mounted) context.go('/home');
    }
  }

  /// 只把用户真正点过的关注交给首页。没选就不写目标，也不补一个默认目标。
  Future<void> _syncChosenGoal() async {
    final prefs = await SharedPreferences.getInstance();
    final earlier = prefs.getStringList('user_concerns') ?? const <String>[];
    final chosen = <String>{
      for (final item in earlier)
        if (item.trim().isNotEmpty) item.trim(),
      ..._healthConcerns,
    };
    final client = ApiClient();
    if (chosen.isNotEmpty) {
      try {
        await client.post('/api/v1/seasons/onboarding/complete', data: {
          'help_goal': chosen.join(' '),
        });
      } catch (_) {}
    }
    const known = {'平和', '气虚', '阳虚', '阴虚', '痰湿', '湿热', '血瘀', '气郁'};
    final label = _constitution.replaceAll('质', '');
    if (!known.contains(label)) return;
    try {
      await client.post('/api/v1/seasons/profile/preferences', data: {'constitution': label});
    } catch (_) {}
  }

  /// 顶部返回键（P0-12b）：有上一页才弹出；登录后用 context.go 进来时栈底只有本页，
  /// 这时退回上一步；第一步又没有上一页就不显示返回键，免得弹掉最后一页变成黑屏。
  bool get _canGoBack => Navigator.of(context).canPop() || _currentStep > 0;

  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    if (_currentStep > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      setState(() => _currentStep--);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
  appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: _canGoBack ? CnBackButton(icon: const Icon(Icons.arrow_back_ios_new), onPressed: _goBack) : null,
        elevation: 0,
      ),
      backgroundColor: ShunshiColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildProgressIndicator(),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildNicknameStep(),
                  _buildGenderStep(),
                  _buildBirthYearStep(),
                  _buildConstitutionStep(),
                ],
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: ShunshiSpacing.pagePadding, vertical: 16),
      child: Row(
        children: List.generate(4, (i) {
          final active = i <= _currentStep;
          return Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: active
                    ? ShunshiColors.primary
                    : ShunshiColors.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          ShunshiSpacing.pagePadding, 0, ShunshiSpacing.pagePadding, 32),
      child: Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!,
                  style: ShunshiTextStyles.caption
                      .copyWith(color: ShunshiColors.error)),
            ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _nextStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: _canProceed
                    ? ShunshiColors.primary
                    : ShunshiColors.primary.withValues(alpha: 0.4),
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                    ShunshiColors.primary.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.circular(ShunshiSpacing.radiusMedium),
                ),
                elevation: 0,
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _currentStep == 3 ? '完成' : '下一步',
                      style: ShunshiTextStyles.button
                          .copyWith(color: Colors.white),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          if (_currentStep > 0)
            TextButton(
              onPressed: () {
                _pageController.previousPage(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                );
                setState(() => _currentStep--);
              },
              child: Text('返回',
                  style: ShunshiTextStyles.caption
                      .copyWith(color: ShunshiColors.textHint)),
            ),
        ],
      ),
    );
  }

  // ── Step 0: 昵称 ──

  Widget _buildNicknameStep() {
    return _stepWrapper(
      icon: '👋',
      title: '你好，怎么称呼你？',
      subtitle: '我们会用这个名字和你打招呼',
      child: Column(
        children: [
          const SizedBox(height: 32),
          Container(
            height: 56,
            decoration: BoxDecoration(
              color: ShunshiColors.surfaceDim,
              borderRadius:
                  BorderRadius.circular(ShunshiSpacing.radiusMedium),
              border: Border.all(color: ShunshiColors.borderLight),
            ),
            child: TextField(
              controller: _nicknameController,
              style: ShunshiTextStyles.heading,
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: '输入你的昵称',
                hintStyle: ShunshiTextStyles.bodySecondary,
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  // ── Step 1: 性别 ──

  Widget _buildGenderStep() {
    return _stepWrapper(
      icon: '✨',
      title: '你的性别是？',
      subtitle: '用于安排适合你的作息',
      child: Column(
        children: [
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(
                child: _genderOption('男', Icons.male, '👨'),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _genderOption('女', Icons.female, '👩'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _genderOption(String label, IconData icon, String emoji) {
    final selected = _gender == label;
    return GestureDetector(
      onTap: () => setState(() => _gender = label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 120,
        decoration: BoxDecoration(
          color: selected
              ? ShunshiColors.primary.withValues(alpha: 0.12)
              : ShunshiColors.surfaceDim,
          borderRadius:
              BorderRadius.circular(ShunshiSpacing.radiusLarge),
          border: Border.all(
            color: selected
                ? ShunshiColors.primary
                : ShunshiColors.borderLight,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            T1GlyphIcon(emoji, size: 36),
            const SizedBox(height: 8),
            Text(label,
                style: ShunshiTextStyles.heading.copyWith(
                    color: selected
                        ? ShunshiColors.primary
                        : ShunshiColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  // ── Step 2: 出生年份 ──

  Widget _buildBirthYearStep() {
    return _stepWrapper(
      icon: '🎂',
      title: '你出生在哪一年？',
      subtitle: '用于按年龄安排作息',
      child: Column(
        children: [
          const SizedBox(height: 40),
          Text('$_birthYear',
              style: const TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w200,
                  color: ShunshiColors.textPrimary)),
          const SizedBox(height: 8),
          Text('${_currentYear - _birthYear}岁',
              style: ShunshiTextStyles.bodySecondary),
          const SizedBox(height: 32),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: ShunshiColors.primary,
              inactiveTrackColor: ShunshiColors.borderLight,
              thumbColor: ShunshiColors.primary,
              overlayColor:
                  ShunshiColors.primary.withValues(alpha: 0.12),
            ),
            child: Slider(
              value: _birthYear.toDouble(),
              min: 1940,
              max: 2010,
              divisions: 70,
              onChanged: (v) => setState(() => _birthYear = v.round()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('1940', style: ShunshiTextStyles.caption),
                Text('2010', style: ShunshiTextStyles.caption),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 选填：健康关注
          const Divider(color: ShunshiColors.divider),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('主要健康关注（选填）',
                style: ShunshiTextStyles.heading.copyWith(fontSize: 15)),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _healthConcernOptions.map((c) {
              final selected = _healthConcerns.contains(c);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (selected) {
                      _healthConcerns.remove(c);
                    } else {
                      _healthConcerns.add(c);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? ShunshiColors.primary.withValues(alpha: 0.12)
                        : ShunshiColors.surfaceDim,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected
                          ? ShunshiColors.primary
                          : ShunshiColors.borderLight,
                    ),
                  ),
                  child: Text(c,
                      style: ShunshiTextStyles.caption.copyWith(
                          color: selected
                              ? ShunshiColors.primary
                              : ShunshiColors.textSecondary)),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Step 3: 体质类型 ──

  Widget _buildConstitutionStep() {
    return _stepWrapper(
      icon: '🌿',
      title: '了解你的生活习惯类型',
      subtitle: '选一个体质标签，只用于作息安排，不是诊断',
      child: Column(
        children: [
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _constitutionTypes.map((type) {
              final selected = _constitution == type;
              return GestureDetector(
                onTap: () => setState(() => _constitution = type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected
                        ? ShunshiColors.primary.withValues(alpha: 0.12)
                        : ShunshiColors.surfaceDim,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected
                          ? ShunshiColors.primary
                          : ShunshiColors.borderLight,
                    ),
                  ),
                  child: Text(type,
                      style: ShunshiTextStyles.bodyMedium.copyWith(
                          color: selected
                              ? ShunshiColors.primary
                              : ShunshiColors.textSecondary)),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          // "不知道" 按钮
          OutlinedButton.icon(
            onPressed: () async {
              // 跳转节气生活习惯自测
              context.push('/constitution-test');
            },
            icon: const Icon(Icons.quiz_outlined, size: 18),
            label: const Text('不知道，帮我测'),
            style: OutlinedButton.styleFrom(
              foregroundColor: ShunshiColors.primary,
              side: const BorderSide(color: ShunshiColors.primary),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
          ),
          const SizedBox(height: 24),
          // 身体描述（选填）
          Align(
            alignment: Alignment.centerLeft,
            child: Text('描述你的身体状况（选填）',
                style: ShunshiTextStyles.heading.copyWith(fontSize: 15)),
          ),
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 100),
            decoration: BoxDecoration(
              color: ShunshiColors.surfaceDim,
              borderRadius:
                  BorderRadius.circular(ShunshiSpacing.radiusMedium),
              border: Border.all(color: ShunshiColors.borderLight),
            ),
            child: TextField(
              controller: _bodyDescController,
              maxLines: 3,
              style: ShunshiTextStyles.bodyMedium,
              decoration: InputDecoration(
                hintText: '比如：容易疲劳、睡眠不好、容易感冒...',
                hintStyle: ShunshiTextStyles.caption
                    .copyWith(color: ShunshiColors.textHint),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ),
          // 注册来源题（选填、可跳过）。后端开关默认关闭，关着时这里不占位。
          const SignupSourceCard(),
        ],
      ),
    );
  }

  Widget _stepWrapper({
    required String icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
          horizontal: ShunshiSpacing.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child:
                Text(icon, style: const TextStyle(fontSize: 48)),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(title,
                style: ShunshiTextStyles.heading
                    .copyWith(fontSize: 20)),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(subtitle,
                style: ShunshiTextStyles.bodySecondary
                    .copyWith(fontSize: 14)),
          ),
          child,
        ],
      ),
    );
  }
}

/// 引导某一步还没填完时，点「下一步 / 完成」给的提示。
String? profileSetupMissingHint(int step) {
  switch (step) {
    case 0:
      return '先填一个昵称，再点下一步';
    case 1:
      return '先选一下性别，再点下一步';
    case 3:
      return '先选一个最接近你的体质标签再点完成。只用于作息安排，不是诊断，拿不准就选感觉最像的一个';
    default:
      return null;
  }
}
