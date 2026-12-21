import Testing
import Foundation
import AVFoundation
import OpenBeanKit
@testable import TypeBye

@Test func levelRange() {
    #expect(Meter.fraction(0) == 0)
    #expect(abs(Meter.fraction(0.0316228)-0.5) < 0.001)
    #expect(Meter.fraction(.nan) == 0)
    #expect(Meter.fraction(2) == 1)
}
@Test func filters() {
    #expect(Meter.matches("", service:true))
    #expect(Meter.matches("soundcore Work 123", service:false))
    #expect(!Meter.matches("soundcore P40i", service:false))
    #expect(!Meter.matches("unknown", service:false))
}
@Test func stereo() {
    let ring = AudioRingBuffer()
    let signal: [Float] = [0, 0.1, -0.25, 0.9, -1.0]
    let high = signal.withUnsafeBufferPointer { ring.push($0, gain:2) }
    #expect(high == 1)
    let fmt = AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)!
    let out = AVAudioPCMBuffer(pcmFormat:fmt, frameCapacity:8)!
    out.frameLength = 8
    ring.pop(into:out.mutableAudioBufferList,frameCount:8)
    for c in 0..<2 {
        let values = Array(UnsafeBufferPointer(start:out.floatChannelData![c], count:8))
        #expect(values == [0,0.2,-0.5,1,-1,0,0,0])
    }
    #expect(ring.consumeStats().pulled == 5)
}
@Test func backlog() {
    let ring = AudioRingBuffer()
    let signal = [Float](repeating:0.5,count:13440)
    _ = signal.withUnsafeBufferPointer { ring.push($0) }
    let stats = ring.consumeStats()
    #expect(stats.bufferedMs == 100)
    #expect(stats.trimmed == 8640)
    ring.clear()
    #expect(ring.consumeStats().bufferedMs == 0)
}
@Test func noSpeakerFallback() {
    let a = AudioBridge(targetName:"Nonexistent Test Device 5522BCF")
    #expect(throws: (any Error).self) { try a.start() }
    #expect(!a.isRunning)
}

