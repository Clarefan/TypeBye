// SPDX-License-Identifier: Apache-2.0
import Foundation
import AVFoundation

// Only used to chunk an explicitly selected archived file for the offline CLI.
final class MeetingBuffer: @unchecked Sendable {
    static let rate = 48_000
    struct Chunk: Sendable {
        let start: Int
        let stop: Int
        let audio: [Float]
    }
    private let lock = NSLock()
    private var accepting = false
    private var frames = [Float]()
    private var offset = 0
    private var quiet = 0
    private var backlog = [Chunk]()
    func begin() {
        lock.lock(); defer {lock.unlock()}
        guard !accepting else {return}
        frames = []; offset = 0; quiet = 0; backlog = []; accepting = true
    }
    private func split() {
        guard !frames.isEmpty else {return}
        let end = offset+frames.count
        if backlog.count < 5 {
            backlog.append(Chunk(start:offset,stop:end,audio:frames))
        } else {
            if let last=backlog.last, last.audio.isEmpty {
                backlog[backlog.count-1] = Chunk(start:last.start,stop:end,audio:[])
            } else { backlog.append(Chunk(start:offset,stop:end,audio:[])) }
        }
        offset = end; quiet = 0; frames = []
    }
    func push(_ pcm:AVAudioPCMBuffer) {
        guard let p = pcm.floatChannelData?[0], pcm.frameLength > 0 else {return}
        lock.lock(); defer {lock.unlock()}
        guard accepting else {return}
        let samples = UnsafeBufferPointer(start:p,count:Int(pcm.frameLength))
        frames.append(contentsOf:samples)
        if samples.contains(where:{abs($0)>0.005}) {quiet = 0} else {quiet += samples.count}
        // Prefer speech pauses. Keep the worst case within one ASR context.
        if frames.count >= Self.rate*26 || (frames.count >= Self.rate*14 && quiet >= Self.rate/3) {split()}
    }
    func drain(stop:Bool = false) -> [Chunk] {
        lock.lock(); defer {lock.unlock()}
        if stop {accepting = false;split()}
        guard !backlog.isEmpty else {return []}
        defer {backlog = []}
        return backlog
    }
}
