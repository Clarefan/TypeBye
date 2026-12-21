// SPDX-License-Identifier: Apache-2.0
import Testing
import Foundation
import AVFoundation
@testable import TypeBye

@Test func languagePreferences() {
    #expect(InterfaceLanguage.preferred(["zh-Hans-CN","en"]) == .chinese)
    #expect(InterfaceLanguage.preferred(["fr","ja-JP"]) == .japanese)
    #expect(InterfaceLanguage.preferred(["en-GB","ja"]) == .english)
    #expect(InterfaceLanguage.preferred([]) == .english)
    #expect(InterfaceLanguage.english.device("my recorder 名称") == "my recorder 名称")
    #expect(InterfaceLanguage.english("同步中 %d / %d · %d%%", 1,2,30) == "Syncing 1 / 2 · 30%")
    #expect(InterfaceLanguage.japanese("剩余 %@", "62 GB") == "空き 62 GB")
    #expect(InterfaceLanguage.chinese("已备份 %d / %d 段", 12,14) == "已备份 12 / 14 段")
    #expect(InterfaceLanguage.english("Qwen · %02d:%02d    再按 Fn 完成",1,3).contains("01:03"))
    #expect(SystemDictation.isDictationAction(id:"",title:"音声入力を開始…"))
    #expect(SystemDictation.isDictationAction(id:"",title:"音声入力を停止"))
    #expect(!SystemDictation.isDictationAction(id:"",title:"音声入力の設定"))
    #expect(SpeechLanguage(code:"fr") == nil)
    #expect(SpeechLanguage(code:"auto") == .automatic)
    #expect(SpeechLanguage(code:"ja") == .japanese)
    for (key,entry) in InterfaceLanguage.strings {
        #expect(!entry.en.isEmpty && !entry.ja.isEmpty)
        let formats = { (s:String) in s.matches(of: #/%[0-9]*[d%@]/#).map { String($0.output) } }
        #expect(formats(entry.en) == formats(key))
        #expect(formats(entry.ja) == formats(key))
    }
}

@Test func languageRecordingAndDictationAreIndependent() {
    func label(_ recording:Bool, _ ready:Bool, _ dictating:Bool=false, _ working:Bool=false) -> String {
        DeckAction.key(recording:recording,enabled:true,watching:ready,listening:dictating,processing:working,local:true)
    }
    #expect(label(false,false) == "按侧键录音")
    #expect(label(true,false) == "Fn 暂不可用")
    #expect(label(true,true) == "按 Fn 听写")
    #expect(label(true,true,true) == "按 Fn 结束")
    #expect(label(true,true,false,true) == "转写中")
    #expect(InterfaceLanguage.english(label(true,true)) == "Fn to dictate")
    #expect(InterfaceLanguage.japanese(label(true,false)) == "Fn 使用不可")
}

@Test(.enabled(if: ProcessInfo.processInfo.environment["TYPEBYE_LANG_TEST"] != nil))
func languageSwitchOnOneWorker() async throws {
    let path = try #require(ProcessInfo.processInfo.environment["TYPEBYE_LANG_TEST"])
    let root = URL(fileURLWithPath:path)
    let runner = QwenRunner(directory:root.appendingPathComponent("runtime"))
    defer {runner.shutdown()}
    let fixtures: [(String,SpeechLanguage,[String])] = [
        ("english",.english,["park","flowers"]),
        ("japanese",.japanese,["公園","花"]),
        ("chinese",.chinese,["公园","鲜花"])
    ]
    for (name,language,tokens) in fixtures {
        let file = try AVAudioFile(forReading:root.appendingPathComponent(name+".wav"))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat:file.processingFormat,frameCapacity:AVAudioFrameCount(file.length)))
        try file.read(into:buffer)
        let samples = Array(UnsafeBufferPointer(start:buffer.floatChannelData![0],count:Int(buffer.frameLength)))
        for mode in [language,.automatic] {
            let text = try await runner.run(samples,language:mode)
            #expect(tokens.allSatisfy { text.lowercased().contains($0) })
        }
    }
}
