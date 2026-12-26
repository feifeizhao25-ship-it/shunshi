import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../design_system/app_colors.dart';
import '../../../core/network/domestic_headers.dart';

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
    return Scaffold(
      appBar: AppBar(title: Text(recipe?['name']?.toString() ?? '节气食谱')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(recipe!['name']?.toString() ?? '', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    Text('食材', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                    ...((recipe['ingredients'] as List?) ?? []).whereType<Map>().map((item) => Text('${item['name'] ?? ''} ${item['amount'] ?? ''}')),
                    const SizedBox(height: 12),
                    Text('做法', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary(context))),
                    ...((recipe['method'] as List?) ?? []).map((step) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(step.toString()),
                        )),
                    const SizedBox(height: 16),
                    const Text('家常做法仅供日常生活参考，不构成医疗诊断。', style: TextStyle(fontSize: 12)),
                  ],
                ),
    );
  }
}
