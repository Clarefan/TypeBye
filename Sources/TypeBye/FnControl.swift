// SPDX-License-Identifier: Apache-2.0
// Local addition, 2026-12-21. Observe modifier changes only during an active BLE stream.
import AppKit
import ApplicationServices
import Carbon

struct TapRecognizer {
    var down: (time: Double, presses: UInt32)?
    var dirty = false
    mutating func update(fn: Bool, other: Bool, time: Double, presses: UInt32) -> Bool {
        if fn {
            if down == nil { down = (time,presses); dirty = other }
            if other { dirty = true }
            return false
        }
        guard let d = down else { return false }
        down = nil
        return !dirty && !other && d.presses == presses && time >= d.time && time-d.time < 0.8
    }
}

@MainActor final class FnControl {
    private var token: Any?
    private var recognizer = TapRecognizer()
    var onTap: (() -> Void)?
    static var trusted: Bool { AXIsProcessTrusted() }
    static func prompt() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }
    func start() -> Bool {
        if token != nil { return true }
        guard Self.trusted else {return false}
        token = NSEvent.addGlobalMonitorForEvents(matching:.flagsChanged) { [weak self] event in
            // No typed characters or key-down events are observed. Check only a system-wide event count
            // to discard combinations like Fn+Left that should never trigger dictation.
            guard event.cgEvent?.getIntegerValueField(.eventSourceUserData) != SystemDictation.tag else { return }
            let flags = event.modifierFlags
            let fn = flags.contains(.function)
            guard event.keyCode == UInt16(kVK_Function) || fn else {return}
            let other = !flags.intersection([.command,.option,.control,.shift]).isEmpty
            let presses = CGEventSource.counterForEventType(.combinedSessionState, eventType:.keyDown)
            let time = event.timestamp
            MainActor.assumeIsolated {
                if self?.recognizer.update(fn:fn,other:other,time:time,presses:presses) == true { self?.onTap?() }
            }
        }
        return token != nil
    }
    func stop() {
        if let token { NSEvent.removeMonitor(token) }
        token = nil
        recognizer = TapRecognizer()
    }
}

enum DictationRoute: String, CaseIterable {
    case auto = "自动"
    case globe = "补一次 Fn"
    case menu = "编辑菜单"
}

enum SystemDictation {
    static let tag: Int64 = 0x42454E464E
    static func isDictationAction(id:String, title:String) -> Bool {
        if id == "startDictation:" || id == "stopDictation:" {return true}
        return ["Start Dictation","Stop Dictation","开始听写","停止听写","结束听写","開始聽寫","停止聽寫","音声入力を開始","音声入力を停止","音声入力を終了"].contains(title.trimmingCharacters(in:CharacterSet(charactersIn:"…。 .")))
    }

    // Read only application menu labels, never text fields, clipboard or user content.
    private static func attr(_ x:AXUIElement, _ key:String) -> CFTypeRef? {
        var object:CFTypeRef?
        guard AXUIElementCopyAttributeValue(x,key as CFString,&object) == .success else {return nil}
        return object
    }
    private static func children(_ x:AXUIElement) -> [AXUIElement] {
        attr(x,kAXChildrenAttribute) as? [AXUIElement] ?? []
    }
    @MainActor static func invokeMenu(pid:pid_t) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app,0.18)
        guard let object=attr(app,kAXMenuBarAttribute), CFGetTypeID(object)==AXUIElementGetTypeID() else {return false}
        let bar = object as! AXUIElement
        for entry in children(bar) {
            guard let title = attr(entry,kAXTitleAttribute) as? String,
                  ["Edit","编辑","編輯","編集"].contains(title) else {continue}
            for menu in children(entry) {
                for item in children(menu).reversed() {
                    let id=attr(item,kAXIdentifierAttribute) as? String ?? ""
                    let title = attr(item,kAXTitleAttribute) as? String ?? ""
                    guard isDictationAction(id:id,title:title),
                          (attr(item,kAXEnabledAttribute) as? Bool) != false else {continue}
                    guard NSWorkspace.shared.frontmostApplication?.processIdentifier==pid && !IsSecureEventInputEnabled() else {return false}
                    return AXUIElementPerformAction(item,kAXPressAction as CFString) == .success
                }
            }
        }
        return false
    }

    // A physical Fn tap has just completed; add a single matching tap for Apple's built-in
    // double-Globe dictation shortcut. Ignore tagged events to prevent recursion.
    @MainActor static func completeGlobePair(pid:pid_t) -> Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier==pid,
              !IsSecureEventInputEnabled(),
              let src = CGEventSource(stateID:.privateState),
              let down = CGEvent(keyboardEventSource:src,virtualKey:CGKeyCode(kVK_Function),keyDown:true),
              let up = CGEvent(keyboardEventSource:src,virtualKey:CGKeyCode(kVK_Function),keyDown:false) else {return false}
        down.type = .flagsChanged; down.flags = .maskSecondaryFn
        up.type = .flagsChanged; up.flags = []
        down.setIntegerValueField(.eventSourceUserData,value:tag)
        up.setIntegerValueField(.eventSourceUserData,value:tag)
        down.post(tap:.cghidEventTap)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.036){ up.post(tap:.cghidEventTap) }
        return true
    }
    @MainActor static func trigger(_ route:DictationRoute) -> String {
        guard FnControl.trusted && !IsSecureEventInputEnabled(),
              let pid=NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid() else {
            return "请先在其他应用点入普通文本框。"
        }
        if route != .globe && invokeMenu(pid:pid) {
            return "已调用前台应用的系统听写菜单。"
        }
        if route != .menu && completeGlobePair(pid:pid) {
            return "已补按一次 Fn，请确认出现系统听写图标。"
        }
        return "未找到可用的听写命令，请选择「补一次 Fn」。"
    }
}
