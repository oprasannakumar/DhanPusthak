import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../services/finance_ai_service.dart';
import '../services/quick_actions_service.dart';
import '../services/quick_nav_controller.dart';
import 'global_speed_dial_fab.dart';

class AiAssistantFloatingButton extends StatefulWidget {
  const AiAssistantFloatingButton({super.key});

  @override
  State<AiAssistantFloatingButton> createState() => _AiAssistantFloatingButtonState();
}

class _AiAssistantFloatingButtonState extends State<AiAssistantFloatingButton> {
  final ValueNotifier<Offset?> _pos = ValueNotifier<Offset?>(null);

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final maxW = mq.size.width;
    final maxH = mq.size.height;
    final defaultOffset = Offset((maxW - 58.0).clamp(12.0, maxW), (maxH - mq.padding.bottom - 134.0).clamp(60.0, maxH));

    return ListenableBuilder(
      listenable: Listenable.merge([
        QuickNavController.instance,
        GlobalSpeedDialFab.isExpandedNotifier,
      ]),
      builder: (context, _) {
        if (QuickNavController.instance.hasOpenPopup ||
            GlobalSpeedDialFab.isExpandedNotifier.value) {
          return const SizedBox.shrink();
        }
        return ValueListenableBuilder<Offset?>(
          valueListenable: _pos,
          builder: (context, pos, child) {
            final current = pos ?? defaultOffset;
            return Positioned(
              left: current.dx.clamp(12.0, (maxW - 54.0).clamp(12.0, maxW)),
              top: current.dy.clamp(mq.padding.top + 12.0, (maxH - mq.padding.bottom - 60.0).clamp(60.0, maxH)),
              child: child!,
            );
          },
          child: GestureDetector(
            onPanUpdate: (details) {
              final cur = _pos.value ?? defaultOffset;
              _pos.value = Offset(
                (cur.dx + details.delta.dx).clamp(12.0, (maxW - 54.0).clamp(12.0, maxW)),
                (cur.dy + details.delta.dy).clamp(mq.padding.top + 12.0, (maxH - mq.padding.bottom - 60.0).clamp(60.0, maxH)),
              );
            },
            child: Material(
              color: const Color(0xFF4F46E5),
              elevation: 6,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  final navCtx = QuickActionsService.instance.navigatorKey.currentContext ?? context;
                  FinanceAiChatSheet.show(navCtx);
                },
                child: const SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(Icons.auto_awesome_rounded, size: 20, color: Colors.white),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;
  final bool usedGemini;
  final List<String> followUps;

  const _ChatMessage({
    required this.text,
    required this.isUser,
    this.usedGemini = false,
    this.followUps = const [],
  });
}

class FinanceAiChatSheet extends StatefulWidget {
  final bool startWithVoice;
  const FinanceAiChatSheet({super.key, this.startWithVoice = false});

  static Future<void> show(BuildContext context, {bool startWithVoice = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF151932) : const Color(0xFFFFFBF8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FinanceAiChatSheet(startWithVoice: startWithVoice),
    );
  }

  @override
  State<FinanceAiChatSheet> createState() => _FinanceAiChatSheetState();
}

class _FinanceAiChatSheetState extends State<FinanceAiChatSheet> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [
    const _ChatMessage(
      text: 'Hi! Ask me about your expenses, income, bank balances, credit card limits, EMIs, or loans.',
      isUser: false,
      followUps: [
        'Total expenses this month',
        'Income this month',
        'Available in SBI',
        'HDFC PhonePe card limit',
      ],
    ),
  ];
  bool _isThinking = false;
  AiEngineMode _engineMode = AiEngineMode.local;
  bool _voiceEnabled = true;
  bool _isTelugu = false;
  bool _isListening = false;
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _loadEngineMode();
    if (widget.startWithVoice) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _toggleListening());
    }
  }

  Future<void> _loadEngineMode() async {
    final mode = await FinanceAiService.instance.getEngineMode();
    if (mounted) {
      setState(() => _engineMode = mode);
    }
  }

