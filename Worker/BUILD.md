# TypeBye 构建说明

需要 macOS 26 或更新版本、Swift 编译器及 macOS SDK。推荐 Apple Silicon。可以用 `xcode-select --install` 安装 Apple 的命令行工具。在项目根目录运行以下命令。

| 用途 | 命令 | 产物 |
| --- | --- | --- |
| 默认构建，含 Qwen 和离线转录工具 | `bash build.sh` | `dist/local/TypeBye.app` |
| 仅使用 macOS 听写、备份和虚拟麦克风 | `bash build.sh --system-only` | `dist/system/TypeBye.app` |

两种构建都会先运行 Swift 测试，再在本机签名。只运行一个版本。系统听写需要在「键盘 → 听写」开启，安装 [BlackHole 2ch](https://existential.audio/blackhole/) 并选择它作为听写输入。默认版用 Qwen 时无需声卡驱动。虚拟麦克风输出、Fn 听写、Mac 备份三者可分开使用。

## 模型和依赖

默认脚本通过系统自带的 curl 下载 [清单中的文件](assets.json)，逐个验证 SHA-256 后才写入构建产物。首次约需 2 GB 下载。下载缓存放在仓库的 `.build/typebye-cache` 下，之后重新构建会复用校验通过的文件。临时目录和上一个构建版本也位于 `.build`。如果空间不足，可在退出构建后清理本项目的编译缓存，再重新构建。录音目录位于用户的 Application Support 下。

- [Qwen3-ASR 0.6B](https://huggingface.co/Qwen/Qwen3-ASR-0.6B/tree/5eb144179a02acc5e5ba31e748d22b0cf3e303b0)，使用 [mlx-qwen3-asr](https://pypi.org/project/mlx-qwen3-asr/) 和 [MLX](https://github.com/ml-explore/mlx) 在 Apple Silicon 上推理。默认自动识别语种，也可指定中文、英语或日语。常用词可在 [qwen.py](qwen.py) 的 VOCAB 中修改，再重新构建。
- [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)、[pyannote 分段模型](https://github.com/k2-fsa/sherpa-onnx/releases/tag/speaker-segmentation-models) 和 [3D-Speaker ERes2Net](https://github.com/k2-fsa/sherpa-onnx/releases/tag/speaker-recongition-models) 用于按声音分组。只在调用本地工具并指定 `--speakers` 时运行。
- [Astral 的独立 CPython 3.12 构建](https://github.com/astral-sh/python-build-standalone)、NumPy、regex、packaging 及其余依赖使用固定版本。Python 从应用内启动，默认使用独立模式，不需要激活虚拟环境。

源码包不包含这些第三方二进制文件。分发自行编译的应用前，请核对各依赖和模型的许可、署名及 macOS 签名要求。

## 故障排查

- 若遇到校验失败，先确认 GitHub、PyPI 和 Hugging Face 是否可访问。重新运行构建会重试未通过的文件。请不要关闭校验。
- 已有自己信任的完整运行环境时，可设置 `TYPEBYE_RUNTIME` 为该构建中 `Contents/Resources/QwenRuntime` 的绝对路径。此选项直接复制运行环境，跳过清单下载及完整性核对，供本地开发使用。
- 只运行 Swift 测试可用 `swift test -c release`。可选的两个模型测试需要设置 `TYPEBYE_TEST_RUNTIME` 和 `TYPEBYE_TEST_WAVE`。前者指向完整运行环境，后者指向内容为「今天天气很好，公园里开满了鲜花」的 48 kHz 单声道合成 WAV。可选的渲染测试需要将 `TYPEBYE_PREVIEW_DIR` 设为已存在的输出目录。使用绝对路径，不要提交个人音频。
- 备份和设备连接无需启用辅助功能。跨应用单按 Fn 听写需要个人授权。更换本机签名后，若 macOS 保留了旧授权记录，可在「隐私与安全性 → 辅助功能」里只移除旧 TypeBye 条目，再重新授权当前版本。
- 仅连接属于你或明确获准使用的设备。一些固件要求已有的合法绑定授权。程序按顺序查找 `TYPEBYE_AUTH_FILE`、`~/.local/share/typebye/d3200-auth.json`、`~/Library/Application Support/openbean/d3200-auth.json`。请勿将此类文件放入仓库或附在反馈中。
