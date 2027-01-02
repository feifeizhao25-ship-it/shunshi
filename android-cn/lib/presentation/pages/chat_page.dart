// ignore_for_file: unused_field
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/ai_safety.dart';
import '../../data/services/speech_text.dart';
import '../../data/services/tts_player_service.dart';
import '../../data/services/voice_service.dart';
import '../../data/services/web_speech.dart';
import '../../design_system/theme.dart';
import '../../design_system/theme_helper.dart';
import '../widgets/feedback_sheet.dart';
import '../../core/config/app_config.dart';
import 'chat/chat_models.dart';
import 'chat/chat_history_store.dart';
import 'chat/chat_membership.dart';
import 'chat/chat_api.dart';
import '../widgets/chat_sources.dart';
import '../widgets/companion_session_notice.dart';
import 'chat/chat_widgets.dart';
import 'chat/voice_chrome.dart';
import '../../core/solar_term/solar_term_table.dart';
import '../../core/network/domestic_headers.dart';
import '../widgets/status_bar_area.dart';

final String _baseUrl = normalizeApiBaseUrl(AppConfig.apiBaseUrl);

/// 没有网络时的唯一提示：不生成、不缓存任何本地「健康建议」，输入原样保留。
const _offlineChatNotice = '当前处于离线状态。离线状态不生成健康建议，输入已保留，请联网后重试。';

/// 节气表没有这一天时，开场用的节气名。
const chatOpeningTermFallback = '立夏';

/// 对话开场。节气名随日期变，句子本身不变，也不写功效。
class ChatOpening {
  const ChatOpening({required this.text, required this.cardTitle, required this.cardSubtitle});

  final String text;
  final String cardTitle;
  final String cardSubtitle;
}

ChatOpening chatOpeningFor(String solarTerm) {
  return ChatOpening(
    text: '$solarTerm到了。按这个节气，把作息放慢一点就好。',
    cardTitle: '当前：$solarTerm',
    cardSubtitle: '按这个节气把作息放慢一点。',
  );
}

class ChatPage extends StatefulWidget {
  final String? conversationId;
  final Dio? client;
  final VoiceInput? voiceInput;
  final SpeechPlayback? playback;
  final VoiceChrome? chrome;
  final String? initialDraft;
  const ChatPage({super.key, this.conversationId, this.client, this.voiceInput, this.playback, this.chrome, this.initialDraft});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with TickerProviderStateMixin {
  static const _blockedKeywords = [
    '自杀',
    '自残',
    '死亡',
    '想死',
    '不想活',
    '抑郁症',
    'depression',
    'suicide',
    'kill',
    '手术',
    '开刀',
    '癌症',
    '肿瘤',
    'cancer',
    'tumor',
    // 怀孕、流产不在这里整句拦截。它们按中风险走：照常回答，并加上免责声明。
    '过敏休克',
    '呼吸困难',
    '胸痛',
    '昏迷',
  ];
  static const _riskKeywords = [
    '发烧',
    '咳嗽',
    '头痛',
    '腹痛',
    '腹泻',
    '呕吐',
    '皮疹',
    '出血',
    '高血压',
    '糖尿病',
    '心脏病',
    '肝病',
    '肾病',
    '吃药',
    '用药',
    '停药',
    '药物',
  ];

  bool _containsBlocked(String text) =>
      _blockedKeywords.any((k) => text.contains(k));
  bool _containsRisk(String text) => _riskKeywords.any((k) => text.contains(k));

  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _focusNode = FocusNode();
  final List<ChatMessage> _messages = [];
  late final _dio = widget.client ?? withDomesticHeaders(Dio(BaseOptions(baseUrl: _baseUrl, connectTimeout: const Duration(seconds: 10), receiveTimeout: const Duration(seconds: 90))));
  bool _isLoading = false;
  String? _chatError;
  bool _isRecording = false;
  bool _voiceBusy = false;
  VoiceInput? _voice;
  SpeechPlayback? _playback;
  VoiceChrome get _chrome => resolveVoiceChrome(widget.chrome);
  bool _membershipKnown = false;
  bool _membershipLoading = false;
  bool _isVip = false;

  String _userName = '';
  String _token = '';
  // 先用节气表（与后端同一份数据）给出当前节气，接口返回后再以接口为准
  String _currentSolarTerm = currentSolarTermName() ?? chatOpeningTermFallback;
  String? _conversationId;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    final draft = widget.initialDraft;
    if (draft != null && draft.isNotEmpty) _controller.text = draft;
    _openChat();
  }

