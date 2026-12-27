import '../../../core/router/safe_pop.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../data/network/api_client.dart';
import '../../widgets/food_card.dart';
import '../../widgets/skeleton_loading.dart';
import '../../widgets/cn_back_button.dart';
import '../../widgets/illustrated_widgets.dart';
import '../../../data/content/dedicated_image_map.dart';

/// 食疗推荐页面
class FoodPage extends StatefulWidget {
  const FoodPage({super.key});

  @override
  State<FoodPage> createState() => _FoodPageState();
}

class _FoodPageState extends State<FoodPage> {
  final _api = ApiClient();
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  String? _error;

  String? _selectedSeason;
  String? _selectedConstitution;
  String? _userConstitutionType;

  static const List<Map<String, String>> _seasonFilters = [
    {'value': 'spring', 'label': '春'},
    {'value': 'summer', 'label': '夏'},
    {'value': 'autumn', 'label': '秋'},
    {'value': 'winter', 'label': '冬'},
    {'value': 'all', 'label': '四季'},
  ];

  static const List<String> _constitutionFilters = [
    '湿气重', '肝火旺', '体寒', '气血虚', '心火旺', '阴虚', '痰湿', '湿热', '气虚', '阳虚',
  ];

  @override
  void initState() {
    super.initState();
    _loadUserConstitution();
  }

  Future<void> _loadUserConstitution() async {
    final prefs = await SharedPreferences.getInstance();
    _userConstitutionType = prefs.getString('constitution_type');
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await _api.get('/api/v1/contents', queryParameters: {
        'type': 'recipe',
        'limit': '20',
      });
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

  List<Map<String, dynamic>> get _filteredFoods {
    return _items.where((food) {
      if (_selectedSeason != null && food['season_tag'] != _selectedSeason) return false;
      if (_selectedConstitution != null) {
        final tags = food['tags'];
        if (tags == null || !(tags is List && tags.contains(_selectedConstitution))) return false;
      }
      return true;
    }).toList();
  }

  static String _seasonLabel(String? season) {
    switch (season) {
      case 'spring':
        return '春季';
      case 'summer':
        return '夏季';
      case 'autumn':
        return '秋季';
      case 'winter':
        return '冬季';
      default:
        return '四季';
    }
  }

  static IconData _seasonIcon(String? season) {
    switch (season) {
      case 'spring':
        return Icons.eco;
      case 'summer':
        return Icons.wb_sunny;
      case 'autumn':
        return Icons.air;
      case 'winter':
        return Icons.ac_unit;
      default:
        return Icons.restaurant;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: CnBackButton(
            icon: const Icon(Icons.arrow_back_ios, size: 20),
            onPressed: () => safePop(context)),
        title: const Text('食疗推荐'),
        backgroundColor: Colors.red[50],
      ),
      body: Column(
        children: [
          // ── Header image with gradient overlay ──
          Stack(
            children: [
              LayoutBuilder(builder: (context, constraints) {
                final headerHeight = (constraints.maxWidth * 3 / 4).clamp(160.0, 292.0);
                return SizedBox(
                  height: headerHeight,
                  width: double.infinity,
                  child: Image.asset(
                    ShunshiArt.seasonalRecipes,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                  ),
                );
              }),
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
            color: Colors.red[50],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('选择季节', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _seasonFilters.map((f) {
                    final v = f['value']!;
                    final l = f['label']!;
                    final colors = {
                      'spring': Colors.green,
                      'summer': Colors.red,
                      'autumn': Colors.orange,
                      'winter': Colors.blue,
                      'all': Colors.grey,
                    };
                    return _buildFilterChip(v, l, colors[v]!);
                  }).toList(),
                ),
                const SizedBox(height: 12),
                const Text('我的体质', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: _constitutionFilters
                      .map((c) => _buildConstitutionChip(c))
                      .toList(),
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildBody(),
          ),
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
    final filtered = _filteredFoods;
    if (filtered.isEmpty) {
      return const Center(
          child: IllustratedEmptyState(
            title: '暂无食疗内容',
            message: '换一个季节或体质看看，内容会随时令更新。',
          ));
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: filtered.length,
        itemBuilder: (context, index) {
          final food = filtered[index];
          final season = food['season_tag'] as String? ?? 'all';
          return FoodCard(
            onTap: () {
              final id = food['id']?.toString();
              if (id != null && id.isNotEmpty) {
                context.push('/content/$id');
              } else {
                context.push('/diet-recommend', extra: {
                  'constitutionType': _userConstitutionType,
                });
              }
            },
            food: FoodCardData(
              name: food['title'] ?? '',
              seasonTag: _seasonLabel(season),
              seasonEmoji: food['emoji'] ?? '🍲',
              description: food['description'] ?? food['benefits']?.join('、') ?? '',
              difficulty: food['difficulty'] ?? '',
              category: food['category'] ?? '',
              ingredients: food['ingredients'] is List
                  ? (food['ingredients'] as List).join('、')
                  : (food['ingredients'] ?? ''),
              effect: food['benefits'] is List
                  ? (food['benefits'] as List).join('、')
                  : (food['benefits'] ?? ''),
              recipe: food['steps'] is List
                  ? (food['steps'] as List).asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')
                  : (food['steps'] ?? ''),
              icon: _seasonIcon(season),
              imageAsset: dedicatedImageFor(
                id: food['id']?.toString(),
                title: food['title']?.toString(),
                imageUrl: (food['image_url'] ?? food['image'])?.toString(),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, Color color) {
    final isSelected = _selectedSeason == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() => _selectedSeason = selected ? value : null);
      },
      selectedColor: color.withValues(alpha: 0.3),
    );
  }

  Widget _buildConstitutionChip(String value) {
    final isSelected = _selectedConstitution == value;
    return FilterChip(
      label: Text(value, style: const TextStyle(fontSize: 12)),
      selected: isSelected,
      onSelected: (selected) {
        setState(() => _selectedConstitution = selected ? value : null);
      },
    );
  }
}
