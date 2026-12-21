// SPDX-License-Identifier: Apache-2.0
import Foundation
import OpenBeanKit

@main struct LocalTranscription {
    enum Failure:Error {case usage, invalid, existing}
    static func main() async {
        do {try await work()} catch {
            FileHandle.standardError.write(Data("本机转写未完成，原音保留。请检查目录中的原音、模型及输出路径。用法 TypeByeTranscribe 录音.opus 新文件.md [--speakers [人数]] [--language auto|zh|en|ja]\n".utf8))
            exit(1)
        }
    }
    static func work() async throws {
        var argv=CommandLine.arguments
        var language = SpeechLanguage.automatic
        if let i = argv.indices.dropFirst(3).first(where: { argv[$0] == "--language" }) {
            guard i+1 < argv.count, let selected = SpeechLanguage(code:argv[i+1]) else {throw Failure.usage}
            language = selected
            argv.removeSubrange(i...i+1)
        }
        guard (3...5).contains(argv.count),argv.count==3 || argv[3]=="--speakers" else {throw Failure.usage}
        let input=URL(fileURLWithPath:argv[1]).standardizedFileURL
        let output=URL(fileURLWithPath:argv[2]).standardizedFileURL
        guard output.pathExtension=="md",input.pathExtension=="opus",!FileManager.default.fileExists(atPath:output.path) else {throw Failure.existing}
        let dir=input.deletingLastPathComponent()
        let index=try JSONDecoder().decode(MacArchive.Index.self,from:Data(contentsOf:dir.appendingPathComponent("index.json")))
        let vault=MacArchive(dir:dir,device:index.device)
        guard let record=try vault.load().records.values.first(where:{$0.filename==input.lastPathComponent}) else {throw Failure.invalid}
        let runtime=URL(fileURLWithPath:argv[0]).resolvingSymlinksInPath().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Resources/QwenRuntime")
        let worker=QwenRunner(directory:runtime,language:language)
        defer {worker.shutdown()}
        let split=argv.count>=4
        let number=argv.count==5 ? Int(argv[4]) ?? 0 : -1
        let lines=try await vault.transcribe(record,worker:worker,split:split,number:number,runtime:runtime){_,_ in}
        let date=record.file.startDate.map{MacArchive.stamp($0)} ?? "时间未知"
        let note = split ? "按声音自动分组，A、B 等只在本段内有效。可能漏掉轻声或短句，请核对换人、重叠和姓名。" : "未按声音分组，请核对数字和姓名。"
        let md="# 会议文字稿 · "+date+"\n\n录音时长 \(record.file.durationSeconds) 秒 · 本机 Qwen3-ASR · \(note)\n\n"+lines.joined(separator:"\n\n")+"\n"
        try Data(md.utf8).write(to:output,options:.withoutOverwriting)
        try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:output.path)
        guard try String(contentsOf:output,encoding:.utf8)==md else {throw Failure.invalid}
        print("已回读核对 \(lines.count) 个片段。")
    }
}
