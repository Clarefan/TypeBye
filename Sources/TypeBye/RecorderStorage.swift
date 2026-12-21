// SPDX-License-Identifier: Apache-2.0
// Local storage display and read-only recording backup.
import Foundation
import Combine
import OpenBeanKit

struct StorageReading: Equatable {
    let totalKB: UInt32
    let freeKB: UInt32
    init?(totalKB: UInt32, freeKB: UInt32) {
        guard totalKB > 0, freeKB <= totalKB, totalKB != UInt32.max else { return nil }
        self.totalKB = totalKB
        self.freeKB = freeKB
    }
    var usedFraction: Double { Double(totalKB - freeKB) / Double(totalKB) }
    private func formatted(_ kb: UInt32) -> String {
        let bytes = Double(kb) * 1024
        if bytes >= 1e9 { return String(format: "%.2f GB", bytes / 1e9) }
        if bytes >= 1e6 { return String(format: "%.1f MB", bytes / 1e6) }
        return kb == 0 ? "0 MB" : "\(kb) KiB"
    }
    var available: String { formatted(freeKB) }
    var total: String { formatted(totalKB) }
    var used: String { formatted(totalKB - freeKB) }
    func summary(_ ui:InterfaceLanguage) -> String { ui("剩余 %@ / %@",available,total) }
    func detail(_ ui:InterfaceLanguage) -> String {
        let percent = usedFraction * 100
        let label = percent > 0 && percent < 0.1 ? "<0.1%" : String(format:"%.1f%%",percent)
        return ui("已用 %@ · %@", used, label)
    }
}

struct StorageReport {
    let space: StorageReading?
    let recording: Bool?
    init(_ info: DeviceInfo?) {
        space = info.flatMap { StorageReading(totalKB: $0.totalKB, freeKB: $0.freeKB) }
        recording = info?.recording
    }
    init(space: StorageReading?, recording: Bool?) { self.space = space; self.recording = recording }
}

@MainActor protocol RecorderAccess: AnyObject {
    func report() async throws -> StorageReport
    func catalogue() async throws -> [RecordingFile]
    func fetch(_ file:RecordingFile,progress:@escaping(Int,Int)->Void) async throws -> [UInt8]
}

@MainActor final class BLEStorage: RecorderAccess {
    let session:D3200Session
    init(_ session:D3200Session) {self.session=session}
    func report() async throws -> StorageReport {StorageReport(try await session.deviceInfo())}
    func catalogue() async throws -> [RecordingFile] {try await session.listFiles(requireComplete:true)}
    func fetch(_ file:RecordingFile,progress:@escaping(Int,Int)->Void) async throws -> [UInt8] {
        try await ArchivedMeeting.read(file,session:session,progress:progress).audio
    }
}

/// Accumulate only hardware recording time. Stopping leaves both reels in place.
struct TapeTransport: Equatable {
    private var carried: TimeInterval = 0
    private var started: TimeInterval?
    var running: Bool { started != nil }

    mutating func setRunning(_ on: Bool, at instant: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        guard running != on else { return }
        carried = seconds(at: instant)
        started = on ? instant : nil
    }

    func seconds(at instant: TimeInterval) -> TimeInterval {
        carried + (started.map { max(0, instant - $0) } ?? 0)
    }

    func degrees(at instant: TimeInterval, takeUp: Bool) -> Double {
        // The smaller take-up pack turns faster at the same tape speed.
        let rate = takeUp ? 56.8 : 40.0
        return (seconds(at: instant) * rate + (takeUp ? 60 : 0)).truncatingRemainder(dividingBy: 360)
    }
}

@MainActor final class RecorderStorage:ObservableObject {
    @Published private(set) var space:StorageReading?
    @Published private(set) var updated:Date?
    @Published private(set) var connected=false
    @Published private(set) var busy=false
    @Published private(set) var transport = TapeTransport()
    var inRecording: Bool { transport.running }
    @Published private(set) var stale=false
    private var device:RecorderAccess?
    private var archive:ArchiveModel?
    private var job:Task<Void,Never>?
    private var token=UUID()
    private var currentID:UInt32?
    private let settle:UInt64
    init(settle:UInt64=1_200_000_000){self.settle=settle}
    private func display(_ data:StorageReport) {
        if let value=data.space {space=value;updated=Date();stale=false}
        else {stale=true}
    }
    func attach(_ device:RecorderAccess,report:StorageReport,archive:ArchiveModel?=nil) {
        detach()
        self.device=device;self.archive=archive
        display(report)
        connected=true;transport.setRunning(report.recording == true)
        if !inRecording && (archive?.automatic==true || space==nil) {refresh()}
    }
    private func cancel() {
        token=UUID()
        job?.cancel()
        archive?.pauseJob()
        busy=false
    }
    func detach() {
        cancel()
        archive?.detached()
        archive=nil;device=nil;connected=false;transport.setRunning(false)
        currentID=nil;space=nil;updated=nil;stale=false
    }
    func started(_ id:UInt32) {
        guard connected else {return}
        cancel()
        currentID=id;transport.setRunning(true)
    }
    func stopped(finalized:Bool=true) {
        guard connected else {return}
        let last=currentID
        currentID=nil;transport.setRunning(false)
        cancel()
        schedule(delay:settle,expected:finalized ? last : nil)
    }
    func refresh() {
        guard connected,!busy else {return}
        schedule(delay:0,expected:nil)
    }
    private func valid(_ id:UUID)->Bool {token==id && connected && !Task.isCancelled}
    private func schedule(delay:UInt64,expected:UInt32?) {
        guard let device else {return}
        let previous=job
        let id=UUID()
        token=id;busy=true
        job=Task { [weak self] in
            await previous?.value
            guard let self,self.valid(id) else {return}
            defer {if self.token==id {self.busy=false;self.job=nil}}
            if delay>0 {do {try await Task.sleep(nanoseconds:delay)}catch{return}}
            for attempt in 0..<3 {
                guard self.valid(id) else {return}
                do {
                    let report=try await device.report()
                    guard self.valid(id) else {return}
                    self.display(report)
                    guard !self.inRecording,let archive=self.archive,archive.automatic else {return}
                    guard report.recording==false else {throw MacArchive.Problem.changed}
                    let list=try await device.catalogue()
                    guard self.valid(id),!self.inRecording else {return}
                    if let expected,!list.contains(where:{$0.id==expected && $0.durationMs>0}) {
                        throw MacArchive.Problem.changed
                    }
                    _=await archive.sync(using:device,list:list)
                    return
                } catch {
                    guard self.valid(id) else {return}
                    self.stale=true
                    if attempt==2 || self.inRecording {
                        if !self.inRecording && self.archive?.automatic==true {self.archive?.listFailed()}
                        return
                    }
                    try? await Task.sleep(nanoseconds:self.settle)
                }
            }
        }
    }
    func waitUntilIdle() async {await job?.value}
}