// ffmpeg sine test at 440 Hz, 48 kHz, 64 kb/s CBR Opus, 20 ms per packet.
@Test func syntheticOpusToStereo() throws {
    let decoder = try OpusDecoder()
    let data = Array(Data(base64Encoded:"+HJJRycQ5MhbeCeLhzLB8BYUvM6Wg+SU5ggFQjUg+d2Sue/BZ3qZTxWpKwYr1+kdwKp5RAtWmj2sStUFpqCZ28Y/qeeAs3GyzOAf4eujVLBmZ2FVkvuiHPoDeqRKrbbB6TR1YFRHPbDldxMqydw1xWjDqH9GUVzKEG/POT1bbEUA0dwuTTJjTeSTuI4NFnNm4mRlSOaGVxzg1+FBjXKMFfiv6R3t2sduSEBEYA8nMG7eAQN3Jer+Z5lbk9AV3IvlLyOBEOzuNA6CQl0kCjNt3th0H+S6obuFkk4yb7sx8Bd5M0lPMx95ZdPxlUAk1+iVc+BZ47uoDHZN6fw7qGBObcNRe9mncZl2jtkZxpmlNr1Z2jJ8pGBIw555dSyxMBA97sz2S1pQS1qtEMDB7qraRl5dQYCRU7+A8s50Hcc9E+74saGg6B28AzZLfQkaVG6tllV0+RQ+aqrvSfr7shfKS72dkdG8at9Ha5G8hJvW8ya5vGPmcNvxSTlx2gzuVUS76lkGqirdB5BozNNjd6MwPc/PaYCpm69ST4vaOin6FacvfvcmvOrW8C8yxTpPvUraxtBH8Ok2MlDctgGkyDEE1GXYvJXH/hC4OlqGNpr0J8ugn3ncOF7YMmViE5lPR93u+Kyntakpe8AxPuDYhr/yi3E2nhZzsNdfzJTdAMKtY33JemzSY45hIqCE0AxkcUr48+tmeGb/0vVRPFBV+8MUWmOsr0emUy4AswSx1HgBFdu6b/1/CQfG/Qrh9fmIIqctTpRVN6iyku8vBegHjZONCna76kMwrZOrrnuW47AQanaK+NhiESUVuQMGANmTnHbkPURduZ5ewme34EYIomIf7viv6RjAmBI9rmOKi7jC7+eQvsK0QNLlMasR6nRtlDnAj5ZjUcZ+7Lz7WZ/1ZV/G2L6JK3n/Wjvjn0NUlvXQrExtEarX2iuwl+wwcZBeHFgIqp5g1cUVxE1gdZgxxCW+fiTcnjWBIYKcoxD6ASR+CSxeUTlmaIJro1YzcWYTzHuhfX+pslfXBf3VHgrdiuiAv5BlEIfsPtZqJcloK57Rc+74sGbxP2pIs1DHYsqB821CUQWxQppFiXhMF11mETNBVE+8z5KVwIiO1NCkgcjgBRz5zs/7nmhBX+CpYgRf092k87qu9EFzuEy4gBr9OtMkk752x9zMdf1i1ApfrW/8Csy/EZKANxZFAxOU++KVkxCOTrxHf4BvfN1OAsCBpt2KYkiIk+ihh4xZvTZuc4mHirnADvDWfF7WZ6aOKteGE83u")!)
    let ring = AudioRingBuffer()
    var peak: Float = 0
    var decodedFrames = 0
    for i in stride(from:0,to:data.count,by:160) {
        let pcm = try decoder.decode(Array(data[i..<i+160]))
        #expect(pcm.format.sampleRate == 48000)
        // The Apple decoder on macOS 26.2 trims 120 priming samples from its first packet.
        if i == 0 { #expect([840,960].contains(Int(pcm.frameLength))) }
        else { #expect(pcm.frameLength == 960) }
        decodedFrames += Int(pcm.frameLength)
        let mono = UnsafeBufferPointer(start:pcm.floatChannelData![0],count:Int(pcm.frameLength))
        peak = max(peak,ring.push(mono))
    }
    #expect(peak > 0.04 && peak < 0.5)
    let fmt = AVAudioFormat(standardFormatWithSampleRate:48000,channels:2)!
    let out = AVAudioPCMBuffer(pcmFormat:fmt,frameCapacity:5760)!
    out.frameLength = 5760
    ring.pop(into:out.mutableAudioBufferList,frameCount:5760)
    let left = Array(UnsafeBufferPointer(start:out.floatChannelData![0],count:5760))
    let right = Array(UnsafeBufferPointer(start:out.floatChannelData![1],count:5760))
    #expect(left == right)
    let zeros = (961..<5760).filter { left[$0-1] < 0 && left[$0] >= 0 }
    #expect((42...46).contains(zeros.count))
    #expect(ring.consumeStats().pulled == decodedFrames)
    #expect(left.dropFirst(decodedFrames).allSatisfy { $0 == 0 })
}

@Test func fnOnly() {
    var t = TapRecognizer()
    let ok82 = !t.update(fn:true,other:false,time:1,presses:5)
    #expect(ok82)
    let ok83 = t.update(fn:false,other:false,time:1.15,presses:5)
    #expect(ok83)
    let ok84 = !t.update(fn:false,other:false,time:1.2,presses:5)
    #expect(ok84)
    let ok85 = !t.update(fn:true,other:false,time:2,presses:5)
    #expect(ok85)
    let ok86 = !t.update(fn:false,other:false,time:2.3,presses:6)
    #expect(ok86)
    let ok87 = !t.update(fn:true,other:true,time:3,presses:6)
    #expect(ok87)
    let ok88 = !t.update(fn:false,other:false,time:3.1,presses:6)
    #expect(ok88)
    let ok89 = !t.update(fn:true,other:false,time:4,presses:6)
    #expect(ok89)
    let ok90 = !t.update(fn:false,other:false,time:5,presses:6)
    #expect(ok90)
}

@Test func onlySystemDictation() {
    #expect(SystemDictation.isDictationAction(id:"startDictation:",title:""))
    #expect(SystemDictation.isDictationAction(id:"stopDictation:",title:""))
    #expect(SystemDictation.isDictationAction(id:"",title:"Start Dictation…"))
    #expect(SystemDictation.isDictationAction(id:"",title:"停止听写"))
    #expect(!SystemDictation.isDictationAction(id:"paste:",title:"Paste"))
    #expect(!SystemDictation.isDictationAction(id:"",title:"Start Dictation Settings"))
}
