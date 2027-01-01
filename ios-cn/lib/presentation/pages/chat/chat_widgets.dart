import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../design_system/theme.dart';
import '../../../design_system/theme_helper.dart';
import '../../widgets/bold_text.dart';
import '../../widgets/chat_sources.dart';
import 'chat_models.dart';
import 'voice_chrome.dart';

/// AI 消息气泡
class AIBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback? onFeedback;
  final VoidCallback? onSpeak;
  final bool speaking;
  final VoiceChrome chrome;
  const AIBubble({super.key, required this.message, this.onFeedback, this.onSpeak, this.speaking = false, this.chrome = VoiceChrome.handset});

  @override
  Widget build(BuildContext context) {
    final speaker = ReplySpeaker(chrome: chrome, speaking: speaking, onPressed: onSpeak);
    return Padding(padding: const EdgeInsets.only(bottom: 20), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.primary(context), shape: BoxShape.circle), child: const Center(child: Icon(Icons.eco_rounded, size: 18, color: Colors.white))),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (chrome == VoiceChrome.browser) speaker,
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border(context))),
          child: Text.rich(boldSpans(message.text, TextStyle(fontSize: 15, color: AppColors.textPrimary(context), height: 1.6)))),
        if (message.cards != null) ...message.cards!.map((c) => Padding(padding: const EdgeInsets.only(top: 10), child: _SuggestionCardWidget(card: c))),
        if (message.sourceDetails != null && message.sourceDetails!.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 10), child: ChatSourcesBar(sources: message.sourceDetails!))
        else if (message.sources != null && message.sources!.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 10), child: _SourcesWrap(sources: message.sources!)),
        const SizedBox(height: 4),
        Row(children: [
          Text(message.time, style: TextStyle(fontFamily: ShunShiTypography.sansFamily, fontSize: 12, color: AppColors.textTertiary(context))),
          if (chrome == VoiceChrome.handset) speaker,
          const SizedBox(width: 8),
          if (onFeedback != null) GestureDetector(onTap: onFeedback, child: Icon(Icons.thumb_up_outlined, size: 16, color: AppColors.textTertiary(context))),
        ]),
      ])),
    ]));
  }
}

/// 用户消息气泡
class UserBubble extends StatelessWidget {
  final ChatMessage message;
  const UserBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.only(bottom: 20), child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), decoration: BoxDecoration(color: AppColors.primary(context), borderRadius: BorderRadius.circular(ShunShiRadius.lg)),
          child: Text(message.text, style: const TextStyle(fontSize: 15, color: Colors.white, height: 1.5))),
        const SizedBox(height: 4),
        Text(message.time, style: TextStyle(fontFamily: ShunShiTypography.sansFamily, fontSize: 12, color: AppColors.textTertiary(context))),
      ])),
    ]));
  }
}

/// 打字指示器
class TypingIndicator extends StatelessWidget {
  const TypingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.only(bottom: 20), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.primary(context), shape: BoxShape.circle), child: const Center(child: Icon(Icons.eco_rounded, size: 18, color: Colors.white))),
      const SizedBox(width: 12),
      Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), decoration: BoxDecoration(color: AppColors.surface(context), borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border(context))),
        child: Row(mainAxisSize: MainAxisSize.min, children: List.generate(3, (i) => Padding(padding: EdgeInsets.only(left: i > 0 ? 4 : 0), child: Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary(context).withValues(alpha: 0.4))))))),
    ]));
  }
}

/// 骨架屏消息
class SkeletonMessage extends StatelessWidget {
  final bool isAI;
  const SkeletonMessage({super.key, required this.isAI});

  @override
  Widget build(BuildContext context) {
    if (isAI) {
      return Padding(padding: const EdgeInsets.only(bottom: 20), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.primary(context).withValues(alpha: 0.3), shape: BoxShape.circle)),
        const SizedBox(width: 12),
        Expanded(child: Container(height: 60, decoration: BoxDecoration(color: AppColors.borderGhost(context).withValues(alpha: 0.3), borderRadius: BorderRadius.circular(16)))),
      ]));
    }
    return Padding(padding: const EdgeInsets.only(bottom: 20), child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      Container(width: 200, height: 40, decoration: BoxDecoration(color: AppColors.borderGhost(context).withValues(alpha: 0.3), borderRadius: BorderRadius.circular(12))),
    ]));
  }
}

