<p align="center">
  <img src="docs/typebye.jpg" width="940" alt="TypeBye for macOS. Tap Fn. Speak. Tap again. The reel-to-reel panel shows recording time, microphone level and backup progress.">
</p>

<p align="center">
  <strong><a href="https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/TypeBye-1.2.1-arm64.dmg">Download for Mac (DMG)</a></strong> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#dictate-on-your-mac">Dictation</a> ·
  <a href="#meetings-and-backups">Meetings</a> ·
  <a href="#中文">中文</a>
</p>

# TypeBye

Clip a **soundcore Work (D3200)** to your collar and dictate into a Mac text field. TypeBye runs Qwen3-ASR 0.6B locally and can back up the recorder’s audio to your Mac.

**No hacking or flashing required.** TypeBye connects over Bluetooth without resetting the recorder or unlinking it from Feishu. We tested dictation and backups on the Feishu edition running firmware **04.92**. Other firmware versions may have different authentication requirements.

**The side button controls recording. Fn controls dictation.** You can dictate a short note while a meeting keeps recording, or record the whole meeting without touching the keyboard.

## Quick start

**[Download TypeBye for Mac · 1.61 GB](https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/TypeBye-1.2.1-arm64.dmg)** · Apple Silicon · macOS 26 or later

The full DMG includes Qwen3-ASR 0.6B, recording backups and a command-line tool for meeting transcripts with optional speaker grouping. No Xcode, Python installation or extra model download is needed. Qwen works directly with the recorder.

