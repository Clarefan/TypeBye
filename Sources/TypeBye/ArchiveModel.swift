// SPDX-License-Identifier: Apache-2.0
import Foundation
import OpenBeanKit
import Combine
import AppKit

@MainActor final class ArchiveModel:ObservableObject {
    @Published private(set) var records=[MacArchive.Record]()
    @Published private(set) var automatic=false
    @Published private(set) var connected=false
    @Published private(set) var working=false
    @Published private(set) var status=""
    @Published private(set) var problem=false
    @Published private(set) var progress=0.0
    private(set) var archive:MacArchive?
    private var job=UUID()
    let directory:URL
    private var unavailable=false
    var savedCount:Int {records.filter{$0.sha256 != nil}.count}
    private var transfer: (index:Int,total:Int)?
    func detail(_ ui:InterfaceLanguage) -> String {
        if working, let transfer {
            return ui("同步中 %d / %d · %d%%",transfer.index,transfer.total,Int(progress*100))
        }
        if !status.isEmpty { return ui(status) }
        if !connected && !records.isEmpty {return ui("本机已有 %d 段 · 未连接",savedCount)}
        if !records.isEmpty {
            let mode = ui(automatic ? "自动同步" : "同步已暂停")
            return ui("已备份 %d / %d 段", savedCount, records.count) + " · " + mode
        }
        return ui(connected ? "开启后同步设备目录和录音" : "连接录音豆后可同步")
    }
    static var defaultDirectory: URL {
        URL.applicationSupportDirectory
            .appendingPathComponent("TypeBye",isDirectory:true)
            .appendingPathComponent("Recordings",isDirectory:true)
    }
    init(directory:URL?=nil) {
        self.directory=directory ?? Self.defaultDirectory
        guard let d=try? Data(contentsOf:self.directory.appendingPathComponent("index.json")),
              let old=try? JSONDecoder().decode(MacArchive.Index.self,from:d) else {return}
        let vault=MacArchive(dir:self.directory,device:old.device)
        if let state=try? vault.load() {archive=vault; apply(state)}
        else {issue("备份目录无法读取，请检查本机文件")}
    }
    private func apply(_ state:MacArchive.Index) {
        records=state.records.values.sorted{$0.id>$1.id}
        automatic=state.auto
    }
    private func issue(_ text:String) {status=text;problem=true}
    func attach(key:String?) {
        pauseJob()
        connected=true;unavailable=false
        let exists=FileManager.default.fileExists(atPath:directory.appendingPathComponent("index.json").path)
        guard let key else {
            unavailable=true
            issue("无法核对设备，已暂停备份")
            return
        }
        let vault=MacArchive(dir:directory,device:key)
        do {
            if exists {apply(try vault.load())}
            else {
                if !records.isEmpty || automatic {throw MacArchive.Problem.missing}
                records=[];automatic=false
            }
            archive=vault;status="";problem=false
        } catch {
            unavailable=true
            issue("设备或备份目录不匹配，已暂停同步")
        }
    }
    func detached() {
        pauseJob()
        connected=false;unavailable=false
        if !problem {status=""}
    }
    var canConfigure:Bool {connected && !unavailable && archive != nil && !working}
    func enable(_ on:Bool) {
        guard canConfigure, let archive else {return}
        do {
            let state=try archive.update([],automatic:on)
            apply(state);status="";problem=false
        } catch {unavailable=true;issue("无法保存备份设置，请检查本机目录")}
    }
    func reveal() {if FileManager.default.fileExists(atPath:directory.path) {NSWorkspace.shared.open(directory)}}
    func listFailed() {issue("目录读取失败，请稍后刷新")}
    func pauseJob() {
        job=UUID()
        if working {working=false;status="停录后继续备份"}
        progress=0
    }
    func sync(using device:RecorderAccess, list:[RecordingFile]) async -> Bool {
        guard connected, automatic,!unavailable,let vault=archive, !working else {return false}
        let id=UUID()
        job=id;working=true;problem=false;progress=0;transfer=nil
        status="核对 Mac 备份…"
        defer {if id==job {working=false}}
        do {
            let index=try vault.update(list)
            apply(index)
            let pending=await vault.verifyPending(list,index:index)
            let missingKeys = Set(pending.map(MacArchive.key))
            if id==job && !Task.isCancelled {
                for i in records.indices where missingKeys.contains(MacArchive.key(records[i].file)) {
                    records[i].sha256=nil
                }
            }
            guard id==job,!Task.isCancelled else {return false}
            for (i,f) in pending.enumerated() {
                try Task.checkCancellation()
                guard id==job else {return false}
                progress=0
                transfer=(i+1,pending.count)
                let t=try await device.fetch(f) { [weak self] n,total in
                    Task { @MainActor in
                        guard let self, self.job==id, self.working else {return}
                        let p=min(1,Double(n)/Double(max(1,total)))
                        self.progress=p
                    }
                }
                guard id==job,!Task.isCancelled else {return false}
                try await vault.validateAndStore(t,file:f)
                guard id==job,!Task.isCancelled else {return false}
                let checked=try vault.load()
                if let slot=records.firstIndex(where:{MacArchive.key($0.file)==MacArchive.key(f)}),
                   let verified=checked.records[MacArchive.key(f)] {records[slot]=verified}
            }
            guard id==job,!Task.isCancelled else {return false}
            status="";problem=false
            return true
        } catch {
            guard id==job,!Task.isCancelled else {return false}
            issue("备份未完成，原音保留 · 点目录重试")
            return false
        }
    }
}
