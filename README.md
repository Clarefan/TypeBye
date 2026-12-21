<p align="center">
  <img src="docs/icon.png" width="112" alt="TypeBye，带橙色录音灯的 fn 键">
</p>
<h1 align="center">TypeBye</h1>
<p align="center"><strong>说完，按一下 Fn。文字就落在光标处。</strong></p>
<p align="center">安克 AI 录音豆 · Mac 本地听写 · 录音备份</p>
<p align="center"><a href="#安装">安装</a>　·　<a href="#第一次使用">第一次使用</a>　·　<a href="docs/transcribe.md">会后转录</a>　·　<a href="docs/english.md">English</a></p>

<p align="center">
  <img src="docs/listening.png" width="355" alt="TypeBye 收音时的双盘、指针电平表和居中计时器">
  <img src="docs/pair.png" width="355" alt="TypeBye 连接面板，核对设备尾号后连接">
</p>
<p align="center"><sub>用模拟设备和音量数据渲染的界面预览</sub></p>

TypeBye 把 soundcore Work（D3200，含安克 AI 录音豆飞书版）接到 Mac。把它夹在领口，点进编辑器、聊天框或文档，就能用语音输入。开会时按侧键录音，散会再按一次，稍后再决定哪段需要文字稿。

| 想做什么 | 怎么用 |
| --- | --- |
| 口述一句话 | 在录音豆收音时，单按 Fn 开始说话，再按 Fn 填入当前输入框。默认 Qwen3-ASR 0.6B 在 Mac 上运行，无需虚拟声卡。 |
| 录一场会议 | 侧键开始，侧键结束。会议时不需要按 Fn。提前开始的录音也可在停录后备份。 |
| 保留两份原音 | 在「录音目录」中为自己的设备开启自动备份。Mac 从录音豆单向复制录音，保留设备上的原件。 |
| 会后整理 | 明确选定一段备份，再用 [TypeByeTranscribe](docs/transcribe.md) 生成带时间戳的 Markdown 文字稿。可以按声音分组。 |
| 做无线麦克风 | 另装 [BlackHole 2ch](https://existential.audio/blackhole/)，在通话软件中选它作为输入。输出仍选扬声器或耳机。 |

## 安装

推荐 Apple Silicon Mac、macOS 26 或更新版本、Xcode 26 或对应的命令行工具。点击右上角齿轮，可将界面设为简体中文、English、日本語或跟随系统。Qwen 听写默认自动识别，也可单独指定中文、英语或日语。macOS 听写语言由系统键盘设置管理。

这是源码发行版。首次构建约需下载 2 GB，预留 6 GB 以上空间给缓存、编译文件和应用。模型、Python 与依赖独立下载并校验，系统 Python 环境保持不变。

```sh
git clone https://github.com/Clarefan/TypeBye.git
cd TypeBye
bash build.sh
open dist/local/TypeBye.app
```

也可以把生成的 `TypeBye.app` 拖到「应用程序」。应用在本机进行临时签名，重新构建后 macOS 可能要求重新授权。只想用系统听写或录音备份，可选 [轻量构建](Worker/BUILD.md)。这里也有依赖来源、版本和构建故障排查。

## 第一次使用

1. 取出录音豆，放到 Mac 旁。打开 TypeBye，允许蓝牙访问。点「搜索录音豆」，核对名称和设备尾号。找到多台时，选择自己的录音豆，再点「连接」。同一时间只让一个应用连接录音豆。
2. 想用 Fn 听写，点「打开授权」，在「系统设置 → 隐私与安全性 → 辅助功能」中允许 TypeBye。只备份录音时可关闭 Fn 单键听写。
3. 先连接，再按录音豆侧键。橙灯亮起，双盘开始转动，指针跟随音量摆动。等左侧旋钮显示「Fn 就绪」后，在普通输入框中轻按一次 Fn，松开后说话。再次轻按 Fn，保持光标位置，等待出字。TypeBye 不会按回车或写入剪贴板。
4. 用完后按侧键，确认橙灯熄灭。**Fn 只控制听写。只要设备在录音，两次听写之间的声音也会保存在录音豆上。** 关闭应用或断开蓝牙不会替你停录。

双盘转动时，录音豆正在录音。右边显示「按 Fn 听写」时，可以边录会议边输入。再次按 Fn 只结束听写，会议录音继续。如果连接前就已开始录音，会显示「Fn 暂不可用」，可以继续录到散会，停录后再备份。三个旋钮从左到右分别用于开关 Fn 听写、切换模型、打开录音目录。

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

<details>
<summary>查看连接前和待机状态</summary>

<img src="docs/pair.png" width="330" alt="搜索录音豆"> <img src="docs/idle.png" width="330" alt="连接成功，等待按侧键开始">

</details>

## 项目来源

TypeBye 是基于 [BeanMic](https://github.com/forrestchang/beanmic/tree/fee8f220803bfa5254c2f4e2aad4d6b75bca7eeb) 的独立衍生项目。感谢 Jiayuan Zhang、[OpenBean](https://github.com/imraywang/openbean) 作者及贡献者。TypeBye 重做了操作面板、设备选择和录音流程，加入了本地听写、单向备份与离线转录工具，移除了设备录音删除功能。

源码使用 [Apache License 2.0](LICENSE)。原作者署名和变更说明见 [NOTICE](NOTICE)。TypeBye 与安克、飞书、Apple 及其他产品提供方没有官方隶属关系。提交问题时请隐去序列号、账号、蓝牙地址和凭据，请勿附上私人录音或文字稿。