[TypeBye Lite · 3.1 MB](https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/TypeBye-Lite-1.2.1-arm64.dmg) supports backups and macOS Dictation. It omits Qwen and the transcription tool. For macOS Dictation or virtual microphone output in either edition, install [BlackHole 2ch](https://existential.audio/blackhole/) separately and select it as the input.

1. Choose one edition. Open the DMG, drag **TypeBye** into **Applications**, then eject the disk image.
2. Open **TypeBye** from Applications. Allow Bluetooth to connect and grant Accessibility access if you want to use Fn. You may need to grant it again after an update.

**First launch.** The app is ad hoc signed and has not been notarized by Apple. If macOS cannot verify the developer, only proceed if you trust the source and the [SHA-256 checksum](https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/SHA256SUMS.txt) matches. Follow [Apple’s instructions](https://support.apple.com/en-us/102445) for **System Settings → Privacy & Security → Open Anyway**. Stop if macOS reports damage or malware.

<details>
<summary>Optional · Build from source</summary>

Building requires macOS 26 or later and Xcode 26 or its Command Line Tools. Local Qwen requires Apple Silicon. The first build downloads about 2 GB of verified dependencies and models. Allow 6 GB of free space for the build and caches.

You can run the commands below or give Codex this prompt on your Mac.

> Help me build and open TypeBye from https://github.com/Clarefan/TypeBye on this Mac. Check the prerequisites first, then follow the README. Walk me through Bluetooth and Accessibility permissions and my first Fn dictation.

```sh
git clone https://github.com/Clarefan/TypeBye.git
cd TypeBye
bash build.sh
open dist/local/TypeBye.app
```

To skip model downloads, run `bash build.sh --system-only` and open `dist/system/TypeBye.app`. For macOS Dictation or wireless mic output to a call, install [BlackHole 2ch](https://existential.audio/blackhole/) and select it as the input. Local Qwen works directly with the recorder.

</details>

## Dictate on your Mac

<p align="center">
  <img src="docs/pair-en.png" width="326" alt="Choose the recorder by its identifying suffix before connecting">
  &nbsp;
  <img src="docs/dictation.gif" width="346" alt="The reels turn as the recorder runs. Tap Fn to switch from ready to dictating, then tap again to transcribe.">
</p>
<p align="center"><sub>Native macOS views rendered with simulated recorder data.</sub></p>

1. **Connect in TypeBye first.** Take the recorder out of its case and place it near your Mac. Allow Bluetooth access, click **Find recorder**, check the device suffix and click **Connect**. If your phone is using the recorder, temporarily turn off Bluetooth on the phone and try again. Leave Bluetooth on your Mac enabled.
2. **Enable Fn.** Give TypeBye Accessibility access under System Settings → Privacy & Security. Rebuilding the app can require a fresh grant. You can leave Fn off for backups alone.
3. **Press the side button.** When the orange light comes on and the panel says **Fn ready**, click in an editable field. Tap <kbd>Fn</kbd>, speak, then tap <kbd>Fn</kbd> again within 120 seconds. Keep the cursor there. Qwen inserts the words without touching the clipboard or pressing Return.
4. **Stop with the side button.** Check that the orange light goes out. The recorder saves audio between dictations, even if you close the app.

If the recorder was already running when you connected, keep recording for one continuous file. To start dictating now, stop with the side button, wait for the light to go out and press it again. This creates a second file.

Use the gear menu for English, Simplified Chinese, Japanese or the system language. Qwen detects speech automatically, or you can choose English, Chinese or Japanese independently. macOS Dictation follows the system keyboard settings.

## Meetings and backups

| Task | What to do |
| --- | --- |
| Record a meeting | Get consent, then press the side button once to start and once to stop. The 120-second limit applies only to Fn dictation. |
| Keep a second copy | Open **Recordings** and enable automatic backup for your device. It starts off. The first sync copies existing recordings. Later syncs pick up new ones after you stop or reconnect. Originals stay on the recorder. |
| Find the audio | Keep the Mac awake until the counts match. Open the folder under **Recordings**. It contains 48 kHz mono Ogg Opus files, a catalog and a verification index. Times are shown in UTC+8. |
| Get a transcript | Choose a verified backup and run [TypeByeTranscribe](docs/english.md#transcribe-one-backup). The local tool writes timestamped Markdown and can group voices within that recording. |

**Privacy.** Store the audio, catalog and index together in a private folder. TypeBye does not upload recordings to Feishu. Its mobile app may sync the originals on reconnection. macOS Dictation and the apps receiving text have their own privacy settings. Share only redacted diagnostics in issues.

[English guide](docs/english.md) · [Build and model details (中文)](Worker/BUILD.md) · [License](LICENSE) · [Credits](NOTICE)

An independent derivative of [BeanMic](https://github.com/forrestchang/beanmic) and [OpenBean](https://github.com/imraywang/openbean). No affiliation with Anker, Feishu or Apple.

---

# 中文

**TypeBye · 跟打字说拜拜。** 把安克 AI 录音豆夹在领口，按一下 Fn，说出想法，再按一下，文字就落在光标处。

**不用自己破解录音豆，也不用刷机、重置或解绑飞书。** TypeBye 已经内置蓝牙连接功能，在 Mac 上装好后就能搜索录音豆。飞书版 soundcore Work（D3200）固件 **04.92** 已实测可听写、可备份。其他固件的认证要求可能不同。

**[下载 Mac 版 DMG](https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/TypeBye-1.2.1-arm64.dmg)** · [安装](#安装) · [第一次使用](#第一次使用) · [会后转录](docs/transcribe.md) · [常见问题](#常见问题) · [English](#typebye)

<p align="center">
  <img src="docs/listening.png" width="346" alt="双盘转动表示录音中，Fn 就绪时可以听写">
  &nbsp;
  <img src="docs/idle.png" width="346" alt="已连接，按录音豆侧键开始录音">
</p>
<p align="center"><sub>用模拟设备数据渲染的 macOS 原生界面。左图正在录音，右图已连接待机。</sub></p>

**侧键控制录音，Fn 控制听写。** 开会时只用侧键就可以录完整场。想顺手记一句话，也能在录音期间用 Fn 输入。

| 想做什么 | 怎么用 |
| --- | --- |
| 口述一句话 | 在录音豆收音时，单按 Fn 开始说话，再按 Fn 填入当前输入框。默认 Qwen3-ASR 0.6B 在 Mac 上运行，无需虚拟声卡。 |
| 录一场会议 | 侧键开始，侧键结束。会议时不需要按 Fn。提前开始的录音也可在停录后备份。 |
| 保留两份原音 | 在「录音目录」中为自己的设备开启自动备份。Mac 从录音豆单向复制录音，保留设备上的原件。 |
| 会后整理 | 明确选定一段备份，再用 [TypeByeTranscribe](docs/transcribe.md) 生成带时间戳的 Markdown 文字稿。可以按声音分组。 |
| 做无线麦克风 | 另装 [BlackHole 2ch](https://existential.audio/blackhole/)，在通话软件中选它作为输入。输出仍选扬声器或耳机。 |

## 安装

**[下载 TypeBye 完整版 · 1.61 GB](https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/TypeBye-1.2.1-arm64.dmg)** · 适用于搭载 Apple 芯片的 Mac，需 macOS 26 或更新版本

完整版内置 Qwen3-ASR 0.6B，支持本地听写和录音备份。会后可用随附的命令行工具转写录音、区分发言人。无需编译、安装 Python 或另外下载模型。用 Qwen 听写无需虚拟声卡。

[下载轻量版 · 3.1 MB](https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/TypeBye-Lite-1.2.1-arm64.dmg)，适合只需备份或使用 macOS 听写的用户。轻量版不含 Qwen 和会后转写工具。无论选择哪个版本，使用 macOS 听写或虚拟麦克风时都需要另装 [BlackHole 2ch](https://existential.audio/blackhole/) 并选它作为输入。

1. 两个版本任选一个。打开 DMG，把 **TypeBye** 拖到「应用程序」，然后推出磁盘映像。
2. 从「应用程序」打开 **TypeBye**，允许蓝牙访问。要用 Fn 听写，再授予「辅助功能」权限。更新后可能需要重新授权。

**首次打开**　应用采用临时签名，尚未通过 Apple 公证。如果 macOS 提示无法验证开发者，请仅在信任来源且核对 [SHA-256 校验值](https://github.com/Clarefan/TypeBye/releases/download/v1.2.1/SHA256SUMS.txt) 一致后，按 [Apple 说明](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」中选择「仍要打开」。如果系统提示应用已损坏或含有恶意软件，请停止安装。

<details>
<summary>可选 · 从源码编译</summary>

编译需要 macOS 26 或更新版本，以及 Xcode 26 或对应的命令行工具。本机 Qwen 听写需要 Apple Silicon。首次构建约需下载 2 GB，预留 6 GB 以上空间给缓存、编译文件和应用。模型、Python 与依赖独立下载并校验，系统 Python 环境保持不变。

可以自己运行下方命令，也可以把这段话发给 Mac 上的 Codex。

> 请帮我在这台 Mac 上编译并打开 TypeBye。先检查安装环境，再按 <https://github.com/Clarefan/TypeBye> 的 README 操作。打开后，带我完成蓝牙和辅助功能授权，试一次 Fn 听写。

```sh
git clone https://github.com/Clarefan/TypeBye.git
cd TypeBye
bash build.sh
open dist/local/TypeBye.app
```

也可以把生成的 `TypeBye.app` 拖到「应用程序」。应用在本机进行临时签名，重新构建后 macOS 可能要求重新授权。只想用系统听写或录音备份，可选 [轻量构建](Worker/BUILD.md)。这里也有依赖来源、版本和构建故障排查。

</details>

## 第一次使用

1. **先在 TypeBye 里连接。** 从充电舱取出录音豆，放在 Mac 旁。打开 TypeBye，允许蓝牙访问，点「搜索录音豆」，核对名称和设备尾号，选中自己的录音豆并点「连接」。如果手机正在占用连接，暂时关闭手机蓝牙再试，Mac 蓝牙保持开启。
2. 想用 Fn 听写，点「打开授权」，在「系统设置 → 隐私与安全性 → 辅助功能」中允许 TypeBye。只备份录音时可关闭 Fn 单键听写。
3. 先连接，再按录音豆侧键。橙灯亮起，双盘开始转动，指针跟随音量摆动。等左侧旋钮显示「Fn 就绪」后，在普通输入框中轻按一次 Fn，松开后说话。再次轻按 Fn，保持光标位置，等待出字。TypeBye 不会按回车或写入剪贴板。
4. 用完后按侧键，确认橙灯熄灭。**Fn 只控制听写。只要设备在录音，两次听写之间的声音也会保存在录音豆上。** 关闭应用或断开蓝牙不会替你停录。

点击右上角齿轮，可将界面设为简体中文、English、日本語或跟随系统。Qwen 听写默认自动识别，也可单独指定中文、英语或日语。macOS 听写语言由系统键盘设置管理。

双盘转动时，录音豆正在录音。右边显示「按 Fn 听写」时，可以边录会议边输入。再次按 Fn 只结束听写，会议录音继续。如果连接前就已开始录音，想用 Fn 请按侧键停录，等橙灯熄灭后再按一次开始新录音。这样会分成两段。需要完整的会议录音时可以继续录到散会。三个旋钮从左到右分别用于开关 Fn 听写、切换模型、打开录音目录。

每次 Fn 听写请在 120 秒内结束，超时会取消这次输入。这个限制不影响硬件录音。想把日常输入和会议分成不同文件，在会议前先停录，再按侧键重新开始。

## 录音和隐私

- **备份默认关闭。** 首次开启会复制这一设备上已有的录音。之后连接和停录时自动检查新增录音。长录音通过蓝牙传输需要一段时间，请保持 Mac 唤醒。中断后可重连或点「立即同步」。
- 在「录音目录 → 打开文件夹」中查看备份。默认目录是 `~/Library/Application Support/TypeBye/Recordings/`，包含单声道 48 kHz Ogg Opus 文件、录音目录和校验索引。时间按北京时间显示。它们是普通本地文件，请保护好 Mac 账户。
- TypeBye 不向飞书上传录音。设备再连手机时，官方应用仍可能同步原音。使用系统听写时，语音处理遵循 macOS 的设置。听写内容进入目标应用后，由该应用处理。
- 使用 Fn 时，应用通过辅助功能检查焦点并向目标输入文字。它在收音时观察修饰键变化并使用系统事件计数排除组合键。切换输入框可能取消听写。请在提交前核对文字。
- 录音前请征得参与者同意。线上会议戴耳机时，录音豆可能只收到你一侧的声音。

## 常见问题

**找不到录音豆**　检查蓝牙权限，暂时断开占用连接的手机或其他 Mac 应用，然后重试。无需解绑、重置或刷机。

**已连接但没有电平**　若录音在连接前已经开始，请在方便停录时再结束这段，然后重新开录。遇到设备拒绝认证时请保留原有绑定。不同固件的支持程度可能不同，本项目不提供提取密钥或绕过认证的步骤。

**输入框没有出字**　等到「Fn 就绪」，确认普通输入框有光标，检查其他工具是否抢占 Fn。在齿轮菜单中可选择逐字输入、应用直送或辅助功能。切换至 macOS 听写时还需选择 BlackHole 2ch 作为听写麦克风。

**备份没完成**　检查「录音目录」的状态和磁盘空间。录音豆空闲后再同步。不要重命名目录内的文件、替换索引或覆盖原件。

## 项目来源

TypeBye 是基于 [BeanMic](https://github.com/forrestchang/beanmic/tree/fee8f220803bfa5254c2f4e2aad4d6b75bca7eeb) 的独立衍生项目。感谢 Jiayuan Zhang、[OpenBean](https://github.com/imraywang/openbean) 作者及贡献者。TypeBye 重做了操作面板、设备选择和录音流程，加入了本地听写、单向备份与离线转录工具，移除了设备录音删除功能。

源码使用 [Apache License 2.0](LICENSE)。原作者署名和变更说明见 [NOTICE](NOTICE)。TypeBye 与安克、飞书、Apple 及其他产品提供方没有官方隶属关系。提交问题时请隐去序列号、账号、蓝牙地址和凭据，请勿附上私人录音或文字稿。
