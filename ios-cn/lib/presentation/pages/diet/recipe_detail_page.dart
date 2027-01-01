import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/domestic_headers.dart';
import '../../../design_system/t1_tokens.dart';
import '../../../design_system/t1_widgets.dart';
import '../../../design_system/theme.dart';
import '../../widgets/cn_readable.dart';
import '../../../data/content/dedicated_image_map.dart';

class RecipeDetailPage extends StatefulWidget {
  const RecipeDetailPage({super.key, required this.recipeId, this.client});

  final String recipeId;
  final Dio? client;

  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> {
  Map<String, dynamic>? _recipe;
  String? _error;
  bool _loading = true;

  Dio get _dio =>
      widget.client ??
      withDomesticHeaders(Dio(BaseOptions(
        baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl),
        connectTimeout: const Duration(seconds: 8),
      )));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await _dio.get('/api/v1/recipes/${widget.recipeId}');
      if (!mounted) return;
      setState(() {
        _recipe = res.data is Map && res.data['data'] is Map ? Map<String, dynamic>.from(res.data['data'] as Map) : null;
        _loading = false;
        if (_recipe == null) _error = '这份食谱暂时打不开，请稍后重试。';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '这份食谱暂时打不开，请稍后重试。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final recipe = _recipe;
    final type = T1Tokens.typeOf(context);
    final name = recipe?['name']?.toString() ?? '节气食谱';
    final image = dedicatedImageFor(id: widget.recipeId, title: name);
    return Scaffold(
      backgroundColor: ShunShiColors.background,
      appBar: AppBar(title: Text(name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? T1EmptyState(
                  icon: Icons.restaurant_rounded,
                  title: '食谱暂时打不开',
                  subtitle: '请稍后重试，或返回列表另选一道。',
                  actionLabel: '返回',
                  onAction: () => Navigator.of(context).maybePop(),
                )
              : ListView(
                  padding: EdgeInsets.all(T1Tokens.pagePad(context)),
                  children: [
                    if (image != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(T1Tokens.cardRadius(context)),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: Image.asset(
                            image,
                            fit: BoxFit.contain,
                            alignment: Alignment.center,
                            errorBuilder: (_, __, ___) => const ColoredBox(
                              color: Color(0xFFF7F3EE),
                              child: Center(child: Icon(Icons.image_not_supported_outlined)),
                            ),
                          ),
                        ),
                      ),
                    if (image != null) const SizedBox(height: 16),
                    T1PageHeader(
                      title: name,
                      subtitle: '按步骤备料，一次做完即可。',
                      icon: Icons.restaurant_rounded,
                    ),
                    if (CnReadable.hasText(recipe!['ingredients']))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: T1Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                const T1IconTile(icon: Icons.shopping_basket_rounded),
                                const SizedBox(width: 10),
                                Text('食材', style: type.h2()),
                              ]),
                              const SizedBox(height: 12),
                              CnBulletList(
                                items: ((recipe['ingredients'] as List?) ?? [])
                                    .whereType<Map>()
                                    .map((item) => '${item['name'] ?? ''} ${item['amount'] ?? ''}'.trim())
                                    .where((line) => line.isNotEmpty)
                                    .toList(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (CnReadable.hasText(recipe['method']))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: T1Card(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                const T1IconTile(icon: Icons.format_list_numbered_rounded),
                                const SizedBox(width: 10),
                                Text('做法', style: type.h2()),
                              ]),
                              const SizedBox(height: 12),
                              CnNumberedSteps(steps: CnReadable.stringList(recipe['method'])),
                            ],
                          ),
                        ),
                      ),
                    const T1FoldNote(
                      summary: '说明',
                      detail: '家常做法仅供日常生活参考，不构成医疗诊断。',
                    ),
                  ],
                ),
    );
  }
}
