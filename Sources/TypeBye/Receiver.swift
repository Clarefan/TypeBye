// SPDX-License-Identifier: Apache-2.0
// TypeBye adaptation of the BeanMic session controller.
import Foundation
import CoreBluetooth
import AVFoundation
import OpenBeanKit
import Combine
import AppKit

struct Candidate: Identifiable {
    let id: UUID
    let name: String
    let suffix: String
    let signal: String
    func label(_ ui:InterfaceLanguage) -> String { "\(ui.device(name)) · \(suffix) · \(ui(signal))" }

    static let multiple = "找到 %d 台，请选择自己的录音豆"
    static func prompt(count:Int) -> String {
        switch count {
        case 0: return "未找到录音豆。若手机占用连接，请先断开再搜索。"
        case 1: return "请核对设备尾号后连接"
        default: return multiple
        }
    }
}

enum Meter {
    static func fraction(_ peak: Float) -> Double {
        guard peak.isFinite && peak > 0 else { return 0 }
        return min(1, max(0, 1 + 20 * log10(Double(peak)) / 60))
    }
    static func matches(_ name: String, service: Bool) -> Bool {
        service || ["soundcore work", "d3200", "录音豆"].contains(where: { name.lowercased().contains($0) })
    }
}

// Only touched by the BLE callback queue. The UI receives levels, not audio.
private final class AudioPipe: @unchecked Sendable {
    private var decoder: OpusDecoder?
    private var bad = 0
    private var high: Float = 0
    private var last = 0.0
    let audio: AudioBridge
    let clip: Clip
    init(_ audio: AudioBridge, clip:Clip) throws {
        self.clip = clip
        self.audio = audio
        decoder = try OpusDecoder()
    }
    func accept(_ data: [UInt8]) -> Float? {
        guard !data.isEmpty, let pcm = try? decoder?.decode(data), pcm.frameLength > 0 else {
            bad += 1
            if bad % 12 == 0 { decoder = try? OpusDecoder() }
            return nil
        }
        bad = 0
        clip.push(pcm)
        high = max(high, audio.feed(pcm))
        let now = ProcessInfo.processInfo.systemUptime
        guard now-last >= 0.065 else { return nil }
        last = now
        defer { high = 0 }
        return high
    }
}

@MainActor
final class Receiver: ObservableObject {
    @Published var candidates = [Candidate]()
    private var peripherals = [UUID: CBPeripheral]()
    @Published var selected: UUID?
    @Published var busy = false
    @Published var connected = false
    @Published var active = false
    @Published var firmware = ""
    @Published var battery: Int?
    @Published var tip = "从充电舱取出录音豆，放在 Mac 旁。"
    func tipText(_ ui:InterfaceLanguage) -> String {
        tip == Candidate.multiple ? ui(tip,candidates.count) : ui(tip)
    }
    @Published var errorNote = false
    @Published var level: Double = 0
    @Published var history = [Double]()
    @Published var startedAt: Date?
    @Published var framesSeen = false
    @Published var verified = false
    @Published var driver = false
    @Published var routed = false
    @Published var refused = false
    @Published var noBluetooth = false
    @Published var routeError = false
    @Published var name = "安克 AI 录音豆"
    private var link: Link?
    private var session: D3200Session?
    private let audio = AudioBridge()
    private var stream: RealtimeStream?
    private var tick: Task<Void, Never>?
    private var generation = UUID()
    private var runID = UUID()
    private var lastSignal: Date?
    private var stalled = false
    // Only this case can be resolved by starting a fresh recording.
    @Published var awaitingStop = false
    static let restartAdvice = "这段录音在连接前已开始。要用 Fn 听写，按一下侧键停录，等橙灯熄灭后再按一次开录。重开会分成两段，想保留完整录音可以继续录。"

