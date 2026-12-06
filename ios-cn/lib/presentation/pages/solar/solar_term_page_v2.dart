/// 节气详情页 — API 驱动
/// 数据: /api/v1/solar-terms/enhanced/current + /enhanced/{name}
/// 展示节气内涵、饮食/起居/功法/冥想建议
/// 空数据和返回键行为与安卓国内版对齐：没有节气时给中文空状态，底栏根页面不放会黑屏的返回键。
library;

import '../../../core/solar_term/solar_cover.dart';
import '../../../core/solar_term/solar_term_table.dart';
import 'package:dio/dio.dart';
import '../../widgets/state_view.dart';
import 'package:flutter/material.dart';
import '../../../design_system/theme.dart';
import '../../../core/config/app_config.dart';
import '../../../design_system/app_colors.dart';

const String solarEmptyText = '暂时没有节气内容，请稍后再来看看。';
const String solarLoadFailedText = '节气内容加载失败，请检查网络后重试。';

class SolarTermPageV2 extends StatefulWidget {
  final String? termName;
  /// 测试注入。正式页面不传，走默认超时。
  final Dio? client;
  const SolarTermPageV2({super.key, this.termName, this.client});

  @override
  State<SolarTermPageV2> createState() => _SolarTermPageV2State();
}

class _SolarTermPageV2State extends State<SolarTermPageV2> {
  static final _baseUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);
  late final Dio _dio = widget.client ?? Dio(BaseOptions(
    baseUrl: _baseUrl,
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 15),
  ));

  Map<String, dynamic> _term = {};
  Map<String, dynamic> _next = {};
  Map<String, dynamic> _wellness = {};
  List<String> _audienceNotes = const [];
  bool _loading = true;
  bool _failed = false;
  bool _confirmed = false;
  bool _offlineArt = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    try {
      final url = widget.termName != null
          ? '/api/v1/solar-terms/enhanced/${Uri.encodeComponent(widget.termName!)}'
          : '/api/v1/solar-terms/enhanced/current';
      final res = await _dio.get(url);
      if (!mounted) return;
      final data = res.data;
      if (data is Map && data['data'] is Map) {
        final d = data['data'] as Map;
        if (d['current'] is Map) {
          _term = Map<String, dynamic>.from(d['current']);
          if (d['next'] is Map) _next = Map<String, dynamic>.from(d['next']);
        } else if (d['term'] is Map) {
          _term = Map<String, dynamic>.from(d['term']);
        }
        if (d['wellness_plan'] is Map) {
          _wellness = Map<String, dynamic>.from(d['wellness_plan']);
        }
        if (d['audience_notes'] is List) {
          _audienceNotes = [for (final note in d['audience_notes']) note.toString()];
        }
        _confirmed = true;
        _offlineArt = false;
      }
      setState(() {
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      _failed = true;
      _alignUnconfirmedTerm(becauseFailed: true);
      setState(() {
        _loading = false;
        _failed = _term.isEmpty;
      });
    }
  }

  void _alignUnconfirmedTerm({bool becauseFailed = false}) {
    if (_confirmed) return;
    if (widget.termName != null && widget.termName!.trim().isNotEmpty) return;
    final local = currentSolarTermName();
    if (local == null || local.isEmpty) return;
    final api = _term['name']?.toString().trim() ?? '';
    if (api.isEmpty) return;
    final next = solarIllustrationTerm(
      apiName: api,
      confirmed: false,
      localName: local,
      failed: becauseFailed,
    );
    if (next.isEmpty || next == api) return;
    _term = {'name': next};
    _wellness = {};
    _next = {};
    _audienceNotes = const [];
    _offlineArt = true;
  }

  void _retry() {
    setState(() {
      _loading = true;
      _failed = false;
      _confirmed = false;
      _offlineArt = false;
      _term = {};
    });
    _fetchData();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : AppColors.background(context);
    final surfaceLow = isDark ? ShunShiColors.darkSurfaceContainerLow : AppColors.surfaceContainerLow(context);
    final textPrimary = isDark ? ShunShiColors.darkTextPrimary : AppColors.textPrimary(context);

    final canPop = Navigator.of(context).canPop();
    final termName = _term['name']?.toString().trim() ?? '';

    return Scaffold(
      backgroundColor: bg,
      body: _loading
          ? const LoadingSkeleton()
          : termName.isEmpty
          ? _buildEmptyState()
          : CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // App Bar
                SliverToBoxAdapter(
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Row(children: [
                        if (canPop)
                          GestureDetector(
                            onTap: () => Navigator.of(context).maybePop(),
                            child: Container(
                              width: 40, height: 40,
                              decoration: BoxDecoration(
                                color: surfaceLow, borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.arrow_back_ios_new, size: 20, color: textPrimary),
                            ),
                          )
                        else
                          const SizedBox(width: 40),
                        const Spacer(),
                        Text('顺时', style: TextStyle(
                          fontFamily: ShunShiTypography.serifFamily,
                          fontSize: 16, fontWeight: FontWeight.w600,
                          color: isDark ? ShunShiColors.darkPrimary : AppColors.primary(context),
                        )),
                        const Spacer(),
                        const SizedBox(width: 40),
                      ]),
                    ),
                  ),
                ),

                // 节气标题
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(_term['emoji']?.toString() ?? '🌿', style: const TextStyle(fontSize: 32)),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_term['name']?.toString() ?? '节气', style: TextStyle(
                            fontFamily: ShunShiTypography.serifFamily,
                            fontSize: 32, fontWeight: FontWeight.bold, color: AppColors.textPrimary(context),
                          )),
                        ])),
                      ]),
                      const SizedBox(height: 8),
                      if (_term['date'] != null)
                        Text('${_term['date']}', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
                      if (_term['days_remaining'] != null) ...[
                        const SizedBox(height: 4),
                        Text('距下一个节气还有 ${_term['days_remaining']} 天', style: TextStyle(fontSize: 13, color: AppColors.primary(context), fontWeight: FontWeight.w500)),
                      ],
                    ]),
                  ),
                ),

                // 节气封面插画
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: _solarCoverImage(),
                      ),
                    ),
                  ),
                ),

                if (_offlineArt)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Text(
                        '未联网，插图按节气表显示当前节气。详细建议联网后更新。',
                        key: Key('solar-offline-art'),
                      ),
                    ),
                  ),

                if (_audienceNotes.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      key: const Key('solar-audience-notes'),
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final note in _audienceNotes)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(note),
                            ),
                        ],
                      ),
                    ),
                  ),

                // 下一个节气预告
                if (_next.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.primary(context).withValues(alpha: 0.06), borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(children: [
                          Text(_next['emoji']?.toString() ?? '🌱', style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 12),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('下一个：${_next['name']}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                            Text('${_next['countdown_days'] != null ? '${_next['countdown_days']}天后' : _next['date'] ?? ''}', // zh-gate:allow 误报：插值里的键名
                              style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
                          ])),
                        ]),
                      ),
                    ),
                  ),

                // 饮食建议
                if (_wellness['diet'] is List) ...[
                  _buildSectionTitle('饮食调养'),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Column(children: (_wellness['diet'] as List).take(3).cast<Map<String, dynamic>>().map((item) => _buildWellnessCard(
                        icon: '🍲',
                        title: item['title']?.toString() ?? '',
                        desc: item['description']?.toString() ?? '',
                        tags: (item['tags'] as List?)?.map((t) => t.toString()).toList() ?? [],
                      )).toList()),
                    ),
                  ),
                ],

                // 运动建议
                if (_wellness['exercise'] is List) ...[
                  _buildSectionTitle('运动养生'),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Column(children: (_wellness['exercise'] as List).take(2).cast<Map<String, dynamic>>().map((item) => _buildWellnessCard(
                        icon: '🧘',
                        title: item['title']?.toString() ?? '',
                        desc: item['description']?.toString() ?? '',
                        tags: (item['tags'] as List?)?.map((t) => t.toString()).toList() ?? [],
                      )).toList()),
                    ),
                  ),
                ],

                // 茶饮建议
                if (_wellness['tea'] is List) ...[
                  _buildSectionTitle('时令茶饮'),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                      child: Column(children: (_wellness['tea'] as List).take(2).cast<Map<String, dynamic>>().map((item) => _buildWellnessCard(
                        icon: '🫖',
                        title: item['title']?.toString() ?? '',
                        desc: item['description']?.toString() ?? '',
                        tags: (item['tags'] as List?)?.map((t) => t.toString()).toList() ?? [],
                      )).toList()),
                    ),
                  ),
                ],

                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
    );
  }

  Widget _offlineCover() {
    final local = currentSolarTermName();
    final asset = solarCoverAssetIfKnown(local);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Column(
        children: [
          if (local != null && local.isNotEmpty)
            Text(local, key: const Key('solar-offline-term')),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: asset == null
                  ? const ColoredBox(color: Color(0xFF2D5A3D))
                  : Image.asset(asset, key: const Key('solar-offline-cover'), fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF2D5A3D))),
            ),
          ),
          const SizedBox(height: 8),
          const Text('未联网，插图按节气表显示当前节气。详细建议联网后更新。', key: Key('solar-offline-art')),
        ],
      ),
    );
  }

  Widget _solarCoverImage() {
    final asset = solarCoverAssetIfKnown(_term['name']?.toString()) ??
        solarCoverAssetIfKnown(currentSolarTermName());
    if (asset == null) return const ColoredBox(color: Color(0xFF2D5A3D));
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF2D5A3D)),
    );
  }

  Widget _buildEmptyState() {
    return SafeArea(
      child: Column(
        key: const ValueKey('solar-empty-state'),
        children: [
          const SizedBox(height: 24),
          Text('节气', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary(context))),
          if (_failed) _offlineCover(),
          Expanded(
            child: ErrorView(
              icon: _failed ? Icons.cloud_off_rounded : Icons.eco_outlined,
              message: _failed ? solarLoadFailedText : solarEmptyText,
              onRetry: _retry,
            ),
          ),
        ],
      ),
    );
  }

  SliverToBoxAdapter _buildSectionTitle(String title) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
      ),
    );
  }

  Widget _buildWellnessCard({required String icon, required String title, required String desc, List<String> tags = const []}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? ShunShiColors.darkSurface : AppColors.surface(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: surfaceColor, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context)))),
          ]),
          const SizedBox(height: 6),
          Text(desc, style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context), height: 1.5), maxLines: 3, overflow: TextOverflow.ellipsis),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: tags.map((t) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: AppColors.primary(context).withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
              child: Text(t, style: TextStyle(fontSize: 10, color: AppColors.primary(context), fontWeight: FontWeight.w500)),
            )).toList()),
          ],
        ]),
      ),
    );
  }
}
