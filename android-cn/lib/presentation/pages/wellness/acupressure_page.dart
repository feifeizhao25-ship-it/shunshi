import 'package:shunshi/core/utils/zh_labels.dart';
import '../../../core/router/safe_pop.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/network/api_client.dart';
import '../../widgets/acupoint_diagram.dart';
import '../../widgets/skeleton_loading.dart';
import '../../widgets/cn_back_button.dart';

/// 穴位保健页面
class AcupressurePage extends StatefulWidget {
  const AcupressurePage({super.key});

  @override
  State<AcupressurePage> createState() => _AcupressurePageState();
}

class _AcupressurePageState extends State<AcupressurePage> {
  final _api = ApiClient();
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  String? _error;

  String? _selectedCategory;

  static const List<Map<String, String>> _categories = [
    {'value': '头部', 'label': '头部', 'emoji': '🧠'},
    {'value': '上肢', 'label': '上肢', 'emoji': '✋'},
    {'value': '下肢', 'label': '下肢', 'emoji': '🦵'},
    {'value': '背部', 'label': '背部', 'emoji': '🔙'},
    {'value': '胸腹', 'label': '胸腹', 'emoji': '🫁'},
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final constitution = prefs.getString('constitution_type');
      final queryParams = <String, String>{
        'type': 'acupoint',
        'limit': '20',
      };
      if (constitution != null) {
        queryParams['constitution'] = constitution;
      }
      final res = await _api.get('/api/v1/contents', queryParameters: queryParams);
      final data = res.data;
      final items = _parseItems(data);
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = '加载失败';
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _parseItems(dynamic data) {
    if (data is Map && data['items'] != null) {
      return List<Map<String, dynamic>>.from(data['items']);
    }
    if (data is Map && data['data'] != null && data['data']['items'] != null) {
      return List<Map<String, dynamic>>.from(data['data']['items']);
    }
    return <Map<String, dynamic>>[];
  }

  List<Map<String, dynamic>> get _filteredAcupoints {
    if (_selectedCategory == null) return _items;
    return _items.where((p) => p['category'] == _selectedCategory).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: CnBackButton(
            icon: const Icon(Icons.arrow_back_ios, size: 20),
            onPressed: () => safePop(context)),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('穴位保健'),
            Text('文化参考，不是诊疗', key: Key('acupoint-culture-note'), style: TextStyle(fontSize: 12)),
          ],
        ),
        backgroundColor: Colors.purple[50],
      ),
      body: Column(
        children: [
          // ── Header image ──
          Stack(
            children: [
              SizedBox(
                height: 120,
                width: double.infinity,
                child: Image.asset(
                  'assets/images/acupressure.jpg',
                  fit: BoxFit.cover,
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.1),
                        Colors.black.withValues(alpha: 0.5),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.purple[50],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('选择部位', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('全部'),
                      selected: _selectedCategory == null,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = null),
                      selectedColor:
                          Colors.purple.withValues(alpha: 0.2),
                    ),
                    ..._categories.map((c) {
                      final isSelected =
                          _selectedCategory == c['value'];
                      return FilterChip(
                        label: Text('${c['emoji']} ${c['label']}'),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() => _selectedCategory =
                              selected ? c['value'] : null);
                        },
                        selectedColor:
                            Colors.purple.withValues(alpha: 0.2),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const SkeletonList(itemCount: 5, itemHeight: 80);
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _loadData, child: const Text('重试')),
          ],
        ),
      );
    }
    final filtered = _filteredAcupoints;
    if (filtered.isEmpty) {
      return const Center(
          child: Text('暂无内容', style: TextStyle(color: Colors.grey)));
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const AcupointDiagram(),
          const SizedBox(height: 20),
          ...filtered.map((point) => Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  onExpansionChanged: (expanded) {
                    // Navigate on first tap collapse (single tap)
                  },
                  leading: CircleAvatar(
                    backgroundColor: Colors.purple[100],
                    child: Text(point['emoji'] ?? '📍',
                        style: const TextStyle(fontSize: 20)),
                  ),
                  title: Text(point['title'] ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${point['category'] ?? ''} · ${point['description'] ?? ''}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.open_in_new, size: 18),
                        onPressed: () {
                          final id = point['id']?.toString() ?? '';
                          context.push('/meridian-detail', extra: {'meridianId': id});
                        },
                        tooltip: '查看经络详情',
                      ),
                    ],
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (point['description'] != null)
                            _buildInfoRow('功效', point['description']),
                          if (point['duration'] != null) ...[
                            const SizedBox(height: 8),
                            _buildInfoRow('时长', point['duration']),
                          ],
                          if (point['difficulty'] != null) ...[
                            const SizedBox(height: 8),
                            _buildInfoRow('难度', ZhLabels.difficulty(point['difficulty'])),
                          ],
                          if (point['steps'] != null && point['steps'] is List) ...[
                            const SizedBox(height: 12),
                            const Text('按摩步骤:',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            ...(point['steps'] as List)
                                .map((s) => Padding(
                                      padding: const EdgeInsets.only(
                                          bottom: 4),
                                      child: Text('• $s',
                                          style: const TextStyle(
                                              height: 1.5)),
                                    )),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, dynamic value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 70,
          child: Text('$label:',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.grey)),
        ),
        Expanded(
            child: Text(value.toString(),
                style: const TextStyle(height: 1.4))),
      ],
    );
  }
}
