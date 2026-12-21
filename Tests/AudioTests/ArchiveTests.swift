import Testing
import Foundation
import OpenBeanKit
@testable import TypeBye

private func scratchArchive() -> MacArchive {
    MacArchive(dir:FileManager.default.temporaryDirectory.appendingPathComponent("TypeByeTests-"+UUID().uuidString),device:"test")
}
private let file=RecordingFile(id:1780000000,endTime:1780000002,durationMs:2120)
private var frames:[UInt8] {
    (0..<106).flatMap{ i in [UInt8(248),UInt8(i),UInt8(20)]+[UInt8](repeating:0,count:157) }
}
@Test func archiveRoundTripAndNoMirrorDelete() throws {
    let a=scratchArchive()
    defer {try? FileManager.default.removeItem(at:a.dir)}
    let state=try a.update([file],automatic:true)
    #expect(state.auto && a.missing([file],index:state)==[file])
    let url=try a.store(frames,file:file)
    let after=try a.update([])
    #expect(after.records.count == 1)
    let ogg=try a.verifiedData(file,index:after)
    #expect(try MacArchive.restore(ogg,file:file)==frames)
    #expect(a.missing([file],index:after).isEmpty)
    #expect(try a.store(frames,file:file)==url)
    #expect(try String(contentsOf:a.csv,encoding:.utf8).contains(url.lastPathComponent))
    #expect(try a.load().auto)
    #expect(throws:MacArchive.Problem.self) {try MacArchive(dir:a.dir,device:"other").load()}
}
@Test func halfHourBackupRestoresAllFramesAcrossPageBoundaries() throws {
    let a=scratchArchive()
    defer {try? FileManager.default.removeItem(at:a.dir)}
    let f=RecordingFile(id:1780000000,endTime:1780001800,durationMs:1_800_000)
    _=try a.update([f],automatic:true)
    var raw=[UInt8](repeating:0,count:f.audioBytes)
    for i in 0..<90_000 {
        let start=i*160
        raw[start]=248
        raw[start+1]=UInt8(truncatingIfNeeded:i)
        raw[start+2]=UInt8(truncatingIfNeeded:i>>8)
        raw[start+3]=UInt8(truncatingIfNeeded:i>>16)
        if i%50==49 {raw[start+159]=1}
    }
    let url=try a.store(raw,file:f)
    let before=try a.load()
    let data=try a.verifiedData(f,index:before)
    let roundTrip=try MacArchive.restore(data,file:f)
    let unchanged=roundTrip==raw
    #expect(unchanged)
    let moved=a.dir.appendingPathComponent("moved.opus")
    try FileManager.default.moveItem(at:url,to:moved)
    #expect(a.missing([f],index:before)==[f])
    _=try a.store(raw,file:f)
    let identical=try Data(contentsOf:moved)==Data(contentsOf:url)
    #expect(identical)
    #expect(try a.load().records.count==1)
}
@Test func tamperFailsClosed() throws {
    let a=scratchArchive()
    defer {try? FileManager.default.removeItem(at:a.dir)}
    _=try a.update([file],automatic:true)
    let dest=try a.store(frames,file:file)
    let index=try a.load()
    let conflict=Data("untouched".utf8)
    try conflict.write(to:dest)
    #expect(a.missing([file],index:index)==[file])
    #expect(throws:MacArchive.Problem.self) {try a.store(frames,file:file)}
    #expect(try Data(contentsOf:dest)==conflict)
    #expect(throws:MacArchive.Problem.self) {try MacArchive.restore(conflict,file:file)}
    #expect(throws:MacArchive.Problem.self) {try a.store([1],file:file)}
}
@Test func invalidPageAndIndexProtection() throws {
    let a=scratchArchive()
    defer {try? FileManager.default.removeItem(at:a.dir)}
    var index=try a.update([file],automatic:true)
    var d=Data(OggOpus.mux(frames:OggOpus.frames(from:frames)))
    d[26]=255
    #expect(throws:MacArchive.Problem.self) {try MacArchive.restore(d,file:file)}
    index.records[MacArchive.key(file)]?.filename="../elsewhere"
    try JSONEncoder().encode(index).write(to:a.manifest)
    #expect(throws:MacArchive.Problem.self) {try a.load()}
}
@MainActor @Test func archiveOptInScopedToKnownDevice() throws {
    let a=scratchArchive()
    defer {try? FileManager.default.removeItem(at:a.dir)}
    let first=ArchiveModel(directory:a.dir)
    first.attach(key:"test")
    #expect(!first.automatic)
    first.enable(true)
    first.detached()
    let second=ArchiveModel(directory:a.dir)
    second.attach(key:"test")
    #expect(second.automatic && second.canConfigure)
    second.detached()
    second.attach(key:"other")
    #expect(second.problem && !second.canConfigure)
}
@Test func archiveDurationLabels() {
    #expect(MacArchive.duration(1547480)=="25:47")
    #expect(MacArchive.duration(3599999)=="59:59")
    #expect(MacArchive.duration(3600000)=="1:00:00")
    #expect(MacArchive.duration(3661000)=="1:01:01")
}
@Test func voiceSpansOrderOverlapAndLongTurns() throws {
    let t=try SpeakerTurns.windows([VoiceSpan(start:29,end:36,speaker:42),
                                   VoiceSpan(start:0,end:30,speaker:10),
                                   VoiceSpan(start:40,end:45,speaker:10)],count:48000*45)
    #expect(t.count==4)
    #expect(t.map(\.label)==["发言人 A","发言人 A","发言人 B","发言人 A"])
    #expect(t[2].overlap && !t[3].overlap && t[2].title.contains("待核"))
    #expect(t[0].stop==t[1].start && t[1].stop==30*48000)
    #expect(throws:SpeakerTurns.Failure.self) {try SpeakerTurns.windows([],count:48000)}
    #expect(throws:SpeakerTurns.Failure.self) {try SpeakerTurns.windows([VoiceSpan(start:0,end:20,speaker:2)],count:48000)}
}
