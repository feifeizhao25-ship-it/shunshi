/// Wellness Library — wired to /api/v1/contents/recommend
library;

import '../../widgets/illustrated_widgets.dart';
import '../../../data/content/dedicated_image_map.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/domestic_headers.dart';
import '../../../core/router/safe_pop.dart';
import '../../../data/network/session.dart';
import '../../../design_system/app_colors.dart';
import '../../../design_system/theme.dart';
import 'wellness_library_parse.dart';
import '../../widgets/cn_back_button.dart';
import '../../widgets/status_bar_area.dart';

class WellnessLibraryPage extends StatefulWidget {
  const WellnessLibraryPage({super.key, this.client});

  final Dio? client;

  @override
  State<WellnessLibraryPage> createState() => _WellnessLibraryPageState();
}

class _WellnessLibraryPageState extends State<WellnessLibraryPage> {
  static final String _baseUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);
  late final Dio _dio = withSessionAuth(
    widget.client ??
        withDomesticHeaders(Dio(BaseOptions(
          baseUrl: _baseUrl,
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 15),
        ))),
  );

  List<Map<String, dynamic>> _contents = [];
  List<Map<String, dynamic>> _filtered = [];
  String _activeFilter = '全部';
  bool _loading = true;
  String? _error;
  final _searchController = TextEditingController();

  static const _filters = ['全部', '睡眠', '饮食', '运动', '冥想', '节气养生'];

  String _failureMessage(Object error) {
    if (error is DioException) {
      final code = error.response?.statusCode;
      if (code == 401 || code == 403) {
        return '登录后才能查看养生文库。请重新登录后再试。';
      }
    }
    return '养生文库暂时读不出来，请检查网络后重试。';
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _filtered = _contents;
        _error = null;
      });
      return;
    }
    try {
      final res = await _dio.get('/api/v1/contents/search', queryParameters: {'q': query.trim()});
      if (!mounted) return;
      final data = res.data;
      if (data is Map && data['data'] is Map) {
        final items = data['data']['items'];
        if (items is List) _filtered = items.cast<Map<String, dynamic>>();
      }
      setState(() => _error = null);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _failureMessage(error));
    }
  }

  @override
  void initState() {
    super.initState();
    _fetchContents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchContents() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _dio.get('/api/v1/contents/recommend', queryParameters: {'limit': 20});
      if (!mounted) return;
      final data = res.data;
      final parsed = parseRecommendItems(data);
      _contents = parsed;
      _applyFilter(_activeFilter);
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _contents = [];
        _filtered = [];
        _error = _failureMessage(error);
      });
    }
  }

  void _applyFilter(String filter) {
    _activeFilter = filter;
    if (filter == '全部') {
      _filtered = List.from(_contents);
    } else {
      _filtered = _contents.where((c) => matchesWellnessFilter(c, filter)).toList();
    }
  }

  IconData _iconForType(String? type) {
    switch (type) {
      case 'recipe': return Icons.restaurant;
      case 'exercise': return Icons.self_improvement;
      case 'meditation': return Icons.spa;
      case 'article': return Icons.article;
      default: return Icons.eco;
    }
  }

  Color _colorForCategory(String? category) {
    switch (category) {
      case 'sleep': return const Color(0xFF3F51B5);
      case 'nutrition': return const Color(0xFF4CAF50);
      case 'movement': return AppColors.primary(context);
      case 'mindfulness': return const Color(0xFF00BCD4);
      case 'seasonal': return const Color(0xFFFF9800);
      default: return AppColors.primary(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppColors.background(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: StatusBarArea.styleFor(Theme.of(context).brightness),
      child: Scaffold(
      backgroundColor: bg,
      body: _loading
          ? SafeArea(child: Center(child: CircularProgressIndicator(color: AppColors.primary(context))))
          : RefreshIndicator(
              color: AppColors.primary(context),
              onRefresh: _fetchContents,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                        child: Row(children: [
                          CnBackButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            icon: Icon(Icons.arrow_back_ios_new, color: AppColors.primary(context), size: 18),
                            onPressed: () => safePop(context),
                          ),
                          const Spacer(),
                          Text('暖时禾', style: TextStyle(
                            fontFamily: ShunShiTypography.serifFamily,
                            fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary(context),
                          )),
                          const Spacer(),
                          const SizedBox(width: 24),
                        ]),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Text('养生文库', style: TextStyle(
                        fontFamily: ShunShiTypography.serifFamily,
                        fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.textPrimary(context),
                      )),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: LayoutBuilder(builder: (context, constraints) {
                              final coverHeight = (constraints.maxWidth * 3 / 4).clamp(168.0, 292.0);
                              return SizedBox(
                                height: coverHeight,
                                width: double.infinity,
                                child: Image.asset(
                                  ShunshiArt.libraryCover,
                                  fit: BoxFit.cover,
                                  alignment: Alignment.center,
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 10),
                          Text('权威养生资料', style: TextStyle(
                            fontFamily: ShunShiTypography.serifFamily,
                            fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context),
                          )),
                          const SizedBox(height: 4),
                          Text('按睡眠、饮食、运动、节气慢慢查阅', style: TextStyle(
                            fontSize: 14, height: 1.6, letterSpacing: 0.25, color: AppColors.textSecondary(context),
                          )),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow(context), borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => _search(v),
                          decoration: InputDecoration(
                            hintText: '搜索养生内容',
                            hintStyle: TextStyle(fontSize: 14, color: AppColors.textTertiary(context)),
                            border: InputBorder.none,
                            icon: Icon(Icons.search, color: AppColors.textTertiary(context), size: 20),
                            suffixIcon: _searchController.text.isNotEmpty ? IconButton(
                              tooltip: '清除',
                              icon: Icon(Icons.clear, size: 18, color: AppColors.textTertiary(context)),
                              onPressed: () { _searchController.clear(); _search(''); },
                            ) : null,
                          ),
                          style: TextStyle(fontSize: 14, color: AppColors.textPrimary(context)),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: _filters.map((f) => _buildChip(f, f == _activeFilter)).toList()),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                      child: _error != null
                          ? Center(
                              child: Column(
                                key: const Key('library-error'),
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_error!, textAlign: TextAlign.center),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    key: const Key('library-retry'),
                                    onPressed: _fetchContents,
                                    child: const Text('重新加载'),
                                  ),
                                ],
                              ),
                            )
                          : _filtered.isEmpty
                              ? const Center(child: IllustratedEmptyState(
                                  title: '这个分类下还没有内容',
                                  message: '换一个分类看看，或稍后再来。我们会陆续整理并审核新的养生内容。',
                                ))
                              : Builder(
                                  builder: (context) {
                                    final cardAssets = resolveLibraryCardAssets(
                                      _filtered,
                                      headerAsset: ShunshiArt.libraryCover,
                                    );
                                    return Column(
                                      children: _filtered.asMap().entries.map((entry) {
                                        final item = entry.value;
                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 10),
                                          child: _buildContentCard(
                                            item: item,
                                            asset: cardAssets[entry.key],
                                            icon: _iconForType(item['type']),
                                            category: (item['category'] ?? '').toString(),
                                            title: item['title'] ?? '未命名',
                                            desc: item['subtitle'] ?? item['description']?.toString().substring(0, (item['description']?.toString().length ?? 50).clamp(0, 80)) ?? '',
                                            color: _colorForCategory(item['category']),
                                          ),
                                        );
                                      }).toList(),
                                    );
                                  },
                                ),
                    ),
                  ),
                ],
              ),
            ),
    ),
    );
  }

  Widget _buildChip(String label, bool active) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _applyFilter(label)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: active ? AppColors.primary(context) : AppColors.surface(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: active ? AppColors.primary(context) : AppColors.borderGhost(context)),
          ),
          child: Text(label, style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w500,
            color: active ? AppColors.onPrimary(context) : AppColors.textSecondary(context),
          )),
        ),
      ),
    );
  }

  Widget _buildContentCard({
    required Map<String, dynamic> item,
    required String asset,
    required IconData icon, required String category,
    required String title, required String desc, required Color color,
  }) {
    final status = (item['review_status'] ?? '待审核').toString();
    final pending = status != '已审核' && status != 'reviewed';
    final id = (item['id'] ?? '').toString();
    return LibraryCard(
      asset: asset,
      categoryLabel: libraryCategoryLabel(category),
      icon: icon,
      title: title,
      desc: desc,
      pendingReview: pending,
      onTap: id.isEmpty ? null : () => context.push('/content/$id'),
    );
  }
}
