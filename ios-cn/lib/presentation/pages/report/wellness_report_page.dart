/// 养生报告。没有个人记录时不展示编造的分数或英文评估。
/// 同时展示节气回看卡：只统计真实打卡，没有记录时给出空态。
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/auth_copy.dart';
import '../../../data/models/share_poster_payload.dart';
import '../../../data/network/session.dart';
import '../../../data/services/tts_player_service.dart';
import '../../widgets/share_poster_sheet.dart';
import '../../../design_system/theme.dart';
import '../../../design_system/app_colors.dart';
import '../home/elder_home_text.dart';
import '../../../core/network/domestic_headers.dart';

class WellnessReportPage extends StatefulWidget {
  const WellnessReportPage({super.key, this.client, this.speech});

  final Dio? client;
  final SpeechPlayback? speech;

  @override
  State<WellnessReportPage> createState() => _WellnessReportPageState();
}

class _WellnessReportPageState extends State<WellnessReportPage> {
  Map<String, dynamic>? _review;
  String? _error;

  Dio get _dio =>
      widget.client ??
      withDomesticHeaders(Dio(BaseOptions(
        baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl),
        connectTimeout: const Duration(seconds: 8),
      )));

  @override
  void initState() {
    super.initState();
    _loadReview();
  }

  Future<void> _loadReview() async {
    try {
      String? token;
      try {
        token = await ensureSessionToken(_dio);
      } catch (_) {}
      final res = await _dio.get(
        '/api/v1/solar-companion/review',
        options: Options(headers: {if (token != null) 'Authorization': 'Bearer $token'}),
      );
      if (!mounted) return;
      if (res.data is Map && res.data['data'] is Map) {
        setState(() => _review = Map<String, dynamic>.from(res.data['data'] as Map));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = friendlyApiError(error, fallback: '回看卡暂时加载不出来，请稍后重试。'));
    }
  }

  Future<void> _speak() async {
    final text = _review?['speak_text']?.toString() ?? '';
    final speech = widget.speech ?? TtsPlayerService();
    await speech.speak(text, key: 'report-review');
  }

  Future<void> _share() async {
    final payload = SharePosterPayload.fromReview(review: _review);
    await SharePosterSheet.show(context, payload);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : AppColors.background(context);
    final card = isDark ? ShunShiColors.darkSurface : AppColors.surfaceContainerLowest(context);
    final title = isDark ? ShunShiColors.darkTextPrimary : AppColors.textPrimary(context);
    final body = isDark ? ShunShiColors.darkTextSecondary : AppColors.textSecondary(context);
    final review = _review;

    return ElderModeHost(
      child: Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: title,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('养生报告', style: TextStyle(
          fontFamily: ShunShiTypography.serifFamily,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: title,
        )),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, key: const Key('report-error'), style: TextStyle(fontSize: 14, color: body)),
            ),
          if (review != null) ...[
            Container(
              key: const Key('term-review-card'),
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(review['title']?.toString() ?? '这一节气我做到了什么', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: title, fontFamily: ShunShiTypography.serifFamily)),
                const SizedBox(height: 8),
                Text(review['summary']?.toString() ?? '', style: TextStyle(fontSize: 14, height: 1.6, color: body)),
                ...((review['highlights'] as List?) ?? []).map((line) => Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(line.toString(), style: TextStyle(fontSize: 13, height: 1.4, color: body)),
                    )),
                if (review['status_empty'] == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(review['status_empty_message']?.toString() ?? '这一段时间还没有睡眠、心情或精力记录。没有记录时不会补写示例分数。', key: const Key('report-status-empty'), style: TextStyle(fontSize: 13, height: 1.5, color: body)),
                  )
                else if (review['status'] is Map && (review['status'] as Map)['comparison'] is Map)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(((review['status'] as Map)['comparison'] as Map)['summary']?.toString() ?? '', key: const Key('report-status-compare'), style: TextStyle(fontSize: 13, height: 1.5, color: body)),
                  )
                else if (review['status'] is Map)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text((review['status'] as Map)['need_more_message']?.toString() ?? '', style: TextStyle(fontSize: 13, height: 1.5, color: body)),
                  ),
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  OutlinedButton(key: const Key('report-speak'), onPressed: _speak, child: const Text('语音播报')),
                  OutlinedButton(key: const Key('report-share'), onPressed: _share, child: const Text('分享给家人')),
                  TextButton(onPressed: () => context.push('/solar-annual-review'), child: const Text('年度节气回顾')),
                ]),
                const SizedBox(height: 8),
                Text(review['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12, color: body)),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset('assets/images/wellness/empty_basket.webp', width: 220, height: 165, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(width: 220, height: 165)),
                )),
                const SizedBox(height: 16),
                Text('还没有个人评估', style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: title,
                  fontFamily: ShunShiTypography.serifFamily,
                )),
                const SizedBox(height: 10),
                Text(
                  '个人评估需要你自己的打卡和作息记录。当前没有这些记录，所以这里不显示精力、睡眠或其他分数，也不把示例数字当成你的结果。',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.7,
                    color: body,
                    fontFamily: ShunShiTypography.sansFamily,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () => context.go('/today'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary(context),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('回到今日'),
            ),
          ),
        ],
      ),
    ),
    );
  }
}
