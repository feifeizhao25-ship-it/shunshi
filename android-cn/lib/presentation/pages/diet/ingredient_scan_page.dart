import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../data/services/image_upload_service.dart';
import '../../../design_system/app_colors.dart';
import '../../../design_system/t1_tokens.dart';
import '../../../design_system/t1_widgets.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/domestic_headers.dart';
import '../../../core/router/safe_pop.dart';
import '../../widgets/cn_back_button.dart';

const String aiGeneratedLabel = '【本内容由 AI 生成】';
const String ingredientScanDisclaimer = '识别结果和营养、食性说明只作日常参考，不能替代医生或营养师的建议。';

class IngredientScanPage extends StatefulWidget {
  const IngredientScanPage({super.key, this.client, this.picker});

  final Dio? client;
  final ImagePicker? picker;

  @override
  State<IngredientScanPage> createState() => _IngredientScanPageState();
}

class _IngredientScanPageState extends State<IngredientScanPage> {
  final _note = TextEditingController();
  final _upload = ImageUploadService();
  File? _image;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _result;
  String? _aiLabel;

  ImagePicker get _picker => widget.picker ?? ImagePicker();

  Dio get _dio =>
      widget.client ??
      withDomesticHeaders(Dio(BaseOptions(
        baseUrl: normalizeApiBaseUrl(AppConfig.apiBaseUrl),
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 60),
      )));

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 85, maxWidth: 1600);
      if (picked == null) return;
      setState(() {
        _image = File(picked.path);
        _error = null;
      });
    } catch (_) {
      setState(() => _error = '没有选到图片，请重试或改用文字说明食材名称。');
    }
  }

  String _messageForStatus(int? status, Object? detail) {
    final text = detail is String ? detail.trim() : '';
    if (text.isNotEmpty && !_looksEnglish(text)) return text;
    if (status == 400) return '这次识别没有通过，请换一张食材图片，或直接输入食材名称。';
    if (status == 422) return '图片未通过内容安全审核，请换一张食材图片，或直接输入食材名称。';
    if (status == 503) return '图片识别暂时不可用，请稍后再试，或直接输入食材名称。';
    return '识别没有完成，请稍后重试。';
  }

  bool _looksEnglish(String text) {
    final letters = RegExp(r'[A-Za-z]').allMatches(text).length;
    return letters >= 8 && letters > text.length / 3;
  }

  Future<void> _scan() async {
    final note = _note.text.trim();
    if (_image == null && note.isEmpty) {
      setState(() => _error = '请先拍照、选择图片，或填写食材名称。');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _aiLabel = null;
    });
    try {
      final payload = <String, dynamic>{};
      if (note.isNotEmpty) {
        payload['ingredient_name'] = note;
        payload['note'] = note;
      }
      if (_image != null && note.isEmpty) {
        final uploaded = await _upload.uploadImage(_image!);
        if (uploaded != null && uploaded.url.startsWith('https://')) {
          payload['image_url'] = uploaded.url;
        } else {
          payload['image_base64'] = base64Encode(await _image!.readAsBytes());
        }
      } else if (_image != null) {
        payload['image_base64'] = base64Encode(await _image!.readAsBytes());
      }
      final response = await (widget.client != null
          ? _dio.post('/api/v1/ingredient-scan/scan', data: payload)
          : ApiClient().post('/ingredient-scan/scan', data: payload));
      final body = response.data;
      if (body is! Map) {
        setState(() => _error = '识别结果无法显示，请稍后重试。');
        return;
      }
      final map = Map<String, dynamic>.from(body);
      final data = map['data'] is Map ? Map<String, dynamic>.from(map['data'] as Map) : map;
      setState(() {
        _result = data;
        _aiLabel = map['ai_label'] as String? ?? (map['ai_generated'] == true ? aiGeneratedLabel : null);
      });
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final detail = error.response?.data is Map ? (error.response!.data as Map)['detail'] : null;
      setState(() => _error = _messageForStatus(status, detail));
    } catch (_) {
      setState(() => _error = '识别没有完成，请稍后重试。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _result;
    final ingredient = data?['ingredient'] is Map ? Map<String, dynamic>.from(data!['ingredient'] as Map) : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('拍照识食材'),
        leading: CnBackButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => safePop(context),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(T1Tokens.pagePad(context)),
        children: [
          const T1PageHeader(
            title: '先看识别结论',
            subtitle: '拍一张照片，再核对名称和用法。',
            icon: Icons.photo_camera_rounded,
          ),
          T1Card(
            child: Text('拍一张食材照片，或从相册选图。也可以补充文字说明，例如食材名称。', style: T1Tokens.typeOf(context).body()),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('scan-camera'),
                  onPressed: _busy ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('拍照'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('scan-gallery'),
                  onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_outlined),
                  label: const Text('从相册选图'),
                ),
              ),
            ],
          ),
          if (_image != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(_image!, height: 180, fit: BoxFit.cover),
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            key: const Key('scan-note'),
            controller: _note,
            decoration: const InputDecoration(
              labelText: '补充文字说明（可不填）',
              hintText: '例如：枸杞',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('scan-submit'),
            onPressed: _busy ? null : _scan,
            child: Text(_busy ? '正在识别' : '开始识别'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, key: const Key('scan-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (data == null) ...[
            const SizedBox(height: 20),
            _IngredientScanGuide(
              onPickSample: (name) {
                setState(() {
                  _note.text = name;
                  _error = null;
                });
              },
            ),
          ],
          if (data != null) ...[
            const SizedBox(height: 20),
            if (_aiLabel != null)
              Text(_aiLabel!, key: const Key('scan-ai-label'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context))),
            const SizedBox(height: 8),
            Text('识别结果：${data['recognized'] ?? '未知'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            if (ingredient != null) ...[
              const SizedBox(height: 8),
              Text('名称：${ingredient['name_cn'] ?? ''}'),
              if (ingredient['cooking_tips'] != null) Text('用法参考：${ingredient['cooking_tips']}'),
              if (ingredient['tcm'] is Map) Text('食性参考：${(ingredient['tcm'] as Map)['nature'] ?? ''}，${(ingredient['tcm'] as Map)['flavor'] ?? ''}'),
            ],
            if (data['message'] != null) Text('${data['message']}'),
            const SizedBox(height: 8),
            Text(data['disclaimer'] as String? ?? ingredientScanDisclaimer, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context), height: 1.5)),
            if (data['seasonal_pairing'] is Map) ...[
              const SizedBox(height: 16),
              _SeasonalPairingCard(pairing: Map<String, dynamic>.from(data['seasonal_pairing'] as Map)),
            ],
          ],
        ],
      ),
    );
  }
}