/// 升级提示条
class UpgradeNudge extends StatelessWidget {
  final VoidCallback onTap;
  const UpgradeNudge({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(onTap: onTap, child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(gradient: LinearGradient(colors: [ShunShiColors.gold.withValues(alpha: 0.08), AppColors.primary(context).withValues(alpha: 0.06)]), borderRadius: BorderRadius.circular(12), border: Border.all(color: ShunShiColors.gold.withValues(alpha: 0.2))),
      child: Row(children: [
        Icon(Icons.auto_awesome, size: 18, color: ShunShiColors.gold),
        const SizedBox(width: 10),
        Expanded(child: Text('继续深度对话，开通会员一键解锁', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ShunShiColors.gold, fontFamily: ShunShiTypography.sansFamily))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: ShunShiColors.gold, borderRadius: BorderRadius.circular(10)), child: const Text('解锁', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white))),
      ]),
    ));
  }
}

class _SuggestionCardWidget extends StatelessWidget {
  final SuggestionCard card;
  const _SuggestionCardWidget({required this.card});

  @override
  Widget build(BuildContext context) {
    final tappable = ['diet', 'tea', 'recipe', 'herb', 'meridian', 'exercise', 'acupoint'].contains(card.type);
    return GestureDetector(
      onTap: tappable ? () => context.push('/diet-recommend', extra: {'constitutionType': null}) : null,
      child: Container(padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.primary(context).withValues(alpha: 0.04), borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.primary(context).withValues(alpha: 0.1))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(card.icon ?? Icons.auto_awesome, size: 16, color: AppColors.primary(context)), const SizedBox(width: 8), Expanded(child: Text(card.title, style: TextStyle(fontFamily: ShunShiTypography.sansFamily, fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary(context)))), if (tappable) Icon(Icons.chevron_right, size: 16, color: AppColors.primary(context))]),
        const SizedBox(height: 6),
        Text(card.subtitle, style: TextStyle(fontSize: 13, color: AppColors.textSecondary(context), height: 1.5)),
        if (card.type == 'crisis') const _CrisisDialRow(),
      ]),
    ));
  }
}

class _SourcesWrap extends StatelessWidget {
  final List<String> sources;
  const _SourcesWrap({required this.sources});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 6, children: sources.map((s) => GestureDetector(
      onTap: () { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('参考来源：$s'), duration: const Duration(seconds: 2))); },
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: AppColors.primary(context).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.primary(context).withValues(alpha: 0.15))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.menu_book_rounded, size: 16),
          const SizedBox(width: 4),
          Text(s, style: TextStyle(fontFamily: ShunShiTypography.sansFamily, fontSize: 12, color: AppColors.primary(context), fontWeight: FontWeight.w500)),
        ]),
      ),
    )).toList());
  }
}

/// 危机援助卡片上的拨打入口：直接唤起系统拨号，失败时提示手动拨打。
class _CrisisDialRow extends StatelessWidget {
  const _CrisisDialRow();

  Future<void> _dial(BuildContext context, String number) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri(scheme: 'tel', path: number));
    } catch (_) {
      ok = false;
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('无法直接拨号，请手动拨打 $number')),
      );
    }
  }

  Widget _button(BuildContext context, String number, String label, Key key) {
    return OutlinedButton.icon(
      key: key,
      onPressed: () => _dial(context, number),
      icon: const Icon(Icons.call, size: 16),
      label: Text('$label $number'),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFB3261E),
        side: const BorderSide(color: Color(0xFFE3A6A1)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _button(context, '12356', '心理援助', const Key('crisis-dial-12356')),
          _button(context, '120', '急救', const Key('crisis-dial-120')),
        ],
      ),
    );
  }
}
