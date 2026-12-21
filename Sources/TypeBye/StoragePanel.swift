// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct StorageMenu: View {
    @ObservedObject var storage: RecorderStorage
    var body: some View {
        if storage.connected {
            Text((storage.space?.summary ?? "容量未知") + (storage.stale ? " · 待刷新" : ""))
            Text("原音保留在录音豆上")
            Button("刷新存储空间") { storage.refresh() }.disabled(storage.busy)
        }
    }
}

struct StoragePanel: View {
    @ObservedObject var storage: RecorderStorage
    @ObservedObject var archive:ArchiveModel
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:9) {
                Image(systemName:"internaldrive").foregroundStyle(Color.sea)
                    .font(.system(size:16,weight:.medium)).frame(width:25)
                Text("设备存储").font(.system(size:14,weight:.semibold))
                Spacer()
                if let space = storage.space {
                    if storage.stale {Text("上次读数").font(.caption).foregroundStyle(.orange)}
                    Text(space.available + " 可用").font(.system(size:13,weight:.semibold)).monospacedDigit()
                } else {
                    Text(storage.connected ? (storage.busy ? "读取中…" : "容量未知") : "连接后显示").foregroundStyle(.secondary)
                }
                if storage.connected {
                    Button {storage.refresh()} label: {
                        Image(systemName:"arrow.clockwise").font(.system(size:12,weight:.medium))
                            .foregroundStyle(.secondary).frame(width:19,height:20)
                    }.buttonStyle(.plain).disabled(storage.busy)
                        .help("刷新存储空间").accessibilityLabel("刷新存储空间")
                }
            }
            if let space = storage.space {
                VStack(spacing:7) {
                    GeometryReader { geo in
                        Capsule().fill(.primary.opacity(0.08))
                            .overlay(alignment:.leading) {
                                Capsule().fill(space.usedFraction >= 0.9 ? Color.orange : Color.sea)
                                    .frame(width:space.usedFraction == 0 ? 0 : max(2,geo.size.width*space.usedFraction))
                            }
                    }.frame(height:5)
                        .accessibilityElement().accessibilityLabel("已用空间").accessibilityValue(space.detail)
                    HStack {
                        Text(space.detail)
                        Spacer()
                        Text("共 " + space.total)
                    }.font(.system(size:11.5)).foregroundStyle(.secondary).monospacedDigit()
                }.help(storage.updated.map {"更新于 " + $0.formatted(date:.omitted,time:.standard)} ?? "")
            }
            Divider()
            ArchiveRow(storage:storage,archive:archive)
        }.modifier(Surface())
    }
}
