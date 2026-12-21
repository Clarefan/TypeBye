// SPDX-License-Identifier: Apache-2.0
import SwiftUI

// Keep display strings separate from saved engine/route values and device metadata.
enum InterfaceLanguage: String, CaseIterable {
    case system, chinese = "zh-Hans", english = "en", japanese = "ja"
    static let key = "interfaceLanguage"
    static var current: Self {
        (Self(rawValue: UserDefaults.standard.string(forKey:key) ?? "") ?? .chinese).resolved
    }
    var nativeName: String {
        switch self {
        case .system: return "跟随系统"
        case .chinese: return "简体中文"
        case .english: return "English"
        case .japanese: return "日本語"
        }
    }
    static func preferred(_ languages: [String]) -> Self {
        for tag in languages {
            switch tag.prefix(2).lowercased() {
            case "zh": return .chinese
            case "en": return .english
            case "ja": return .japanese
            default: continue
            }
        }
        return .english
    }
    var resolved: Self { self == .system ? Self.preferred(Locale.preferredLanguages) : self }

    func device(_ name:String) -> String {
        name == "录音豆" || name == "安克 AI 录音豆" ? self(name) : name
    }
    func callAsFunction(_ key: String, _ args: CVarArg...) -> String {
        let value: String
        switch resolved {
        case .english: value = Self.strings[key]?.en ?? key
        case .japanese: value = Self.strings[key]?.ja ?? key
        default: value = key
        }
        return args.isEmpty ? value : String(format:value, arguments:args)
    }
}

private struct InterfaceLanguageKey: EnvironmentKey {
    static let defaultValue = InterfaceLanguage.chinese
}
extension EnvironmentValues {
    var interfaceLanguage: InterfaceLanguage {
        get { self[InterfaceLanguageKey.self] }
        set { self[InterfaceLanguageKey.self] = newValue }
    }
}

extension SpeechLanguage {
    func title(_ ui:InterfaceLanguage) -> String {
        switch self {
        case .automatic: return ui("自动识别")
        case .chinese: return "中文"
        case .english: return "English"
        case .japanese: return "日本語"
        }
    }
}

