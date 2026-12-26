import '../../../core/router/safe_pop.dart';
import 'package:flutter/material.dart';
import '../../../data/models/share_poster_payload.dart';
import '../../../data/models/family_relation.dart';
import '../../../data/services/family_api.dart';
import '../../../data/services/tts_player_service.dart';
import '../../../design_system/theme.dart';
import '../../widgets/cn_back_button.dart';
import '../../widgets/share_poster_sheet.dart';
import '../home/elder_home_text.dart';
import 'family_care_copy.dart';

/// 家庭成员档案与当季节气关怀。没有数据时给出中文空态，不展示示例家人。
class FamilyMemberDetailPage extends StatefulWidget {
  final String memberId;
  const FamilyMemberDetailPage({super.key, required this.memberId, this.api, this.speech});

  final FamilyApi? api;
  final SpeechPlayback? speech;

  @override
  State<FamilyMemberDetailPage> createState() => _FamilyMemberDetailPageState();
}

class _FamilyMemberDetailPageState extends State<FamilyMemberDetailPage> {
  late final FamilyApi _api = widget.api ?? FamilyApi();
  Map<String, dynamic>? _member;
  Map<String, dynamic>? _care;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  final _diet = TextEditingController();
  final _rest = TextEditingController();
  final _taboo = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _diet.dispose();
    _rest.dispose();
    _taboo.dispose();
    if (widget.api == null) _api.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final member = await _api.member(widget.memberId);
      Map<String, dynamic>? care;
      try {
        care = await _api.seasonalCare(widget.memberId);
      } catch (_) {}
      if (!mounted) return;
      final profile = member['profile'] is Map ? Map<String, dynamic>.from(member['profile'] as Map) : <String, dynamic>{};
      _diet.text = profile['diet_notes']?.toString() ?? '';
      _rest.text = profile['rest_notes']?.toString() ?? '';
      _taboo.text = profile['taboo_notes']?.toString() ?? '';
      setState(() {
        _member = member;
        _care = care;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _member = null;
        _care = null;
        _loading = false;
        _error = '这位家人的档案暂时读不出来。请确认已登录，并且查看的是自己家庭里的成员。';
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _api.saveProfile(widget.memberId, {
        'diet_notes': _diet.text.trim(),
        'rest_notes': _rest.text.trim(),
        'taboo_notes': _taboo.text.trim(),
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('这位家人的饮食、作息和禁忌已保存')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('档案没有保存成功，请稍后重试')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _speak() async {
    final text = _care?['speak_text']?.toString() ?? '';
    if (text.isEmpty) return;
    final speech = widget.speech ?? TtsPlayerService();
    final ok = await speech.speak(text, key: 'family-care');
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(speech.errorMsg.isEmpty ? '语音播报暂不可用，请稍后再试' : speech.errorMsg)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;
    return ElderModeHost(
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          leading: CnBackButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 20),
            onPressed: () => safePop(context),
          ),
          title: Text(_member?['name']?.toString() ?? '家人档案',
              style: const TextStyle(fontFamily: ShunShiTypography.serifFamily)),
          actions: [
            IconButton(
              tooltip: '朗读节气关怀',
              onPressed: _care == null ? null : _speak,
              icon: const Icon(Icons.volume_up_outlined),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: ShunShiColors.primary))
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(onPressed: _load, child: const Text('重新读取')),
                      ]),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(_member?['name']?.toString() ?? '',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Text('关系：${familyRelationLabel(_member?['relation'])}'),
                      const SizedBox(height: 20),
                      const Text('这位家人的饮食、作息和禁忌单独保存，不会套用其他人的备注。',
                          style: TextStyle(height: 1.5)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _diet,
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: '饮食备注', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _rest,
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: '作息备注', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _taboo,
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: '禁忌备注', border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          child: Text(_saving ? '正在保存…' : '保存这位家人的档案'),
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_care != null) ...[
                        Text('${_care!['term'] ?? ''}节气关怀',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Text(displayFamilyCareLine('饮食：', _care!['diet']?.toString()), style: const TextStyle(height: 1.5)),
                        Text(displayFamilyCareLine('作息：', _care!['rest']?.toString()), style: const TextStyle(height: 1.5)),
                        Text(displayFamilyCareLine('禁忌：', _care!['taboo']?.toString()), style: const TextStyle(height: 1.5)),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _speak,
                            icon: const Icon(Icons.volume_up_outlined),
                            label: const Text('播报这位家人的节气关怀'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            key: const Key('family-care-share'),
                            onPressed: () => SharePosterSheet.show(context, SharePosterPayload.fromFamilyCare(_care!)),
                            icon: const Icon(Icons.ios_share_outlined),
                            label: const Text('分享节气关怀海报'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(_care!['disclaimer']?.toString() ?? '以上内容仅供日常生活参考，不构成医疗诊断。'),
                      ] else
                        const Text('当季节气关怀暂时加载不出来，请稍后重试。'),
                    ],
                  ),
      ),
    );
  }
}