class _SeasonalPairingCard extends StatelessWidget {
  const _SeasonalPairingCard({required this.pairing});

  final Map<String, dynamic> pairing;

  @override
  Widget build(BuildContext context) {
    final recipe = pairing['recipe'] is Map ? Map<String, dynamic>.from(pairing['recipe'] as Map) : null;
    final alternatives = (pairing['alternatives'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
    final notes = (pairing['audience_notes'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
    return Container(
      key: const Key('seasonal-pairing-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(pairing['title']?.toString() ?? '当季节气搭配', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('当前节气：${pairing['term'] ?? ''}', style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context))),
          const SizedBox(height: 8),
          Text(pairing['advice']?.toString() ?? '', style: const TextStyle(height: 1.5)),
          if (alternatives.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('可替换食材：${alternatives.join('、')}'),
          ],
          ...notes.map((note) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(note, style: TextStyle(fontSize: 12, color: AppColors.textSecondary(context))),
              )),
          if (pairing['source'] != null) ...[
            const SizedBox(height: 8),
            Text('${pairing['source']}（${pairing['review_status'] ?? '待审核'}）', style: TextStyle(fontSize: 12, color: AppColors.textTertiary(context))),
          ],
          if (recipe != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('open-seasonal-recipe'),
              onPressed: () => context.push(recipe['path']?.toString() ?? '/recipe-detail/${recipe['id']}'),
              child: Text('查看节气食谱：${recipe['name'] ?? ''}'),
            ),
          ],
          const SizedBox(height: 8),
          Text(pairing['disclaimer']?.toString() ?? '搭配建议只作日常饮食参考，不构成医疗诊断。', style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _SampleIngredient {
  const _SampleIngredient({
    required this.name,
    required this.tag,
    required this.tip,
    required this.asset,
  });

  final String name;
  final String tag;
  final String tip;
  final String asset;
}

class _IngredientScanGuide extends StatelessWidget {
  const _IngredientScanGuide({required this.onPickSample});

  final ValueChanged<String> onPickSample;

  static const _samples = <_SampleIngredient>[
    _SampleIngredient(
      name: '山药',
      tag: '温和家常',
      tip: '炖汤煮粥皆宜',
      asset: 'assets/images/dedicated/food_yam_goji_porridge.jpg',
    ),
    _SampleIngredient(
      name: '红枣',
      tag: '甘润醇香',
      tip: '泡茶煲汤常备',
      asset: 'assets/images/dedicated/food_jujube_peanut_soup.jpg',
    ),
    _SampleIngredient(
      name: '银耳',
      tag: '清润爽滑',
      tip: '慢炖甜羹佳选',
      asset: 'assets/images/dedicated/food_lily_tremella_dessert.jpg',
    ),
    _SampleIngredient(
      name: '枸杞',
      tag: '清甜小粒',
      tip: '冲泡焖煮方便',
      asset: 'assets/images/dedicated/food_chrysanthemum_goji_tea.jpg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surface(context);
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);
    final primary = AppColors.primary(context);

    return Column(
      key: const Key('ingredient-scan-guide'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderGhost(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.tips_and_updates_outlined, size: 18, color: primary),
                  const SizedBox(width: 6),
                  Text('拍摄小贴士', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: textPrimary)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _ScanTipChip(icon: Icons.wb_sunny_outlined, label: '光线充足'),
                  _ScanTipChip(icon: Icons.center_focus_strong_outlined, label: '主体居中'),
                  _ScanTipChip(icon: Icons.edit_note_outlined, label: '可补名称'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text('当季常见食材参考', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textPrimary)),
        const SizedBox(height: 4),
        Text('点选下方示例可快速填入名称，直接体验食性与搭配参考', style: TextStyle(fontSize: 13, color: textSecondary)),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _samples.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.92,
          ),
          itemBuilder: (context, index) {
            final item = _samples[index];
            return Material(
              color: surface,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('scan-sample-${item.name}'),
                onTap: () => onPickSample(item.name),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderGhost(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: SizedBox(
                          width: double.infinity,
                          child: Image.asset(
                            item.asset,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: primary.withValues(alpha: 0.08),
                              child: Icon(Icons.eco_outlined, color: primary),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(item.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: textPrimary)),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: primary.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      item.tag,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11, color: primary, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.tip,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ScanTipChip extends StatelessWidget {
  const _ScanTipChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: primary),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: primary)),
        ],
      ),
    );
  }
}
