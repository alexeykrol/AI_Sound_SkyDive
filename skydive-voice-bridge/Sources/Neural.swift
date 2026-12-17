import Foundation

final class Neural {
    var process: Process?
    private var writer: FileHandle?
    private(set) var ready = false
    var onEvent: (String) -> Void = { _ in }

    private var deadline: Timer?
    private func armTimeout(_ seconds: TimeInterval) {
        deadline?.invalidate()
        deadline = Timer.scheduledTimer(withTimeInterval:seconds, repeats:false) { [weak self] _ in
            self?.stop()
            self?.onEvent("exited")
        }
    }

    private func checkRuntime(_ root: URL) throws {
        for part in ["", ".venv", ".venv/bin", ".build"] {
            let path = part.isEmpty ? root.path : root.appendingPathComponent(part).path
            let attrs = try FileManager.default.attributesOfItem(atPath:path)
            guard attrs[.type] as? FileAttributeType == .typeDirectory,
                  (attrs[.ownerAccountID] as? NSNumber)?.uint32Value == getuid(),
                  let mode = attrs[.posixPermissions] as? NSNumber, mode.intValue & 0o022 == 0
            else { throw CocoaError(.fileReadNoPermission) }
            if part.isEmpty {
                guard let expected = Bundle.main.object(forInfoDictionaryKey:"VoiceBridgeDirectoryID") as? String,
                      (attrs[.systemFileNumber] as? NSNumber)?.stringValue == expected
                else { throw CocoaError(.fileReadNoPermission) }
            }
        }
    }

    func start(silent: Bool) throws {
        guard process == nil else {return}
        guard let runtime = Bundle.main.object(forInfoDictionaryKey:"VoiceBridgeRuntime") as? String else {
            throw CocoaError(.fileNoSuchFile)
        }
        let base = URL(fileURLWithPath:runtime, isDirectory:true)
        try checkRuntime(base)
        guard let scripts = Bundle.main.resourceURL?.appendingPathComponent("Speech") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let proc = Process()
        let input = Pipe(), output = Pipe()
        proc.executableURL = base.appendingPathComponent(".venv/bin/python")
        // Import only bundled project modules. Do not inherit caller credentials,
        // PYTHONPATH, the working directory or a user site-packages directory.
        proc.currentDirectoryURL = scripts
        proc.environment = ["PATH":"/usr/bin:/bin","LANG":"en_US.UTF-8","HOME":NSHomeDirectory(),
                            "TMPDIR":NSTemporaryDirectory(),
                            "VOICE_BRIDGE_MODEL_ROOT":base.appendingPathComponent(".build").path]
        proc.arguments = ["-I", "-B", "-c",
            "import runpy, sys; sys.path.insert(0, sys.argv.pop(1)); runpy.run_module('worker', run_name='__main__')",
            scripts.path] + (silent ? ["--silent"] : [])
        proc.standardInput = input
        proc.standardOutput = output
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        process = proc
        armTimeout(120)
        writer = input.fileHandleForWriting
        DispatchQueue.global(qos:.userInitiated).async { [weak self] in
            var pending = Data()
            while true {
                let data = output.fileHandleForReading.availableData
                if data.isEmpty {break}
                guard pending.count + data.count <= 65536 else { break }
                pending.append(data)
                while let i = pending.firstIndex(of:10) {
                    let line = String(decoding:pending[..<i],as:UTF8.self)
                    pending.removeSubrange(...i)
                    DispatchQueue.main.async { [weak self] in
                        guard let self, self.process === proc else {return}
                        if line == "ready" {
                            self.ready = true
                            self.deadline?.invalidate()
                        } else if line.hasPrefix("done ") || line.hasPrefix("error ") {
                            self.deadline?.invalidate()
                        }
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
        armTimeout(300)
    }
    func stop() {
        deadline?.invalidate()
        deadline = nil
        ready = false
        let old = process
        process = nil
        try? writer?.close()
        writer = nil
        if let old, old.isRunning {old.terminate()}
    }
}