  @override
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final draft = widget.initialDraft;
    if (draft != null && draft.isNotEmpty && draft != oldWidget.initialDraft) {
      _controller.text = draft;
    }
  }

  Future<void> _openChat() async {
    await _fetchSolarTerm();
    if (mounted) await _initChat();
  }

  Future<void> _fetchSolarTerm() async {
    try {
      final res = await _dio.get('/api/v1/solar-terms/current');
      if (res.data is Map && res.data['success'] == true) {
        final data = res.data['data'] as Map<String, dynamic>;
        if (mounted)
          setState(() {
            _currentSolarTerm = data['name']?.toString() ?? chatOpeningTermFallback;
            // 节气说明里的「温补肾阳」一类句子不进开场白。开场只说季节，不说养生功效。
          });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _voice?.cancel().catchError((Object _) {});
    _playback?.removeListener(_onPlayback);
    _playback?.stop();
    _controller.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  SpeechPlayback _ensurePlayback() {
    final current = _playback;
    if (current != null) return current;
    final created = widget.playback ?? TtsPlayerService();
    created.addListener(_onPlayback);
    _playback = created;
    return created;
  }

  void _onPlayback() {
    if (!mounted) return;
    final err = _playback?.errorMsg ?? '';
    setState(() {
      if (err.isNotEmpty) _chatError = err;
    });
  }

  bool _speakingAt(int index) =>
      (_playback?.isSpeaking ?? false) && _playback?.activeKey == 'ai-$index';

  Future<void> _toggleSpeak(int index, ChatMessage message) async {
    final extras = <String>[
      for (final card in message.cards ?? const <SuggestionCard>[]) ...[card.title, card.subtitle],
    ];
    await SpeechToggle(_ensurePlayback()).toggle('ai-$index', speakableReply(message.text, extras));
  }

  // ── 初始化 & 数据加载 ──

  Future<void> _initChat() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _token = prefs.getString('auth_token') ?? '';
      _userName = prefs.getString('user_name') ?? '朋友';
    });
    if (_token.isEmpty) {
      try {
        final res = await _dio.post(
          '/api/v1/auth/guest-login',
          options: Options(receiveTimeout: const Duration(seconds: 10)),
          data: {
            'device_id': 'shunshi_${DateTime.now().millisecondsSinceEpoch}',
          },
        );
        final token = parseGuestToken(res.data);
        if (!mounted || (prefs.getString('auth_token') ?? '').isNotEmpty) return;
        await prefs.setString('auth_token', token);
        if (!mounted) return;
        setState(() => _token = token);
      } catch (_) {
        if (mounted) setState(() => _chatError = '暂时无法建立访客登录，请检查网络或登录账户后重试。');
      }
    }
    await _loadConversation(prefs);
    if (_messages.isEmpty && mounted) {
      setState(() {
        final opening = chatOpeningFor(_currentSolarTerm);
        _messages.add(
          ChatMessage(
            role: 'ai',
            text: opening.text,
            cards: [
              SuggestionCard(
                type: 'greeting',
                title: opening.cardTitle,
                subtitle: opening.cardSubtitle,
              ),
            ],
            time: _fmt(DateTime.now()),
          ),
        );
      });
    }
    _loadMembership();
  }

  Future<void> _loadMembership() async {
    if (_membershipLoading || !mounted) return;
    setState(() => _membershipLoading = true);
    try {
      _dio.options.headers['Authorization'] = 'Bearer $_token';
      final res = await _dio.get('/api/v1/subscription/status',
          options: Options(receiveTimeout: const Duration(seconds: 10)));
      final paid = parseChatMembership(res.data);
      if (!mounted) return;
      setState(() {
        _isVip = paid;
        _membershipKnown = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isVip = false;
        _membershipKnown = false;
      });
    } finally {
      if (mounted) setState(() => _membershipLoading = false);
    }
  }

  // ── 对话持久化 ──

  Future<void> _saveConversation() async {
    final token = _token;
    final messages = List<ChatMessage>.of(_messages);
    final conversation = _conversationId;
    try {
      final prefs = await SharedPreferences.getInstance();
      await ChatHistoryStore(prefs, token).save(messages, conversation);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('聊天记录未能保存，请先复制重要内容再重试')),
        );
      }
    }
  }

  Future<void> _loadConversation(SharedPreferences prefs) async {
    final stored = ChatHistoryStore(prefs, _token)
        .load(conversationId: widget.conversationId);
    if (!mounted) return;
    setState(() {
      _conversationId = stored.conversationId;
      _messages
        ..clear()
        ..addAll(stored.messages);
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ── 发送消息 ──

  /// 本地危机词命中时立即展示援助卡片（含 12356 / 120 拨打入口），不依赖登录与网络。
  bool _interceptLocalCrisis(String text) {
    if (AISafetyService.assessRisk(text) != RiskLevel.crisis) return false;
    _controller.clear();
    setState(() {
      _chatError = null;
      _messages.add(
        ChatMessage(role: 'user', text: text, time: _fmt(DateTime.now())),
      );
      _messages.add(
        ChatMessage(
          role: 'ai',
          text: AISafetyService.getCrisisResponse(RiskLevel.crisis),
          cards: [
            SuggestionCard(
              type: 'crisis',
              title: '紧急求助热线',
              subtitle: '12356 · 全国统一心理援助热线',
              icon: Icons.phone_in_talk,
            ),
          ],
          time: _fmt(DateTime.now()),
        ),
      );
    });
    _saveConversation();
    _scrollToBottom();
    return true;
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;
    // P1-1：本地 0-token 危机识别必须先于登录态校验与任何网络请求，
    // 未登录或断网时输入高危内容也要立刻给出援助卡片与拨打入口。
    if (_interceptLocalCrisis(text)) return;
    if (_token.isEmpty) {
      setState(() => _chatError = '尚未完成登录，请稍后重试或登录账户。');
      return;
    }
    setState(() => _chatError = null);
    _controller.clear();

    // Prompt Injection 防护
    if (AISafetyService.isPromptInjection(text)) {
      setState(() {
        _messages.add(
          ChatMessage(role: 'user', text: text, time: _fmt(DateTime.now())),
        );
        _messages.add(
          ChatMessage(
            role: 'ai',
            text: '检测到异常输入，请重新描述您的问题。',
            time: _fmt(DateTime.now()),
          ),
        );
      });
      _saveConversation();
      _scrollToBottom();
      return;
    }

    // 健康风险评估
    final riskLevel = AISafetyService.assessRisk(text);
    if (riskLevel == RiskLevel.crisis || riskLevel == RiskLevel.high) {
      final crisisResponse = AISafetyService.getCrisisResponse(riskLevel);
      setState(() {
        _messages.add(
          ChatMessage(role: 'user', text: text, time: _fmt(DateTime.now())),
        );
        _messages.add(
          ChatMessage(
            role: 'ai',
            text: crisisResponse,
            cards: riskLevel == RiskLevel.crisis
                ? [
                    SuggestionCard(
                      type: 'crisis',
                      title: '紧急求助热线',
                      subtitle: '12356 · 全国统一心理援助热线',
                      icon: Icons.phone_in_talk,
                    ),
                  ]
                : [
                    SuggestionCard(
                      type: 'health',
                      title: '建议就医',
                      subtitle: '请及时咨询专业医师',
                      icon: Icons.local_hospital,
                    ),
                  ],
            time: _fmt(DateTime.now()),
          ),
        );
      });
      _saveConversation();
      _scrollToBottom();
      return;
    }

    if (_containsBlocked(text)) {
      setState(() {
        _messages.add(
          ChatMessage(role: 'user', text: text, time: _fmt(DateTime.now())),
        );
      });
      _showSafetyDialog();
      _saveConversation();
      _scrollToBottom();
      return;
    }

    final hasRisk = riskLevel == RiskLevel.medium || _containsRisk(text);

    setState(() {
      _messages.add(
        ChatMessage(role: 'user', text: text, time: _fmt(DateTime.now())),
      );
      _isLoading = true;
    });
    _scrollToBottom();

    void handleAIReply(
      String aiText, {
      List<SuggestionCard>? cards,
      List<String>? sources,
      List<ChatSource>? sourceDetails,
      String? convId,
      String? usageReminder,
    }) {
      var reply = aiText;
      final c =
          cards ??
          [
            SuggestionCard(
              type: 'insight',
              title: '节气调护建议',
              subtitle: '顺应天时，调和身心',
            ),
          ];
      if (hasRisk) reply = '⚠️ 以下内容仅供作息参考，不能替代医生诊断。如有不适请及时就医。\n\n$reply';
      if (convId != null) _conversationId = convId;
      setState(() {
        final reminder = usageReminder?.trim() ?? '';
        if (reminder.isNotEmpty && !reply.contains(reminder)) {
          _messages.add(
            ChatMessage(
              role: 'ai',
              text: reminder,
              time: _fmt(DateTime.now()),
            ),
          );
        }
        _messages.add(
          ChatMessage(
            role: 'ai',
            text: reply,
            cards: c,
            sources: sources ?? [],
            sourceDetails: sourceDetails,
            time: _fmt(DateTime.now()),
          ),
        );
        _isLoading = false;
        _incrementChatCount();
      });
      _saveConversation();
    }

    final requestToken = _token;
    try {
      final reply = await sendChat(_dio, requestToken, text);
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || prefs.getString('auth_token') != requestToken) return;
      handleAIReply(
        reply.text,
        cards: [],
        sources: reply.sources,
        sourceDetails: reply.sourceDetails,
        usageReminder: reply.usageReminder,
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _chatError = isOfflineFailure(error)
              ? _offlineChatNotice
              : chatFailureMessage(error);
          if (_controller.text.isEmpty) _controller.text = text;
        });
      }
      try {
        final prefs = await SharedPreferences.getInstance();
        if (!mounted || prefs.getString('auth_token') != requestToken) return;
      } catch (_) {}
      await _saveConversation();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
    _scrollToBottom();
  }

  Widget _chatErrorBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _chatError!,
            key: const ValueKey('chat-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13, height: 1.4),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('chat-retry'),
              onPressed: _isLoading ? null : _sendMessage,
              child: const Text('重新发送'),
            ),
          ),
        ],
      ),
    );
  }

  String _fmt(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  Future<void> _incrementChatCount() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (prefs.getInt('chat_count') ?? 0) + 1;
    await prefs.setInt('chat_count', count);
  }

  int get _aiMessageCount => _messages.where((m) => m.role == 'ai').length;

  bool get _showQuickChips => QuickQuestionChips.shouldShow(
        userHasSpoken: _messages.any((m) => m.role == 'user'),
        screen: MediaQuery.sizeOf(context),
        textScale: MediaQuery.textScalerOf(context).scale(1),
      );

  // ── 弹窗 ──

  void _showUpgradePrompt() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: ShunShiColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: ShunShiColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: ShunShiColors.gold.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.star_rounded,
                size: 36,
                color: ShunShiColors.gold,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '查看会员权益',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: ShunShiColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '查看各档会员的对话、养生建议与家庭功能\n具体权益以套餐页面为准',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: ShunShiColors.textSecondary,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ShunShiColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/subscription');
                },
                child: const Text(
                  '立即升级',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                '稍后再说',
                style: TextStyle(color: ShunShiColors.textTertiary),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showSafetyDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: ShunShiColors.surface,
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: Colors.orange.shade700,
              size: 28,
            ),
            const SizedBox(width: 8),
            const Text(
              '健康安全提示',
              style: TextStyle(
                fontFamily: ShunShiTypography.sansFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: ShunShiColors.textPrimary,
              ),
            ),
          ],
        ),
        content: const Text(
          '您提到的内容涉及健康安全风险。请您立即联系专业医疗机构或拨打：\n\n'
          '• 全国统一心理援助热线：12356\n'
          '• 急救电话：120，报警电话：110\n\n'
          '暖时禾AI不能替代专业医疗诊断。',
          style: TextStyle(
            fontSize: 15,
            color: ShunShiColors.textSecondary,
            height: 1.6,
          ),
        ),
        actions: [
          TextButton(
            key: const Key('safety-notice-ack'),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              '我知道了',
              style: TextStyle(
                color: ShunShiColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 语音 ──

  void _showVoiceInput() async {
    if (_voiceBusy) return;
    final voice = _voice ??= widget.voiceInput ?? VoiceService();
    setState(() {
      _voiceBusy = true;
      _chatError = null;
    });
    try {
      if (_isRecording) {
        setState(() => _isRecording = false);
        final text = await voice.stopAndRecognize();
        if (!mounted) return;
        if (text == null || text.trim().isEmpty) {
          setState(() => _chatError = voice.errorMsg.isEmpty
              ? '未识别到语音，请重新录音或输入文字。' : voice.errorMsg);
        } else {
          // Never overwrite words typed while recognition was in flight.
          setState(() => _controller.text = _controller.text.isEmpty
              ? text : '${_controller.text}\n$text');
        }
      } else {
        if (voice is LateVoiceFailure) {
          (voice as LateVoiceFailure).onLateFailure = (message) {
            if (!mounted) return;
            setState(() {
              _isRecording = false;
              _chatError = message;
            });
          };
        }
        final started = await voice.startRecording();
        if (!mounted) {
          await voice.cancel();
          return;
        }
        setState(() {
          _isRecording = started;
          if (!started) _chatError = voice.errorMsg.isEmpty
              ? '录音启动失败，请检查麦克风权限。' : voice.errorMsg;
        });
      }
    } catch (_) {
      if (mounted) setState(() {
        _isRecording = false;
        _chatError = '语音服务暂不可用，请重新录音或输入文字。';
      });
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  void _showQuickTopics() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark
          ? ShunShiColors.darkBackground
          : ShunShiColors.background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: ShunShiColors.borderGhost,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '快捷话题',
              style: TextStyle(
                fontFamily: ShunShiTypography.serifFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: ShunShiColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            _IngredientScanEntry(
              key: const Key('chat-plus-ingredient-scan'),
              onTap: () {
                Navigator.pop(context);
                context.push('/ingredient-scan');
              },
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children:
                  [
                        '最近睡眠不好',
                        '换季怎么安排',
                        '推荐节气食谱',
                        '适合什么运动',
                        '情绪低落怎么办',
                        '想学八段锦',
                        '换季喝什么',
                        '节气生活习惯自测',
                      ]
                      .map(
                        (t) => ActionChip(
                          label: Text(t),
                          labelStyle: TextStyle(
                            fontFamily: ShunShiTypography.sansFamily,
                            fontSize: 13,
                            color: ShunShiColors.textPrimary,
                          ),
                          backgroundColor: ShunShiColors.surface,
                          side: BorderSide(color: ShunShiColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            _controller.text = t;
                            _sendMessage();
                          },
                        ),
                      )
                      .toList(),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: AppColors.background(context),
      resizeToAvoidBottomInset: true,
      body: StatusBarArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(child: _buildList()),
            Padding(
              padding: EdgeInsets.fromLTRB(12, keyboardOpen ? 6 : 4, 12, keyboardOpen ? 8 : 6),
              child: Text(
                '内容由AI生成，仅供作息与节气安排参考，\n不构成医疗诊断或治疗建议。',
                key: const Key('chat-ai-disclaimer'),
                style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.textTertiary(context)),
                textAlign: TextAlign.center,
              ),
            ),
            _buildInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : ShunShiColors.background;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? ShunShiColors.darkBorderGhost
                : ShunShiColors.borderGhost,
            width: 0.5,
          ),
        ),
      ),
      child: Column(
        children: [
          if (!_membershipKnown)
            TextButton(
              onPressed: _membershipLoading ? null : _loadMembership,
              child: Text(_membershipLoading
                  ? '正在查询会员状态'
                  : '会员状态暂未查到，点击重试'),
            ),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: ShunShiColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(Icons.eco_rounded, size: 18, color: Colors.white),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '暖时禾 AI 助手',
                      style: TextStyle(
                        fontFamily: ShunShiTypography.sansFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary(context), // 深色模式下跟主题走（问题 19）
                      ),
                    ),
                    Text(
                      '【本内容由 AI 生成】',
                      style: TextStyle(
                        fontFamily: ShunShiTypography.sansFamily,
                        fontSize: 12,
                        color: AppColors.textTertiary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _isVip
                      ? ShunShiColors.gold.withValues(alpha: 0.15)
                      : ShunShiColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isVip) ...[
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: ShunShiColors.gold,
                      ),
                      const SizedBox(width: 2),
                      const Text(
                        '会员',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: ShunShiColors.gold,
                        ),
                      ),
                    ] else ...[
                      Icon(
                        _membershipKnown
                            ? Icons.chat_bubble_outline_rounded
                            : Icons.chat_bubble_rounded,
                        size: 13,
                        color: _membershipKnown
                            ? ShunShiColors.primary
                            : Colors.orange,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        _membershipKnown ? '免费版' : '状态待查询',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _membershipKnown
                              ? ShunShiColors.primary
                              : Colors.orange,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '打开菜单',
                icon: const Icon(
                  Icons.more_vert,
                  size: 22,
                  color: ShunShiColors.textTertiary,
                ),
                onSelected: (v) async {
                  if (v == 'end') {
                    setState(() {
                      _messages
                        ..clear()
                        ..add(ChatMessage(
                          role: 'ai',
                          text: '这次陪伴先到这里。你在和人工智能对话，不是真人。需要的时候可以再开始。',
                          time: _fmt(DateTime.now()),
                        ));
                      _conversationId = null;
                    });
                    await _saveConversation();
                    return;
                  }
                  if (v == 'clear') {
                    setState(() => _messages.clear());
                    await _saveConversation();
                    if (mounted) await _initChat();
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'end', child: Text('结束陪伴')),
                  const PopupMenuItem(value: 'clear', child: Text('清空对话')),
                ],
              ),
            ],
          ),
          const CompanionSessionNotice(),
        ],
      ),
    );
  }

  Widget _buildList() {
    final showUpgradeNudge = _aiMessageCount >= 5 && _membershipKnown && !_isVip;
    if (_messages.isEmpty && _isLoading) {
      return ListView(
        children: [
          const SkeletonMessage(isAI: true),
          const SkeletonMessage(isAI: false),
          const SkeletonMessage(isAI: true),
        ],
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      itemCount:
          _messages.length + (_isLoading ? 1 : 0) + (showUpgradeNudge ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == 0 && showUpgradeNudge) {
          return Column(
            children: [
              UpgradeNudge(onTap: _showUpgradePrompt),
              const SizedBox(height: 16),
            ],
          );
        }
        final idx = showUpgradeNudge ? i - 1 : i;
        if (idx == _messages.length && _isLoading)
          return const TypingIndicator();
        if (idx >= _messages.length) return const SizedBox.shrink();
        final m = _messages[idx];
        if (m.role == 'ai')
          return AIBubble(
            message: m,
            speaking: _speakingAt(idx),
            chrome: _chrome,
            onSpeak: () => _toggleSpeak(idx, m),
            onFeedback: () => FeedbackSheet.show(
              context,
              contentId: 'chat-$idx',
              type: 'chat',
            ),
          );
        return UserBubble(message: m);
      },
    );
  }

  String _pageSpokenText() {
    for (var i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (m.role == 'ai' && m.text.trim().isNotEmpty) return speakablePlainText(m.text);
    }
    return '你在和人工智能对话，不是真人。';
  }

  Future<void> _togglePageSpeak() async {
    await SpeechToggle(_ensurePlayback()).toggle('chat-page', _pageSpokenText());
  }

  Widget _pageSpeaker() {
    final speaking = (_playback?.isSpeaking ?? false) && _playback?.activeKey == 'chat-page';
    return Align(
      alignment: Alignment.centerLeft,
      child: ReplySpeaker(
        key: const ValueKey('chat-page-speaker'),
        chrome: VoiceChrome.browser,
        speaking: speaking,
        onPressed: _togglePageSpeak,
      ),
    );
  }

  Widget _buildBrowserInput() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inputBg = isDark ? ShunShiColors.darkSurfaceContainerLowest : ShunShiColors.surfaceContainerLowest;
    final hintC = isDark ? ShunShiColors.darkTextTertiary : ShunShiColors.textTertiary;
    final ink = isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary;
    final line = isDark ? ShunShiColors.darkBorderGhost : ShunShiColors.borderGhost;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? ShunShiColors.darkBackground : ShunShiColors.background,
        border: Border(top: BorderSide(color: line, width: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pageSpeaker(),
          if (_chatError != null) _chatErrorBanner(),
          if (_showQuickChips)
            QuickQuestionChips(onTap: (q) {
              _controller.text = q;
              _sendMessage();
            }),
          BrowserCompose(
            field: TextField(
              controller: _controller,
              focusNode: _focusNode,
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendMessage(),
              decoration: InputDecoration(
                hintText: '写下这个节气里想安排的事，或用语音说',
                hintStyle: TextStyle(fontFamily: ShunShiTypography.sansFamily, fontSize: 15, color: hintC),
                filled: true,
                fillColor: inputBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
            recording: _isRecording,
            onMic: _showVoiceInput,
            onSend: _sendMessage,
            accent: ShunShiColors.primary,
            ink: ink,
            muted: hintC,
            line: line,
          ),
        ],
      ),
    );
  }

  Widget _buildInput() {
    if (_chrome == VoiceChrome.browser) return _buildBrowserInput();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inputBg = isDark
        ? ShunShiColors.darkSurfaceContainerLowest
        : ShunShiColors.surfaceContainerLowest;
    final borderC = isDark
        ? ShunShiColors.darkBorderGhost
        : ShunShiColors.borderGhost;
    final hintC = isDark
        ? ShunShiColors.darkTextTertiary
        : ShunShiColors.textTertiary;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Container(
      padding: EdgeInsets.fromLTRB(0, 6, 0, keyboardOpen ? 8 : 12),
      decoration: BoxDecoration(
        color: isDark ? ShunShiColors.darkBackground : ShunShiColors.background,
        border: Border(top: BorderSide(color: borderC, width: 0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_chatError != null) _chatErrorBanner(),
          if (_isRecording)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(children: [
                Icon(Icons.graphic_eq, size: 16, color: Color(0xFFB85450)),
                SizedBox(width: 6),
                Text('正在听你说', style: TextStyle(fontSize: 13, color: ShunShiColors.textSecondary)),
              ]),
            ),
          // 快捷提问标签（小屏/大字且已开始聊天时收起，右侧「+」仍可打开话题）
          if (_showQuickChips) ...[
            QuickQuestionChips(
              onTap: (q) {
                _controller.text = q;
                _sendMessage();
              },
            ),
            const SizedBox(height: 8),
          ],
          // 输入行
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _showQuickTopics,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: inputBg,
                      border: Border.all(color: borderC),
                    ),
                    child: Icon(
                      Icons.add_circle_outline,
                      size: 20,
                      color: hintC,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // 拍照识食材：输入框旁常驻一级入口，一键直达 /ingredient-scan
                _IngredientScanButton(
                  key: const Key('chat-ingredient-scan-entry'),
                  onTap: () => context.push('/ingredient-scan'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _focusNode,
                    builder: (context, child) {
                      final focused = _focusNode.hasFocus;
                      return Container(
                        constraints: const BoxConstraints(maxHeight: 120),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          border: focused
                              ? Border.all(
                                  color: ShunShiColors.primary.withValues(
                                    alpha: 0.6,
                                  ),
                                  width: 1.5,
                                )
                              : Border.all(color: Colors.transparent, width: 0),
                        ),
                        child: TextField(
                          controller: _controller,
                          focusNode: _focusNode,
                          maxLines: null,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: InputDecoration(
                            hintText: '输入想和暖时禾聊的...',
                            hintStyle: TextStyle(
                              fontFamily: ShunShiTypography.sansFamily,
                              fontSize: 15,
                              color: hintC,
                            ),
                            filled: true,
                            fillColor: inputBg,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: _showVoiceInput,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isRecording
                          ? Colors.red
                          : ShunShiColors.secondary,
                    ),
                    child: Icon(
                      _isRecording ? Icons.stop : Icons.mic,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GradientSendButton(onTap: _sendMessage, enabled: !_isLoading),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


/// 对话输入框旁的「拍照识食材」一级入口。
class _IngredientScanButton extends StatelessWidget {
  const _IngredientScanButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? ShunShiColors.darkPrimary : ShunShiColors.primary;
    final bg = isDark ? ShunShiColors.darkSurfaceContainerLowest : ShunShiColors.surfaceContainerLowest;
    final border = isDark ? ShunShiColors.darkBorderGhost : ShunShiColors.borderGhost;
    return Semantics(
      button: true,
      label: '拍照识食材',
      child: Tooltip(
        message: '拍照识食材',
        child: Material(
          color: bg,
          shape: CircleBorder(side: BorderSide(color: border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(Icons.photo_camera_outlined, size: 20, color: accent),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「+」快捷面板顶部的「拍照识食材」入口卡片。
class _IngredientScanEntry extends StatelessWidget {
  const _IngredientScanEntry({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? ShunShiColors.darkPrimary : ShunShiColors.primary;
    return Material(
      color: isDark ? ShunShiColors.darkSurfaceContainerLowest : ShunShiColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isDark ? ShunShiColors.darkBorderGhost : ShunShiColors.borderGhost),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.photo_camera_outlined, size: 22, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('拍照识食材', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: isDark ? ShunShiColors.darkTextPrimary : ShunShiColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text('拍下食材，看看性味与节气搭配建议', style: TextStyle(fontSize: 12, color: isDark ? ShunShiColors.darkTextSecondary : ShunShiColors.textSecondary)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}
