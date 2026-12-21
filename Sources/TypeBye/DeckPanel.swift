// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct DeckPanel: View {
    @Environment(\.interfaceLanguage) private var ui
    @ObservedObject var r: Receiver
    @ObservedObject var storage: RecorderStorage
    @ObservedObject var archive: ArchiveModel
    @ObservedObject var input: LocalInput
    @State private var settings = false
    @State private var recordings = false
    @State private var capacity = false
    @State private var detail: Status?
    @State private var expiredNotice: String?

    var body: some View {
        VStack(spacing:0) {
            heading
            TapeReels(transport:storage.transport)
                .padding(.bottom,r.connected ? 0:16)
            if r.connected {
                readout
            } else {
                SignalPanel(r:r)
                Divider().overlay(Deck.type.opacity(0.32)).padding(.horizontal,22).background(Deck.face)
            }
            console
        }
        .frame(width:454)
        .fixedSize(horizontal:false,vertical:true)
        .modifier(DeckCasing())
        .padding(.horizontal,6).padding(.bottom,7).padding(.top,3)
        .background(Deck.rgb(0xe9dfce).ignoresSafeArea())
        .sheet(isPresented:$recordings) { ArchiveSheet(storage:storage,archive:archive) }
    }

    private var heading: some View {
        HStack(spacing:10) {
            Text("TypeBye").font(.custom(Wordmark.postScriptName,fixedSize:25))
                .tracking(-0.1).foregroundStyle(Deck.ink).accessibilityAddTraits(.isHeader)
            Spacer(minLength:10)
            if let b = r.battery {
                HStack(spacing:4) {
                    Image(systemName:"battery.\(min(4,max(0,(b+12)/25))*25)percent")
                        .font(.system(size:16))
                    Text("\(b)%").font(.system(size:12,weight:.semibold)).monospacedDigit()
                }.foregroundStyle(b <= 15 ? Deck.red : Deck.ink)
                    .accessibilityElement(children:.ignore).accessibilityLabel(ui("电量 %d%%",b))
            }
            Button {settings.toggle()} label: {
                Image(systemName:"gearshape").font(.system(size:17,weight:.medium)).foregroundStyle(Deck.ink)
                    .frame(width:28,height:32).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(ui("设置")).help(ui("设置"))
                .popover(isPresented:$settings,arrowEdge:.bottom) {Preferences(r:r,input:input)}
        }.padding(.horizontal,23).frame(height:61)
    }

    private var recordingLabel: String {
        ui(storage.inRecording ? "录音中" : r.errorNote ? "连接异常" : "已连接")
    }

    private var needsNewRecording: Bool {
        r.connected && storage.inRecording && r.awaitingStop && !r.active && !r.errorNote &&
            r.enableFn && r.accessibility && (r.engine == .qwen || r.driver)
    }

    private var actionLabel: String {
        ui(DeckAction.key(recording:storage.inRecording, enabled:r.enableFn, watching:r.watching,
                          listening:input.recording, processing:input.processing, local:r.engine == .qwen,
                          needsAccess:!r.accessibility, needsNewRecording:needsNewRecording))
    }

    private var readout: some View {
        ZStack {
            HStack {
                HStack(spacing:8) {
                    RecordingLamp(lit:storage.inRecording)
                    Text(recordingLabel)
                }.accessibilityElement(children:.combine)
                Spacer()
                Text(actionLabel).font(.system(size:12,weight:.medium))
                    .lineLimit(1).minimumScaleFactor(0.86).frame(width:119,alignment:.trailing)
            }.foregroundStyle(Deck.ink).font(.system(size:13,weight:.semibold)).padding(.horizontal,26)
            DeckCounter(start:r.startedAt, recording:storage.inRecording)
        }.frame(height:86)
        .help(ui("侧键控制录音，Fn 只控制听写。橙灯熄灭才表示设备已停录。"))
    }

    private var fnLabel: String {
        if !r.enableFn {return "Fn 已关"}
        if input.recording {return "听写中"}
        if input.processing {return "转写中"}
        return r.watching ? "Fn 就绪" : "Fn 听写"
    }

    private struct Status: Identifiable {
        enum Action { case details, authorize, audio, archive }
        let text: String
        var full: String? = nil
        var action: Action = .details
        var id: String { full ?? text }
    }

    private var speechNotice: String? {
        guard r.connected, r.enableFn else {return nil}
        if r.engine == .apple {return r.notice.isEmpty ? nil : r.notice}
        guard !["本地就绪","转写完成","连接后在本机加载模型"].contains(input.status) else {return nil}
        return input.status
    }

    private var status: Status {
        if r.enableFn && !r.accessibility {
            return Status(text:ui("Fn 需要授权") + " · " + ui("打开授权…"),
                          full:ui("单按 Fn 需要辅助功能权限"),action:.authorize)
        }
        if r.connected && r.errorNote {
            return Status(text:ui("音频接收异常 · 查看详情"),full:r.tipText(ui))
        }
        if r.routeError {
            return Status(text:ui("BlackHole 输出异常 · 重新检测"),action:.audio)
        }
        if r.enableFn && r.active && r.framesSeen && !r.watching {
            return Status(text:ui(r.engine == .apple && !r.routed ? "系统听写需要 BlackHole 2ch" : "请检查 Fn 辅助功能授权"))
        }
        if needsNewRecording {
            return Status(text:ui("按侧键停录，等橙灯灭后再按一次"),full:ui(Receiver.restartAdvice))
        }
        if let key = speechNotice, key != expiredNotice {
            return Status(text:ui(key))
        }
        if archive.problem {return Status(text:archive.detail(ui),action:.archive)}
        return Status(text:archive.detail(ui),action:.archive)
    }

    private var statusButton: some View {
        let item = status
        let attention = item.action != .archive || archive.problem
        return Button {
            switch item.action {
            case .authorize: r.requestFn()
            case .audio: r.checkRoute()
            case .archive: recordings = true
            case .details: detail = item
            }
        } label: {
            HStack(spacing:6) {
                Circle().fill(attention ? Deck.lit : archive.automatic ? Deck.rgb(0xa7c4a1):Deck.rgb(0xb3a799))
                    .frame(width:6,height:6)
                Text(item.text).lineLimit(1).minimumScaleFactor(0.92).truncationMode(.tail)
                    .foregroundStyle(attention ? Deck.rgb(0xffbd87) : Deck.type.opacity(0.86))
                    .font(.system(size:12.5,weight:.medium)).monospacedDigit()
                    .underline(item.action == .authorize || item.action == .audio)
                if item.action == .details && item.full != nil {
                    Image(systemName:"chevron.right").font(.system(size:10,weight:.semibold))
                        .foregroundStyle(Deck.rgb(0xffbd87)).accessibilityHidden(true)
                }
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(item.full ?? item.text)
        .accessibilityLabel(item.text)
        .popover(item:$detail,arrowEdge:.bottom) { value in
            DeckStatusDetail(message:value.full ?? value.text, backup:archive.detail(ui))
        }
        .task(id:speechNotice) {
            expiredNotice = nil
            guard let key = speechNotice, !input.recording, !input.processing,
                  !input.warmingUp, key != "模型加载失败，可切回 macOS 听写。" else {return}
            do {try await Task.sleep(for:.seconds(7))} catch {return}
            if !Task.isCancelled {expiredNotice = key}
        }
    }

    private var console: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack(spacing:12) {
                TapeMeter(level:r.framesSeen ? r.level:0).padding(.trailing,5)
                Button {r.enableFn.toggle()} label: {
                    DeckKnob(title:ui(fnLabel),angle:r.enableFn ? 44:-44,light:r.enableFn)
                }
                .accessibilityLabel(ui("Fn 单键听写")).accessibilityValue(r.enableFn ? ui(fnLabel) + " · " + ui("开启"):ui("关闭"))
                .help(ui("开启或关闭 Fn 单键听写，录音不受影响"))
                Button {r.engine = r.engine == .qwen ? .apple : .qwen} label: {
                    DeckKnob(title:r.engine == .qwen ? "Qwen":"macOS",angle:r.engine == .qwen ? -44:44)
                }
                .disabled(!r.hasLocalASR || input.recording || input.processing)
                .accessibilityLabel(ui("听写模型")).accessibilityValue(ui(r.engine.rawValue))
                .help(r.hasLocalASR ? ui("当前 %@ · 点按切换模型",ui(r.engine.rawValue)) : ui("当前版本使用系统听写"))
                Button {recordings=true} label: {
                    DeckKnob(title:ui("录音目录"),angle:nil)
                }.accessibilityLabel(ui("录音目录")).help(ui("查看录音和自动备份设置"))
            }.buttonStyle(DeckPress()).padding(.vertical,2)
            Rectangle().fill(Deck.type.opacity(0.62)).frame(height:0.7)
            HStack(spacing:8) {
                Button { capacity.toggle() } label: {
                    Text(storage.space.map { ui(storage.stale ? "上次剩余 %@" : "剩余 %@",$0.available) }
                         ?? ui(r.connected ? "容量未知" : "设备未连接"))
                        .foregroundStyle(Deck.type.opacity(0.86))
                        .font(.system(size:12.5,weight:.medium)).monospacedDigit().fixedSize()
                }.buttonStyle(.plain).help(ui("查看已用空间与容量"))
                    .popover(isPresented:$capacity,arrowEdge:.top) {
                        StoragePanel(storage:storage,archive:archive).frame(width:368).tint(.sea)
                    }
                Spacer(minLength:0)
                statusButton
            }
        }
        .padding(.horizontal,24).padding(.top,21).padding(.bottom,17)
        .frame(maxWidth:.infinity)
        .background { Rectangle().fill(Deck.face) }
    }

}

