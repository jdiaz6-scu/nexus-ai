import 'package:flutter/foundation.dart';
import 'package:runanywhere/runanywhere.dart';
import 'package:runanywhere_llamacpp/runanywhere_llamacpp.dart';
import 'package:runanywhere_onnx/runanywhere_onnx.dart';

class AppInitializer {
  /// Quick init: SDK + backend + model registration only.
  /// Does NOT download or load models — that happens lazily in each screen.
  static Future<void> initialize() async {
    try {
      await RunAnywhere.initialize();
      debugPrint('SDK: RunAnywhere initialized');

      await LlamaCpp.register();
      debugPrint('SDK: LlamaCpp backend registered');

      await Onnx.register();
      debugPrint('SDK: ONNX backend registered');

      // Register LLM
      LlamaCpp.addModel(
        id: 'smollm2-1.7b-instruct-q4km',
        name: 'SmolLM2 1.7B Instruct Q4_K_M',
        url:
            'https://huggingface.co/HuggingFaceTB/SmolLM2-1.7B-Instruct-GGUF/resolve/main/smollm2-1.7b-instruct-q4_k_m.gguf',
        memoryRequirement: 1200000000,
      );

      // Register STT (Whisper)
      Onnx.addModel(
        id: 'sherpa-onnx-whisper-tiny.en',
        name: 'Whisper Tiny English',
        url:
            'https://github.com/RunanywhereAI/sherpa-onnx/releases/download/runanywhere-models-v1/sherpa-onnx-whisper-tiny.en.tar.gz',
        modality: ModelCategory.speechRecognition,
        memoryRequirement: 75000000,
      );

      // Register TTS (Piper)
      RunAnywhere.registerModel(
        id: 'vits-piper-en_US-lessac-medium',
        name: 'Piper US English',
        url: Uri.parse(
          'https://github.com/RunanywhereAI/sherpa-onnx/releases/download/runanywhere-models-v1/vits-piper-en_US-lessac-medium.tar.gz',
        ),
        framework: InferenceFramework.onnx,
        modality: ModelCategory.speechSynthesis,
        artifactType: ModelArtifactType.tarGzArchive(),
        memoryRequirement: 65000000,
      );

      debugPrint('SDK: All models registered');
    } catch (e) {
      debugPrint('SDK: Initialization failed: $e');
      rethrow;
    }
  }

  /// Ensure a model is downloaded. Returns true when ready.
  static Future<void> ensureDownloaded(
    String modelId, {
    void Function(double)? onProgress,
  }) async {
    final isDownloaded = (await RunAnywhere.availableModels())
        .any((m) => m.id == modelId && m.localPath != null);

    if (!isDownloaded) {
      await for (final progress in RunAnywhere.downloadModel(modelId)) {
        onProgress?.call(progress.percentage);
        if (progress.state.isCompleted) break;
      }
    }
  }

  /// Load STT + TTS in background (call after UI is visible).
  static Future<void> loadVoiceModels({
    void Function(String status, double progress)? onStatus,
  }) async {
    try {
      onStatus?.call('Loading speech recognition...', 0.0);
      await ensureDownloaded('sherpa-onnx-whisper-tiny.en',
          onProgress: (p) => onStatus?.call('Downloading STT...', p));
      await RunAnywhere.loadSTTModel('sherpa-onnx-whisper-tiny.en');
      debugPrint('SDK: STT model loaded');

      onStatus?.call('Loading voice synthesis...', 0.5);
      await ensureDownloaded('vits-piper-en_US-lessac-medium',
          onProgress: (p) => onStatus?.call('Downloading TTS...', p));
      await RunAnywhere.loadTTSVoice('vits-piper-en_US-lessac-medium');
      debugPrint('SDK: TTS voice loaded');

      onStatus?.call('Ready', 1.0);
      debugPrint('SDK: All voice models loaded');
    } catch (e) {
      debugPrint('SDK: Voice model loading failed: $e');
    }
  }
}
