// SPDX-License-Identifier: Apache-2.0
import Foundation
import OpenBeanKit

enum ArchivedMeeting {
    enum Failure: Error { case notIdle, changed, incomplete, badAudio, noSpeech }
    static func verify(_ t: Transfer, file:RecordingFile) throws {
        guard let head = t.head, head.fileId == file.id, t.fileId == file.id,
              head.errorCode == 0, t.heads.allSatisfy({$0.fileId == file.id && $0.errorCode == 0}),
              t.decrypted, t.decryptError == nil, t.missingSeqs == 0, !t.audio.isEmpty, t.audio.count%160 == 0,
              abs(t.audio.count-file.audioBytes) <= 160,
              t.gotDone || Int(head.size) == (t.audio.count/160)*166 else {throw Failure.incomplete}
    }
    static func read(_ file:RecordingFile, session:D3200Session, progress:@escaping (Int,Int)->Void) async throws -> Transfer {
        guard try await session.deviceInfo()?.recording == false else {throw Failure.notIdle}
        let list = try await session.listFiles(requireComplete:true)
        guard list.contains(file), file.durationMs > 0 else {throw Failure.changed}
        try Task.checkCancellation()
        let t = try await session.pull(file,idle:12,shouldCancel:{Task.isCancelled}) { n,total,_ in
            progress(n,total)
        }
        try Task.checkCancellation()
        try verify(t,file:file)
        return t
    }
    static func transcribe(_ bytes:[UInt8], worker:QwenRunner, progress:@escaping (Int,Int)->Void) async throws -> [String] {
        guard !bytes.isEmpty, bytes.count%160 == 0 else {throw Failure.incomplete}
        let decoder = try OpusDecoder()
        let buffer=MeetingBuffer()
        buffer.begin()
        var lines = [String]()
        var nonSilent = 0
        for pos in stride(from:0,to:bytes.count,by:160) {
            try Task.checkCancellation()
            let pcm=try decoder.decode(Array(bytes[pos..<(pos+160)]))
            guard pcm.frameLength == 960 || (pos == 0 && pcm.frameLength == 840) else {throw Failure.badAudio}
            buffer.push(pcm)
            for chunk in buffer.drain(stop:pos+160==bytes.count) {
                try Task.checkCancellation()
                let phrase = try await worker.run(chunk.audio).trimmingCharacters(in:.whitespacesAndNewlines)
                if !phrase.isEmpty {nonSilent += 1}
                let span = MacArchive.duration(UInt32(chunk.start / 48)) + "–" + MacArchive.duration(UInt32(chunk.stop / 48))
                lines.append("## " + span + "\n\n" + (phrase.isEmpty ? "〔未识别到语音〕" : phrase))
                progress(pos+160,bytes.count)
            }
        }
        guard nonSilent > 0 else {throw Failure.noSpeech}
        return lines
    }
}