// The deck uses fixed ink colors. Popovers have their own opaque surface and
// matching text colors, independent of the button or the material behind them.
struct DeckStatusDetail: View {
    @Environment(\.colorScheme) private var scheme
    let message: String
    let backup: String

    var body: some View {
        let dark = scheme == .dark
        let ink = dark ? Deck.rgb(0xfffaf1) : Deck.rgb(0x1d201d)
        let secondaryInk = dark ? Deck.rgb(0xdddcd4) : Deck.rgb(0x454942)
        let paper = dark ? Deck.rgb(0x272826) : Deck.rgb(0xfcfaf6)
        VStack(alignment:.leading,spacing:13) {
            Text(message)
                .font(.system(size:14,weight:.regular))
                .lineSpacing(4)
                .foregroundStyle(ink)
            Rectangle().fill(ink.opacity(0.17)).frame(height:1)
            HStack(alignment:.firstTextBaseline,spacing:8) {
                Image(systemName:"internaldrive").accessibilityHidden(true)
                Text(backup).monospacedDigit()
            }
            .font(.system(size:13,weight:.medium))
            .foregroundStyle(secondaryInk)
        }
        .lineLimit(nil).multilineTextAlignment(.leading)
        .padding(.horizontal,19).padding(.vertical,17)
        .frame(width:342,alignment:.leading)
        .fixedSize(horizontal:false,vertical:true)
        .background(paper.ignoresSafeArea())
    }
}

