// SPDX-License-Identifier: Apache-2.0
import Foundation
import OpenBeanKit
import Darwin

struct VoiceSpan:Decodable {
    let start:Double
    let end:Double
    let speaker:Int
}
struct VoiceTurn:Equatable {
    let start:Int
    let stop:Int
    let label:String
    let overlap:Bool
    static func stamp(_ index:Int)->String {
        let time=index/4800
        return String(format:"%02d:%02d.%d",time/600,time/10%60,time%10)
    }
    var title:String {
        "## \(Self.stamp(start))–\(Self.stamp(stop)) · \(label)" + (overlap ? "〔有重叠，归属待核〕":"")
    }
}
enum SpeakerTurns {
    enum Failure:Error {case invalid, output, unavailable, noVoices}
    static func windows(_ spans:[VoiceSpan],count:Int) throws -> [VoiceTurn] {
        guard count>0 else {throw Failure.invalid}
        var turns=[VoiceTurn]()
        var ids=[Int:Int]()
        let ordered=spans.sorted{$0.start < $1.start}
        for (i,s) in ordered.enumerated() {
            guard s.start.isFinite, s.end.isFinite, s.start>=0,s.end>s.start,s.end<Double(count)/48000+0.1,
                  s.speaker>=0 else {throw Failure.invalid}
            let id = ids[s.speaker] ?? ids.count
            ids[s.speaker]=id
            let who=id<26 ? String(UnicodeScalar(65+id)!) : String(id+1)
            let overlap=(i>0 && s.start<ordered[i-1].end-0.08) || (i+1<ordered.count && s.end>ordered[i+1].start+0.08)
            var first=max(0,Int(s.start*48000))
            let end=min(count,Int(s.end*48000))
            while first<end {
                let final=min(end,first+26*48000)
                turns.append(VoiceTurn(start:first,stop:final,label:"发言人 "+who,overlap:overlap))
                first=final
            }
        }
        guard !turns.isEmpty else {throw Failure.noVoices}
        return turns
    }
    static func detect(_ bytes:[UInt8],runtime:URL,number:Int,progress:(Int,Int)->Void) throws -> [VoiceSpan] {
        guard number == -1 || (2...12).contains(number),!bytes.isEmpty,bytes.count%160==0 else {throw Failure.invalid}
        let child=Process(),input=Pipe(),output=Pipe()
        child.executableURL=runtime.appendingPathComponent("bin/python3.12")
        child.arguments=["-I","-B","-S","-u",runtime.appendingPathComponent("speakers.py").path,String(number)]
        child.currentDirectoryURL=runtime
        child.environment=["LANG":"en_US.UTF-8","PATH":"/usr/bin:/bin","HOME":NSHomeDirectory(),
                           "TMPDIR":NSTemporaryDirectory(),"HF_HUB_OFFLINE":"1"]
        child.standardInput=input;child.standardOutput=output;child.standardError=FileHandle.nullDevice
        try child.run()
        let writer=input.fileHandleForWriting
        _=fcntl(writer.fileDescriptor,F_SETNOSIGPIPE,1)
        let deadline=DispatchWorkItem { [weak child] in if let child,child.isRunning {child.terminate()} }
        DispatchQueue.global().asyncAfter(deadline:.now()+max(80,Double(bytes.count)/8000*2),execute:deadline)
        defer {
            deadline.cancel()
            try? writer.close()
            if child.isRunning {child.terminate()}
        }
        let decoder=try OpusDecoder()
        var part=Data()
        for pos in stride(from:0,to:bytes.count,by:160) {
            try Task.checkCancellation()
            let pcm=try decoder.decode(Array(bytes[pos..<(pos+160)]))
            guard let mono=pcm.floatChannelData?[0],pcm.frameLength==960 || (pos==0 && pcm.frameLength==840) else {throw Failure.invalid}
            let buf=UnsafeBufferPointer(start:mono,count:Int(pcm.frameLength))
            part.append(UnsafeRawBufferPointer(buf).bindMemory(to:UInt8.self))
            if part.count>=192000 || pos+160==bytes.count {
                try writer.write(contentsOf:part);part.removeAll(keepingCapacity:true)
                progress(pos+160,bytes.count)
            }
        }
        try writer.close()
        guard let encoded=try output.fileHandleForReading.readToEnd(),encoded.count<=8*1024*1024 else {throw Failure.output}
        child.waitUntilExit()
        try Task.checkCancellation()
        guard child.terminationStatus==0 else {throw Failure.unavailable}
        return try JSONDecoder().decode([VoiceSpan].self,from:encoded)
    }
    static func transcribe(_ bytes:[UInt8],worker:QwenRunner,runtime:URL,number:Int,
                           progress:@escaping(Int,Int)->Void) async throws ->[String] {
        let spans=try detect(bytes,runtime:runtime,number:number){n,total in progress(n,total*4)}
        let turns=try windows(spans,count:bytes.count/160*960)
        let decoder=try OpusDecoder()
        var cursor=0, offset=0, samples=[Float](), lines=[String]()
        var speechCount=0
        for (i,t) in turns.enumerated() {
            try Task.checkCancellation()
            let from=max(0,t.start-4800), to=t.stop+4800
            let drop=min(samples.count,max(0,from-offset))
            if drop>0 {samples.removeFirst(drop);offset+=drop}
            while cursor<bytes.count && offset+samples.count<to {
                let pcm=try decoder.decode(Array(bytes[cursor..<(cursor+160)]))
                guard let mono=pcm.floatChannelData?[0] else {throw Failure.invalid}
                let n=Int(pcm.frameLength)
                if samples.isEmpty && offset+n<=from {offset+=n}
                else {samples.append(contentsOf:UnsafeBufferPointer(start:mono,count:n))}
                cursor+=160
            }
            let a=max(0,from-offset),b=min(samples.count,to-offset)
            guard b>a else {throw Failure.invalid}
            let text=try await worker.run(Array(samples[a..<b])).trimmingCharacters(in:.whitespacesAndNewlines)
            if !text.isEmpty {speechCount+=1}
            lines.append(t.title+"\n\n"+(text.isEmpty ? "〔未识别到语音〕" : text))
            progress(turns.count+3*(i+1),turns.count*4)
        }
        guard speechCount>0 else {throw Failure.noVoices}
        return lines
    }
}
