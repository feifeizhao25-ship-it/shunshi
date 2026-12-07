import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'portrait.dart';

const portraitCityKey = 'portrait_city';
const portraitScheduleKey = 'portrait_schedule';
const portraitConcernsKey = 'portrait_concerns';
const portraitDietKey = 'portrait_diet';
const portraitRoleKey = 'portrait_role';
const portraitSlotKey = 'portrait_slot';
const personalizationOpenKey = 'personalization_open';

Future<bool> loadPersonalizationOpen() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(personalizationOpenKey) ?? true;
}

Future<void> savePersonalizationOpen(bool open) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(personalizationOpenKey, open);
}

Future<Portrait> loadPortrait() async {
  final prefs = await SharedPreferences.getInstance();
  return Portrait(
    city: prefs.getString(portraitCityKey) ?? '',
    schedule: prefs.getString(portraitScheduleKey) ?? '',
    concerns: prefs.getStringList(portraitConcernsKey) ?? const [],
    diet: prefs.getString(portraitDietKey) ?? '',
    familyRole: prefs.getString(portraitRoleKey) ?? '',
    timeSlot: prefs.getString(portraitSlotKey) ?? '',
  );
}

Future<void> savePortrait(Portrait portrait) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(portraitCityKey, portrait.city.trim());
  await prefs.setString(portraitScheduleKey, portrait.schedule);
  await prefs.setStringList(portraitConcernsKey, portrait.concerns);
  await prefs.setString(portraitDietKey, portrait.diet);
  await prefs.setString(portraitRoleKey, portrait.familyRole);
  await prefs.setString(portraitSlotKey, portrait.timeSlot);
}

class PortraitPage extends StatefulWidget {
  const PortraitPage({super.key, this.load, this.save});

  final Future<Portrait> Function()? load;
  final Future<void> Function(Portrait portrait)? save;

  @override
  State<PortraitPage> createState() => _PortraitPageState();
}

class _PortraitPageState extends State<PortraitPage> {
  final _city = TextEditingController();
  Portrait _portrait = const Portrait();
  bool _ready = false;
  bool _personalizationOpen = true;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    final loaded = await (widget.load ?? loadPortrait)();
    final open = await loadPersonalizationOpen();
    if (!mounted) return;
    _city.text = loaded.city;
    setState(() {
      _portrait = loaded;
      _personalizationOpen = open;
      _ready = true;
    });
  }

  Portrait get _current => _portrait.copyWith(city: _city.text);

  Future<void> _save() async {
    final next = _current;
    await (widget.save ?? savePortrait)(next);
    if (!mounted) return;
    setState(() => _portrait = next);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('画像已保存')));
  }

  @override
  Widget build(BuildContext context) {
    final sentence = becauseYouChose(_current, personalizationOpen: _personalizationOpen);
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的画像'),
        leading: IconButton(
          tooltip: '返回',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: !_ready
          ? const Center(child: Text('正在读取你填过的画像'))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('这六项只在你自己选择后才用于说明推荐原因。没填的项不会被编出来。'),
                const SizedBox(height: 8),
                Text(sentence.isEmpty ? '还没有可说明的选择' : sentence, key: const Key('portrait-because')),
                SwitchListTile(
                  key: const Key('portrait-personalization'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('使用个性化说明'),
                  value: _personalizationOpen,
                  onChanged: (value) async {
                    await savePersonalizationOpen(value);
                    if (!mounted) return;
                    setState(() => _personalizationOpen = value);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('portrait-city'),
                  controller: _city,
                  decoration: const InputDecoration(labelText: '城市'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                _choices('作息', Portrait.schedules, _portrait.schedule, (value) {
                  setState(() => _portrait = _portrait.copyWith(schedule: value));
                }),
                _choices('关心', Portrait.concernsChoices, null, (value) {
                  final next = [..._portrait.concerns];
                  if (next.contains(value)) {
                    next.remove(value);
                  } else {
                    next.add(value);
                  }
                  setState(() => _portrait = _portrait.copyWith(concerns: next));
                }, selectedMany: _portrait.concerns),
                _choices('饮食禁忌', Portrait.diets, _portrait.diet, (value) {
                  setState(() => _portrait = _portrait.copyWith(diet: value));
                }),
                _choices('家庭角色', Portrait.roles, _portrait.familyRole, (value) {
                  setState(() => _portrait = _portrait.copyWith(familyRole: value));
                }),
                _choices('时段', Portrait.slots, _portrait.timeSlot, (value) {
                  setState(() => _portrait = _portrait.copyWith(timeSlot: value));
                }),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const Key('portrait-save'),
                    onPressed: _save,
                    child: const Text('保存'),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _choices(String title, List<String> options, String? selected, ValueChanged<String> onPick, {List<String> selectedMany = const []}) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in options)
                ChoiceChip(
                  label: Text(option),
                  selected: selectedMany.isNotEmpty ? selectedMany.contains(option) : selected == option,
                  onSelected: (_) => onPick(option),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
