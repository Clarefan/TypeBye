// SPDX-License-Identifier: Apache-2.0
// TypeBye control panel.
import AppKit
import CoreText
import SwiftUI

enum Wordmark {
    static let postScriptName = "YoungSerif-Regular"

    static func load(in resources:URL) {
        let url = resources.appendingPathComponent("Fonts/YoungSerif-Regular.ttf")
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

@main
struct TypeByeApp: App {
    init() {
        if let resources = Bundle.main.resourceURL { Wordmark.load(in:resources) }
    }
    @StateObject private var receiver = Receiver()
    @AppStorage(InterfaceLanguage.key) private var language = InterfaceLanguage.chinese
    var body: some Scene {
        Window("TypeBye", id: "main") {
            Panel(r: receiver).environment(\.interfaceLanguage,language.resolved)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    receiver.checkRoute()
                    receiver.refreshFn()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    receiver.disconnect()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands { CommandGroup(replacing: .newItem) {} }
        MenuBarExtra {
            MenuControls(r: receiver).environment(\.interfaceLanguage,language.resolved)
        } label: {
            Image(systemName: receiver.active ? "mic.fill" : receiver.connected ? "mic" : "mic.slash")
                .accessibilityLabel("TypeBye")
        }
    }
}

struct MenuControls: View {
    @Environment(\.interfaceLanguage) private var ui
    @ObservedObject var r: Receiver
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Text(r.tipText(ui))
        StorageMenu(storage:r.storage)
        if r.watching {Text(ui("Fn 就绪") + " · " + ui(r.engine.rawValue))}
        if !r.notice.isEmpty {Text(ui(r.notice))}
        Toggle(ui("Fn 单键听写"),isOn:$r.enableFn)
        Button(ui("显示录音豆面板")) {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        if r.connected { Button(ui("断开连接")) { r.disconnect() } }
        Divider()
        if r.storage.inRecording { Text(ui("退出前请按侧键结束设备录音")) }
        Button(ui("退出 TypeBye")) { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

extension Color {
    static let sea = Color(red:0.025,green:0.57,blue:0.47)
}
struct Surface: ViewModifier {
    @Environment(\.colorScheme) var scheme
    func body(content:Content) -> some View {
        let shape = RoundedRectangle(cornerRadius:18,style:.continuous)
        content.padding(.horizontal,20).padding(.vertical,18)
            .background(scheme == .dark ? Color(white:0.155) : Color.white,in:shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.055)))
            .shadow(color:.black.opacity(0.035),radius:3,y:2)
    }
}
struct Panel: View {
    @ObservedObject var r: Receiver
    var body: some View {
        DeckPanel(r:r, storage:r.storage, archive:r.archive, input:r.localInput)
            .onReceive(Timer.publish(every:2,on:.main,in:.common).autoconnect()) { _ in
                if r.accessibility != FnControl.trusted { r.refreshFn() }
            }
    }
}

struct Preferences: View {
    @Environment(\.interfaceLanguage) private var ui
    @AppStorage(InterfaceLanguage.key) private var language = InterfaceLanguage.chinese
    @ObservedObject var r: Receiver
    @ObservedObject var input: LocalInput
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(ui("设置")).font(.headline)
                Spacer()
                Text("TypeBye  " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "")).foregroundStyle(.secondary).font(.caption)
            }
            Picker(ui("界面语言"),selection:$language) {
                ForEach(InterfaceLanguage.allCases,id:\.self) { value in
                    Text(value == .system ? ui("跟随系统") : value.nativeName).tag(value)
                }
            }
            SpeechPanel(r:r,input:input)
            if r.engine == .qwen {
                Picker(ui("听写语言"),selection:$input.language) {
                    ForEach(SpeechLanguage.allCases,id:\.self) { value in
                        Text(value.title(ui)).tag(value)
                    }
                }.disabled(input.recording || input.processing)
                Picker(ui("输入方式"),selection:$input.delivery) {
                    ForEach(TextDestination.Delivery.allCases,id:\.self) { Text(ui($0.rawValue)).tag($0) }
                }.disabled(input.recording || input.processing)
            } else {
                Text(ui("听写语言由 macOS 键盘设置管理")).font(.callout).foregroundStyle(.secondary)
                Picker(ui("触发方式"),selection:$r.route) {
                    ForEach(DictationRoute.allCases,id:\.self) { Text(ui($0.rawValue)).tag($0) }
                }
            }
            HStack {
                Text("BlackHole 2ch")
                Spacer()
                Text(ui(r.routeError ? "输出异常" : r.routed ? "输出中" : r.driver ? "可用" : "未安装"))
                    .foregroundStyle(.secondary)
                Button { r.checkRoute() } label: {Image(systemName:"arrow.clockwise")}.help(ui("重新检测虚拟声卡"))
            }
            if !r.driver {
                SwiftUI.Link(ui("获取虚拟声卡 ↗"),destination:URL(string:"https://existential.audio/blackhole/")!)
            }
            if r.connected {
                Divider()
                HStack {
                    Text(ui.device(r.name))
                    Spacer()
                    Text(ui("固件 %@", r.firmware.isEmpty ? ui("未知") : r.firmware)).foregroundStyle(.secondary)
                }
                HStack {
                    if r.storage.inRecording { Text(ui("请用侧键停录")).foregroundStyle(.secondary) }
                    Spacer()
                    Button(ui("断开连接")) { r.disconnect() }
                }
            }
            Text(ui("录音豆保留原音，重连飞书后可能同步。")).font(.callout).foregroundStyle(.secondary)
        }.padding(18).frame(width:438).tint(.sea)
    }
}

struct BeanSwitch: ToggleStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration:Configuration) -> some View {
        Button {configuration.isOn.toggle()} label: {
            Capsule().fill(configuration.isOn ? Color.sea : Color.secondary.opacity(0.32))
                .frame(width:36,height:21)
                .overlay(alignment:configuration.isOn ? .trailing : .leading) {
                    Circle().fill(.white).frame(width:17,height:17).shadow(color:.black.opacity(0.16),radius:1,y:1).padding(2)
                }
                .opacity(enabled ? 1 : 0.52)
                .animation(reduceMotion ? nil : .easeOut(duration:0.14),value:configuration.isOn)
                .frame(height:24).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityRepresentation {Toggle(isOn:configuration.$isOn) {configuration.label}.toggleStyle(.switch)}
    }
}
