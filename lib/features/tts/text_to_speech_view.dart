import 'package:flutter/material.dart';
import 'package:runanywhere/runanywhere.dart';
import '../../app/theme.dart';
import '../../services/audio_playback_service.dart';

class TextToSpeechView extends StatefulWidget {
  const TextToSpeechView({super.key});

  @override
  State<TextToSpeechView> createState() => _TextToSpeechViewState();
}

class _TextToSpeechViewState extends State<TextToSpeechView>
    with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController(
    text: 'Hello! This is text-to-speech running entirely on your device.',
  );
  final AudioPlaybackService _audioService = AudioPlaybackService();

  bool _isSynthesizing = false;
  bool _isModelLoaded = false;
  double _downloadProgress = 0.0;
  double _speechRate = 1.0;
  double _pitch = 1.0;

  late AnimationController _speakAnim;

  @override
  void initState() {
    super.initState();
    _speakAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _loadModel();
  }

  Future<void> _loadModel() async {
    const modelId = 'vits-piper-en_US-lessac-medium';

    final isDownloaded = (await RunAnywhere.availableModels())
        .any((m) => m.id == modelId && m.localPath != null);

    if (!isDownloaded) {
      await for (final progress in RunAnywhere.downloadModel(modelId)) {
        if (!mounted) return;
        setState(() => _downloadProgress = progress.percentage);
        if (progress.state.isCompleted) break;
      }
    }

    await RunAnywhere.loadTTSVoice(modelId);
    if (!mounted) return;
    setState(() => _isModelLoaded = true);
  }

  Future<void> _synthesizeAndPlay() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSynthesizing) return;

    setState(() => _isSynthesizing = true);
    _speakAnim.repeat(reverse: true);

    try {
      final result = await RunAnywhere.synthesize(
        text,
        rate: _speechRate,
        pitch: _pitch,
        volume: 1.0,
      );
      if (!mounted) return;

      debugPrint(
        'Synthesized: ${(result.durationMs / 1000.0).toStringAsFixed(2)}s, '
        '${result.sampleRate}Hz',
      );

      await _audioService.playFloat32Audio(result.samples, result.sampleRate);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('TTS Error: $e')),
      );
    } finally {
      if (mounted) {
        _speakAnim.stop();
        _speakAnim.value = 0;
        setState(() => _isSynthesizing = false);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _audioService.dispose();
    _speakAnim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(title: const Text('Text to Speech')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isModelLoaded) ...[
                const SizedBox(height: 8),
                GlassContainer(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Column(
                    children: [
                      const Text('Downloading voice model...',
                          style: TextStyle(
                              color: AppTheme.textSecondary, fontSize: 13)),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                            value: _downloadProgress, minHeight: 4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Text input
              GlassContainer(
                padding: const EdgeInsets.all(4),
                borderRadius: BorderRadius.circular(20),
                child: TextField(
                  controller: _controller,
                  maxLines: 5,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppTheme.textPrimary,
                    height: 1.5,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Type something to hear it spoken...',
                    hintStyle: const TextStyle(color: AppTheme.textSecondary),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: Colors.transparent,
                    contentPadding: const EdgeInsets.all(16),
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // Speed
              _GlassSlider(
                icon: Icons.speed_rounded,
                label: 'Speed',
                value: _speechRate,
                display: '${_speechRate.toStringAsFixed(1)}x',
                min: 0.5,
                max: 2.0,
                divisions: 15,
                onChanged: (v) => setState(() => _speechRate = v),
              ),

              const SizedBox(height: 16),

              // Pitch
              _GlassSlider(
                icon: Icons.tune_rounded,
                label: 'Pitch',
                value: _pitch,
                display: _pitch.toStringAsFixed(1),
                min: 0.5,
                max: 1.5,
                divisions: 10,
                onChanged: (v) => setState(() => _pitch = v),
              ),

              const Spacer(),

              // Speaker visualizer
              if (_isSynthesizing)
                Center(
                  child: AnimatedBuilder(
                    animation: _speakAnim,
                    builder: (context, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(7, (i) {
                        final h = 8.0 +
                            22 *
                                (((_speakAnim.value + i * 0.12) % 1.0) * 0.7 +
                                    0.3);
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 80),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          width: 4,
                          height: h,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: AppTheme.accentGradient,
                          ),
                        );
                      }),
                    ),
                  ),
                ),

              if (_isSynthesizing) const SizedBox(height: 20),

              // Speak button
              SizedBox(
                width: double.infinity,
                child: GestureDetector(
                  onTap: _isModelLoaded && !_isSynthesizing
                      ? _synthesizeAndPlay
                      : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      gradient: _isModelLoaded && !_isSynthesizing
                          ? AppTheme.accentGradient
                          : null,
                      color: _isModelLoaded && !_isSynthesizing
                          ? null
                          : AppTheme.dividerColor,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: _isModelLoaded && !_isSynthesizing
                          ? [
                              BoxShadow(
                                color: AppTheme.accent.withValues(alpha: 0.3),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : [],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _isSynthesizing
                              ? Icons.hourglass_bottom_rounded
                              : Icons.graphic_eq_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _isSynthesizing ? 'Synthesizing...' : 'Speak',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassSlider extends StatelessWidget {
  final IconData icon;
  final String label;
  final String display;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  const _GlassSlider({
    required this.icon,
    required this.label,
    required this.display,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      borderRadius: BorderRadius.circular(16),
      blur: 10,
      child: Column(
        children: [
          Row(
            children: [
              ShaderMask(
                shaderCallback: (bounds) =>
                    AppTheme.shimmerGradient.createShader(bounds),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  display,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
