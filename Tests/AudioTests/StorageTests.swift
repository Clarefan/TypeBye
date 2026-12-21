import Foundation
import Testing
import OpenBeanKit
@testable import TypeBye

private let original = RecordingFile(id: 50,endTime: 73,durationMs:23_000)
private let sample = RecordingFile(id: 100,endTime:110,durationMs:10_000)
private enum SimError: Error { case fail }

@MainActor private final class TestRecorder: RecorderAccess {
    var files = [original]
    var space = StorageReading(totalKB:62_500_000, freeKB:60_000_000)
    var recording: Bool? = false
    var reads = 0
    var downloads=[UInt32]()
    var incomplete=false
    func fetch(_ f:RecordingFile,progress:@escaping(Int,Int)->Void) async throws -> [UInt8] {
        downloads.append(f.id)
        return [UInt8](repeating:22,count:f.audioBytes-(incomplete ? 160 : 0))
    }
    var listError = false
    var reportError = false
    func report() async throws -> StorageReport {
        if reportError { throw SimError.fail }
        return StorageReport(space:space,recording:recording)
    }
    func catalogue() async throws -> [RecordingFile] {
        reads += 1
        if listError { throw SimError.fail }
        return files
    }
}
@Test func capacityBounds() {
    #expect(StorageReading(totalKB:0,freeKB:0) == nil)
    #expect(StorageReading(totalKB:1,freeKB:2) == nil)
    #expect(StorageReading(totalKB:.max,freeKB:0) == nil)
    #expect(StorageReading(totalKB:62_500_000,freeKB:62_500_000)?.total == "64.00 GB")
    #expect(StorageReading(totalKB:62_500_000,freeKB:0)?.usedFraction == 1)
    #expect(StorageReading(totalKB:100,freeKB:25)?.usedFraction == 0.75)
}
import SwiftUI

@Test func tapeTransportPreservesBothReelPositions() {
    var t=TapeTransport()
    t.setRunning(true,at:12)
    t.setRunning(true,at:12.5)
    #expect(t.seconds(at:13)==1)
    #expect(t.degrees(at:13,takeUp:false)==40)
    #expect(abs(t.degrees(at:13,takeUp:true)-116.8)<0.01)
    t.setRunning(false,at:13)
    let supply=t.degrees(at:13,takeUp:false), take=t.degrees(at:13,takeUp:true)
    #expect(t.degrees(at:122,takeUp:false)==supply)
    #expect(t.degrees(at:122,takeUp:true)==take)
    t.setRunning(true,at:122)
    #expect(t.degrees(at:122,takeUp:false)==supply)
    #expect(t.degrees(at:122,takeUp:true)==take)
    #expect(t.seconds(at:1922)==1801)
}

@MainActor @Test func tapeFollowsDeviceEvenWithoutRealtimeAudio() async {
    let device=TestRecorder(),store=RecorderStorage(settle:0)
    store.attach(device,report:StorageReport(space:device.space,recording:true))
    #expect(store.transport.running)
    store.stopped(finalized:false)
    #expect(!store.transport.running)
    store.started(500)
    #expect(store.transport.running)
    store.stopped()
    #expect(!store.transport.running)
    store.started(501)
    store.detach()
    #expect(!store.transport.running)
}