private struct DeckCounter: View {
    @Environment(\.interfaceLanguage) private var ui
    let start: Date?
    let recording: Bool
    private func value(_ date: Date) -> String {
        guard recording else {return "00:00:00"}
        guard let start else {return "--:--:--"}
        let t=max(0,Int(date.timeIntervalSince(start)))
        return String(format:"%02d:%02d:%02d",t/3600,t/60%60,t%60)
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:1)) { ctx in
            Text(verbatim:value(ctx.date)).font(.system(size:26,weight:.bold,design:.monospaced))
                .tracking(0.8).monospacedDigit().foregroundStyle(Deck.type)
                .padding(.horizontal,12).padding(.vertical,5)
                .background(Deck.face)
                .overlay(Rectangle().strokeBorder(Deck.type,lineWidth:1.8))
                .overlay(Rectangle().stroke(Deck.face,lineWidth:1.5).padding(-0.7))
                .background(Deck.rgb(0x867c65).offset(x:-6,y:5))
                .background(Deck.face.offset(x:-10,y:8))
                .offset(y:-3)
                .accessibilityLabel(ui("收音时长")).accessibilityValue(value(ctx.date))
        }
    }
}

private struct DeckPress: ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.offset(y:configuration.isPressed ? 2:0)
            .brightness(configuration.isPressed ? -0.08:0)
    }
}

private struct DeckKnob: View {
    let title: String
    let angle: Double?
    var light = false
    var body: some View {
        VStack(spacing:12) {
            ZStack {
                Circle().fill(Deck.rgb(0x645642)).offset(y:4)
                    .shadow(color:.black.opacity(0.64),radius:2,y:2)
                Circle().fill(Deck.rgb(0xaea18a)).offset(y:2)
                Circle().fill(Deck.metal)
                    .overlay(Circle().strokeBorder(.white.opacity(0.35),lineWidth:1))
                    .overlay(Circle().strokeBorder(Deck.rgb(0xb49b73).opacity(0.32),lineWidth:0.8).padding(3))
                if let angle {
                    Capsule().fill(light ? Deck.red:Deck.ink).frame(width:3,height:15)
                        .offset(y:-16).rotationEffect(.degrees(angle))
                        .animation(.easeInOut(duration:0.18),value:angle)
                } else {
                    Image(systemName:"folder").font(.system(size:17,weight:.medium)).foregroundStyle(Deck.rgb(0x443a28))
                }
            }.frame(width:52,height:52)
            Text(title).font(.system(size:13,weight:.medium)).foregroundStyle(Deck.type)
                .lineLimit(1).minimumScaleFactor(0.86)
        }.frame(maxWidth:.infinity).contentShape(Rectangle())
    }
}

// The hardware can record while the Mac receives audio and Fn captures a short phrase.
enum DeckAction {
    static func key(recording:Bool, enabled:Bool, watching:Bool, listening:Bool,
                    processing:Bool, local:Bool, needsAccess:Bool = false, needsNewRecording:Bool = false) -> String {
        guard recording else {return "按侧键录音"}
        if processing {return "转写中"}
        if listening {return "按 Fn 结束"}
        guard enabled else {return "Fn 已关"}
        if needsAccess {return "Fn 需要授权"}
        if needsNewRecording {return "重开录音用 Fn"}
        guard watching else {return "Fn 暂不可用"}
        return local ? "按 Fn 听写" : "Fn 系统听写"
    }
}
