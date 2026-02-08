import 'package:flutter/foundation.dart';
import 'package:runanywhere/runanywhere.dart';

class ModelService extends ChangeNotifier {
  double _downloadProgress = 0.0;
  bool _isDownloading = false;
  bool _isModelLoaded = false;
  String? _error;

  double get downloadProgress => _downloadProgress;
  bool get isDownloading => _isDownloading;
  bool get isModelLoaded => _isModelLoaded;
  String? get error => _error;

  Future<void> downloadAndLoadModel(String modelId) async {
    _isDownloading = true;
    _error = null;
    notifyListeners();

    try {
      // Check if already downloaded
      final isDownloaded = (await RunAnywhere.availableModels()).any((m) => m.id == modelId && m.localPath != null);

      if (!isDownloaded) {
        // Download with progress tracking
        await for (final progress in RunAnywhere.downloadModel(modelId)) {
          _downloadProgress = progress.percentage;
          notifyListeners();

          debugPrint('Download: ${(_downloadProgress * 100).toStringAsFixed(1)}%');

          if (progress.state.isCompleted) break;
        }
      }

      // Load into memory
      await RunAnywhere.loadModel(modelId);

      _isModelLoaded = true;
      _isDownloading = false;
      notifyListeners();

      debugPrint('Model loaded successfully');
    } catch (e) {
      _error = e.toString();
      _isDownloading = false;
      notifyListeners();
      debugPrint('Model error: $e');
    }
  }
}