@MainActor @Test func tapePixelsMoveOnBothSidesAndFreezeWhenStopped() throws {
    func pixels(_ transport:TapeTransport, _ time:Double) throws -> (Data,Data) {
        let renderer=ImageRenderer(content:TapeFrame(transport:transport,instant:time).frame(width:454))
        let frame=try #require(renderer.cgImage)
        func sample(_ x:Int) throws -> Data {
            let hub=try #require(frame.cropping(to:CGRect(x:x,y:56,width:86,height:86)))
            let ctx=try #require(CGContext(data:nil,width:86,height:86,bitsPerComponent:8,bytesPerRow:344,
                                           space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(hub,in:CGRect(x:0,y:0,width:86,height:86))
            return Data(bytes:try #require(ctx.data),count:86*344)
        }
        return try (sample(77),sample(291))
    }
    var transport=TapeTransport()
    transport.setRunning(true,at:10)
    let first=try pixels(transport,10),second=try pixels(transport,11)
    // Core Graphics may round a gradient channel by one level between renders.
    // Require visible movement, not merely a different byte in the shadow.
    func changed(_ a:Data,_ b:Data) -> Int {
        zip(a,b).reduce(0) { n, pair in
            n + (abs(Int(pair.0) - Int(pair.1)) > 2 ? 1 : 0)
        }
    }
    #expect(changed(first.0,second.0) > 100)
    #expect(changed(first.1,second.1) > 100)
    transport.setRunning(false,at:11)
    let stopped=try pixels(transport,70)
    #expect(changed(second.0,stopped.0) == 0)
    #expect(changed(second.1,stopped.1) == 0)
}

@MainActor @Test func pairingCardKeepsRoomForControls() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let r = Receiver(archiveDirectory:dir,previewEngine:.qwen)
    func size() throws -> CGSize {
        let card = SignalPanel(r:r).frame(width:454)
        let image = try #require(ImageRenderer(content:card).cgImage)
        return CGSize(width:image.width,height:image.height)
    }
    let search = try size()
    r.candidates = [Candidate(id:UUID(),name:"录音豆",suffix:"A026",signal:"-53 dBm")]
    r.selected = r.candidates.first?.id
    r.tip = Candidate.prompt(count:1)
    let single = try size()
    #expect(single == search)
    #expect(single.height >= 96)
    r.candidates.append(Candidate(id:UUID(),name:String(repeating:"很长的名称",count:5),suffix:"B081",signal:"系统已连接"))
    r.tip = Candidate.prompt(count:2)
    r.selected = nil
    #expect(try size() == single)
    r.selected = r.candidates.last?.id
    #expect(try size() == single)
    r.candidates = []
    r.selected = nil
    r.tip = String(repeating:"请检查录音豆和这台电脑的连接状态。",count:5)
    let longMessage = try size()
    #expect(longMessage.width == single.width)
    #expect(longMessage.height > single.height)
}

