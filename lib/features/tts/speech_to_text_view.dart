import 'package:flutter/material.dart';
import 'package:runanywhere/runanywhere.dart';
import '../../app/theme.dart';
import '../../services/audio_recording_service.dart';

class SpeechToTextView extends StatefulWidget {
  const SpeechToTextView({super.key});

  @override
  State<SpeechToTextView> createState() => _SpeechToTextViewState();
}

class _SpeechToTextViewState extends State<SpeechToTextView>
    with TickerProviderStateMixin {
  final AudioRecordingService _audioService = AudioRecordingService();

  bool _isRecording = false;
  bool _isTranscribing = false;
  bool _isModelLoaded = false;
  String _transcription = '';
  double _downloadProgress = 0.0;

  late AnimationController _waveCtrl;
  late AnimationController _ringCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _ringCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _loadModel();
  }

  Future<void> _loadModel() async {
    const modelId = 'sherpa-onnx-whisper-tiny.en';

    final isDownloaded = (await RunAnywhere.availableModels())
        .any((m) => m.id == modelId && m.localPath != null);

    if (!isDownloaded) {
      await for (final progress in RunAnywhere.downloadModel(modelId)) {
        if (!mounted) return;
        setState(() => _downloadProgress = progress.percentage);
        if (progress.state.isCompleted) break;
      }
    }

    await RunAnywhere.loadSTTModel(modelId);
    if (!mounted) return;
    setState(() => _isModelLoaded = true);
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopAndTranscribe();
    } else {
      await _startRecording();
    }
  }

  Future<void> _startRecording() async {
    try {
      await _audioService.startRecording();
      if (!mounted) return;
      setState(() {
        _isRecording = true;
        _transcription = '';
      });
      _waveCtrl.repeat();
      _ringCtrl.repeat();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start recording: $e')),
      );
    }
  }

  Future<void> _stopAndTranscribe() async {
    _waveCtrl.stop();
    _ringCtrl.stop();
    setState(() {
      _isRecording = false;
      _isTranscribing = true;
    });

    try {
      final audioBytes = await _audioService.stopRecording();
      if (!mounted) return;

      if (audioBytes != null && audioBytes.isNotEmpty) {
        final text = await RunAnywhere.transcribe(audioBytes);
        if (!mounted) return;
        setState(() => _transcription = text);
      } else {
        setState(() => _transcription = 'No audio recorded');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _transcription = 'Error: $e');
    } finally {
      if (mounted) setState(() => _isTranscribing = false);
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _ringCtrl.dispose();
    _audioService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppBar(title: const Text('Speech to Text')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            children: [
              if (!_isModelLoaded) ...[
                const SizedBox(height: 8),
                GlassContainer(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Column(
                    children: [
                      const Text('Downloading STT model...',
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
              ],

              const SizedBox(height: 16),

              // Transcription card
              Expanded(
                child: GlassContainer(
                  padding: const EdgeInsets.all(20),
                  borderRadius: BorderRadius.circular(24),
                  child: SizedBox(
                    width: double.infinity,
                    child: SingleChildScrollView(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Text(
                          _transcription.isEmpty
                              ? (_isRecording
                                  ? 'Listening...'
                                  : 'Tap the mic to start')
                              : _transcription,
                          key: ValueKey(_transcription.isEmpty),
                          style: TextStyle(
                            fontSize: _transcription.isEmpty ? 16 : 18,
                            height: 1.5,
                            fontWeight: _transcription.isEmpty
                                ? FontWeight.w400
                                : FontWeight.w500,
                            color: _transcription.isEmpty
                                ? AppTheme.textSecondary
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // Mic button with rings
              SizedBox(
                height: 160,
                child: Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Expanding rings
                      if (_isRecording)
                        AnimatedBuilder(
                          animation: _ringCtrl,
                          builder: (context, _) => _buildRings(),
                        ),
                      // Button
                      GestureDetector(
                        onTap: _isModelLoaded && !_isTranscribing
                            ? _toggleRecording
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          width: _isRecording ? 90 : 80,
                          height: _isRecording ? 90 : 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: !_isModelLoaded
                                ? null
                                : _isRecording
                                    ? AppTheme.dangerGradient
                                    : AppTheme.primaryGradient,
                            color: _isModelLoaded
                                ? null
                                : AppTheme.dividerColor,
                            boxShadow: _isModelLoaded
                                ? [
                                    BoxShadow(
                                      color: (_isRecording
                                              ? AppTheme.error
                                              : AppTheme.primary)
                                          .withValues(alpha: 0.4),
                                      blurRadius: 24,
                                      spreadRadius: 2,
                                    ),
                                  ]
                                : [],
                          ),
                          child: Icon(
                            _isRecording
                                ? Icons.stop_rounded
                                : Icons.mic_rounded,
                            size: 38,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Status
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _isTranscribing
                    ? Row(
                        key: const ValueKey('transcribing'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: AppTheme.accent),
                          ),
                          const SizedBox(width: 8),
                          const Text('Transcribing...',
                              style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 13)),
                        ],
                      )
                    : Text(
                        _isRecording
                            ? 'Listening... tap to stop'
                            : 'Tap to record',
                        key: ValueKey(_isRecording),
                        style: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 13),
                      ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRings() {
    return Stack(
      alignment: Alignment.center,
      children: List.generate(3, (i) {
        final delay = i * 0.33;
        final t = ((_ringCtrl.value + delay) % 1.0);
        return Container(
          width: 80 + 60 * t,
          height: 80 + 60 * t,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppTheme.error.withValues(alpha: (1 - t) * 0.3),
              width: 2,
            ),
          ),
        );
      }),
    );
  }
}
