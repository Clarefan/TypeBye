// SPDX-License-Identifier: Apache-2.0
// TypeBye control panel.
import AppKit
import SwiftUI

@main
struct TypeByeApp: App {
    @StateObject private var receiver = Receiver()
    var body: some Scene {
        Window("TypeBye", id: "main") {
            Panel(r: receiver)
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
            MenuControls(r: receiver)
        } label: {
            Image(systemName: receiver.active ? "mic.fill" : receiver.connected ? "mic" : "mic.slash")
                .accessibilityLabel("TypeBye")
        }
    }
}

struct MenuControls: View {
    @ObservedObject var r: Receiver
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Text(r.tip)
        StorageMenu(storage:r.storage)
        if r.watching {Text("Fn 单键听写已就绪 · " + r.engine.rawValue)}
        if !r.notice.isEmpty {Text(r.notice)}
        Toggle("Fn 单键听写",isOn:$r.enableFn)
        Button("显示录音豆面板") {
            openWindow(id: "main")
            NSApp.activate(ignoringOtherApps: true)
        }
        if r.connected { Button("断开连接") { r.disconnect() } }
        Divider()
        if r.active { Text("退出前请按侧键结束设备录音") }
        Button("退出 TypeBye") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

extension Color {
    static let sea = Color(red:0.025,green:0.57,blue:0.47)
    static let glow = Color(red:0.46,green:1,blue:0.83)
}
struct Surface: ViewModifier {
    @Environment(\.colorScheme) var scheme
    func body(content:Content) -> some View {
        let shape = RoundedRectangle(cornerRadius:18,style:.continuous)
        content.padding(.horizontal,18).padding(.vertical,15)
            .background(scheme == .dark ? Color(white:0.155) : Color.white,in:shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.055)))
            .shadow(color:.black.opacity(0.035),radius:3,y:2)
    }
}
struct Brand: View {
    var body: some View {
        HStack(spacing:2.4) {
            ForEach([7,14,20,12,6].indices,id:\.self) { i in
                Capsule().fill(Color.sea).frame(width:2.8,height:[7,14,20,12,6][i])
            }
        }.accessibilityHidden(true)
    }
}

struct Panel: View {
    @ObservedObject var r: Receiver
    @Environment(\.colorScheme) var scheme
    @State private var settings = false
    var body: some View {
        VStack(spacing:0) {
            ZStack {
                HStack(spacing:7) {
                    Brand()
                    Text("TypeBye").font(.system(size:16,weight:.bold,design:.rounded))
                }
                HStack {
                    Spacer()
                    Button { settings.toggle() } label: {
                        Image(systemName:"gearshape").font(.system(size:16,weight:.medium))
                            .foregroundStyle(.secondary).frame(width:30,height:30).contentShape(Circle())
                    }.buttonStyle(.plain).help("设置").accessibilityLabel("设置")
                        .popover(isPresented:$settings,arrowEdge:.bottom) {
                            Preferences(r:r,input:r.localInput)
                        }
                }
            }.frame(height:46)
            VStack(spacing:12) {
                SignalPanel(r:r,storage:r.storage)
                SpeechPanel(r:r,input:r.localInput)
                StoragePanel(storage:r.storage,archive:r.archive)
            }
            HStack(spacing:6) {
                Image(systemName:!r.driver && r.engine == .qwen ? "speaker.wave.2" : r.driver && !r.routeError ? "checkmark.circle.fill" : "exclamationmark.circle")
                    .foregroundStyle(!r.driver && r.engine == .qwen ? Color.secondary : r.driver && !r.routeError ? Color.sea : .orange)
                Text(!r.driver && r.engine == .qwen ? "BlackHole 2ch · 可选" : "BlackHole 2ch")
                if r.driver { Text(r.routeError ? "输出异常" : r.routed ? "输出中" : "可用") }
                Spacer()
                if !r.driver {
                    SwiftUI.Link("获取虚拟声卡 ↗", destination: URL(string:"https://existential.audio/blackhole/")!)
                } else if r.routeError {
                    Button("重新检测") {r.checkRoute()}
                } else {
                    Text("保留的录音可能同步至飞书")
                }
            }.font(.system(size:11.5,weight:.medium)).foregroundStyle(.secondary)
                .padding(.horizontal,5).frame(height:40)
        }.padding(.horizontal,16).padding(.bottom,2).frame(width:454)
        .background((scheme == .dark ? Color(white:0.095) : Color(red:0.951,green:0.961,blue:0.965)).ignoresSafeArea())
        .tint(.sea)
        .onReceive(Timer.publish(every:2,on:.main,in:.common).autoconnect()) { _ in
            if r.accessibility != FnControl.trusted { r.refreshFn() }
        }
    }
}

private struct Preferences: View {
    @ObservedObject var r: Receiver
    @ObservedObject var input: LocalInput
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("设置").font(.headline)
                Spacer()
                Text("TypeBye  " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "")).foregroundStyle(.secondary).font(.caption)
            }
            if r.engine == .qwen {
                Picker("输入方式",selection:$input.delivery) {
                    ForEach(TextDestination.Delivery.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.disabled(input.recording || input.processing)
            } else {
                Picker("触发方式",selection:$r.route) {
                    ForEach(DictationRoute.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }
            }
            HStack {
                Text("BlackHole 2ch")
                Spacer()
                Text(r.routeError ? "输出异常" : r.routed ? "输出中" : r.driver ? "可用" : "未安装")
                    .foregroundStyle(.secondary)
                Button { r.checkRoute() } label: {Image(systemName:"arrow.clockwise")}.help("重新检测虚拟声卡")
            }
            if r.connected {
                Divider()
                HStack {
                    Text(r.name)
                    Spacer()
                    Text("固件 " + (r.firmware.isEmpty ? "未知" : r.firmware)).foregroundStyle(.secondary)
                }
                HStack {
                    if r.active { Text("请用侧键停录").foregroundStyle(.secondary) }
                    Spacer()
                    Button("断开连接") { r.disconnect() }
                }
            }
        }.padding(18).frame(width:300)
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
