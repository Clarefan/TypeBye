// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct DeckPanel: View {
    @ObservedObject var r: Receiver
    @ObservedObject var storage: RecorderStorage
    @ObservedObject var archive: ArchiveModel
    @ObservedObject var input: LocalInput
    @State private var settings = false
    @State private var recordings = false
    @State private var capacity = false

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
            Text("TypeBye").font(.system(size:26,weight:.heavy))
                .tracking(-1).accessibilityAddTraits(.isHeader)
            Spacer(minLength:10)
            Text(r.connected ? r.name : "未连接").lineLimit(1).truncationMode(.tail)
                .font(.system(size:12,weight:.medium))
            if let b = r.battery {
                HStack(spacing:4) {
                    Image(systemName:"battery.\(min(4,max(0,(b+12)/25))*25)percent")
                        .font(.system(size:16))
                    Text("\(b)%").font(.system(size:12,weight:.semibold)).monospacedDigit()
                }.foregroundStyle(b <= 15 ? Deck.red : Deck.ink)
                    .accessibilityElement(children:.ignore).accessibilityLabel("电量 \(b)%")
            }
            Button {settings.toggle()} label: {
                Image(systemName:"gearshape").font(.system(size:17,weight:.medium))
                    .frame(width:28,height:32).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("设置").help("设置")
                .popover(isPresented:$settings,arrowEdge:.bottom) {Preferences(r:r,input:input)}
        }.foregroundStyle(Deck.ink).padding(.horizontal,23).frame(height:61)
    }

    private var recordingLabel: String {
        if storage.inRecording {
            if r.errorNote || !r.active {return "豆上录音"}
            return r.framesSeen ? "收音中" : "等待音频"
        }
        return r.errorNote ? "连接异常" : "已连接"
    }

    private var readout: some View {
        ZStack {
            HStack {
                HStack(spacing:8) {
                    RoundedRectangle(cornerRadius:2)
                        .fill(storage.inRecording ? Deck.lit : Deck.rgb(0x91877a))
                        .frame(width:10,height:10)
                        .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(Deck.face,lineWidth:3).padding(-3))
                        .shadow(color:Deck.lit.opacity(storage.inRecording ? 0.6:0),radius:4)
                    Text(recordingLabel)
                }.accessibilityElement(children:.combine)
                Spacer()
                if storage.inRecording {
                    Text(r.framesSeen ? "48 kHz" : "录音中")
                        .font(.system(size:13,weight:.semibold,design:.monospaced))
                } else {
                    Text("按侧键开录").font(.system(size:12,weight:.medium))
                }
            }.foregroundStyle(Deck.ink).font(.system(size:13,weight:.semibold)).padding(.horizontal,26)
            DeckCounter(start:r.startedAt, recording:storage.inRecording)
        }.frame(height:86)
        .help("侧键控制录音，Fn 只控制听写。橙灯熄灭才表示设备已停录。")
    }

    @ViewBuilder private var alertLine: some View {
        if r.connected && (r.errorNote || (storage.inRecording && !r.active)) {
            Text(r.tip).fixedSize(horizontal:false,vertical:true)
        }
        if r.enableFn && !r.accessibility {
            HStack {
                Text("单按 Fn 需要辅助功能权限")
                Spacer()
                Button("打开授权…") { r.requestFn() }.buttonStyle(.plain).underline()
            }
        } else if r.engine == .apple && r.enableFn && !r.notice.isEmpty {
            Text(r.notice).fixedSize(horizontal:false,vertical:true)
        } else if r.connected && r.engine == .qwen && r.enableFn &&
                    !["本地就绪","转写完成","连接后在本机加载模型"].contains(input.status) {
            Text(input.status).fixedSize(horizontal:false,vertical:true)
        } else if r.enableFn && r.active && r.framesSeen && !r.watching {
            Text(r.engine == .apple && !r.routed ? "系统听写需要 BlackHole 2ch" : "请检查 Fn 辅助功能授权")
        } else if r.routeError {
            Button("BlackHole 输出异常 · 重新检测") {r.checkRoute()}.buttonStyle(.plain)
        }
    }

    private var fnLabel: String {
        if !r.enableFn {return "Fn 已关"}
        if input.recording {return "听写中"}
        if input.processing {return "转写中"}
        return r.watching ? "Fn 就绪" : "Fn 听写"
    }

    private var console: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack(spacing:12) {
                TapeMeter(level:r.framesSeen ? r.level:0).padding(.trailing,5)
                Button {r.enableFn.toggle()} label: {
                    DeckKnob(title:fnLabel,angle:r.enableFn ? 44:-44,light:r.enableFn)
                }
                .accessibilityLabel("Fn 单键听写").accessibilityValue(r.enableFn ? fnLabel + " · 开启":"关闭")
                .help("开启或关闭 Fn 单键听写，录音不受影响")
                Button {r.engine = r.engine == .qwen ? .apple : .qwen} label: {
                    DeckKnob(title:r.engine == .qwen ? "Qwen":"macOS",angle:r.engine == .qwen ? -44:44)
                }
                .disabled(!r.hasLocalASR || input.recording || input.processing)
                .accessibilityLabel("听写模型").accessibilityValue(r.engine.rawValue)
                .help(r.hasLocalASR ? "当前 \(r.engine.rawValue) · 点按切换模型" : "当前版本使用系统听写")
                Button {recordings=true} label: {
                    DeckKnob(title:"录音目录",angle:nil)
                }.accessibilityLabel("录音目录").help("查看录音和自动备份设置")
            }.buttonStyle(DeckPress()).padding(.vertical,2)
            Group { alertLine }
                .foregroundStyle(Deck.rgb(0xffbd87)).font(.system(size:12,weight:.medium))
            Rectangle().fill(Deck.type.opacity(0.62)).frame(height:0.7)
            HStack(spacing:8) {
                Button { capacity.toggle() } label: {
                    Text(storage.space.map { (storage.stale ? "上次剩余 " : "剩余 ") + $0.available }
                         ?? (r.connected ? "容量未知" : "设备未连接"))
                        .fixedSize()
                }.buttonStyle(.plain).help("查看已用空间与容量")
                    .popover(isPresented:$capacity,arrowEdge:.top) {
                        StoragePanel(storage:storage,archive:archive).frame(width:368).tint(.sea)
                    }
                Spacer(minLength:0)
                Button {recordings = true} label: {
                    HStack(spacing:6) {
                        Circle().fill(archive.problem ? Deck.lit : archive.automatic ? Deck.rgb(0xa7c4a1):Deck.rgb(0xb3a799))
                            .frame(width:6,height:6)
                        Text(backupText).fixedSize(horizontal:false,vertical:true)
                    }
                }.buttonStyle(.plain).help(archive.detail)
            }
            .foregroundStyle(Deck.type.opacity(0.86)).font(.system(size:12.5,weight:.medium)).monospacedDigit()
        }
        .padding(.horizontal,24).padding(.top,21).padding(.bottom,17)
        .frame(maxWidth:.infinity)
        .background { Rectangle().fill(Deck.face) }
    }

    private var backupText: String {
        guard archive.automatic, archive.connected, !archive.records.isEmpty,
              archive.status.isEmpty, !archive.problem else {return archive.detail}
        return "已备份 \(archive.savedCount) / \(archive.records.count) 段 · 自动同步"
    }
}

private struct DeckCounter: View {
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
                .accessibilityLabel("收音时长").accessibilityValue(value(ctx.date))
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
                .lineLimit(1).fixedSize()
        }.frame(maxWidth:.infinity).contentShape(Rectangle())
    }
}
