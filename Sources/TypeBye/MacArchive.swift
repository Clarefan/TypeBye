// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit
import OpenBeanKit

struct MacArchive: Sendable {
    enum Problem:Error {case wrongDevice, missing, invalidData, unsafePath, changed, conflict, fullDisk}
    struct Record: Codable, Equatable, Sendable {
        let id: UInt32
        let durationMs: UInt32
        let endTime: UInt32?
        var sha256: String?
        var filename: String
        var file: RecordingFile {RecordingFile(id:id,endTime:endTime,durationMs:durationMs)}
    }
    struct Index: Codable, Sendable {
        let device:String
        var auto:Bool
        var records:[String:Record]
    }
    let dir:URL
    let device:String
    var manifest:URL {dir.appendingPathComponent("index.json")}
    var csv:URL {dir.appendingPathComponent("录音目录.csv")}
    static func digest(_ d:Data)->String {
        SHA256.hash(data:d).map{String(format:"%02x",$0)}.joined()
    }
    static func deviceKey(_ info:DeviceInfo)->String? {
        let id = info.serial.isEmpty ? info.caseMac : info.serial
        guard id.count >= 5 else {return nil}
        return digest(Data(("TypeBye.D3200."+id).utf8))
    }
    static func key(_ f:RecordingFile)->String {"\(f.id)-\(f.durationMs)"}
    static func stamp(_ date:Date, name:Bool=false)->String {
        let fmt=DateFormatter()
        fmt.locale=Locale(identifier:"en_US_POSIX")
        fmt.timeZone=TimeZone(identifier:"Asia/Shanghai")
        fmt.dateFormat=name ? "yyyy-MM-dd_HH-mm-ss" : "yyyy-MM-dd HH:mm:ss"
        return fmt.string(from:date)
    }
    static func duration(_ milliseconds:UInt32) -> String {
        let seconds=Int(milliseconds)/1000
        if seconds>=3600 {return String(format:"%d:%02d:%02d",seconds/3600,seconds/60%60,seconds%60)}
        return String(format:"%02d:%02d",seconds/60,seconds%60)
    }
    static func baseName(_ f:RecordingFile)->String {
        (f.startDate.map{stamp($0,name:true)} ?? String(f.id))+"_"+String(f.durationMs)+"ms.opus"
    }
    func check(_ u:URL) throws {
        if (try? u.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink) == true ||
           FileManager.default.isUbiquitousItem(at:u) {throw Problem.unsafePath}
    }
    func load(create:Bool=false) throws -> Index {
        try check(dir)
        try check(manifest)
        if !FileManager.default.fileExists(atPath:manifest.path) {
            guard create else {throw Problem.missing}
            try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            try check(dir)
            return Index(device:device,auto:false,records:[:])
        }
        let state=try JSONDecoder().decode(Index.self,from:Data(contentsOf:manifest))
        guard state.device==device else {throw Problem.wrongDevice}
        for (key,r) in state.records {
            guard key==Self.key(r.file),r.filename==Self.baseName(r.file) else {throw Problem.invalidData}
        }
        return state
    }
    func write(_ state:Index)throws {
        try check(dir);try check(manifest);try check(csv)
        guard state.device==device else {throw Problem.wrongDevice}
        let encoder=JSONEncoder()
        encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        let d=try encoder.encode(state)
        try d.write(to:manifest,options:.atomic)
        var rows=["\u{FEFF}开始时间（北京时间）,结束时间（北京时间）,时长（秒）,备份状态,文件名,SHA256"]
        for r in state.records.values.sorted(by:{$0.id>$1.id}) {
            let a=r.file.startDate.map{Self.stamp($0)} ?? ""
            let b=r.endTime.flatMap{$0>1500000000 ? Self.stamp(Date(timeIntervalSince1970:Double($0))) : nil} ?? ""
            let duration=String(format:"%.3f",r.file.durationSeconds)
            rows.append([a,b,duration,r.sha256 == nil ? "待备份":"已核对",r.filename,r.sha256 ?? ""].joined(separator:","))
        }
        try Data((rows.joined(separator:"\r\n")+"\r\n").utf8).write(to:csv,options:.atomic)
        for url in [csv,manifest] {try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:url.path)}
    }
    func update(_ list:[RecordingFile], automatic:Bool?=nil)throws -> Index {
        var state=try load(create:automatic != nil)
        if let automatic {state.auto=automatic}
        for f in list {
            let k=Self.key(f)
            if state.records[k]==nil {
                state.records[k]=Record(id:f.id,durationMs:f.durationMs,endTime:f.endTime,sha256:nil,filename:Self.baseName(f))
            }
        }
        try write(state)
        return state
    }
    func verifiedData(_ f:RecordingFile, index:Index)throws -> Data {
        guard index.device==device,let r=index.records[Self.key(f)], let hash=r.sha256 else {throw Problem.missing}
        let url=dir.appendingPathComponent(r.filename)
        try check(url)
        let bytes=try Data(contentsOf:url)
        guard !bytes.isEmpty,Self.digest(bytes)==hash else {throw Problem.invalidData}
        return bytes
    }
    func missing(_ list:[RecordingFile], index:Index)->[RecordingFile] {
        list.filter { (try? verifiedData($0,index:index)) == nil }.sorted{$0.durationMs<$1.durationMs}
    }
    @discardableResult
    func store(_ raw:[UInt8], file f:RecordingFile)throws -> URL {
        guard raw.count>0,raw.count%160==0,raw.count==f.audioBytes else {throw Problem.invalidData}
        var state=try load()
        let key=Self.key(f)
        guard var r=state.records[key] else {throw Problem.changed}
        let dest=dir.appendingPathComponent(r.filename)
        try check(dest)
        let encoded=Data(OggOpus.mux(frames:OggOpus.frames(from:raw)))
        let hash=Self.digest(encoded)
        guard r.sha256 == nil || r.sha256 == hash else {throw Problem.conflict}
        if FileManager.default.fileExists(atPath:dest.path) {
            guard try Data(contentsOf:dest)==encoded else {throw Problem.conflict}
        } else {
            let tmp=dir.appendingPathComponent("."+UUID().uuidString+".partial")
            try encoded.write(to:tmp,options:.withoutOverwriting)
            defer {try? FileManager.default.removeItem(at:tmp)}
            try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:tmp.path)
            guard try Self.digest(Data(contentsOf:tmp))==hash else {throw Problem.invalidData}
            try FileManager.default.moveItem(at:tmp,to:dest)
        }
        guard try Self.digest(Data(contentsOf:dest))==hash else {throw Problem.invalidData}
        r.sha256=hash;state.records[key]=r
        try write(state)
        return dest
    }
}

