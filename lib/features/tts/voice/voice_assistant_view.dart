import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../app/theme.dart';
import 'voice_pipeline.dart';

class VoiceAssistantView extends StatelessWidget {
  const VoiceAssistantView({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => VoicePipeline(),
      child: const _VoiceAssistantBody(),
    );
  }
}

class _VoiceAssistantBody extends StatelessWidget {
  const _VoiceAssistantBody();

  @override
  Widget build(BuildContext context) {
    final pipeline = context.watch<VoicePipeline>();

    return GradientScaffold(
      appBar: AppBar(title: const Text('Voice Assistant')),
      body: SafeArea(
        child: Column(
          children: [
            // Error
            if (pipeline.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: _ErrorCard(message: pipeline.errorMessage!),
              ),

            // Conversation cards
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SingleChildScrollView(
                  reverse: true,
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      if (pipeline.transcribedText.isNotEmpty)
                        _BubbleCard(
                          label: 'You',
                          text: pipeline.transcribedText,
                          gradient: AppTheme.primaryGradient,
                          icon: Icons.person_rounded,
                        ),
                      if (pipeline.transcribedText.isNotEmpty)
                        const SizedBox(height: 12),
                      if (pipeline.responseText.isNotEmpty)
                        _BubbleCard(
                          label: 'Nexus',
                          text: pipeline.responseText,
                          gradient: AppTheme.accentGradient,
                          icon: Icons.auto_awesome,
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // Orb area
            SizedBox(
              height: 230,
              child: Center(
                child: _AnimatedOrb(state: pipeline.state),
              ),
            ),

            // Status text
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                _stateLabel(pipeline.state),
                key: ValueKey(pipeline.state),
                style: TextStyle(
                  color: _stateColor(pipeline.state),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Button row
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: _ActionButton(
                state: pipeline.state,
                onTap: () {
                  if (pipeline.state == PipelineState.idle) {
                    pipeline.start();
                  } else if (pipeline.state == PipelineState.listening) {
                    pipeline.stopManually();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _stateLabel(PipelineState s) {
    switch (s) {
      case PipelineState.idle:
        return 'Tap to speak';
      case PipelineState.listening:
        return 'Listening...';
      case PipelineState.transcribing:
        return 'Transcribing speech...';
      case PipelineState.thinking:
        return 'Thinking...';
      case PipelineState.speaking:
        return 'Speaking...';
    }
  }

  Color _stateColor(PipelineState s) {
    switch (s) {
      case PipelineState.idle:
        return AppTheme.textSecondary;
      case PipelineState.listening:
        return AppTheme.error;
      case PipelineState.transcribing:
      case PipelineState.thinking:
        return AppTheme.warning;
      case PipelineState.speaking:
        return AppTheme.accent;
    }
  }
}

// ---------------------------------------------------------------------------
// Animated orb that changes based on pipeline state
// ---------------------------------------------------------------------------

class _AnimatedOrb extends StatefulWidget {
  final PipelineState state;
  const _AnimatedOrb({required this.state});

  @override
  State<_AnimatedOrb> createState() => _AnimatedOrbState();
}

class _AnimatedOrbState extends State<_AnimatedOrb>
    with TickerProviderStateMixin {
  late AnimationController _breathe;
  late AnimationController _rotate;

  @override
  void initState() {
    super.initState();
    _breathe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _rotate = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6000),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant _AnimatedOrb old) {
    super.didUpdateWidget(old);
    if (widget.state != PipelineState.idle) {
      if (!_breathe.isAnimating) _breathe.repeat(reverse: true);
      if (!_rotate.isAnimating) _rotate.repeat();
    }
  }

  @override
  void dispose() {
    _breathe.dispose();
    _rotate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.state != PipelineState.idle;

    return AnimatedBuilder(
      animation: Listenable.merge([_breathe, _rotate]),
      builder: (context, _) {
        final breatheVal = _breathe.value;
        final rotateVal = _rotate.value;
        final baseSize = isActive ? 110.0 : 90.0;
        final size = baseSize + breatheVal * (isActive ? 20 : 8);

        return SizedBox(
          width: 180,
          height: 180,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer glow rings
              if (isActive)
                ...List.generate(3, (i) {
                  final ringSize =
                      size + 20 + i * 18 + breatheVal * 10;
                  return Container(
                    width: ringSize,
                    height: ringSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _orbColor()
                            .withValues(alpha: 0.12 - i * 0.03),
                        width: 1.5,
                      ),
                    ),
                  );
                }),

              // Glow
              Container(
                width: size + 40,
                height: size + 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      _orbColor().withValues(alpha: isActive ? 0.2 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),

              // Main orb with rotating gradient
              Transform.rotate(
                angle: rotateVal * 2 * pi,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        _orbColor(),
                        _orbColorSecondary(),
                        _orbColor(),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _orbColor().withValues(alpha: 0.4),
                        blurRadius: 30,
                        spreadRadius: isActive ? 8 : 2,
                      ),
                    ],
                  ),
                ),
              ),

              // Inner highlight
              Container(
                width: size * 0.55,
                height: size * 0.55,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.2),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                    center: const Alignment(-0.3, -0.3),
                  ),
                ),
              ),

              // Icon
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Icon(
                  _orbIcon(),
                  key: ValueKey(widget.state),
                  size: 32,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Color _orbColor() {
    switch (widget.state) {
      case PipelineState.idle:
        return AppTheme.primary;
      case PipelineState.listening:
        return AppTheme.error;
      case PipelineState.transcribing:
      case PipelineState.thinking:
        return AppTheme.warning;
      case PipelineState.speaking:
        return AppTheme.accent;
    }
  }

  Color _orbColorSecondary() {
    switch (widget.state) {
      case PipelineState.idle:
        return AppTheme.primaryLight;
      case PipelineState.listening:
        return const Color(0xFFFF4757);
      case PipelineState.transcribing:
      case PipelineState.thinking:
        return const Color(0xFFFF9F43);
      case PipelineState.speaking:
        return AppTheme.accentDark;
    }
  }

  IconData _orbIcon() {
    switch (widget.state) {
      case PipelineState.idle:
        return Icons.mic_none_rounded;
      case PipelineState.listening:
        return Icons.hearing_rounded;
      case PipelineState.transcribing:
        return Icons.text_fields_rounded;
      case PipelineState.thinking:
        return Icons.psychology_rounded;
      case PipelineState.speaking:
        return Icons.graphic_eq_rounded;
    }
  }
}

// ---------------------------------------------------------------------------

class _ActionButton extends StatelessWidget {
  final PipelineState state;
  final VoidCallback onTap;
  const _ActionButton({required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isActive =
        state == PipelineState.idle || state == PipelineState.listening;
    final isListening = state == PipelineState.listening;

    return GestureDetector(
      onTap: isActive ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
        decoration: BoxDecoration(
          gradient: isActive
              ? (isListening
                  ? AppTheme.dangerGradient
                  : AppTheme.primaryGradient)
              : null,
          color: isActive ? null : AppTheme.dividerColor,
          borderRadius: BorderRadius.circular(28),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: (isListening ? AppTheme.error : AppTheme.primary)
                        .withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isListening ? Icons.stop_rounded : Icons.mic_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 10),
            Text(
              isListening ? 'Stop' : 'Start',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  const _ErrorCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: AppTheme.error, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(message,
                style: const TextStyle(color: AppTheme.error, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _BubbleCard extends StatelessWidget {
  final String label;
  final String text;
  final LinearGradient gradient;
  final IconData icon;

  const _BubbleCard({
    required this.label,
    required this.text,
    required this.gradient,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: BorderRadius.circular(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShaderMask(
                shaderCallback: (bounds) => gradient.createShader(bounds),
                child: Icon(icon, size: 16, color: Colors.white),
              ),
              const SizedBox(width: 6),
              ShaderMask(
                shaderCallback: (bounds) => gradient.createShader(bounds),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              height: 1.45,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