@MainActor @Test(.enabled(if: ProcessInfo.processInfo.environment["TYPEBYE_PREVIEW_DIR"] != nil))
func renderPreview() async throws {
    let resources = URL(fileURLWithPath:#filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
    Wordmark.load(in:resources)
    #expect(NSFont(name:Wordmark.postScriptName,size:25)?.familyName == "Young Serif")
    let directory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["TYPEBYE_PREVIEW_DIR"]!)
    let archiveDir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {try? FileManager.default.removeItem(at:archiveDir)}
    let r = Receiver(archiveDirectory:archiveDir,previewEngine:.qwen)
    let device = TestRecorder()
    device.space = StorageReading(totalKB:61_075_000, freeKB:61_041_000)
    r.driver = true
    r.accessibility = true
    var heights = [String:Int]()
    func render(_ name: String, dark: Bool = false, ui:InterfaceLanguage = .chinese) throws {
        let view = Panel(r:r).environment(\.colorScheme,dark ? .dark : .light).environment(\.interfaceLanguage,ui)
        let renderer = ImageRenderer(content:view)
        renderer.scale = 2
        let bitmap = NSBitmapImageRep(cgImage:try #require(renderer.cgImage))
        heights[name] = bitmap.pixelsHigh
        #expect(bitmap.pixelsWide == 984)
        #expect(bitmap.pixelsHigh < 1470)
        let data = try #require(bitmap.representation(using:.png,properties:[:]))
        try data.write(to:directory.appendingPathComponent(name+".png"))
    }
    let lamps = HStack(spacing:22) {
        RecordingLamp(lit:false)
        RecordingLamp(lit:true)
        Text("Recording").font(.system(size:13,weight:.semibold)).foregroundStyle(Deck.ink)
    }.padding(18).background(Deck.paper)
    let lampRenderer = ImageRenderer(content:lamps)
    lampRenderer.scale = 6
    let image = try #require(lampRenderer.cgImage)
    let png = try #require(NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]))
    try png.write(to:directory.appendingPathComponent("lamps.png"))
    try render("search")
    let sampleBean = Candidate(id:UUID(),name:"录音豆",suffix:"A026",signal:"-53 dBm")
    r.candidates = [sampleBean]
    r.selected = sampleBean.id
    r.tip = Candidate.prompt(count:1)
    try render("pair")
    try render("pair-dark",dark:true)
    for ui in [InterfaceLanguage.english,.japanese] {
        try render("pair-"+ui.rawValue,ui:ui)
    }
    r.candidates.append(Candidate(id:UUID(),name:"soundcore Work · 一台名称很长的录音豆",suffix:"B081",signal:"系统已连接"))
    r.selected = nil
    r.tip = Candidate.prompt(count:2)
    try render("multiple")
    r.selected = r.candidates.last?.id
    try render("long-name")
    r.candidates = []
    r.selected = nil
    r.noBluetooth = true
    r.errorNote = true
    r.tip = "请开启 Mac 蓝牙，并允许 TypeBye 访问。"
    try render("permission")
    r.noBluetooth = false
    r.errorNote = false
    r.tip = ""
    r.connected = true
    let fake=MacArchive(dir:archiveDir,device:"sim")
    _=try fake.update([sample],automatic:true)
    _=try fake.store([UInt8](repeating:11,count:sample.audioBytes),file:sample)
    r.archive.attach(key:"sim")
    r.battery = 99
    r.name = "soundcore Work"
    r.storage.attach(device,report:StorageReport(space:device.space,recording:false))
    await r.storage.waitUntilIdle()
    try render("idle")
    r.localInput.prepare()
    #expect(r.localInput.warmingUp)
    try render("warming")
    r.localInput.shutdown()
    #expect(!r.localInput.warmingUp)
    #expect(heights["idle"] == heights["warming"])
    r.accessibility = false
    try render("grant")
    #expect(heights["idle"] == heights["grant"])
    r.accessibility = true
    r.storage.started(500)
    r.awaitingStop = true
    r.tip=Receiver.restartAdvice
    for ui in [InterfaceLanguage.chinese,.english,.japanese] {
        try render("ongoing-"+ui.rawValue,ui:ui)
        #expect(heights["idle"] == heights["ongoing-"+ui.rawValue])
    }
    r.storage.stopped()
    r.awaitingStop = false
    r.tip=""
    for ui in [InterfaceLanguage.english,.japanese] {
        try render("idle-"+ui.rawValue,ui:ui)
    }
    r.active = true; r.framesSeen = true; r.routed = true; r.watching = true
    r.storage.started(501)
    r.startedAt = Date().addingTimeInterval(-128)
    r.level = 0.63
    for i in 0..<84 {
        let x = Double(i)
        let envelope = 0.38 + 0.29 * sin(x * 0.36) + 0.12 * cos(x * 0.71)
        r.history.append(min(1,max(0.07,envelope + 0.22 * sin(17*x))))
    }
    try render("listening")
    try render("dark",dark:true)
    for ui in [InterfaceLanguage.chinese,.english,.japanese] {
        try render("live-"+ui.rawValue,ui:ui)
    }
    if let output=ProcessInfo.processInfo.environment["TYPEBYE_MOTION_DIR"] {
        let movie = URL(fileURLWithPath:output)
        let start=ProcessInfo.processInfo.systemUptime
        for i in 0..<120 {
            let t=Double(i)/24
            let delay=start+t-ProcessInfo.processInfo.systemUptime
            if delay>0 {try await Task.sleep(for:.seconds(delay))}
            if i==96 {
                r.storage.stopped()
                r.active=false; r.framesSeen=false; r.watching=false; r.routed=false; r.startedAt=nil
            }
            r.level=0.53+0.17*sin(t*9)+0.13*cos(t*6)+0.11*sin(t*17)
            let image=try #require(ImageRenderer(content:Panel(r:r).environment(\.colorScheme,.light)).cgImage)
            let data=try #require(NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]))
            try data.write(to:movie.appendingPathComponent(String(format:"deck-%03d.png",i)))
        }
    }
}

@MainActor @Test func newRecordingIsBackedUpOnceAfterStop() async throws {
    let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {try? FileManager.default.removeItem(at:dir)}
    let a=ArchiveModel(directory:dir)
    let store=RecorderStorage(settle:0)
    let device=TestRecorder()
    a.attach(key:"test")
    a.enable(true)
    store.attach(device,report:StorageReport(space:device.space,recording:false),archive:a)
    await store.waitUntilIdle()
    #expect(a.savedCount==1 && device.downloads==[original.id])
    store.started(sample.id)
    device.files.insert(sample,at:0)
    for _ in 0..<30 {
        store.refresh()
        await store.waitUntilIdle()
    }
    #expect(device.downloads==[original.id])
    store.stopped()
    await store.waitUntilIdle()
    store.refresh();await store.waitUntilIdle()
    #expect(a.savedCount==2 && device.downloads==[original.id,sample.id])
    #expect(device.files==[sample,original])
    device.files=[sample]
    store.refresh();await store.waitUntilIdle()
    #expect(a.savedCount==2)
    store.detach()
    #expect(ArchiveModel(directory:dir).savedCount==2)
}
@MainActor @Test func aPartialCopyIsRetriedAndNeverCommitted() async throws {
    let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {try? FileManager.default.removeItem(at:dir)}
    let a=ArchiveModel(directory:dir)
    let store=RecorderStorage(settle:0)
    let device=TestRecorder()
    device.incomplete=true
    a.attach(key:"test");a.enable(true)
    store.attach(device,report:StorageReport(space:device.space,recording:false),archive:a)
    await store.waitUntilIdle()
    #expect(a.problem && a.savedCount==0 && device.files==[original])
    device.incomplete=false
    store.refresh()
    await store.waitUntilIdle()
    #expect(!a.problem && a.savedCount==1 && device.downloads==[original.id,original.id])
    #expect(device.files==[original])
}
@MainActor @Test func pausedBackupSkipsAllRecordings() async {
    let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {try? FileManager.default.removeItem(at:dir)}
    let a=ArchiveModel(directory:dir)
    let store=RecorderStorage(settle:0)
    let device=TestRecorder()
    a.attach(key:"test");a.enable(true);a.enable(false)
    store.attach(device,report:StorageReport(space:device.space,recording:false),archive:a)
    store.started(sample.id)
    device.files.append(sample)
    store.stopped()
    await store.waitUntilIdle()
    #expect(device.files==[original,sample] && device.downloads.isEmpty && device.reads==0)
}

@MainActor @Test func archiveLivesOutsideTheCheckout() {
    let url=ArchiveModel.defaultDirectory
    #expect(url.deletingLastPathComponent().deletingLastPathComponent()==URL.applicationSupportDirectory)
    #expect(url.lastPathComponent=="Recordings")
}
@MainActor @Test func lightweightBuildUsesMacDictation() {
    #expect(Receiver.preferredEngine(saved:VoiceEngine.qwen.rawValue,installed:false) == .apple)
    #expect(Receiver.preferredEngine(saved:nil,installed:false) == .apple)
    #expect(Receiver.preferredEngine(saved:nil,installed:true) == .qwen)
    #expect(Receiver.preferredEngine(saved:VoiceEngine.apple.rawValue,installed:true) == .apple)
}
