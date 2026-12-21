// SPDX-License-Identifier: Apache-2.0
import SwiftUI

// Metal ring with a recessed grille and a small recording light.
private struct Bean: View {
    let live: Bool
    var body: some View {
        ZStack {
            Circle().fill(AngularGradient(colors:[.white,.gray,.white,Color(white:0.35),.white,.gray,.white],center:.center))
                .shadow(color:.black.opacity(0.32),radius:4,y:3)
            Circle().fill(LinearGradient(colors:[.white,Color(white:0.7),Color(white:0.96)],
                                         startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(Circle().strokeBorder(.black.opacity(0.25),lineWidth:0.6))
                .padding(2)
            Circle().stroke(.white.opacity(0.6),lineWidth:0.8).padding(4)
            VStack(spacing:4) {
                Capsule().fill(live ? Color.orange : Color(white:0.36)).frame(width:9,height:2.5)
                VStack(spacing:1.8) {
                    ForEach(0..<5,id:\.self) { j in
                        HStack(spacing:1.8) {
                            ForEach(0..<[4,5,6,5,4][j],id:\.self) { _ in
                                Circle().fill(Color(white:0.25)).frame(width:1.5,height:1.5)
                            }
                        }
                    }
                }
            }.offset(y:-2)
        }.frame(width:45,height:45).rotationEffect(.degrees(-18)).accessibilityHidden(true)
    }
}

struct WaveTrace: View {
    let history: [Double]
    let level: Double
    var body: some View {
        Canvas { ctx, size in
            let stride = size.width/84, mid = size.height/2
            for i in 0..<84 {
                let index = history.count - 84 + i
                let v = index >= 0 ? history[index] : 0
                let height = max(2.6, min(1,1.42*v*v) * size.height)
                let x = (CGFloat(i)+0.5)*stride
                let rect = CGRect(x:x-1.35,y:mid-height/2,width:2.7,height:height)
                let opacity = v == 0 ? 0.28 : 0.32+Double(i)/122
                ctx.fill(Path(roundedRect:rect,cornerRadius:1.35),with:.color(.glow.opacity(opacity)))
            }
        }.accessibilityLabel("实时电平").accessibilityValue("\(Int(level*100))%")
    }
}

struct SignalPanel: View {
    @ObservedObject var r: Receiver
    @ObservedObject var storage: RecorderStorage
    private var state: String {
        if r.refused {return "设备已拒绝传输"}
        if r.errorNote {return r.connected ? "音频异常" : "连接异常"}
        if r.framesSeen {return "正在收音"}
        if r.active {return "等待音频"}
        if storage.inRecording {return "已有录音 · 未接管"}
        if r.connected {return "已连接"}
        if r.busy {return r.selected == nil ? "正在搜索" : "正在连接"}
        return r.candidates.isEmpty ? "未连接" : r.tip
    }
    private var dot: Color {
        if r.errorNote || r.active || storage.inRecording { return Color(red:1,green:0.64,blue:0.32) }
        return r.connected ? .glow : .white.opacity(0.55)
    }
    private var heading: some View {
        HStack(spacing:12) {
            Bean(live:storage.inRecording)
            VStack(alignment:.leading,spacing:3) {
                Text(r.name).font(.system(size:18,weight:.semibold)).lineLimit(1)
                HStack(spacing:6) {
                    Circle().fill(dot).frame(width:6,height:6).shadow(color:dot.opacity(0.7),radius:4)
                    Text(state).font(.system(size:12,weight:.medium)).foregroundStyle(.white.opacity(0.82))
                    if r.framesSeen && !r.errorNote {
                        Text("·  48 kHz").font(.system(size:12)).foregroundStyle(.white.opacity(0.62))
                    }
                }
            }
            Spacer(minLength:0)
            if r.busy {
                ProgressView().controlSize(.small).environment(\.colorScheme,.dark)
            } else if !r.connected && (!r.candidates.isEmpty || r.noBluetooth) {
                Button { Task { await r.scan() } } label: {
                    Label("重新搜索",systemImage:"arrow.clockwise")
                        .font(.system(size:12,weight:.medium))
                        .foregroundStyle(.white.opacity(0.84)).frame(minHeight:30)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).fixedSize()
            }
            if let b=r.battery {
                HStack(spacing:6) {
                    Image(systemName: "battery.\(min(4,max(0,(b+12)/25))*25)percent")
                        .font(.system(size:17)).foregroundStyle(b <= 15 ? Color.orange : .glow)
                        .accessibilityHidden(true)
                    Text("\(b)%").font(.system(size:13,weight:.medium)).monospacedDigit()
                }.accessibilityLabel("电量 \(b)%")
            }
        }
    }
    private var measures: some View {
        VStack(spacing:9) {
            ZStack {
                WaveTrace(history:r.history,level:r.level)
                if !r.active || r.errorNote {
                    Text(r.errorNote ? "请检查连接" : storage.inRecording ? "请先用侧键停止已有录音" : "按侧键开始收音")
                        .font(.system(size:13,weight:.medium)).foregroundStyle(Color.glow)
                        .padding(.horizontal,13).padding(.vertical,6)
                        .background(Color(red:0.08,green:0.21,blue:0.21),in:Capsule())
                }
            }.frame(height:47)
            TimelineView(.periodic(from:.now,by:1)) { ctx in
                let t = max(0,Int(ctx.date.timeIntervalSince(r.startedAt ?? ctx.date)))
                let duration = String(format:"%02d:%02d:%02d",t/3600,t/60%60,t%60)
                Text(verbatim:duration)
                    .font(.system(size:21,weight:.semibold,design:.rounded))
                    .monospacedDigit()
                    .accessibilityLabel("收音时长")
                    .accessibilityValue(duration)
            }
            .frame(maxWidth:.infinity, minHeight:27, maxHeight:27, alignment:.center)
        }
    }
    private var choice: Candidate? { r.candidates.first { $0.id == r.selected } }
    private var deviceLabel: some View {
        HStack(spacing:8) {
            if let choice {
                Text(choice.name).lineLimit(1)
                Text(verbatim:choice.suffix).monospacedDigit().fixedSize()
                    .foregroundStyle(.white.opacity(0.90))
                Spacer(minLength:0)
                Text(choice.signal).font(.system(size:12)).monospacedDigit()
                    .foregroundStyle(.white.opacity(0.72)).fixedSize()
            } else {
                Text("选择录音豆")
                Spacer(minLength:0)
            }
            if r.candidates.count > 1 {
                Image(systemName:"chevron.up.chevron.down").font(.system(size:11,weight:.semibold))
            }
        }
        .font(.system(size:13,weight:.medium)).foregroundStyle(.white)
        .padding(.horizontal,14).frame(maxWidth:.infinity,minHeight:40)
        .background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:11))
        .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(.white.opacity(0.12)))
        .contentShape(Rectangle())
        .accessibilityElement(children:.combine)
        .accessibilityLabel(choice?.label ?? "选择录音豆")
        .help(choice?.label ?? "请核对设备名称和尾号")
    }
    @ViewBuilder private var pairing: some View {
        if r.candidates.isEmpty {
            HStack(spacing:16) {
                Text(r.tip).font(.system(size:13)).lineSpacing(3)
                    .foregroundStyle(r.errorNote ? Color.orange : Color.white.opacity(0.83))
                    .frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
                if r.noBluetooth {
                    Button("蓝牙设置") {
                        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth") {
                            NSWorkspace.shared.open(url)
                        }
                    }.buttonStyle(PairingAction())
                } else {
                    Button(r.busy ? "搜索中…" : "搜索录音豆") { Task { await r.scan() } }
                        .buttonStyle(PairingAction()).disabled(r.busy)
                }
            }
        } else {
            HStack(spacing:12) {
                if r.candidates.count == 1 {
                    deviceLabel
                } else {
                    Menu {
                        Picker("设备",selection:$r.selected) {
                            Text("选择录音豆").tag(nil as UUID?)
                            ForEach(r.candidates) { c in Text(c.label).tag(c.id as UUID?) }
                        }.pickerStyle(.inline)
                    } label: { deviceLabel }
                    .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain)
                    .disabled(r.busy).accessibilityLabel("选择录音豆")
                    .accessibilityValue(choice?.label ?? "未选择")
                }
                Button(r.busy ? "连接中…" : "连接") { Task { await r.connect() } }
                    .buttonStyle(PairingAction()).disabled(r.busy || choice == nil)
            }
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:r.connected ? 12 : 20) {
            heading
            if r.connected {
                measures
                if r.errorNote {Text(r.tip).font(.callout).foregroundStyle(.orange).fixedSize(horizontal:false,vertical:true)}
            } else {
                pairing
            }
        }.padding(.horizontal,20).padding(.top,20).padding(.bottom,r.connected ? 17 : 20)
            .fixedSize(horizontal:false,vertical:true).foregroundStyle(.white)
            .background {
                ZStack {
                    LinearGradient(colors:[Color(red:0.075,green:0.18,blue:0.18),Color(red:0.045,green:0.10,blue:0.135)],
                                   startPoint:.topLeading,endPoint:.bottomTrailing)
                    RadialGradient(colors:[Color.sea.opacity(0.37),.clear],
                                   center:UnitPoint(x:0.85,y:-0.24),startRadius:1,endRadius:245)
                }.clipShape(RoundedRectangle(cornerRadius:20,style:.continuous))
            }
            .shadow(color:.black.opacity(0.09),radius:6,y:3)
    }
}

private struct PairingAction: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.semibold)).lineLimit(1)
            .padding(.horizontal,18).frame(minWidth:92,minHeight:40).fixedSize()
            .foregroundStyle(enabled ? Color(red:0.03,green:0.18,blue:0.16) : Color.white.opacity(0.55))
            .background(enabled ? Color.glow : Color.white.opacity(0.09),in:RoundedRectangle(cornerRadius:11))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
    }
}
