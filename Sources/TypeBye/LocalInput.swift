// SPDX-License-Identifier: Apache-2.0
import AppKit
import ApplicationServices
import AVFoundation
import Carbon
import Combine
import SwiftUI
import Foundation

final class Clip: @unchecked Sendable {
    static let limit = 48_000 * 120
    private let lock = NSLock()
    private var enabled = false
    func begin() {
        lock.lock()
        defer { lock.unlock() }
        enabled = true
        overflow = false
        data = []
    }
    private var data: [Float] = []
    private var overflow = false
    func push(_ buffer: AVAudioPCMBuffer) {
        guard let chan = buffer.floatChannelData?[0] else { return }
        let n = Int(buffer.frameLength)
        lock.lock()
        defer { lock.unlock() }
        guard enabled else { return }
        let count = min(n, Self.limit - data.count)
        if count < n { overflow = true }
        if count > 0 { data.append(contentsOf: UnsafeBufferPointer(start: chan, count:count)) }
    }
    func take() -> ([Float],Bool) {
        lock.lock()
        defer { lock.unlock() }
        enabled = false
        let captured = (data,overflow)
        data = []
        overflow = false
        return captured
    }
}
@MainActor final class DictationBadge {
    private var window: NSPanel?
    private var label: NSTextField?
    private var hideTask: Task<Void,Never>?
    func show(_ value: String, seconds: Double? = nil) {
        hideTask?.cancel()
        if window == nil {
            let panel = NSPanel(contentRect:NSRect(x:0,y:0,width:252,height:38),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            panel.hidesOnDeactivate = false
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.level = .floating
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
            let bg=NSView(frame:NSRect(x:0,y:0,width:252,height:38))
            bg.wantsLayer = true
            bg.layer?.backgroundColor = NSColor(calibratedRed:0.065,green:0.14,blue:0.15,alpha:0.96).cgColor
            bg.layer?.cornerRadius = 19
            let text = NSTextField(labelWithString:"")
            text.frame = NSRect(x:8,y:9,width:236,height:20)
            text.alignment = .center
            text.textColor = NSColor(calibratedRed:0.74,green:1.0,blue:0.91,alpha:1)
            text.font = NSFont.monospacedDigitSystemFont(ofSize:13,weight:.medium)
            bg.addSubview(text)
            panel.contentView = bg
            window = panel
            label = text
        }
        guard let font = label?.font else { return }
        let localized = InterfaceLanguage.current(value)
        let width = max(252, ceil((localized as NSString).size(withAttributes:[.font:font]).width) + 40)
        window?.setContentSize(NSSize(width:width,height:38))
        label?.frame = NSRect(x:10,y:9,width:width-20,height:20)
        label?.stringValue = localized
        if let frame = NSScreen.main?.visibleFrame {
            window?.setFrameOrigin(NSPoint(x:frame.midX-width/2,y:frame.minY+48))
        }
        window?.orderFrontRegardless()
        if let seconds {
            hideTask = Task { @MainActor [weak self] in
                do {try await Task.sleep(for:.seconds(seconds))}catch{return}
                self?.hide()
            }
        }
    }
    func hide() {hideTask?.cancel();window?.orderOut(nil)}
}
@MainActor struct TextDestination {
    let pid: pid_t
    let field: AXUIElement?
    let window: AXUIElement?
    private static func element(_ obj: AXUIElement, _ attribute:String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(obj,attribute as CFString,&value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {return nil}
        return (value as! AXUIElement)
    }
    private static func isProtected(_ obj: AXUIElement?) -> Bool {
        if IsSecureEventInputEnabled() { return true }
        guard let obj else {return false}
        var value: CFTypeRef?
        _ = AXUIElementCopyAttributeValue(obj,kAXSubroleAttribute as CFString,&value)
        return (value as? String) == kAXSecureTextFieldSubrole
    }
    static let claudeID = "com.anthropic.claudefordesktop"
    private static var preparedPID: pid_t?
    private let claude: Bool
    private let clicks: UInt32
    private let keys: UInt32
    private static var clickCount: UInt32 {
        CGEventSource.counterForEventType(.combinedSessionState,eventType:.leftMouseDown) &+
        CGEventSource.counterForEventType(.combinedSessionState,eventType:.rightMouseDown)
    }
    static func sameTarget(claude:Bool, sameWindow:Bool, sameField:Bool, hasField:Bool,
                           clicked:Bool, typed:Bool, secure:Bool) -> Bool {
        if secure || !sameWindow {return false}
        if hasField {return sameField}
        return claude && !clicked && !typed
    }
    static func current() -> TextDestination? {
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != getpid(), FnControl.trusted, !IsSecureEventInputEnabled() else {return nil}
        let pid = front.processIdentifier
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app,0.30)
        let claude = front.bundleIdentifier == claudeID
        var field = element(app,kAXFocusedUIElementAttribute)
        if claude && field == nil {
            // Ask Electron to expose its document's accessibility tree, without inspecting text.
            if preparedPID != pid {
                if AXUIElementSetAttributeValue(app,"AXManualAccessibility" as CFString,kCFBooleanTrue) == .success {
                    preparedPID = pid
                }
            }
            field = element(app,kAXFocusedUIElementAttribute)
            if field == nil, let global = element(AXUIElementCreateSystemWide(),kAXFocusedUIElementAttribute) {
                var owner:pid_t = 0
                if AXUIElementGetPid(global,&owner) == .success && owner == pid {field = global}
            }
        }
        let window = element(app,kAXFocusedWindowAttribute) ?? (claude ? element(app,kAXMainWindowAttribute) : nil)
        guard !isProtected(field), field != nil || (claude && window != nil),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {return nil}
        return TextDestination(pid:pid,field:field,window:window,claude:claude,clicks:clickCount,
            keys:CGEventSource.counterForEventType(.combinedSessionState,eventType:.keyDown))
    }
    func stillFocused(delivering: Bool = false) -> Bool {
        guard let now = Self.current(), now.pid == pid else {return false}
        let sameWindow = window.map { original in now.window.map { CFEqual(original,$0) } ?? false } ?? (field != nil)
        let sameField = field.map { original in now.field.map { CFEqual(original,$0) } ?? false } ?? false
        return Self.sameTarget(claude:claude && now.claude,sameWindow:sameWindow,sameField:sameField,
            hasField:field != nil,clicked:clicks != now.clicks,typed:!delivering && now.keys != keys,
            secure:IsSecureEventInputEnabled())
    }
    static func clean(_ text: String) -> String {
        text.components(separatedBy:.controlCharacters.union(.newlines)).filter { !$0.isEmpty }.joined(separator:" ")
    }
    enum Delivery: String, CaseIterable {
        case keys = "逐字输入"
        case directed = "应用直送"
        case accessibility = "辅助功能"
    }
    func insert(_ text:String, via method: Delivery) async -> Bool {
        let value = Self.clean(text)
        guard !value.isEmpty, stillFocused() else {return false}
        if method == .accessibility {
            guard let field else {return false}
            var canSet:DarwinBoolean = false
            let key = kAXSelectedTextAttribute as CFString
            return AXUIElementIsAttributeSettable(field,key,&canSet) == .success && canSet.boolValue &&
                AXUIElementSetAttributeValue(field,key,value as CFString) == .success
        }
        guard let source = CGEventSource(stateID:.privateState) else {return false}
        // Individual composed characters for Chromium. No pasteboard, Return or modifier shortcuts.
        for (index,ch) in value.enumerated() {
            if Task.isCancelled || IsSecureEventInputEnabled() ||
                NSWorkspace.shared.frontmostApplication?.processIdentifier != pid {return false}
            if index % 5 == 0 && !stillFocused(delivering:true) {return false}
            if !NSEvent.modifierFlags.intersection([.command,.option,.control,.shift,.function]).isEmpty {return false}
            let codes = Array(String(ch).utf16)
            guard !codes.isEmpty, codes.count <= 20,
                  let down=CGEvent(keyboardEventSource:source,virtualKey:0,keyDown:true),
                  let up=CGEvent(keyboardEventSource:source,virtualKey:0,keyDown:false) else {return false}
            for event in [down,up] {
                event.flags = []
                event.setIntegerValueField(.eventSourceUserData,value:SystemDictation.tag)
                codes.withUnsafeBufferPointer { buf in
                    event.keyboardSetUnicodeString(stringLength:buf.count,unicodeString:buf.baseAddress!)
                }
                if method == .directed { event.postToPid(pid) }
                else { event.post(tap:.cghidEventTap) }
            }
            do {try await Task.sleep(nanoseconds:6_000_000)} catch {return false}
        }
        return true
    }
}

enum VoiceEngine: String, CaseIterable {
    case qwen = "Qwen3-ASR 0.6B"
    case apple = "macOS 听写"
}

@MainActor final class LocalInput: ObservableObject {
    let clip = Clip()
    let worker = QwenRunner()
    private let badge = DictationBadge()
    private var destination: TextDestination?
    private var ticker: Task<Void,Never>?
    private var request: Task<Void,Never>?
    private var preload: Task<Void,Never>?
    private var ticket = UUID()
    @Published private(set) var recording = false
    @Published private(set) var processing = false
    static let warmup = "正在预热本地模型…"
    var warmingUp: Bool {status == Self.warmup}
    @Published private(set) var status = "连接后在本机加载模型"
    @Published var language = SpeechLanguage(rawValue:UserDefaults.standard.integer(forKey:"qwenSpeechLanguage")) ?? .automatic {
        didSet { UserDefaults.standard.set(language.rawValue,forKey:"qwenSpeechLanguage") }
    }
    @Published var delivery = TextDestination.Delivery(rawValue:UserDefaults.standard.string(forKey:"qwenInputMethod") ?? "") ?? .keys {
        didSet {UserDefaults.standard.set(delivery.rawValue,forKey:"qwenInputMethod")}
    }
    func prepare() {
        guard preload == nil, !recording, !processing else {return}
        status = Self.warmup
        preload = Task { [weak self,worker] in
            do {
                _ = try await worker.run()
                if !Task.isCancelled, let self, !self.recording && !self.processing {self.status = "本地就绪"}
            } catch {
                if !Task.isCancelled {self?.status = "模型加载失败，可切回 macOS 听写。"}
            }
            if !Task.isCancelled { self?.preload = nil }
        }
    }
    func shutdown() {
        cancel()
        preload?.cancel(); preload = nil; worker.shutdown()
        status = "连接后在本机加载模型"
    }
    func cancel() {
        ticket = UUID()
        ticker?.cancel(); ticker = nil
        request?.cancel(); request = nil
        _ = clip.take()
        recording = false; processing = false
        destination = nil; badge.hide()
    }
    func interrupted() {
        guard recording else {return}
        cancel()
        feedback("收音结束，本段未输入")
    }
    private func feedback(_ message:String) {
        status = message
        badge.show(message,seconds:2.4)
    }
    func tap() {
        if processing { badge.show("Qwen · 正在处理，请稍候",seconds:1.5);return }
        if recording { finish(); return }
        guard let target = TextDestination.current() else {
            feedback(IsSecureEventInputEnabled() ? "安全输入已启用，已暂停听写" : "未找到可用的输入位置"); return
        }
        destination = target
        recording = true
        clip.begin()
        status = "正在听写，再按 Fn 完成"
        badge.show(InterfaceLanguage.current("Qwen · %02d:%02d    再按 Fn 完成",0,0))
        ticker = Task { [weak self] in
            for n in 1...120 {
                do {try await Task.sleep(for:.seconds(1))} catch {return}
                guard let self, self.recording else {return}
                if n == 120 {
                    self.cancel(); self.feedback("超过 120 秒，已取消输入");return
                }
                self.badge.show(InterfaceLanguage.current("Qwen · %02d:%02d    再按 Fn 完成",n/60,n%60))
            }
        }
    }
    private func finish() {
        ticker?.cancel(); ticker = nil
        recording = false
        let (samples,overflow) = clip.take()
        guard let target = destination else {feedback("没有目标输入框");return}
        destination = nil
        guard !overflow, samples.count >= 12000 else { feedback("时长需在 0.25 至 120 秒内");return }
        guard target.stillFocused() else {feedback("输入位置已变，本段已取消");return}
        let id = UUID()
        ticket = id
        processing = true; status = "正在本机转写…"; badge.show("Qwen · 正在本机转写…")
        request = Task { [weak self,worker,language] in
            defer { if self?.ticket == id {self?.processing = false; self?.request = nil} }
            do {
                let text = try await worker.run(samples,language:language)
                guard let self, self.ticket == id, !Task.isCancelled else {return}
                guard !TextDestination.clean(text).isEmpty else {self.feedback("没有识别到语音");return}
                let sent = await target.insert(text,via:self.delivery)
                guard self.ticket == id, !Task.isCancelled else { return }
                if sent {
                    self.badge.hide()
                    self.status = "转写完成"
                } else {self.feedback("输入中止，请确认焦点和授权")}
            } catch {
                if let self, self.ticket == id, !Task.isCancelled {self.feedback("本地转写失败，可切回系统听写")}
            }
        }
    }
}
