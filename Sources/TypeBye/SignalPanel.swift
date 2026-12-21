// SPDX-License-Identifier: Apache-2.0
import SwiftUI

// Recorder search and explicit selection before connecting.
struct SignalPanel: View {
    @Environment(\.interfaceLanguage) private var ui
    @ObservedObject var r: Receiver

    private var heading: some View {
        HStack(spacing:10) {
            Text(ui(r.busy ? (r.selected == nil ? "正在搜索…" : "正在连接…") :
                    r.errorNote ? "连接异常" : r.candidates.isEmpty ? "连接录音豆" : r.tipText(ui)))
                .font(.system(size:13,weight:.semibold))
                .fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
            if r.busy {
                ProgressView().controlSize(.small).environment(\.colorScheme,.dark)
            } else if !r.candidates.isEmpty || r.noBluetooth {
                Button { Task { await r.scan() } } label: {
                    Label(ui("重新搜索"),systemImage:"arrow.clockwise")
                        .font(.system(size:12,weight:.medium))
                        .foregroundStyle(Deck.type.opacity(0.88))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).fixedSize()
            }
        }.frame(minHeight:18)
    }
    private var choice: Candidate? { r.candidates.first { $0.id == r.selected } }
    private var deviceLabel: some View {
        HStack(spacing:8) {
            if let choice {
                Text(ui.device(choice.name)).lineLimit(1)
                Text(verbatim:choice.suffix).monospacedDigit().fixedSize()
                    .foregroundStyle(.white.opacity(0.90))
                Spacer(minLength:0)
                Text(ui(choice.signal)).font(.system(size:12)).monospacedDigit()
                    .foregroundStyle(.white.opacity(0.72)).fixedSize()
            } else {
                Text(ui("选择录音豆"))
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
        .accessibilityLabel(choice?.label(ui) ?? ui("选择录音豆"))
        .help(choice?.label(ui) ?? ui("请核对设备名称和尾号"))
    }
    @ViewBuilder private var pairing: some View {
        if r.candidates.isEmpty {
            HStack(spacing:16) {
                Text(r.tipText(ui)).font(.system(size:13)).lineSpacing(3)
                    .foregroundStyle(r.errorNote ? Color.orange : Color.white.opacity(0.83))
                    .frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
                if r.noBluetooth {
                    Button(ui("蓝牙设置")) {
                        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth") {
                            NSWorkspace.shared.open(url)
                        }
                    }.buttonStyle(PairingAction())
                } else {
                    Button(ui(r.busy ? "搜索中…" : "搜索录音豆")) { Task { await r.scan() } }
                        .buttonStyle(PairingAction()).disabled(r.busy)
                }
            }
        } else {
            HStack(spacing:12) {
                if r.candidates.count == 1 {
                    deviceLabel
                } else {
                    Menu {
                        Picker(ui("设备"),selection:$r.selected) {
                            Text(ui("选择录音豆")).tag(nil as UUID?)
                            ForEach(r.candidates) { c in Text(c.label(ui)).tag(c.id as UUID?) }
                        }.pickerStyle(.inline)
                    } label: { deviceLabel }
                    .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain)
                    .disabled(r.busy).accessibilityLabel(ui("选择录音豆"))
                    .accessibilityValue(choice?.label(ui) ?? ui("未选择"))
                }
                Button(ui(r.busy ? "连接中…" : "连接")) { Task { await r.connect() } }
                    .buttonStyle(PairingAction()).disabled(r.busy || choice == nil)
            }
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            heading
            pairing
        }.padding(.horizontal,20).padding(.vertical,14)
            .fixedSize(horizontal:false,vertical:true).foregroundStyle(Deck.type)
            .background { Rectangle().fill(Deck.face) }
    }
}

private struct PairingAction: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.semibold)).lineLimit(1)
            .padding(.horizontal,18).frame(minWidth:92,minHeight:40).fixedSize()
            .foregroundStyle(enabled ? Deck.ink : Color.white.opacity(0.55))
            .background(enabled ? Deck.paper : Color.white.opacity(0.09),in:RoundedRectangle(cornerRadius:11))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
    }
}
