# TypeBye

**Tap Fn, speak, tap again.** TypeBye turns a soundcore Work recorder (D3200) into a dictation device for your Mac. Record a meeting with the physical side button and choose later whether to transcribe it. Use the gear icon to choose English, Japanese, Simplified Chinese or the system language. Qwen detects the spoken language by default. You can also choose Chinese, English or Japanese independently of the interface.

[中文说明](../README.md) · [Build details](../Worker/BUILD.md) · [Transcription CLI](transcribe.md)

## Build on your Mac

Use an Apple Silicon Mac on macOS 26 or later with Xcode 26 or its command line tools. This is a source release. The first build downloads about 2 GB of pinned assets with SHA-256 verification. Allow at least 6 GB for downloads, compilation and the app.

```sh
git clone https://github.com/Clarefan/TypeBye.git
cd TypeBye
bash build.sh
open dist/local/TypeBye.app
```

The default build runs Qwen3-ASR 0.6B on your Mac. It includes a separate transcription helper with optional speaker grouping. To skip all model downloads, run `bash build.sh --system-only` and open `dist/system/TypeBye.app`. For macOS Dictation or virtual microphone output, install [BlackHole 2ch](https://existential.audio/blackhole/) and select it as the input. Local Qwen dictation works directly from the recorder.

## Use

1. Allow Bluetooth access, search for your recorder and select it. Disconnect any other app currently using the device. Firmware compatibility varies.
2. For dictation, authorize Accessibility, connect first, then start the recorder using its side button. Focus an editable field, tap Fn, speak and tap Fn again within 120 seconds. Keep the same field focused. Qwen inserts the result without using the clipboard or submitting the text.
3. For meetings, use the side button. When the panel says “Fn to dictate”, you can dictate without interrupting the recording. Connect before starting the recording if you plan to dictate. If you connected mid-recording, stop with the side button, wait for the orange light to go out, then press it again to begin a new recording with Fn available. This creates two files. You can keep recording without dictation to preserve one continuous file. **The device continues recording between Fn taps.** Press the side button to stop and check that the orange light goes out. Disconnecting the app does not stop hardware recording.
4. For one-way backup, open the recording directory and enable automatic backup for your device. This copies existing and future recordings. Keep the computer awake and connected until the count is complete. Files are stored under `~/Library/Application Support/TypeBye/Recordings/` as ordinary Ogg Opus files. The time display uses China Standard Time (UTC+8).

For a verified backup, run `dist/local/TypeBye.app/Contents/Helpers/TypeByeTranscribe "/absolute/path/to/recording.opus" "$HOME/Documents/notes.md" --speakers`. Add `--language en`, `--language ja` or `--language zh` to specify the spoken language. The default is `auto`. Keep the original file next to its index. Use a new output path. Labels such as A and B are estimates within one recording. They do not identify people.

Ask participants for consent before recording. TypeBye does not upload recordings to Feishu. The official mobile app may sync recordings when it reconnects. System dictation and any app receiving the text have their own privacy settings.

Derived from [BeanMic](https://github.com/forrestchang/beanmic) and [OpenBean](https://github.com/imraywang/openbean). See [LICENSE](../LICENSE) and [NOTICE](../NOTICE) for licensing and credits.
