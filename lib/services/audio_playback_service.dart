import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';

class AudioPlaybackService {
  final AudioPlayer _player = AudioPlayer();
  /// Convert Float32 samples to WAV file and play
  Future<void> playFloat32Audio(Float32List samples, int sampleRate) async {
    // Convert Float32 to Int16
    final int16Data = _convertFloat32ToInt16(samples);

    // Create WAV file
    final wavData = _createWavFile(int16Data, sampleRate);

    // Save to temp file
    final directory = await getTemporaryDirectory();
    final wavPath = '${directory.path}/tts_output_${DateTime.now().millisecondsSinceEpoch}.wav';
    final file = File(wavPath);
    await file.writeAsBytes(wavData);

    // Play using platform audio player
    // Note: Use a package like audioplayers or just_audio for actual playback
    

    await _player.play(DeviceFileSource(wavPath));
  }

  /// Convert Float32 samples to Int16
  Uint8List _convertFloat32ToInt16(Float32List samples) {
    final int16Bytes = ByteData(samples.length * 2);

    for (int i = 0; i < samples.length; i++) {
      // Clamp to [-1, 1] range and scale to Int16
      final clamped = samples[i].clamp(-1.0, 1.0);
      final int16Value = (clamped * 32767).toInt();
      int16Bytes.setInt16(i * 2, int16Value, Endian.little);
    }

    return int16Bytes.buffer.asUint8List();
  }

  /// Create a WAV file from Int16 audio data
  Uint8List _createWavFile(Uint8List audioData, int sampleRate) {
    const channels = 1;
    const bitsPerSample = 16;
    final byteRate = sampleRate * channels * (bitsPerSample ~/ 8);
    final blockAlign = channels * (bitsPerSample ~/ 8);
    final dataSize = audioData.length;
    final fileSize = 36 + dataSize;

    final header = ByteData(44);
    int offset = 0;

    // RIFF header
    header.setUint8(offset++, 0x52); // R
    header.setUint8(offset++, 0x49); // I
    header.setUint8(offset++, 0x46); // F
    header.setUint8(offset++, 0x46); // F
    header.setUint32(offset, fileSize, Endian.little);
    offset += 4;
    header.setUint8(offset++, 0x57); // W
    header.setUint8(offset++, 0x41); // A
    header.setUint8(offset++, 0x56); // V
    header.setUint8(offset++, 0x45); // E

    // fmt subchunk
    header.setUint8(offset++, 0x66); // f
    header.setUint8(offset++, 0x6D); // m
    header.setUint8(offset++, 0x74); // t
    header.setUint8(offset++, 0x20); // space
    header.setUint32(offset, 16, Endian.little); // Subchunk size
    offset += 4;
    header.setUint16(offset, 1, Endian.little); // PCM format
    offset += 2;
    header.setUint16(offset, channels, Endian.little);
    offset += 2;
    header.setUint32(offset, sampleRate, Endian.little);
    offset += 4;
    header.setUint32(offset, byteRate, Endian.little);
    offset += 4;
    header.setUint16(offset, blockAlign, Endian.little);
    offset += 2;
    header.setUint16(offset, bitsPerSample, Endian.little);
    offset += 2;

    // data subchunk
    header.setUint8(offset++, 0x64); // d
    header.setUint8(offset++, 0x61); // a
    header.setUint8(offset++, 0x74); // t
    header.setUint8(offset++, 0x61); // a
    header.setUint32(offset, dataSize, Endian.little);

    // Combine header and audio data
    final result = Uint8List(44 + audioData.length);
    result.setRange(0, 44, header.buffer.asUint8List());
    result.setRange(44, 44 + audioData.length, audioData);

    return result;
  }

  void dispose() {
    _player.dispose();
  }
}