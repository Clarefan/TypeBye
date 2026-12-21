// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct SpeechPanel: View {
    @Environment(\.interfaceLanguage) private var ui
    @ObservedObject var r: Receiver
    @ObservedObject var input: LocalInput
    @Environment(\.colorScheme) var scheme
    private var detail: String {
        if !r.enableFn {return "听写已关闭，仍可用作无线麦克风"}
        if r.storage.inRecording && !r.active {return "当前录音无法听写。下一段请先连接，再按侧键录音。"}
        if r.engine == .apple && !r.notice.isEmpty {return r.notice}
        if r.engine == .qwen && r.connected && !["本地就绪","转写完成","连接后在本机加载模型"].contains(input.status) {
            return input.status
        }
        if r.active && !r.watching {
            if r.engine == .apple && !r.routed {return "系统听写需要 BlackHole 2ch"}
            return r.framesSeen ? "请检查 Fn 辅助功能授权" : "等待录音豆传入声音"
        }
        if !r.hasLocalASR {return "macOS 听写 · 点入输入框，按 Fn 开始或结束"}
        return r.engine == .qwen ? "点入输入框，按 Fn 开始，再按一次输入" : "点入输入框，按 Fn 开始，再按一次结束"
    }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:9) {
                Text("Fn").font(.system(size:12,weight:.semibold,design:.rounded))
                    .frame(width:25,height:19).foregroundStyle(Color.sea)
                    .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color.sea,lineWidth:1.3))
                Text(ui("单键听写")).font(.system(size:14,weight:.semibold))
                if r.watching {
                    Text(ui(input.recording ? "听写中" : input.processing ? "转写中" : "已就绪"))
                        .font(.system(size:12,weight:.medium)).foregroundStyle(Color.sea)
                }
                Spacer()
                Toggle(ui("Fn 单键听写"),isOn:$r.enableFn).labelsHidden().toggleStyle(BeanSwitch())
            }
            if r.enableFn && r.hasLocalASR {
                HStack(spacing:2) {
                    ForEach(VoiceEngine.allCases,id:\.self) { engine in
                        let selected = engine == r.engine
                        Button {
                            withAnimation(.easeInOut(duration:0.14)) {r.engine = engine}
                        } label: {
                            HStack(spacing:7) {
                                Image(systemName:engine == .qwen ? "waveform" : "apple.logo")
                                    .foregroundStyle(selected && engine == .qwen ? Color.sea : .primary)
                                Text(ui(engine.rawValue))
                            }.font(.system(size:13,weight:selected ? .semibold : .medium))
                                .frame(maxWidth:.infinity).frame(height:30)
                                .background {
                                    if selected {
                                        RoundedRectangle(cornerRadius:9,style:.continuous)
                                            .fill(scheme == .dark ? Color(white:0.31) : .white)
                                            .shadow(color:.black.opacity(0.10),radius:2,y:1)
                                    }
                                }.contentShape(Rectangle())
                        }.buttonStyle(.plain).foregroundStyle(selected ? Color.primary : .secondary)
                            .accessibilityLabel(ui(engine.rawValue)).accessibilityAddTraits(selected ? .isSelected : [])
                            .disabled(input.recording || input.processing)
                    }
                }.padding(3).background(.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:12,style:.continuous))
            }
            HStack(spacing:5) {
                if r.enableFn && !r.accessibility {
                    Text(ui("单按 Fn 需要辅助功能权限"))
                    Spacer()
                    Button(ui("打开授权…")) { r.requestFn() }.buttonStyle(.link)
                } else {
                    Text(ui(detail)).fixedSize(horizontal:false,vertical:true)
                    Spacer(minLength:0)
                    if r.enableFn && r.engine == .qwen {
                        Text(ui("每段 ≤ 120 秒")).monospacedDigit().fixedSize()
                    }
                }
            }.font(.system(size:12)).foregroundStyle(.secondary).frame(minHeight:16)
        }.modifier(Surface())
    }
}
