import Testing
import Foundation
import AVFoundation
@testable import TypeBye

@Test func clipsOnlyBetweenTaps() {
    let clip=Clip()
    let fmt=AVAudioFormat(standardFormatWithSampleRate:48000,channels:1)!
    let b=AVAudioPCMBuffer(pcmFormat:fmt,frameCapacity:960)!
    b.frameLength=960
    b.floatChannelData![0].initialize(repeating:0.1,count:960)
    clip.push(b)
    #expect(clip.take().0.isEmpty)
    clip.begin()
    clip.push(b)
    let (audio,overflow)=clip.take()
    #expect(audio.count==960 && !overflow)
    clip.push(b)
    #expect(clip.take().0.isEmpty)
}
@MainActor @Test func removeLineBreaksAndControlKeys() {
    #expect(TextDestination.clean("让 Claude\n检查这个 API\r\n不要发送") == "让 Claude 检查这个 API 不要发送")
    #expect(TextDestination.clean("\t\n\r").isEmpty)
    #expect(TextDestination.clean("Codex 你好！") == "Codex 你好！")
}
@Test(.enabled(if: ProcessInfo.processInfo.environment["TYPEBYE_TEST_RUNTIME"] != nil))
func offlineQwenRoundTrip() async throws {
    let env = ProcessInfo.processInfo.environment
    let runtime = URL(fileURLWithPath:env["TYPEBYE_TEST_RUNTIME"]!)
    let sound = URL(fileURLWithPath:try #require(env["TYPEBYE_TEST_WAVE"]))
    let file=try AVAudioFile(forReading:sound)
    let buffer=AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:AVAudioFrameCount(file.length))!
    try file.read(into:buffer)
    let runner=QwenRunner(directory:runtime)
    defer {runner.shutdown()}
    _ = try await runner.run()
    let quiet=try await runner.run([Float](repeating:0,count:48000))
    #expect(quiet.isEmpty)
    let samples=Array(UnsafeBufferPointer(start:buffer.floatChannelData![0],count:Int(buffer.frameLength)))
    let result=try await runner.run(samples)
    #expect(result.contains("公园") && result.contains("鲜花"))
}

@MainActor @Test func electronFocusGuard() {
    func check(_ claude:Bool=true,_ window:Bool=true,_ same:Bool=false,_ field:Bool=false,
               _ click:Bool=false,_ key:Bool=false,_ secure:Bool=false) -> Bool {
        TextDestination.sameTarget(claude:claude,sameWindow:window,sameField:same,hasField:field,
                                  clicked:click,typed:key,secure:secure)
    }
    #expect(check())
    #expect(!check(false))
    #expect(!check(true,false))
    #expect(!check(true,true,false,true))
    #expect(!check(true,true,false,false,true))
    #expect(!check(true,true,false,false,false,true))
    #expect(!check(true,true,false,false,false,false,true))
    #expect(check(false,true,true,true))
}

@MainActor @Test func localDictationDoesNotRequireAVirtualOutput() {
    #expect(Receiver.acceptsFn(.qwen,routed:false))
    #expect(Receiver.acceptsFn(.qwen,routed:true))
    #expect(!Receiver.acceptsFn(.apple,routed:false))
    #expect(Receiver.acceptsFn(.apple,routed:true))
}
