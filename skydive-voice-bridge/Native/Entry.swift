import Foundation
import AVFoundation
import CryptoKit
import MLX

enum Failure: Error { case invalidModel, invalidInput, invalidAudio }
struct Manifest: Decodable {
    struct File: Decodable { let size: Int; let sha256: String }
    let revision: String
    let files: [String:File]

    func verify(root: URL) throws -> URL {
        let dir = root.appendingPathComponent(revision)
        let fm = FileManager.default
        for folder in [root, dir, dir.appendingPathComponent("speech_tokenizer")] {
            guard try fm.attributesOfItem(atPath: folder.path)[.type] as? FileAttributeType == .typeDirectory
                else { throw Failure.invalidModel }
        }
        for (name, file) in files {
            let url = dir.appendingPathComponent(name)
            let attrs = try fm.attributesOfItem(atPath: url.path)
            guard attrs[.type] as? FileAttributeType == .typeRegular,
                  attrs[.size] as? Int == file.size else { throw Failure.invalidModel }
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var hash = SHA256()
            while let data = try handle.read(upToCount: 1048576), !data.isEmpty { hash.update(data:data) }
            guard hash.finalize().map({String(format:"%02x",$0)}).joined() == file.sha256
                else { throw Failure.invalidModel }
        }
        return dir
    }
}

func now() -> Double { ProcessInfo.processInfo.systemUptime }
func status(_ line: String) { print(line); fflush(stdout) }
struct Request: Decodable { let id: Int; let text, language, voice: String }

// Decoder callbacks are serial. Playback callbacks only signal the group.
final class StreamOutput: @unchecked Sendable {
    let format = AVAudioFormat(standardFormatWithSampleRate:24000, channels:1)!
    let player = AVAudioPlayerNode()
    let engine: AVAudioEngine?
    let pending = DispatchGroup()
    let id: Int
    var audio = [Float]()
    var first = 0.0, start = 0.0
    var chunks = 0

    init(id:Int, play:Bool) throws {
        self.id = id
        engine = play ? AVAudioEngine() : nil
        if let engine {
            engine.attach(player)
            engine.connect(player, to:engine.mainMixerNode, format:format)
            try engine.start()
        }
    }
    func append(_ samples:[Float]) {
        if samples.isEmpty { return }
        if chunks == 0 {
            first = now() - start
            if id > 0 { status("pcm \(id) \(Int(first * 1000))") }
        }
        chunks += 1
        if id == 0 { audio += samples }
        if engine != nil {
            let buf = buffer(samples)
            pending.enter()
            player.scheduleBuffer(buf, completionCallbackType:.dataPlayedBack) { [pending] _ in pending.leave() }
            if chunks == 1 { player.play() }
        }
    }
    func buffer(_ samples:[Float]) -> AVAudioPCMBuffer {
        let buf = AVAudioPCMBuffer(pcmFormat:format, frameCapacity:UInt32(samples.count))!
        buf.frameLength = buf.frameCapacity
        buf.floatChannelData![0].update(from:samples,count:samples.count)
        return buf
    }
    func finish() throws {
        defer { engine?.stop() }
        guard chunks > 0, pending.wait(timeout:.now()+260) == .success else { throw Failure.invalidAudio }
    }
    func save(_ url:URL) throws {
        let settings:[String:Any] = [AVFormatIDKey:kAudioFormatLinearPCM, AVSampleRateKey:24000,
            AVNumberOfChannelsKey:1, AVLinearPCMBitDepthKey:16, AVLinearPCMIsFloatKey:false]
        let file = try AVAudioFile(forWriting:url, settings:settings)
        try file.write(from:buffer(audio))
    }
}

@main struct Entry {
    static func main() async throws {
        let args = CommandLine.arguments
        guard args.count >= 3 else { throw Failure.invalidInput }
        let manifest = try JSONDecoder().decode(Manifest.self, from:Data(contentsOf:URL(fileURLWithPath:args[1])))
        let dir = try manifest.verify(root:URL(fileURLWithPath:args[2]))
        let model = try await NativeQwen(directory:dir)
        MLXRandom.seed(42)
        try await model.generate(text:"Проверка.", language:"Russian", speaker:"serena") { _ in }
        status("ready")
        if args.count == 6 && args[3] == "--benchmark" {
            let out = URL(fileURLWithPath:args[5])
            try FileManager.default.createDirectory(at:out, withIntermediateDirectories:true)
            let lines = try String(contentsOfFile:args[4],encoding:.utf8).split(separator:"\n")
            var rows = [[String:Any]]()
            for run in 1...2 {
                for line in lines {
                    let fields = line.components(separatedBy:"\t")
                    guard fields.count == 3, fields[0].range(of:"^[0-9]+$", options:.regularExpression) != nil
                        else { throw Failure.invalidInput }
                    let id = fields[0], output = try StreamOutput(id:0,play:false)
                    MLXRandom.seed(42)
                    output.start = now()
                    try await model.generate(text:fields[2], language:fields[1], speaker:"serena") { output.append($0) }
                    let total = now() - output.start
                    try output.finish()
                    try output.save(out.appendingPathComponent(id + (run == 1 ? ".wav" : "-2.wav")))
                    rows.append(["id":id, "pass":run, "first_s":output.first, "total_s":total, "chunks":output.chunks])
                    status("\(id) \(output.first) \(total) \(output.audio.count)")
                }
            }
            try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys])
                .write(to:out.appendingPathComponent("metrics.json"))
            return
        }
        while let line = readLine() {
            var id = 0
            do {
                guard line.utf8.count <= 32768 else { throw Failure.invalidInput }
                let job = try JSONDecoder().decode(Request.self, from:Data(line.utf8))
                guard job.id > 0 else { throw Failure.invalidInput }
                id = job.id
                let text = job.text.trimmingCharacters(in:.whitespacesAndNewlines)
                guard !text.isEmpty, job.text.utf8.count <= 3000,
                      ["serena","vivian","aiden","ryan"].contains(job.voice),
                      ["Russian","English"].contains(job.language) else { throw Failure.invalidInput }
                let output = try StreamOutput(id:id,play:!args.contains("--silent"))
                output.start = now()
                try await model.generate(text:text,language:job.language,speaker:job.voice) { output.append($0) }
                try output.finish()
                status("done \(id)")
            } catch { status("error \(id) Failed") }
        }
    }
}
