import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

class AudioRecordingService {
  final AudioRecorder _recorder = AudioRecorder();
  String? _currentRecordingPath;

  /// Check and request microphone permission
  Future<bool> requestPermission() async {
    return await _recorder.hasPermission();
  }

  /// Start recording with Whisper-compatible settings
  Future<void> startRecording() async {
    final hasPermission = await requestPermission();
    if (!hasPermission) {
      throw Exception('Microphone permission denied');
    }

    final directory = await getTemporaryDirectory();
    _currentRecordingPath = '${directory.path}/recording_${DateTime.now().millisecondsSinceEpoch}.wav';

    // Configure for Whisper: 16kHz, mono, PCM16
    await _recorder.start(
      RecordConfig(
        encoder: AudioEncoder.pcm16bits,  // 16-bit PCM
        sampleRate: 16000,                 // 16kHz required by Whisper
        numChannels: 1,                     // Mono
        bitRate: 256000,
      ),
      path: _currentRecordingPath!,
    );

    debugPrint('Recording started: $_currentRecordingPath');
  }

  /// Stop recording and return the audio bytes
  Future<Uint8List?> stopRecording() async {
    final path = await _recorder.stop();

    if (path == null || path.isEmpty) {
      debugPrint('Recording stopped but no file created');
      return null;
    }

    final file = File(path);
    if (await file.exists()) {
      final bytes = await file.readAsBytes();
      debugPrint('Recording stopped: ${bytes.length} bytes');

      // Clean up temp file
      await file.delete();

      return bytes;
    }

    return null;
  }

  /// Check if currently recording
  Future<bool> isRecording() async {
    return await _recorder.isRecording();
  }

  /// Dispose of resources
  void dispose() {
    _recorder.dispose();
  }
}