    let storage = RecorderStorage()
    let archive: ArchiveModel
    let localInput = LocalInput()
    let hasLocalASR:Bool
    static let bundledASR: Bool = {
        guard let runtime = Bundle.main.resourceURL?.appendingPathComponent("QwenRuntime") else {return false}
        return FileManager.default.isExecutableFile(atPath:runtime.appendingPathComponent("bin/python3.12").path)
            && FileManager.default.fileExists(atPath:runtime.appendingPathComponent("model/model.safetensors").path)
    }()
    static func preferredEngine(saved:String?, installed:Bool) -> VoiceEngine {
        guard installed else {return .apple}
        return saved.flatMap(VoiceEngine.init(rawValue:)) ?? .qwen
    }
    static func acceptsFn(_ engine:VoiceEngine, routed:Bool) -> Bool {
        engine == .qwen || routed
    }
    @Published var engine:VoiceEngine {
        didSet {
            guard engine != oldValue else {return}
            notice = ""
            UserDefaults.standard.set(engine.rawValue,forKey:"dictationEngine")
            if engine == .qwen && connected && enableFn { localInput.prepare() }
            else {localInput.shutdown()}
            refreshFn()
        }
    }
    private let fn = FnControl()
    @Published var accessibility = FnControl.trusted
    @Published var watching = false
    @Published var enableFn = true {
        didSet {
            if !enableFn { localInput.shutdown() }
            else if engine == .qwen && connected { localInput.prepare() }
            refreshFn()
        }
    }
    @Published var route: DictationRoute = DictationRoute(rawValue:UserDefaults.standard.string(forKey:"dictationRoute") ?? "") ?? .auto {
        didSet { UserDefaults.standard.set(route.rawValue,forKey:"dictationRoute"); notice = "" }
    }
    @Published var notice = ""
    private var lastTap: Double = 0
    init(archiveDirectory:URL?=nil, previewEngine:VoiceEngine?=nil) {
        hasLocalASR = previewEngine.map{$0 == .qwen} ?? Self.bundledASR
        engine = previewEngine ?? Self.preferredEngine(saved:UserDefaults.standard.string(forKey:"dictationEngine"), installed:Self.bundledASR)
        archive=ArchiveModel(directory:archiveDirectory)
        checkRoute()
        fn.onTap = { [weak self] in
            guard let self, self.watching, self.active, Self.acceptsFn(self.engine,routed:self.routed), self.framesSeen, self.enableFn else {return}
            let now = ProcessInfo.processInfo.systemUptime
            guard now-self.lastTap > 0.46 else { return }
            self.lastTap = now
            if self.engine == .qwen {self.localInput.tap()}
            else {self.notice = SystemDictation.trigger(self.route)}
        }
    }
    func refreshFn() {
        accessibility = FnControl.trusted
        if active && framesSeen && Self.acceptsFn(engine,routed:routed) && enableFn && accessibility {
            watching = fn.start()
        } else {
            fn.stop()
            localInput.interrupted()
            watching = false
        }
    }
    func requestFn() {
        FnControl.prompt()
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func checkRoute() {
        driver = AudioBridge.findOutputDevice(named: "BlackHole 2ch") != nil
        routeError = false
        guard active, driver else {
            if routed { audio.stop() }
            routed = false
            return
        }
        do {
            try audio.ensureRunning()
            routed = audio.isRunning
            routeError = !routed
        } catch {
            audio.stop()
            routed = false
            routeError = true
        }
    }

    func scan() async {
        guard !busy, !connected else { return }
        busy = true
        defer { busy = false }
        selected = nil
        candidates = []
        peripherals.removeAll()
        noBluetooth = false
        tip = "请允许蓝牙访问，并将录音豆放在 Mac 旁。"
        errorNote = false
        let l = Link()
        link = l
        l.sync { l.logHandler = { _ in } }
        do {
            try await l.waitPoweredOn()
            let nearby = await l.scan(seconds: 5)
            var matches = [Candidate]()
            for found in nearby where Meter.matches(found.name, service: found.serviceMatch) {
                let label = found.name.isEmpty ? "录音豆" : String(found.name.prefix(32))
                let suffix = found.mac?.replacingOccurrences(of: ":", with: "").suffix(4) ?? found.peripheral.identifier.uuidString.suffix(4)
                let id = found.peripheral.identifier
                peripherals[id] = found.peripheral
                matches.append(Candidate(id:id, name:label, suffix:String(suffix), signal:"\(found.rssi) dBm"))
            }
            for p in l.retrieveConnected() where !matches.contains(where: { $0.id == p.identifier }) {
                peripherals[p.identifier] = p
                matches.append(Candidate(id:p.identifier, name:p.name ?? "录音豆",
                                         suffix:String(p.identifier.uuidString.suffix(4)), signal:"系统已连接"))
            }
            candidates = matches
            if matches.count == 1 { selected = matches[0].id }
            tip = Candidate.prompt(count:matches.count)
        } catch {
            errorNote = true
            noBluetooth = true
            tip = "请开启 Mac 蓝牙，并允许 TypeBye 访问。"
        }
    }

    func connect() async {
        guard !busy, !connected, let l = link, let selected, let device = peripherals[selected] else { return }
        busy = true
        defer { busy = false }
        generation = UUID()
        let token = generation
        tip = "正在连接所选录音豆…"
        errorNote = false
        refused = false
        verified = false
        l.sync {
            l.onDisconnect = { [weak self] in
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    self.disconnect("蓝牙已断开。请检查录音指示灯，确保录音已停止，再重新搜索。")
                }
            }
        }
        do {
            try await l.connect(device, timeout: 15, scanAssist: true)
            _ = await l.waitForWriteLimit(timeout: 2)
            guard token == generation else { return }
            let s = D3200Session(link: l)
            try await s.handshake()
            let info = try? await s.deviceInfo()
            guard token == generation else { return }
            firmware = info?.firmware ?? ""
            battery = info?.micBattery
            name = String((device.name ?? "安克 AI 录音豆").prefix(24))
            if let status = s.authResult, status != .ok {
                disconnect("设备未通过绑定认证。请保留飞书绑定，勿重置设备。")
                errorNote = true
                return
            }
            session = s
            connected = true
            archive.attach(key:info.flatMap{MacArchive.deviceKey($0)})
            storage.attach(BLEStorage(s),report:StorageReport(info),archive:archive)
            if engine == .qwen && enableFn { localInput.prepare() }
            awaitingStop = info?.recording == true
            if awaitingStop {
                tip = Self.restartAdvice
            } else {
                tip = "单击录音豆侧键开始，再按一次结束。先用一句不含隐私的话测试。"
            }
            s.observeEvents { [weak self] event in
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    switch event {
                    case .recordingStarted(let id):
                        if !self.storage.inRecording { self.storage.started(id) }
                        if !self.awaitingStop && !self.refused && !self.active {
                            self.receive(id)
                        }
                    case .recordingPaused:
                        self.storage.stopped(finalized:false)
                        self.endStream()
                        self.tip = "设备已暂停，本段保留。"
                    case .recordingStopped:
                        self.storage.stopped()
                        self.awaitingStop = false
                        self.endStream()
                        if !self.refused {
                            self.tip = self.verified ? "已收到录音豆音频。单击侧键可以再次收音。" : "侧键已停止录音。可再按一次测试。"
                        }
                    case .battery(let mic, _): self.battery = mic
                    case .charging: break
                    }
                }
            }
        } catch {
            guard token == generation else { return }
            disconnect("连接未完成。请让录音豆靠近 Mac，确认手机已断开连接，再重新搜索。")
            errorNote = true
        }
    }

    private func receive(_ id: UInt32) {
        guard let session, id > 0 else { return }
        runID = UUID()
        let token = runID
        startedAt = Date()
        history = []
        active = true
        framesSeen = false
        errorNote = false
        stalled = false
        audio.clearBuffer()
        lastSignal = Date()
        checkRoute()
        tip = "录音豆正在录音，等待第一帧声音…"
        do {
            let pipe = try AudioPipe(audio,clip:localInput.clip)
            stream = try session.startRealtime(fileId: id, discardFrames: true, onRefused: { [weak self] _ in
                Task { @MainActor in
                    guard let self, token == self.runID else { return }

                    self.endStream()
                    self.refused = true
                    self.errorNote = true
                    self.tip = "设备拒绝实时音频。请按侧键停止录音，保留飞书绑定。部分固件需要有效的绑定授权。"
                }
            }, onFrame: { [weak self] _, bytes in
                guard let peak = pipe.accept(bytes) else { return }
                Task { @MainActor in
                    guard let self, token == self.runID else { return }
                    self.level = max(self.level * 0.7, Meter.fraction(peak))
                    if self.history.count >= 84 {self.history.removeFirst()}
                    self.history.append(Meter.fraction(peak))
                    self.lastSignal = Date()
                    if !self.framesSeen || self.stalled {

                        self.verified = true
                        self.framesSeen = true
                        self.refreshFn()
                        self.errorNote = false
                        self.stalled = false
                        self.updateTip()
                    }
                }
            })
            tick = Task { [weak self] in
                var seconds = 0
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                    guard let self, token == self.runID else { return }
                    seconds += 1
                    if seconds % 60 == 0 { self.storage.refresh() }
                    let old = self.routed
                    self.checkRoute()
                    self.refreshFn()
                    if let t = self.lastSignal, Date().timeIntervalSince(t) > 4 {
                        self.history = []
                        self.level = 0
                        self.framesSeen = false

                        self.stalled = true
                        self.refreshFn()
                        self.errorNote = true
                        self.tip = "未持续收到音频。请检查录音灯，按侧键结束后再试。若仍无信号，请核对固件与绑定授权。"
                    } else if old != self.routed && self.framesSeen { self.updateTip() }
                }
            }
        } catch {

            endStream()
            errorNote = true
            tip = "无法开启实时音频。请按侧键停止录音，重新连接后再试。"
        }
    }
    private func updateTip() {
        tip = Self.acceptsFn(engine,routed:routed) ? "录音豆正在持续收音。请先点进输入框，按 Fn 看到听写提示后再说话。" : "已收到录音豆音频。当前仅显示电平，按侧键停止录音后再设置虚拟声卡。"
    }
    private func endStream() {
        fn.stop()
        localInput.interrupted()
        notice = ""
        watching = false
        runID = UUID()
        tick?.cancel()
        tick = nil
        stream?.stop()
        stream = nil
        startedAt = nil
        history = []
        active = false
        framesSeen = false
        routed = false
        level = 0
        errorNote = false
        // Leave a short tail for the last samples to reach the virtual output.
        let token = runID
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(310))
            guard let self, token == self.runID else { return }
            self.audio.stop()
        }
    }
    func disconnect(_ note: String = "已断开。请确认录音豆的橙色录音灯已熄灭。") {
        generation = UUID()
        storage.detach()
        localInput.shutdown()
        endStream()
        audio.stop()
        if let l = link {
            l.sync { l.onEvent = nil; l.onDisconnect = nil; l.onPacket = nil }
            l.disconnect()
        }
        link = nil
        session = nil
        connected = false
        awaitingStop = false
        selected = nil
        candidates = []
        peripherals.removeAll()
        firmware = ""
        battery = nil
        name = "安克 AI 录音豆"
        tip = note
        refused = false
        verified = false
    }
}