extension InterfaceLanguage {
    static let strings: [String:(en:String,ja:String)] = [
        "Fn 需要授权": ("Fn needs access", "Fn の許可が必要です"),
        "音频接收异常 · 查看详情": ("Audio issue · Details", "音声受信エラー · 詳細"),
        "重开录音用 Fn": ("New take for Fn", "再録音で Fn 使用可"),
        "按侧键停录，等橙灯灭后再按一次": ("Side button → light off → press again", "サイドボタン → 消灯後もう一度押す"),
        "%@ 可用": ("%@ free", "空き %@"),
        "BlackHole 输出异常 · 重新检测": ("BlackHole unavailable · Check again", "BlackHole 出力エラー · 再確認"),
        "Fn 单键听写": ("Fn dictation", "Fn キーで音声入力"),
        "Fn 听写": ("Fn input", "Fn 音声入力"),
        "Fn 就绪": ("Fn ready", "Fn 使用可"),
        "Fn 已关": ("Fn off", "Fn オフ"),
        "Fn 暂不可用": ("Fn unavailable", "Fn 使用不可"),
        "Fn 系统听写": ("Fn dictation", "Fn 音声入力"),
        "Mac 备份": ("Mac backup", "Mac バックアップ"),
        "Qwen · %02d:%02d    再按 Fn 完成": ("Qwen · %02d:%02d    Press Fn to finish", "Qwen · %02d:%02d    Fn で終了"),
        "Qwen · 正在处理，请稍候": ("Qwen · Still processing…", "Qwen · 処理中です…"),
        "Qwen · 正在本机转写…": ("Qwen · Transcribing on Mac…", "Qwen · Mac で文字起こし中…"),
        "macOS 听写": ("macOS Dictation", "macOS 音声入力"),
        "macOS 听写 · 点入输入框，按 Fn 开始或结束": ("Click a text field and press Fn to start or stop macOS Dictation.", "入力欄をクリックし、Fn で macOS の音声入力を開始・終了します。"),
        "上次剩余 %@": ("Last known free space %@", "前回の空き %@"),
        "上次读数": ("Last reading", "前回の値"),
        "从充电舱取出录音豆，放在 Mac 旁。": ("Take the recorder out of its case and place it near your Mac.", "レコーダーをケースから取り出し、Mac の近くに置いてください。"),
        "会把这颗录音豆上现有和以后的录音复制到 Mac 的应用支持目录。两边独立保留。": ("Copy existing and future recordings to Application Support on this Mac. The originals stay on the recorder.", "このレコーダーの既存の録音と今後の録音を Mac の Application Support にコピーします。元の録音も残ります。"),
        "侧键已停止录音。可再按一次测试。": ("Recording stopped. Press the side button to start again.", "録音が停止しました。サイドボタンで再び録音できます。"),
        "侧键控制录音，Fn 只控制听写。橙灯熄灭才表示设备已停录。": ("The side button controls recording. Fn controls dictation. Check that the orange light is off when you stop.", "録音はサイドボタン、音声入力は Fn で操作します。停止後はオレンジのランプが消えたことを確認してください。"),
        "共 %@": ("%@ total", "合計 %@"),
        "关闭": ("Off", "オフ"),
        "刷新存储空间": ("Refresh storage", "容量を更新"),
        "剩余 %@": ("%@ free", "空き %@"),
        "剩余 %@ / %@": ("%@ free of %@", "空き %@ / %@"),
        "单击录音豆侧键开始，再按一次结束。先用一句不含隐私的话测试。": ("Press the side button once to record and again to stop. Try a short, nonprivate phrase.", "サイドボタンで録音を開始し、もう一度押すと停止します。個人情報を含まない短い言葉でお試しください。"),
        "单按 Fn 需要辅助功能权限": ("Fn needs Accessibility access", "Fn にはアクセシビリティの許可が必要です"),
        "单键听写": ("One-tap dictation", "ワンタッチ音声入力"),
        "原音保留在录音豆上": ("Originals stay on the recorder", "元の録音は本体に残ります"),
        "双盘": ("Tape reels", "テープリール"),
        "取消": ("Cancel", "キャンセル"),
        "可用": ("Available", "使用可能"),
        "同步中 %d / %d · %d%%": ("Syncing %d / %d · %d%%", "同期中 %d / %d · %d%%"),
        "同步已暂停": ("Sync paused", "同期を一時停止中"),
        "听写中": ("Dictating", "入力中"),
        "听写已关闭，仍可用作无线麦克风": ("Dictation is off. The wireless mic still works.", "音声入力がオフでもワイヤレスマイクとして使えます。"),
        "听写模型": ("Dictation model", "音声入力モデル"),
        "听写语言": ("Dictation language", "音声入力の言語"),
        "听写语言由 macOS 键盘设置管理": ("Choose dictation languages in macOS Keyboard settings.", "音声入力の言語は macOS のキーボード設定で変更できます。"),
        "固件 %@": ("Firmware %@", "ファームウェア %@"),
        "停录后继续备份": ("Backup resumes after recording", "録音停止後にバックアップを再試行"),
        "备份未完成，原音保留 · 点目录重试": ("Backup incomplete. Originals kept. Open Recordings to retry.", "元の録音は残っています。「録音一覧」で再試行してください。"),
        "备份状态": ("Backup", "バックアップ"),
        "备份目录无法读取，请检查本机文件": ("Can’t read the backup folder. Check the files on this Mac.", "バックアップ先を読み込めません。Mac のファイルを確認してください。"),
        "安克 AI 录音豆": ("Anker AI Recorder", "Anker AI レコーダー"),
        "安全输入已启用，已暂停听写": ("Dictation paused for secure input", "セキュア入力中のため音声入力を一時停止しました"),
        "完成": ("Done", "完了"),
        "实时电平": ("Input level", "入力レベル"),
        "容量未知": ("Storage unknown", "容量不明"),
        "已停止": ("Stopped", "停止中"),
        "已备份": ("Backed up", "保存済み"),
        "已备份 %d / %d 段": ("%d / %d backed up", "%d / %d 件保存済み"),
        "已就绪": ("Ready", "準備完了"),
        "已收到录音豆音频。单击侧键可以再次收音。": ("Audio received. Press the side button to record again.", "音声を受信しました。サイドボタンで再び録音できます。"),
        "已收到录音豆音频。当前仅显示电平，按侧键停止录音后再设置虚拟声卡。": ("Audio received. Only the meter is active. Stop recording before configuring the virtual audio device.", "音声を受信しています。現在はレベル表示のみです。サイドボタンで録音を停止してから仮想オーディオ機器を設定してください。"),
        "已断开。请确认录音豆的橙色录音灯已熄灭。": ("Disconnected. Check that the orange recording light is off.", "接続が切れました。オレンジの録音ランプが消えていることを確認してください。"),
        "已用 %@ · %@": ("%@ used · %@", "使用済み %@ · %@"),
        "已用空间": ("Used space", "使用済み容量"),
        "已补按一次 Fn，请确认出现系统听写图标。": ("Sent a second Fn tap. Check for the Dictation icon.", "Fn の2回目の入力を送信しました。音声入力アイコンを確認してください。"),
        "已调用前台应用的系统听写菜单。": ("Invoked Dictation from the active app’s menu.", "使用中のアプリのメニューから音声入力を呼び出しました。"),
        "已连接": ("Connected", "接続済み"),
        "应用直送": ("Send to app", "アプリに直接入力"),
        "开启": ("On", "オン"),
        "开启后同步设备目录和录音": ("Turn on backup to sync recordings and the file list", "有効にすると録音と一覧を同期します"),
        "开启备份": ("Enable backup", "バックアップを有効にする"),
        "开启或关闭 Fn 单键听写，录音不受影响": ("Toggle Fn dictation without stopping the recording", "録音を続けながら Fn 音声入力をオン・オフ"),
        "开始时间（北京时间）": ("Start time (UTC+8)", "開始時刻（UTC+8）"),
        "当前 %@ · 点按切换模型": ("%@ · Click to switch models", "%@ · クリックでモデルを切り替え"),
        "当前录音无法听写。下一段请先连接，再按侧键录音。": ("Dictation is unavailable for this recording. Connect before starting the next one.", "今回は音声入力を使用できません。次回は接続後に録音を開始してください。"),
        "当前版本使用系统听写": ("This version uses macOS Dictation", "このバージョンでは macOS 音声入力を使用します"),
        "录音中": ("Recording", "録音中"),
        "录音目录": ("Recordings", "録音一覧"),
        "录音豆": ("Recorder", "レコーダー"),
        "录音豆保留原音，重连飞书后可能同步。": ("The recorder keeps originals. Reconnecting to Feishu may sync them.", "本体には元の録音が残ります。Feishu に再接続すると同期される場合があります。"),
        "录音豆正在录音，等待第一帧声音…": ("Recording. Waiting for audio…", "録音中です。音声を待っています…"),
        "录音豆正在持续收音。请先点进输入框，按 Fn 看到听写提示后再说话。": ("Recording continues. Click a text field, press Fn and wait for the prompt before speaking.", "録音中です。入力欄をクリックし、Fn を押して音声入力の表示が出てから話してください。"),
        "待刷新": ("Refresh needed", "要更新"),
        "待备份": ("Pending", "未保存"),
        "打开授权…": ("Grant access…", "許可設定…"),
        "打开文件夹": ("Open folder", "フォルダを開く"),
        "找到 %d 台，请选择自己的录音豆": ("%d devices found. Choose your recorder.", "%d 台見つかりました。自分のレコーダーを選択してください。"),
        "按 Fn 听写": ("Fn to dictate", "Fn で音声入力"),
        "按 Fn 结束": ("Fn to finish", "Fn で終了"),
        "按侧键录音": ("Side button to start", "サイドボタンで録音"),
        "搜索中…": ("Searching…", "検索中…"),
        "搜索录音豆": ("Find recorder", "レコーダーを検索"),
        "收音时长": ("Recording time", "録音時間"),
        "收音结束，本段未输入": ("Recording ended. No text inserted.", "録音が終了しました。テキストは入力されていません。"),
        "断开连接": ("Disconnect", "接続を解除"),
        "无法保存备份设置，请检查本机目录": ("Can’t save backup settings. Check the local folder.", "バックアップ設定を保存できません。保存先を確認してください。"),
        "无法开启实时音频。请按侧键停止录音，重新连接后再试。": ("Can’t receive live audio. Stop recording, reconnect and try again.", "音声を受信できません。録音を停止し、接続し直してください。"),
        "无法核对设备，已暂停备份": ("Backup paused. Couldn’t verify the recorder.", "機器を確認できないためバックアップを一時停止しました"),
        "时长": ("Duration", "長さ"),
        "时长需在 0.25 至 120 秒内": ("Dictate for 0.25 to 120 seconds", "0.25〜120 秒以内で話してください"),
        "时间未知": ("Unknown time", "時刻不明"),
        "显示录音豆面板": ("Show TypeBye", "TypeBye を表示"),
        "更新于 %@": ("Updated %@", "更新 %@"),
        "未安装": ("Not installed", "未インストール"),
        "未找到可用的听写命令，请选择「补一次 Fn」。": ("Dictation command unavailable. Choose “Second Fn tap”.", "音声入力コマンドが見つかりません。「Fn をもう一度送信」を選択してください。"),
        "未找到可用的输入位置": ("No editable field found", "入力できる欄が見つかりません"),
        "未找到录音豆。若手机占用连接，请先断开再搜索。": ("No recorder found. Disconnect your phone if connected, then try again.", "レコーダーが見つかりません。スマートフォンとの接続を解除して再検索してください。"),
        "未持续收到音频。请检查录音灯，按侧键结束后再试。若仍无信号，请核对固件与绑定授权。": ("Audio stopped. Check the light, stop with the side button and try again. Check firmware and pairing if needed.", "音声が途切れました。ランプを確認してサイドボタンで録音を止め、再試行してください。改善しない場合はファームウェアと連携状態を確認してください。"),
        "未知": ("Unknown", "不明"),
        "未连接": ("Disconnected", "未接続"),
        "未选择": ("None selected", "未選択"),
        "本地就绪": ("Ready on Mac", "準備完了"),
        "本地转写失败，可切回系统听写": ("Local transcription failed. Try macOS Dictation.", "文字起こしに失敗しました。macOS 音声入力をお試しください。"),
        "本机已有 %d 段 · 未连接": ("%d on Mac · Disconnected", "Mac に %d 件 · 未接続"),
        "查看已用空间与容量": ("View storage usage", "使用容量と空き容量を表示"),
        "查看录音和自动备份设置": ("View recordings and backup settings", "録音一覧とバックアップ設定を表示"),
        "核对 Mac 备份…": ("Checking backups…", "バックアップを確認中…"),
        "模型加载失败，可切回 macOS 听写。": ("Couldn’t load the model. Try macOS Dictation.", "モデルを読み込めません。macOS 音声入力をお試しください。"),
        "正在听写，再按 Fn 完成": ("Dictating. Press Fn to finish.", "音声入力中です。Fn で終了します。"),
        "正在搜索…": ("Searching…", "検索中…"),
        "正在本机转写…": ("Transcribing locally…", "Mac で文字起こし中…"),
        "正在连接…": ("Connecting…", "接続中…"),
        "正在连接所选录音豆…": ("Connecting to your recorder…", "選択したレコーダーに接続中…"),
        "正在预热本地模型…": ("Loading the local model…", "ローカルモデルを準備中…"),
        "每段 ≤ 120 秒": ("Up to 120 s", "最長120秒"),
        "没有目标输入框": ("No text field selected", "入力欄が選択されていません"),
        "没有识别到语音": ("No speech detected", "音声を認識できませんでした"),
        "点入输入框，按 Fn 开始，再按一次结束": ("Click a text field. Press Fn to start and again to stop.", "入力欄をクリックし、Fn で開始、もう一度押すと終了します。"),
        "点入输入框，按 Fn 开始，再按一次输入": ("Click a text field. Press Fn to speak and again to insert.", "入力欄をクリックし、Fn で話し始め、もう一度押すと文字が入ります。"),
        "电量 %d%%": ("Battery %d%%", "バッテリー %d%%"),
        "界面语言": ("Interface language", "表示言語"),
        "目录读取失败，请稍后刷新": ("Can’t read recordings. Try refreshing later.", "録音一覧を取得できません。後で更新してください"),
        "立即同步": ("Sync now", "今すぐ同期"),
        "等待录音豆传入声音": ("Waiting for audio…", "音声を待っています…"),
        "系统听写需要 BlackHole 2ch": ("macOS Dictation needs BlackHole 2ch", "macOS 音声入力には BlackHole 2ch が必要です"),
        "系统已连接": ("Connected to Mac", "Mac に接続済み"),
        "编辑菜单": ("Edit menu", "編集メニュー"),
        "自动": ("Automatic", "自動"),
        "自动同步": ("Auto-sync", "自動同期"),
        "自动备份到这台 Mac": ("Back up to this Mac automatically", "この Mac に自動バックアップ"),
        "自动备份这颗录音豆？": ("Back up this recorder automatically?", "このレコーダーを自動バックアップしますか？"),
        "自动识别": ("Auto-detect", "自動検出"),
        "获取虚拟声卡 ↗": ("Get BlackHole ↗", "BlackHole を入手 ↗"),
        "蓝牙已断开。请检查录音指示灯，确保录音已停止，再重新搜索。": ("Bluetooth disconnected. Check that the recording light is off, then search again.", "Bluetooth 接続が切れました。録音ランプが消えたことを確認して再検索してください。"),
        "蓝牙设置": ("Bluetooth settings", "Bluetooth 設定"),
        "补一次 Fn": ("Second Fn tap", "Fn をもう一度送信"),
        "触发方式": ("Trigger", "起動方法"),
        "设备": ("Device", "デバイス"),
        "设备存储": ("Device storage", "本体ストレージ"),
        "设备已暂停，本段保留。": ("Recording paused. Audio retained.", "録音を一時停止しました。音声は保持されています。"),
        "设备或备份目录不匹配，已暂停同步": ("Device or folder mismatch. Sync paused.", "機器または保存先が一致しないため同期を一時停止しました"),
        "设备拒绝实时音频。请按侧键停止录音，保留飞书绑定。部分固件需要有效的绑定授权。": ("Live audio denied. Stop with the side button. Keep Feishu linked and check device authorization.", "音声の受信が拒否されました。サイドボタンで録音を停止し、Feishu の連携を維持したまま認証状態を確認してください。"),
        "设备未连接": ("No device", "未接続"),
        "设备未通过绑定认证。请保留飞书绑定，勿重置设备。": ("Device authentication failed. Keep Feishu linked and do not reset the recorder.", "機器認証に失敗しました。Feishu の連携を解除したり、本体をリセットしたりしないでください。"),
        "设置": ("Settings", "設定"),
        "请允许蓝牙访问，并将录音豆放在 Mac 旁。": ("Allow Bluetooth access and bring the recorder near your Mac.", "Bluetooth の使用を許可し、レコーダーを Mac に近づけてください。"),
        "请先在其他应用点入普通文本框。": ("Click a text field in another app first.", "ほかのアプリの入力欄をクリックしてください。"),
        "请开启 Mac 蓝牙，并允许 TypeBye 访问。": ("Turn on Bluetooth and allow TypeBye to use it.", "Bluetooth をオンにして、TypeBye のアクセスを許可してください。"),
        "请核对设备名称和尾号": ("Check the device name and last digits", "機器名と末尾の番号を確認してください"),
        "请核对设备尾号后连接": ("Check the last digits before connecting", "末尾の番号を確認して接続"),
        "请检查 Fn 辅助功能授权": ("Check Accessibility access for Fn", "Fn のアクセシビリティ権限を確認してください"),
        "请用侧键停录": ("Use the side button to stop", "サイドボタンで録音停止"),
        "读取中…": ("Reading…", "読み込み中…"),
        "超过 120 秒，已取消输入": ("120-second limit reached. Input canceled.", "120 秒を超えたため入力をキャンセルしました"),
        "跟随系统": ("System default", "システムに合わせる"),
        "转写中": ("Transcribing", "変換中"),
        "转写完成": ("Transcribed", "文字起こし完了"),
        "转动中": ("Turning", "回転中"),
        "辅助功能": ("Accessibility", "アクセシビリティ"),
        "输入中止，请确认焦点和授权": ("Input stopped. Check focus and access.", "入力中断。入力欄と権限を確認してください"),
        "输入位置已变，本段已取消": ("Focus changed. Input canceled.", "入力先が変わったためキャンセルしました"),
        "输入方式": ("Text insertion", "入力方法"),
        "输出中": ("Active", "出力中"),
        "输出异常": ("Output error", "出力エラー"),
        "还没有本地录音": ("No recordings on this Mac yet", "Mac に保存された録音はありません"),
        "这段录音在连接前已开始。要用 Fn 听写，按一下侧键停录，等橙灯熄灭后再按一次开录。重开会分成两段，想保留完整录音可以继续录。": ("Recording began before you connected. For Fn dictation, press the side button to stop. Wait for the orange light to go out, then press again to start a new recording. Keep recording if you want one continuous file.", "接続前から録音しています。Fn で音声入力するには、サイドボタンで録音を停止し、オレンジのランプが消えたらもう一度押します。録音が2つに分かれるため、1つにまとめたい場合はそのまま録音を続けてください。"),
        "连接": ("Connect", "接続"),
        "连接中…": ("Connecting…", "接続中…"),
        "连接后在本机加载模型": ("The model loads when you connect", "接続するとモデルを読み込みます"),
        "连接后显示": ("Connect to view", "接続後に表示"),
        "连接和停录后复制原音。两边的文件各自保留。": ("Copy recordings on connection and after recording stops. Both copies are kept.", "接続時と録音停止後にコピーします。両方の録音が残ります。"),
        "连接异常": ("Error", "接続エラー"),
        "连接录音豆": ("Connect recorder", "レコーダーを接続"),
        "连接录音豆后可同步": ("Connect a recorder to sync", "接続すると同期できます"),
        "连接未完成。请让录音豆靠近 Mac，确认手机已断开连接，再重新搜索。": ("Connection failed. Move the recorder closer, disconnect your phone and search again.", "接続できません。レコーダーを Mac に近づけ、スマートフォンとの接続を解除して再検索してください。"),
        "退出 TypeBye": ("Quit TypeBye", "TypeBye を終了"),
        "退出前请按侧键结束设备录音": ("Before quitting, stop recording with the side button", "終了前にサイドボタンで録音を停止してください"),
        "选择录音豆": ("Choose recorder", "レコーダーを選択"),
        "逐字输入": ("Type characters", "1 文字ずつ入力"),
        "重新搜索": ("Search again", "再検索"),
        "重新检测虚拟声卡": ("Check audio device again", "仮想オーディオ機器を再確認"),
    ]
}
