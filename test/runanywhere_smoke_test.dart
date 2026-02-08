// Standalone smoke test for RunAnywhere package.
// Run with: flutter test test/runanywhere_smoke_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:runanywhere/runanywhere.dart';

void main() {
  test('RunAnywhere package loads and exposes version', () {
    expect(RunAnywhere.version, isNotEmpty);
  });

  test('RunAnywhere is not initialized before init', () {
    expect(RunAnywhere.isSDKInitialized, false);
  });

  test('RunAnywhere exposes isVoiceAgentReady getter', () {
    expect(RunAnywhere.isVoiceAgentReady, isA<bool>());
  });
}