  @override
  void dispose() {
    _speech.stop();
    _tts.stop();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _speak(String text) async {
    if (!_voiceEnabled) return;
    final hasTelugu = RegExp(r'[\u0C00-\u0C7F]').hasMatch(text) ||
        (_messages.isNotEmpty && RegExp(r'[\u0C00-\u0C7F]').hasMatch(_messages.last.text));
    final clean = text
        .replaceAll('**', '')
        .replaceAll(RegExp(r'[•💳🏦💵👛📉📈📊📅🔁🤝🔍ℹ️🏺📆]'), '')
        .replaceAll('₹', hasTelugu ? 'రూపాయలు ' : 'rupees ');
    final lang = (_isTelugu || hasTelugu) ? 'te-IN' : 'en-IN';
    await _tts.setLanguage(lang);
    await _tts.setPitch(1.0);
    await _tts.setSpeechRate(0.48);
    try {
      final voices = await _tts.getVoices;
      if (voices is List) {
        final preferred = voices.cast<Map>().where((v) {
          final locale = (v['locale'] ?? '').toString().toLowerCase();
          final name = (v['name'] ?? '').toString().toLowerCase();
          return locale.startsWith(lang.substring(0, 2).toLowerCase()) &&
              (name.contains('network') || name.contains('neural') || name.contains('wavenet'));
        }).toList();
        if (preferred.isNotEmpty) {
          await _tts.setVoice({
            'name': preferred.first['name'].toString(),
            'locale': preferred.first['locale'].toString(),
          });
        }
      }
    } catch (_) {}
    await _tts.speak(clean);
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    await _tts.stop();
    final available = await _speech.initialize(
      onStatus: (status) {
        if ((status == 'done' || status == 'notListening') && _isListening && mounted) {
          setState(() => _isListening = false);
          final spoken = _controller.text.trim();
          if (spoken.isNotEmpty) {
            _send(spoken);
          }
        }
      },
      onError: (_) {
        if (mounted) setState(() => _isListening = false);
      },
    );
    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission is required for voice input.')),
        );
      }
      return;
    }
    if (mounted) setState(() => _isListening = true);
    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        setState(() {
          _controller.text = result.recognizedWords;
        });
      },
      listenFor: const Duration(seconds: 15),
      pauseFor: const Duration(seconds: 3),
      localeId: _isTelugu ? 'te_IN' : null,
    );
  }

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _isThinking) return;
    _controller.clear();
    setState(() {
      _messages.add(_ChatMessage(text: q, isUser: true));
      _isThinking = true;
    });
    _scrollToBottom();

    final resp = await FinanceAiService.instance.ask(q);
    if (!mounted) return;
    setState(() {
      _messages.add(
        _ChatMessage(
          text: resp.answer,
          isUser: false,
          usedGemini: resp.usedGemini,
          followUps: resp.followUps,
        ),
      );
      _isThinking = false;
    });
    _scrollToBottom();
    _speak(resp.answer);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFF4F46E5), size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'DhanPusthak AI',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _isTelugu = !_isTelugu),
                    child: Text(
                      _isTelugu ? 'TE' : 'EN',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF4F46E5),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: _voiceEnabled ? 'Voice Replies On' : 'Voice Replies Muted',
                    onPressed: () {
                      setState(() => _voiceEnabled = !_voiceEnabled);
                      if (!_voiceEnabled) _tts.stop();
                    },
                    icon: Icon(
                      _voiceEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                      color: _voiceEnabled ? const Color(0xFF4F46E5) : (isDark ? Colors.white54 : Colors.black45),
                    ),
                  ),
                  PopupMenuButton<AiEngineMode>(
                    initialValue: _engineMode,
                    tooltip: 'Switch AI Engine',
                    onSelected: (mode) async {
                      await FinanceAiService.instance.setEngineMode(mode);
                      if (mounted) setState(() => _engineMode = mode);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: AiEngineMode.local, child: Text('Local Engine')),
                      PopupMenuItem(value: AiEngineMode.gemini, child: Text('Gemini')),
                      PopupMenuItem(value: AiEngineMode.grok, child: Text('Grok')),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _engineMode == AiEngineMode.local
                            ? 'Local'
                            : (_engineMode == AiEngineMode.gemini ? 'Gemini' : 'Grok'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4F46E5),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(14),
                itemCount: _messages.length + (_isThinking ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_isThinking && index == _messages.length) {
                    return const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  }
                  final msg = _messages[index];
                  return Column(
                    crossAxisAlignment: msg.isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.8,
                        ),
                        decoration: BoxDecoration(
                          color: msg.isUser
                              ? const Color(0xFF4F46E5)
                              : (isDark ? const Color(0xFF1E2547) : Colors.grey.shade100),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          msg.text.replaceAll('**', ''),
                          style: TextStyle(
                            color: msg.isUser ? Colors.white : (isDark ? Colors.white : Colors.black87),
                            fontSize: 13.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                      if (!msg.isUser && msg.followUps.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: msg.followUps
                                .map(
                                  (f) => ActionChip(
                                    label: Text(f, style: const TextStyle(fontSize: 12)),
                                    onPressed: () => _send(f),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        hintText: 'Ask about expenses, SBI balance, card limit...',
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E2547) : Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _toggleListening,
                    style: IconButton.styleFrom(
                      backgroundColor: _isListening ? Colors.redAccent : const Color(0xFF0EA5E9),
                    ),
                    icon: Icon(_isListening ? Icons.mic_off_rounded : Icons.mic_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    onPressed: () => _send(_controller.text),
                    style: IconButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
