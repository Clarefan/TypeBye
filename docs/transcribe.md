# 选一段录音，生成会议稿

请先安装 [TypeBye 完整版](../README.md#安装)。轻量版不含转写工具。

录音时只需要侧键。会后打开「录音目录」，找到会议开始时间和时长，确认状态为「已备份」。点「打开文件夹」查看文件名。TypeBye 没有自动整场转写或自动发送功能。

## 让 Codex 帮忙

在能访问这台 Mac 的 Codex 会话里，请给出明确的录音日期和时间，例如下面这段话。

> 请在本机 TypeBye 的录音目录中找到今天上午 10 点开始、约 30 分钟的会议。若有多段符合，先让我确认。只对指定文件调用 TypeByeTranscribe，用 --speakers 按声音分组。把文字稿另存为 Markdown，再整理决定、待办、负责人和期限。保留原稿时间戳，无法确认就标「待确认」。不要上传原音或发送消息。

默认备份目录是 `~/Library/Application Support/TypeBye/Recordings/`。如果 TypeBye 没有移到「应用程序」，请一并给出应用路径。命令行工具在 Mac 上运行。若让在线助手读取文字稿，稿件会按助手和工作区的隐私设置处理。

## 选择语种

会后转写默认按片段自动识别。可指定 `--language zh`、`--language en` 或 `--language ja`，分别对应中文、英语和日语。可以和 `--speakers` 一起用。切换界面语言不会影响识别语言。

## 自己运行

以下示例适用于安装到「应用程序」的完整版。从源码构建时，在仓库根目录运行，将工具路径中的 `/Applications/` 换成 `./dist/local/`。把 `录音文件名.opus` 换成实际文件名。输出路径须为尚不存在的 Markdown 文件。

```sh
archive="$HOME/Library/Application Support/TypeBye/Recordings"
tool="/Applications/TypeBye.app/Contents/Helpers/TypeByeTranscribe"
"$tool" "$archive/录音文件名.opus" "$HOME/Documents/会议稿.md" --speakers
```

| 参数 | 输出 |
| --- | --- |
| 不加参数 | 连续文字稿，每段有时间戳 |
| `--speakers` | 自动估计人数，用 A、B 等标记本段录音中的不同声音 |
| `--speakers 3` | 按指定人数分组，支持 2 到 12 人 |

工具仅读取同目录索引中已登记并通过完整性核对的 TypeBye 备份。它不会覆盖已有文字稿。请将导出的稿件放在源码仓库以外的私人目录，避免误提交。说话重叠、背景音和轻声短句都可能造成错分。字母在不同录音之间没有对应关系，不能据此确认身份。工具不建立持久声纹库。
