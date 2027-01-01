import 'package:flutter/material.dart';

import '../presentation/widgets/bold_text.dart';
import 'theme.dart';
import 't1_tokens.dart';
import 't1_widgets.dart';

/// 把一段 AI 文本拆成 T1 五段结构：结论、要点、标签、折叠详情。
class T1AiParsed {
  const T1AiParsed({
    required this.conclusion,
    required this.points,
    required this.tags,
    required this.details,
  });

  final String conclusion;
  final List<String> points;
  final List<String> tags;
  final String details;
}

final _bullet = RegExp(r'^\s*(?:[-*•]|\d+[\.、\)）]|[①②③④⑤⑥⑦⑧⑨⑩])\s*');
final _tag = RegExp(r'[#＃]([\u4e00-\u9fffA-Za-z0-9]{1,12})');

T1AiParsed parseT1AiText(String raw) {
  final text = raw.trim();
  if (text.isEmpty) {
    return const T1AiParsed(conclusion: '', points: [], tags: [], details: '');
  }

  final tags = _tag.allMatches(text).map((m) => m.group(1)!).toSet().take(6).toList();
  final lines = text.split(RegExp(r'\n+')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final points = <String>[];
  final prose = <String>[];

  for (final line in lines) {
    if (_bullet.hasMatch(line)) {
      points.add(line.replaceFirst(_bullet, '').trim());
    } else {
      prose.add(line);
    }
  }

  String conclusion;
  String details;
  if (prose.isEmpty) {
    conclusion = points.isNotEmpty ? points.first : text;
    details = text;
  } else {
    conclusion = prose.first;
    if (conclusion.length > 48) {
      final cut = conclusion.indexOf(RegExp(r'[。！？]'));
      if (cut > 8 && cut < 48) {
        conclusion = conclusion.substring(0, cut + 1);
      }
    }
    details = prose.skip(1).join('\n');
    if (details.isEmpty && text != conclusion) details = text;
  }

  if (points.isEmpty && prose.length > 1) {
    points.addAll(prose.skip(1).take(8));
    details = prose.length > 3 ? prose.skip(1).join('\n') : details;
  }

  return T1AiParsed(
    conclusion: conclusion,
    points: points.where((p) => p.isNotEmpty && p != conclusion).toList(),
    tags: tags,
    details: details,
  );
}

class T1AiOutput extends StatefulWidget {
  const T1AiOutput({
    super.key,
    required this.text,
    this.aiLabel,
    this.aiLabelKey,
    this.actions,
    this.disclaimer = '以上内容仅供日常生活参考，不构成医疗诊断。',
  });

  final String text;
  final String? aiLabel;
  final Key? aiLabelKey;
  final Widget? actions;
  final String disclaimer;

  @override
  State<T1AiOutput> createState() => _T1AiOutputState();
}

class _T1AiOutputState extends State<T1AiOutput> {
  bool _openPoints = false;
  bool _openDetails = false;

  @override
  Widget build(BuildContext context) {
    final parsed = parseT1AiText(widget.text);
    final type = T1Tokens.typeOf(context);
    final visiblePoints = _openPoints ? parsed.points : parsed.points.take(5).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.aiLabel != null && widget.aiLabel!.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: KeyedSubtree(
              key: widget.aiLabelKey,
              child: T1StatusChip(label: widget.aiLabel!, tone: T1ChipTone.brand, icon: Icons.auto_awesome_rounded),
            ),
          ),
        T1Card(
          inset: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('核心结论', style: type.caption(weight: FontWeight.w500, color: ShunShiColors.primary)),
              const SizedBox(height: 6),
              Text.rich(
                boldSpans(parsed.conclusion, type.h2()),
              ),
            ],
          ),
        ),
        if (visiblePoints.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final point in visiblePoints)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  T1IconTile(icon: t1IconForLabel(point)),
                  const SizedBox(width: 10),
                  Expanded(child: Text.rich(boldSpans(point, type.body()))),
                ],
              ),
            ),
          if (parsed.points.length > 5)
            TextButton(
              onPressed: () => setState(() => _openPoints = !_openPoints),
              child: Text(_openPoints ? '收起要点' : '展开其余 ${parsed.points.length - 5} 条'),
            ),
        ],
        if (parsed.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final tag in parsed.tags) T1StatusChip(label: tag, tone: T1ChipTone.brand)],
          ),
        ],
        const SizedBox(height: 12),
        T1Card(
          inset: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: () => setState(() => _openDetails = !_openDetails),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, size: 20, color: T1Tokens.textWeak),
                    const SizedBox(width: 8),
                    Expanded(child: Text('依据、完整分析与说明', style: type.caption(weight: FontWeight.w500, color: T1Tokens.textSecondary))),
                    Icon(_openDetails ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: T1Tokens.textWeak),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(widget.text, style: type.body(color: T1Tokens.textSecondary)),
              if (_openDetails) ...[
                const SizedBox(height: 8),
                Text(widget.disclaimer, style: type.caption()),
              ],
            ],
          ),
        ),
        if (widget.actions != null) ...[
          const SizedBox(height: 8),
          widget.actions!,
        ],
      ],
    );
  }
}
