import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:runanywhere/runanywhere.dart';
import '../../app/theme.dart';
import '../tts/speech_to_text_view.dart';
import '../tts/text_to_speech_view.dart';
import '../tts/voice/voice_assistant_view.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key});

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isGenerating = false;
  bool _isModelLoaded = false;
  double _downloadProgress = 0.0;

  late final AnimationController _fabPulse;

  @override
  void initState() {
    super.initState();
    _fabPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _loadModel();
  }

  Future<void> _loadModel() async {
    const modelId = 'smollm2-1.7b-instruct-q4km';

    final isDownloaded = (await RunAnywhere.availableModels())
        .any((m) => m.id == modelId && m.localPath != null);

    if (!isDownloaded) {
      await for (final progress in RunAnywhere.downloadModel(modelId)) {
        if (!mounted) return;
        setState(() => _downloadProgress = progress.percentage);
        if (progress.state.isCompleted) break;
      }
    }

    await RunAnywhere.loadModel(modelId);
    if (!mounted) return;
    setState(() => _isModelLoaded = true);
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isGenerating) return;

    _controller.clear();

    setState(() {
      _messages.add(ChatMessage(role: 'user', content: text));
      _messages.add(ChatMessage(role: 'assistant', content: ''));
      _isGenerating = true;
    });
    _scrollToBottom();

    try {
      final options = LLMGenerationOptions(
        maxTokens: 512,
        temperature: 0.7,
      );

      final streamResult =
          await RunAnywhere.generateStream(text, options: options);
      if (!mounted) return;

      String fullResponse = '';
      await for (final token in streamResult.stream) {
        if (!mounted) return;
        fullResponse += token;
        setState(() {
          _messages.last =
              ChatMessage(role: 'assistant', content: fullResponse);
        });
        _scrollToBottom();
      }

      final metrics = await streamResult.result;
      debugPrint('Speed: ${metrics.tokensPerSecond.toStringAsFixed(1)} tok/s');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.last = ChatMessage(
          role: 'assistant',
          content: 'Error: ${e.toString()}',
        );
      });
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _fabPulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: _buildAppBar(context),
      body: SafeArea(
        child: Column(
          children: [
            if (!_isModelLoaded) _DownloadBar(progress: _downloadProgress),
            Expanded(
              child: _messages.isEmpty
                  ? _EmptyState(pulse: _fabPulse)
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final msg = _messages[index];
                        final isLast = index == _messages.length - 1;
                        return _MessageBubble(
                          message: msg,
                          isTyping:
                              isLast && msg.role == 'assistant' && _isGenerating,
                        );
                      },
                    ),
            ),
            _InputBar(
              controller: _controller,
              enabled: _isModelLoaded && !_isGenerating,
              isGenerating: _isGenerating,
              onSend: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isModelLoaded ? AppTheme.accent : AppTheme.warning,
              boxShadow: [
                BoxShadow(
                  color: (_isModelLoaded ? AppTheme.accent : AppTheme.warning)
                      .withValues(alpha: 0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const Text('Nexus AI'),
        ],
      ),
      actions: [
        _GlowIconButton(
          icon: Icons.mic_rounded,
          tooltip: 'Speech to Text',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SpeechToTextView()),
          ),
        ),
        _GlowIconButton(
          icon: Icons.graphic_eq_rounded,
          tooltip: 'Text to Speech',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const TextToSpeechView()),
          ),
        ),
        _GlowIconButton(
          icon: Icons.auto_awesome,
          tooltip: 'Voice Assistant',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const VoiceAssistantView()),
          ),
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
class ChatMessage {
  final String role;
  final String content;
  ChatMessage({required this.role, required this.content});
}

// ---------------------------------------------------------------------------

class _GlowIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _GlowIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ShaderMask(
              shaderCallback: (bounds) =>
                  AppTheme.shimmerGradient.createShader(bounds),
              child: Icon(icon, size: 22, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class _DownloadBar extends StatelessWidget {
  final double progress;
  const _DownloadBar({required this.progress});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      child: GlassContainer(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: progress > 0 ? progress : null,
                color: AppTheme.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    progress > 0
                        ? 'Downloading model... ${(progress * 100).toInt()}%'
                        : 'Preparing model...',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress > 0 ? progress : null,
                      minHeight: 3,
                    ),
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

class _EmptyState extends StatelessWidget {
  final AnimationController pulse;
  const _EmptyState({required this.pulse});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AnimatedBuilder(
        animation: pulse,
        builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.primary.withValues(alpha: 0.15 + pulse.value * 0.1),
                    Colors.transparent,
                  ],
                ),
              ),
              child: ShaderMask(
                shaderCallback: (bounds) =>
                    AppTheme.shimmerGradient.createShader(bounds),
                child: const Icon(Icons.auto_awesome,
                    size: 40, color: Colors.white),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Nexus AI',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'On-device intelligence. Private & fast.',
              style: TextStyle(
                color: AppTheme.textSecondary.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isTyping;

  const _MessageBubble({required this.message, this.isTyping = false});

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == 'user';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppTheme.shimmerGradient,
              ),
              child: const Icon(Icons.auto_awesome, size: 14, color: Colors.white),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.76,
              ),
              decoration: BoxDecoration(
                gradient: isUser ? AppTheme.primaryGradient : null,
                color: isUser ? null : AppTheme.cardLight,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 18),
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isUser ? AppTheme.primary : Colors.black)
                        .withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: message.content.isEmpty && isTyping
                  ? _TypingDots()
                  : Text(
                      message.content.isEmpty ? '...' : message.content,
                      style: TextStyle(
                        color: isUser
                            ? Colors.white
                            : AppTheme.textPrimary,
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
            ),
          ),
          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final delay = i * 0.2;
          final t = ((_ctrl.value - delay) % 1.0).clamp(0.0, 1.0);
          final scale = 0.5 + 0.5 * (t < 0.5 ? t * 2 : (1 - t) * 2);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Transform.scale(
              scale: scale,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool enabled;
  final bool isGenerating;
  final VoidCallback onSend;

  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.isGenerating,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: EdgeInsets.only(
            left: 14,
            right: 8,
            top: 10,
            bottom: MediaQuery.of(context).padding.bottom + 10,
          ),
          decoration: BoxDecoration(
            color: AppTheme.surface.withValues(alpha: 0.8),
            border: Border(
              top: BorderSide(
                  color: AppTheme.dividerColor.withValues(alpha: 0.3)),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  style: const TextStyle(
                      fontSize: 15, color: AppTheme.textPrimary),
                  decoration: InputDecoration(
                    hintText:
                        isGenerating ? 'Thinking...' : 'Ask me anything...',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide(
                          color: AppTheme.dividerColor.withValues(alpha: 0.4)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: const BorderSide(
                          color: AppTheme.primary, width: 1.2),
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    filled: true,
                    fillColor: AppTheme.surfaceLight.withValues(alpha: 0.7),
                  ),
                  onSubmitted: (_) => onSend(),
                ),
              ),
              const SizedBox(width: 8),
              _SendButton(enabled: enabled, onTap: onSend),
            ],
          ),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  const _SendButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          gradient: enabled ? AppTheme.primaryGradient : null,
          color: enabled ? null : AppTheme.dividerColor,
          shape: BoxShape.circle,
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [],
        ),
        child: const Icon(Icons.arrow_upward_rounded,
            size: 20, color: Colors.white),
      ),
    );
  }
}
