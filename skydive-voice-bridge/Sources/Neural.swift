import Foundation

final class Neural {
    var process: Process?
    private var writer: FileHandle?
    private(set) var ready = false
    var onEvent: (String) -> Void = { _ in }

    func start(silent: Bool) throws {
        guard process == nil else {return}
        guard let runtime = Bundle.main.object(forInfoDictionaryKey:"VoiceBridgeRuntime") as? String else {
            throw CocoaError(.fileNoSuchFile)
        }
        let base = URL(fileURLWithPath:runtime, isDirectory:true)
        let proc = Process()
        let input = Pipe(), output = Pipe()
        proc.executableURL = base.appendingPathComponent(".venv/bin/python")
        proc.arguments = [base.appendingPathComponent("worker.py").path] + (silent ? ["--silent"] : [])
        proc.standardInput = input
        proc.standardOutput = output
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        process = proc
        writer = input.fileHandleForWriting
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            var pending = Data()
            while true {
                let data = output.fileHandleForReading.availableData
                if data.isEmpty {break}
                pending.append(data)
                while let i = pending.firstIndex(of:10) {
                    let line = String(decoding:pending[..<i],as:UTF8.self)
                    pending.removeSubrange(...i)
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.process === proc else {return}
                        if line == "ready" {self.ready = true}
                        self.onEvent(line)
                    }
                }
            }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.process === proc else {return}
                self.stop()
                self.onEvent("exited")
            }
        }
    }
    func send(_ text:String, id:Int, voice:String, language:String) throws {
        guard ready, let writer, process?.isRunning == true else {throw CocoaError(.fileWriteUnknown)}
        let packet:[String:Any] = ["text":text,"id":id,"voice":voice.lowercased(),"language":language]
        var data = try JSONSerialization.data(withJSONObject:packet)
        data.append(10)
        try writer.write(contentsOf:data)
    }
    func stop() {
        ready = false
        let old = process
        process = nil
        try? writer?.close()
        writer = nil
        if let old, old.isRunning {old.terminate()}
    }
}
