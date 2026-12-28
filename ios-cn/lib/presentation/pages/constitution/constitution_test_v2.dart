/// 体质辨识测试页 V3 — 接 API
/// GET /api/v1/constitution/questions → 问卷, POST /submit → 结果
library;

import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../design_system/theme.dart';
import '../../../core/config/app_config.dart';
import '../../../design_system/app_colors.dart';
import '../../../data/network/session.dart';
import 'constitution_questions.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/domestic_headers.dart';

class ConstitutionTestV2 extends StatefulWidget {
  const ConstitutionTestV2({super.key, this.loadQuestions});

  /// Test hook. Production loads [kConstitutionQuestionsPath].
  final Future<List<Map<String, dynamic>>> Function()? loadQuestions;

  @override
  State<ConstitutionTestV2> createState() => _ConstitutionTestV2State();
}

class _ConstitutionTestV2State extends State<ConstitutionTestV2> {
  static final _baseUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);
  final _dio = withDomesticHeaders(Dio(BaseOptions(baseUrl: _baseUrl, connectTimeout: const Duration(seconds: 8))));

  List<Map<String, dynamic>> _questions = [];
  final Map<int, int> _answers = {}; // question_id → answer_index
  int _current = 0;
  bool _loading = true;
  bool _submitting = false;
  Map<String, dynamic>? _result;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    try {
      if (widget.loadQuestions != null) {
        _questions = await widget.loadQuestions!();
      } else {
        final res = await _dio.get(kConstitutionQuestionsPath);
        _questions = parseConstitutionQuestions(res.data);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    try {
      // 用本机已有的登录令牌；没有才建一个游客会话并保存
      final token = await ensureSessionToken(_dio);

      // Map answers: option index → score (0=是→3, 1=有时→2, 2=否→1)
      final scores = <String, int>{};
      _answers.forEach((qId, optIdx) {
        scores[qId.toString()] = [3, 2, 1][optIdx.clamp(0, 2)];
      });

      final res = await _dio.post('/submit',
        data: {'answers': scores},
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );

      if (res.data is Map && res.data['data'] is Map) {
        _result = Map<String, dynamic>.from(res.data['data']);
      }
    } catch (e) {
      // Fallback: calculate locally from answers
      _result = _calculateLocal();
    }
    // 复测保存：把新结果写回本地，与体质页（constitution_page.dart）同一口径；
    // 个人页与首页读 constitution_type 展示，复测后不再显示旧结果。
    try {
      final prefs = await SharedPreferences.getInstance();
      final primaryType = _result?['primary_type']?.toString() ?? '';
      if (primaryType.isNotEmpty) {
        await prefs.setString('constitution_type', primaryType);
        await prefs.setString('constitution_name', _result?['primary_name']?.toString() ?? primaryType);
        final secondary = _result?['secondary_types'];
        await prefs.setString('constitution_secondary', jsonEncode(secondary is List ? secondary : const []));
        await prefs.setString('constitution_scores', jsonEncode(_result?['scores'] ?? const {}));
        await prefs.setString('constitution_test_date', DateTime.now().toIso8601String());
        await prefs.setString('constitution_result_id', _result?['result_id']?.toString() ?? '');
      }
    } catch (_) {
      // 本地保存失败不影响结果展示。
    }

    setState(() => _submitting = false);
  }

  Map<String, dynamic> _calculateLocal() {
    // Simple local scoring: count answer patterns
    final typeNames = ['平和质', '气虚质', '阳虚质', '阴虚质', '痰湿质', '湿热质', '血瘀质', '气郁质', '特禀质'];
    final scores = List.filled(9, 0);
    _answers.forEach((qId, optIdx) {
      final score = [3, 2, 1][optIdx.clamp(0, 2)];
      final typeIdx = ((qId - 1) % 9);
      scores[typeIdx] += score;
    });
    final maxIdx = scores.indexOf(scores.reduce((a, b) => a > b ? a : b));
    return {
      'primary_type': typeNames[maxIdx],
      'scores': {for (int i = 0; i < 9; i++) typeNames[i]: scores[i]},
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : AppColors.background(context);

    if (_loading) return Scaffold(backgroundColor: bg, body: Center(child: CircularProgressIndicator(color: AppColors.primary(context))));
    if (_result != null) return _buildResult();
    if (_questions.isEmpty) return Scaffold(backgroundColor: bg, body: Center(child: Text('暂无题目', style: TextStyle(color: AppColors.textTertiary(context)))));

    final q = _questions[_current];
    final options = (q['options'] as List?)?.cast<String>() ?? ['是', '有时是', '否'];

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(child: Column(children: [
        // Progress
        Padding(padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Row(children: [
            GestureDetector(onTap: _current > 0 ? () => setState(() => _current--) : null,
              child: Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(10)),
                child: Icon(Icons.arrow_back, size: 18, color: _current > 0 ? AppColors.textPrimary(context) : AppColors.textTertiary(context)))),
            const Spacer(),
            Text('体质辨识', style: TextStyle(fontFamily: ShunShiTypography.serifFamily, fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary(context))),
            const Spacer(),
            Text('${_current + 1}/${_questions.length}', style: TextStyle(fontSize: 13, color: AppColors.textTertiary(context))),
          ]),
        ),
        // Progress bar
        Padding(padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: ClipRRect(borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: (_current + 1) / _questions.length,
              backgroundColor: AppColors.surface(context), color: AppColors.primary(context), minHeight: 4)),
        ),
        const Spacer(),
        // Question
        Padding(padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(q['question'] ?? '', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context), height: 1.4),
            textAlign: TextAlign.center),
        ),
        const SizedBox(height: 40),
        // Options
        ...options.asMap().entries.map((e) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          child: GestureDetector(
            onTap: () {
              setState(() => _answers[q['id'] as int] = e.key);
              // Auto advance after short delay
              Future.delayed(const Duration(milliseconds: 300), () {
                if (_current < _questions.length - 1) {
                  setState(() => _current++);
                } else {
                  _submit();
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _answers[q['id']] == e.key ? AppColors.primary(context).withOpacity(0.08) : AppColors.surface(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _answers[q['id']] == e.key ? AppColors.primary(context) : Colors.transparent, width: 1.5),
              ),
              child: Row(children: [
                Container(width: 24, height: 24, decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _answers[q['id']] == e.key ? AppColors.primary(context) : Colors.transparent,
                  border: Border.all(color: _answers[q['id']] == e.key ? AppColors.primary(context) : AppColors.borderGhost(context)),
                ), child: _answers[q['id']] == e.key ? Icon(Icons.check, size: 14, color: Colors.white) : null),
                const SizedBox(width: 12),
                Text(e.value, style: TextStyle(fontSize: 15, color: _answers[q['id']] == e.key ? AppColors.primary(context) : AppColors.textPrimary(context))),
              ]),
            ),
          ),
        )),
        const Spacer(flex: 2),
      ])),
    );
  }

  Widget _buildResult() {
    final typeName = _result?['primary_type']?.toString() ?? '平和质';
    final scores = _result?['scores'] as Map<String, dynamic>? ?? {};
    final bg = Theme.of(context).brightness == Brightness.dark ? ShunShiColors.darkBackground : AppColors.background(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Column(children: [
            Container(width: 80, height: 80, decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF144227), Color(0xFF2D7A4A)]),
              borderRadius: BorderRadius.circular(20)),
              child: Icon(Icons.self_improvement, color: Colors.white, size: 36)),
            const SizedBox(height: 16),
            Text('生活习惯倾向', style: TextStyle(fontSize: 14, color: AppColors.textTertiary(context))),
            const SizedBox(height: 4),
            Text(typeName.replaceAll('质', ''), style: TextStyle(fontFamily: ShunShiTypography.serifFamily, fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.primary(context))),
          ])),
          const SizedBox(height: 24),
          // Score chart
          Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('倾向对照', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
              const SizedBox(height: 16),
              ...scores.entries.map((e) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  SizedBox(width: 60, child: Text(e.key.replaceAll('质', ''), style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context)))),
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: (e.value as int) / 15,
                      backgroundColor: AppColors.surfaceContainerLow(context), color: e.key == typeName ? AppColors.primary(context) : AppColors.textTertiary(context).withOpacity(0.3), minHeight: 8))),
                  const SizedBox(width: 8),
                  Text('${e.value}', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
                ]),
              )),
            ]),
          ),
          const SizedBox(height: 20),
          // Recommendations
          Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF144227), Color(0xFF2D7A4A)]),
            borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.auto_awesome, color: Color(0xFFE4C285), size: 18),
                const SizedBox(width: 8),
                Text('养生建议', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
              ]),
              const SizedBox(height: 10),
              Text('根据您的$typeName特征，建议关注饮食安排和起居养生。具体方案请咨询AI养生助手获取个性化指导。',
                style: TextStyle(fontSize: 13, color: Colors.white70, height: 1.6)),
            ]),
          ),
          const SizedBox(height: 16),
          Text(_result?['source']?.toString() ?? '结果来自你本人提交的生活习惯自测记录。', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
          const SizedBox(height: 6),
          Text(_result?['disclaimer']?.toString() ?? '仅供参考，不构成医疗诊断', key: const Key('constitution-disclaimer'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context))),
          const SizedBox(height: 12),
          TextButton(
            key: const Key('open-constitution-timeline'),
            onPressed: () => context.push('/constitution-timeline'),
            child: const Text('查看体质变化时间线'),
          ),
          const SizedBox(height: 24),
          // Buttons
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => setState(() {_result = null; _answers.clear(); _current = 0;}),
              style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.primary(context)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), minimumSize: Size(0, 48)),
              child: Text('重新测试', style: TextStyle(color: AppColors.primary(context))))),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary(context), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), minimumSize: Size(0, 48)),
              child: Text('完成', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)))),
          ]),
        ]),
      )),
    );
  }
}
