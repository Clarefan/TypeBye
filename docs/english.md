# TypeBye for Mac

[Home](../README.md) · [中文](../README.md#中文)

**Tap Fn, speak, tap again.** TypeBye turns a soundcore Work recorder (D3200) into a dictation device for your Mac. Record a meeting with the physical side button and choose later whether to transcribe it. Use the gear icon to choose English, Japanese, Simplified Chinese or the system language. Qwen detects the spoken language by default. You can also choose Chinese, English or Japanese independently of the interface.

[Build details](../Worker/BUILD.md) · [Transcription CLI](transcribe.md)

[Download and install TypeBye for Apple Silicon](../README.md#quick-start) on macOS 26 or later. Choose the full DMG for local Qwen dictation and meeting transcripts.

## Build on your Mac (optional)

Use macOS 26 or later with Xcode 26 or its Command Line Tools. The default Qwen build requires Apple Silicon. The first build downloads about 2 GB of pinned assets with SHA-256 verification. Allow at least 6 GB for downloads, compilation and the app.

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

## Transcribe one backup

Use the full version in Applications. For a source build, replace `/Applications/` with `./dist/local/` from the repository root. Substitute the filename shown in **Recordings**. Use a new output file outside the source tree. The helper checks the backup against its index before transcription.

```sh
archive="$HOME/Library/Application Support/TypeBye/Recordings"
tool="/Applications/TypeBye.app/Contents/Helpers/TypeByeTranscribe"
"$tool" "$archive/your-recording.opus" "$HOME/Documents/meeting.md" --speakers
```

- Omit `--speakers` for a timestamped transcript without speaker labels.
- Use `--speakers` to estimate the number of speakers, or `--speakers 3` to specify a count between 2 and 12. Letters group similar voices within a single file. Overlap and background noise can cause mistakes. The helper does not identify people.
- Add `--language en`, `--language ja` or `--language zh` to set the spoken language. The default is `auto`.

## Troubleshooting

- **No levels.** Connect before starting a new recording. Some firmware versions require an existing authorized pairing. Keep the original pairing intact.
- **No text.** Focus a regular text field, check for other Fn shortcuts and review Accessibility access for the current build. If a stale permission remains after rebuilding, remove only the old TypeBye entry and add the current app.
- **Backup interrupted.** Stop recording when ready, reconnect and retry. Keep the original filenames and index together.

Ask participants for consent before recording. TypeBye does not upload recordings to Feishu. The official mobile app may sync recordings when it reconnects. System dictation and any app receiving the text have their own privacy settings.

Derived from [BeanMic](https://github.com/forrestchang/beanmic) and [OpenBean](https://github.com/imraywang/openbean). See [LICENSE](../LICENSE) and [NOTICE](../NOTICE) for licensing and credits.