extension MacArchive {
    // Read back only this app's own verified, single-page-packet Ogg Opus layout.
    static func restore(_ data:Data, file:RecordingFile) throws -> [UInt8] {
        let bytes=[UInt8](data)
        var offset=0, page=0
        var raw=[UInt8]()
        while offset < bytes.count {
            guard bytes.count-offset >= 27,bytes[offset..<(offset+4)].elementsEqual("OggS".utf8),
                  bytes[offset+4]==0 else {throw Problem.invalidData}
            let count=Int(bytes[offset+26])
            guard (1...50).contains(count),offset+27+count<=bytes.count else {throw Problem.invalidData}
            let sizes=bytes[(offset+27)..<(offset+27+count)]
            offset+=27+count
            for size in sizes {
                let n=Int(size)
                guard (1...160).contains(n),offset+n<=bytes.count else {throw Problem.invalidData}
                if page>=2 {
                    raw += bytes[offset..<(offset+n)]
                    raw += repeatElement(UInt8(0),count:160-n)
                }
                offset+=n
            }
            page+=1
        }
        guard page>2,raw.count==file.audioBytes,raw.count>0,
              OggOpus.mux(frames:OggOpus.frames(from:raw))==bytes else {throw Problem.invalidData}
        return raw
    }
    func validateAndStore(_ audio:[UInt8], file:RecordingFile) async throws {
        try Task.checkCancellation()
        try store(audio,file:file)
    }
    func verifyPending(_ list:[RecordingFile],index:Index) async ->[RecordingFile] {
        missing(list,index:index)
    }
    func transcribe(_ record:Record,worker:QwenRunner,split:Bool=false,number:Int = -1,runtime:URL?=nil,progress:@escaping(Int,Int)->Void) async throws -> [String] {
        let f=record.file
        let data=try verifiedData(f,index:load())
        let raw=try Self.restore(data,file:f)
        if split {
            guard let runtime=runtime ?? Bundle.main.resourceURL?.appendingPathComponent("QwenRuntime") else {throw Problem.missing}
            return try await SpeakerTurns.transcribe(raw,worker:worker,runtime:runtime,number:number,progress:progress)
        }
        return try await ArchivedMeeting.transcribe(raw,worker:worker,progress:progress)
    }
}
