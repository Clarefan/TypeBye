// SPDX-License-Identifier: Apache-2.0
import Foundation
import Darwin

// The language byte follows the PCM byte count on our private pipe.
// Keep these stable for saved preferences and in sync with Worker/qwen.py.
enum SpeechLanguage: Int, CaseIterable, Sendable {
    case automatic = 0, chinese = 1, english = 2, japanese = 3
    init?(code: String) {
        switch code {
        case "auto": self = .automatic
        case "zh": self = .chinese
        case "en": self = .english
        case "ja": self = .japanese
        default: return nil
        }
    }
}

// A single serial queue owns the worker and its pipes. It never reads audio from the OS.
final class QwenRunner: @unchecked Sendable {
    enum Failure: Error { case unavailable, invalid, noSpeech }
    private struct Response: Decodable { let status:String; let text:String }
    private let queue = DispatchQueue(label:"io.github.clarefan.TypeBye.qwen", qos:.userInitiated)
    private var process: Process?
    private var writer: FileHandle?
    private var reader: FileHandle?
    private let directory: URL?
    private let defaultLanguage: SpeechLanguage
    init(directory: URL? = Bundle.main.resourceURL?.appendingPathComponent("QwenRuntime"),
         language: SpeechLanguage = .automatic) {
        defaultLanguage = language
        self.directory = directory
    }
    private func stop() {
        try? writer?.close()
        try? reader?.close()
        if let process, process.isRunning { process.terminate() }
        writer = nil; reader = nil; process = nil
    }
    func shutdown() { queue.async { self.stop() } }
    private func receive(_ n: Int) throws -> Data {
        guard let reader else {throw Failure.unavailable}
        var result = Data()
        while result.count < n {
            guard let part = try reader.read(upToCount:n-result.count), !part.isEmpty else {throw Failure.invalid}
            result.append(part)
        }
        return result
    }
    private func response() throws -> Response {
        let size = try receive(4).withUnsafeBytes { Int(UInt32(littleEndian:$0.loadUnaligned(as:UInt32.self))) }
        guard (1...262144).contains(size) else {throw Failure.invalid}
        return try JSONDecoder().decode(Response.self,from:receive(size))
    }
    private func timeout(_ worker: Process, seconds:Double) -> DispatchWorkItem {
        let watchdog = DispatchWorkItem { [weak worker] in
            if let worker, worker.isRunning { worker.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline:.now()+seconds,execute:watchdog)
        return watchdog
    }
    private func start() throws {
        if process?.isRunning == true { return }
        stop()
        guard let directory else {throw Failure.unavailable}
        let child = Process(), input = Pipe(), output = Pipe()
        child.executableURL = directory.appendingPathComponent("bin/python3.12")
        child.arguments = ["-I","-B","-S","-u",directory.appendingPathComponent("qwen.py").path]
        child.currentDirectoryURL = directory
        child.environment = ["PATH":"/usr/bin:/bin","LANG":"en_US.UTF-8","HOME":NSHomeDirectory(),
                             "TMPDIR":NSTemporaryDirectory(),"HF_HUB_OFFLINE":"1"]
        child.standardInput = input
        child.standardOutput = output
        child.standardError = FileHandle.nullDevice
        try child.run()
        process = child; writer = input.fileHandleForWriting; reader = output.fileHandleForReading
        _ = fcntl(input.fileHandleForWriting.fileDescriptor,F_SETNOSIGPIPE,1)
        let deadline = timeout(child,seconds:60)
        defer { deadline.cancel() }
        guard try response().status == "ready" else {throw Failure.unavailable}
    }
    // A nil buffer preloads the model; audio is transferred on a second Fn or by the offline transcription tool.
    func run(_ samples:[Float]? = nil, language:SpeechLanguage? = nil) async throws -> String {
        try await withCheckedThrowingContinuation { c in
            queue.async {
                do {
                    try self.start()
                    guard let samples else {c.resume(returning:"");return}
                    guard !samples.isEmpty, samples.count <= 48000*120,
                          let child=self.process, let writer=self.writer else {throw Failure.invalid}
                    let deadline = self.timeout(child,seconds:50)
                    defer { deadline.cancel() }
                    var len = UInt32(samples.count * MemoryLayout<Float>.size).littleEndian
                    var header = withUnsafeBytes(of:&len) {Data($0)}
                    header.append(UInt8((language ?? self.defaultLanguage).rawValue))
                    try writer.write(contentsOf:header)
                    try samples.withUnsafeBytes { try writer.write(contentsOf:Data($0)) }
                    let reply = try self.response()
                    guard reply.status == "done" else {throw Failure.invalid}
                    c.resume(returning:reply.text)
                } catch {
                    self.stop()
                    c.resume(throwing:error)
                }
            }
        }
    }
}
