import AVFoundation
import Foundation
import Testing
@testable import TypeBye

private func second(_ sample:Float) -> AVAudioPCMBuffer {
    let f=AVAudioFormat(standardFormatWithSampleRate:48000,channels:1)!
    let b=AVAudioPCMBuffer(pcmFormat:f,frameCapacity:48000)!
    b.frameLength=48000
    b.floatChannelData![0].initialize(repeating:sample,count:48000)
    return b
}

@Test func offlineThirtyMinuteSegmentation() {
    let f=MeetingBuffer()
    let speech=second(0.12), silence=second(0)
    f.begin()
    var samples=0, count=0
    for i in 0..<1800 {
        f.push(i%18==17 ? silence : speech)
        for c in f.drain(stop:i==1799) {
            #expect(c.start==samples)
            samples+=c.audio.count; count+=1
            #expect(samples==c.stop)
        }
    }
    #expect(samples==1800*48000 && count==100)
}
@Test func offlineRecordingEndsOnPartialWindow() {
    let f=MeetingBuffer()
    let speech=second(0.12)
    f.begin()
    for _ in 0..<29 { f.push(speech) }
    let windows=f.drain(stop:true)
    #expect(windows.map{$0.stop}==[26*48000,29*48000])
    #expect(f.drain(stop:true).isEmpty)
}
@Test func offlineSegmentsRequireExplicitStart() {
    let f=MeetingBuffer()
    let speech=second(0.12)
    for _ in 0..<30 {f.push(speech)}
    #expect(f.drain(stop:true).isEmpty)
    f.begin();f.push(speech)
    #expect(f.drain(stop:true).first?.stop==48000)
    f.push(speech)
    #expect(f.drain(stop:true).isEmpty)
}
@Test(.enabled(if: ProcessInfo.processInfo.environment["TYPEBYE_TEST_RUNTIME"] != nil))
func offlineSegmentSpeechRoundTrip() async throws {
    let env=ProcessInfo.processInfo.environment
    let runner=QwenRunner(directory:URL(fileURLWithPath:env["TYPEBYE_TEST_RUNTIME"]!))
    defer {runner.shutdown()}
    let sound=try AVAudioFile(forReading:URL(fileURLWithPath:env["TYPEBYE_TEST_WAVE"]!))
    let pcm=AVAudioPCMBuffer(pcmFormat:sound.processingFormat,frameCapacity:AVAudioFrameCount(sound.length))!
    try sound.read(into:pcm)
    let f=MeetingBuffer()
    f.begin();f.push(pcm)
    let silence=second(0)
    for _ in 0..<12 { f.push(silence) }
    f.push(pcm)
    let chunks=f.drain(stop:true)
    #expect(chunks.count==2)
    for chunk in chunks {
        let result=try await runner.run(chunk.audio)
        #expect(result.contains("公园") && result.contains("鲜花"))
    }
}
