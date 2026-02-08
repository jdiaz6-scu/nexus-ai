# Nexus AI

**Private, on-device AI that runs on your phone—no cloud, no compromise.**

Chat with an LLM, speak to text, text to speech, and talk to a full voice assistant—all running locally on your iPhone. Your conversations never touch a server.

---

## Built with RunAnywhere

This app is powered by **[RunAnywhere](https://github.com/RunanywhereAI/runanywhere-sdks)**. RunAnywhere lets you run LLMs, speech-to-text, text-to-speech, and voice agents entirely on-device—production-ready SDKs for iOS, Android, and edge.

- **GitHub:** [RunAnywhere SDKs](https://github.com/RunanywhereAI/runanywhere-sdks)  
- **Docs:** [docs.runanywhere.ai](https://docs.runanywhere.ai/)  
- **Site:** [runanywhere.ai](https://www.runanywhere.ai/)

---

## What’s inside

- **Chat** — SmolLM2-1.7B-Instruct runs on-device. Type, get answers. No data leaves your phone.
- **Speech-to-Text** — Whisper Tiny. Tap the mic, speak, see your words. Perfect for notes and commands.
- **Text-to-Speech** — Piper voice. Type anything and hear it spoken in natural, on-device synthesis.
- **Voice Assistant** — Full pipeline: speak → transcribe → LLM → speak back. Tap to talk, get a spoken reply. Multi-turn conversation, all local.
- **UI** — Gradient “Nexus” theme, glassmorphism cards, and an animated orb on the voice screen. Built to feel fast and modern.
- **Privacy-first** — Everything runs locally. Your conversations never touch a server.

---

## Tech stack

Flutter for the app; [RunAnywhere](https://github.com/RunanywhereAI/runanywhere-sdks) (`runanywhere`, `runanywhere_llamacpp`, `runanywhere_onnx`) for on-device LLM, STT, and TTS. Models: **SmolLM2-1.7B-Instruct** (LLM), **Whisper Tiny** (STT), **Piper** (TTS).

---

## Getting started

**Prerequisites:** Flutter SDK, Xcode (for iOS), and a device or simulator.

```bash
git clone https://github.com/YOUR_USERNAME/YOUR_REPO_NAME.git
cd local_ai_playground
flutter pub get
flutter run
```

Pick your device with `flutter devices`, then e.g. `flutter run -d <device_id>`.

**First run:** The app downloads STT, TTS, and LLM models once (Whisper ~75MB, Piper ~65MB, SmolLM2-1.7B ~1GB). After that, everything runs offline. On iOS, allow microphone access when prompted for speech and voice assistant features.

---

## License

MIT. See [LICENSE](LICENSE) for details.
