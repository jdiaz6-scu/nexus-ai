import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:runanywhere/runanywhere.dart';
import '../../../services/audio_recording_service.dart';
import '../../../services/audio_playback_service.dart';

enum PipelineState {
  idle,
  listening,
  transcribing,
  thinking,
  speaking,
}

class VoicePipeline extends ChangeNotifier {
  final AudioRecordingService _audioService = AudioRecordingService();
  final AudioPlaybackService _playbackService = AudioPlaybackService();

  PipelineState _state = PipelineState.idle;
  String _transcribedText = '';
  String _responseText = '';
  String? _errorMessage;
  Timer? _silenceTimer;
  bool _disposed = false;

  // Conversation history for multi-turn
  final List<_Turn> _history = [];

  PipelineState get state => _state;
  String get transcribedText => _transcribedText;
  String get responseText => _responseText;
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    if (_disposed || _state != PipelineState.idle) return;

    if (!_isReady()) {
      _errorMessage = 'Models not loaded. Please wait for initialization.';
      _safeNotify();
      return;
    }

    _state = PipelineState.listening;
    _transcribedText = '';
    _responseText = '';
    _errorMessage = null;
    _safeNotify();

    try {
      await _audioService.startRecording();
      if (_disposed) return;
      // No auto-silence — the user taps stop manually for reliability
    } catch (e) {
      if (_disposed) return;
      _errorMessage = e.toString();
      _state = PipelineState.idle;
      _safeNotify();
    }
  }

  Future<void> stopManually() async {
    if (_disposed || _state != PipelineState.listening) return;
    _silenceTimer?.cancel();
    await _processRecording();
  }

  Future<void> _processRecording() async {
    if (_disposed || _state != PipelineState.listening) return;

    // --- Phase 1: Transcribe ---
    _state = PipelineState.transcribing;
    _safeNotify();

    try {
      final audioData = await _audioService.stopRecording();
      if (_disposed) return;

      if (audioData == null || audioData.isEmpty) {
        _errorMessage = 'No audio captured. Try again.';
        _state = PipelineState.idle;
        _safeNotify();
        return;
      }

      final text = await RunAnywhere.transcribe(audioData);
      if (_disposed) return;

      _transcribedText = text;
      _safeNotify();

      if (text.trim().isEmpty) {
        _errorMessage = 'Could not understand speech. Try again.';
        _state = PipelineState.idle;
        _safeNotify();
        return;
      }

      // --- Phase 2: Generate LLM response ---
      _state = PipelineState.thinking;
      _safeNotify();

      _history.add(_Turn(role: 'user', text: text.trim()));

      // Build multi-turn prompt for the instruct model
      final promptBuf = StringBuffer()
        ..writeln(
            'You are a helpful, concise voice assistant. '
            'Answer in 1-3 short sentences. Be natural and friendly.')
        ..writeln();
      for (final turn in _history) {
        promptBuf.writeln('${turn.role == 'user' ? 'User' : 'Assistant'}: ${turn.text}');
      }
      promptBuf.write('Assistant:');

      final options = LLMGenerationOptions(
        maxTokens: 150,
        temperature: 0.7,
      );

      final streamResult =
          await RunAnywhere.generateStream(promptBuf.toString(), options: options);
      if (_disposed) return;

      String response = '';
      await for (final token in streamResult.stream) {
        if (_disposed) return;
        response += token;
        _responseText = response;
        _safeNotify();
      }

      if (_disposed) return;
      _history.add(_Turn(role: 'assistant', text: response.trim()));

      // Keep history short to avoid context overflows
      if (_history.length > 10) {
        _history.removeRange(0, _history.length - 10);
      }

      // --- Phase 3: Speak the response ---
      _state = PipelineState.speaking;
      _safeNotify();

      final ttsResult = await RunAnywhere.synthesize(
        response.trim(),
        rate: 1.0,
        pitch: 1.0,
        volume: 1.0,
      );
      if (_disposed) return;

      await _playbackService.playFloat32Audio(
        ttsResult.samples,
        ttsResult.sampleRate,
      );
      if (_disposed) return;

      // Wait for audio to finish
      await Future.delayed(Duration(
        milliseconds: ttsResult.durationMs + 500,
      ));
    } catch (e) {
      if (_disposed) return;
      debugPrint('Pipeline error: $e');
      _errorMessage = e.toString();
    }

    if (_disposed) return;
    _state = PipelineState.idle;
    _safeNotify();
  }

  bool _isReady() {
    return RunAnywhere.isModelLoaded &&
        RunAnywhere.isSTTModelLoaded &&
        RunAnywhere.isTTSVoiceLoaded;
  }

  @override
  void dispose() {
    _disposed = true;
    _silenceTimer?.cancel();
    _audioService.dispose();
    _playbackService.dispose();
    super.dispose();
  }
}

class _Turn {
  final String role;
  final String text;
  _Turn({required this.role, required this.text});
}
