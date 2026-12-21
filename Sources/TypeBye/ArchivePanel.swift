// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import OpenBeanKit

struct ArchiveRow:View {
    @Environment(\.interfaceLanguage) private var ui
    @ObservedObject var storage:RecorderStorage
    @ObservedObject var archive:ArchiveModel
    @State private var open=false
    var body:some View {
        HStack(spacing:8) {
            VStack(alignment:.leading,spacing:4) {
                Text(ui("Mac 备份")).font(.system(size:13,weight:.medium))
                Text(archive.detail(ui))
                    .font(.system(size:12)).foregroundStyle(archive.problem ? Color.orange : Color.secondary)
                    .fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
            Button(ui("录音目录")) {open=true}.buttonStyle(.bordered)
        }.sheet(isPresented:$open) {
            ArchiveSheet(storage:storage,archive:archive)
        }
    }
}
struct ArchiveSheet:View {
    @Environment(\.interfaceLanguage) private var ui
    @ObservedObject var storage:RecorderStorage
    @ObservedObject var archive:ArchiveModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirm=false
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:10) {
                Image(systemName:"folder.fill").font(.title2).foregroundStyle(Color.sea)
                Text(ui("录音目录")).font(.system(size:17,weight:.semibold))
                Spacer()
                Button(ui("打开文件夹")) {archive.reveal()}.disabled(archive.records.isEmpty)
                Button(ui("完成")) {dismiss()}.keyboardShortcut(.defaultAction)
            }
            HStack {
                VStack(alignment:.leading,spacing:4) {
                    Text(ui("自动备份到这台 Mac")).font(.headline)
                    Text(ui("连接和停录后复制原音。两边的文件各自保留。"))
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle(ui("自动备份到这台 Mac"),isOn:Binding(get:{archive.automatic},set:{on in
                    if on {confirm=true} else {
                        archive.enable(false)
                    }
                })).toggleStyle(BeanSwitch()).labelsHidden()
                    .disabled(!archive.canConfigure || storage.busy || storage.inRecording)
            }
            Divider()
            HStack {
                Text(archive.detail(ui)).foregroundStyle(archive.problem ? Color.orange : Color.secondary)
                    .font(.callout)
                Spacer()
                Button(ui("立即同步")) {storage.refresh()}
                    .disabled(!archive.automatic || !archive.canConfigure || storage.busy || storage.inRecording)
            }
            if archive.working {ProgressView(value:archive.progress).tint(Color.sea)}
            HStack {
                Text(ui("开始时间（北京时间）"))
                Spacer()
                Text(ui("时长")).frame(width:64,alignment:.trailing)
                Text(ui("备份状态")).frame(width:92,alignment:.trailing)
            }.font(.callout).foregroundStyle(.secondary)
            if archive.records.isEmpty {
                Text(ui("还没有本地录音")).foregroundStyle(.secondary)
                    .frame(maxWidth:.infinity,minHeight:115)
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(archive.records,id:\.filename) {r in
                            HStack(spacing:10) {
                                Image(systemName:r.sha256 == nil ? "arrow.down.circle" : "waveform")
                                    .frame(width:22).foregroundStyle(r.sha256 == nil ? Color.secondary : Color.sea)
                                Text(r.file.startDate.map{MacArchive.stamp($0)} ?? ui("时间未知"))
                                    .font(.system(size:12,weight:.medium)).monospacedDigit()
                                Spacer()
                                Text(MacArchive.duration(r.durationMs)).monospacedDigit()
                                    .frame(width:64,alignment:.trailing)
                                Text(ui(r.sha256 == nil ? "待备份" : "已备份"))
                                    .font(.callout).foregroundStyle(r.sha256 == nil ? Color.secondary : Color.sea)
                                    .frame(width:92,alignment:.trailing)
                            }.frame(height:40)
                            Divider()
                        }
                    }
                }.frame(height:245)
            }
        }.frame(width:450).padding(22).tint(Color.sea)
        .alert(ui("自动备份这颗录音豆？"),isPresented:$confirm) {
            Button(ui("取消"),role:.cancel){}
            Button(ui("开启备份")){archive.enable(true);storage.refresh()}
        } message:{Text(ui("会把这颗录音豆上现有和以后的录音复制到 Mac 的应用支持目录。两边独立保留。"))}
    }
}
