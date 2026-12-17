import Foundation

// Requires an empty, isolated parent and a network connection. No installed app state.
@main struct Download {
    static func main() async throws {
        let fm = FileManager.default
        let parent = URL(fileURLWithPath:CommandLine.arguments[1])
        let manifest = URL(fileURLWithPath:"model-manifest.json")
        let model = try JSONDecoder().decode(ModelStore.Manifest.self, from:Data(contentsOf:manifest))
        let base = parent.appendingPathComponent(UUID().uuidString)
        let store = ModelStore(base:base, manifest:manifest)
        let dir = store.root.appendingPathComponent(model.revision)
        let link = base.appendingPathComponent("Models")
        try fm.createDirectory(at:base, withIntermediateDirectories:false)
        try fm.createSymbolicLink(at:link, withDestinationURL:parent)
        do {
            _ = try await store.prepare { _ in }
            fatalError("Followed a symlink")
        } catch ModelStore.Issue.directory {}
        try fm.removeItem(at:link)
        let job = Task {
            try await store.prepare { message in
                if message.hasPrefix("Qwen ") { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        do {
            _ = try await job.value
            fatalError("Cancellation failed")
        } catch is CancellationError {
        } catch let error as URLError where error.code == .cancelled {}
        print("OK symlink rejection and cancellation")
        let fixture = URL(fileURLWithPath:CommandLine.arguments[2])
        for name in model.files.keys {
            let dest = dir.appendingPathComponent(name)
            try fm.copyItem(at:fixture.appendingPathComponent(name),to:dest)
        }
        let file = dir.appendingPathComponent("config.json")
        let weights = dir.appendingPathComponent("model.safetensors")
        let before = try fm.attributesOfItem(atPath:weights.path)[.systemFileNumber] as! NSNumber
        try Data(repeating:0,count:Int(model.files["config.json"]!.size)).write(to:file)
        _ = try await store.prepare { print($0) }
        let after = try fm.attributesOfItem(atPath:weights.path)[.systemFileNumber] as! NSNumber
        let valid = try model.files["config.json"]!.valid(file)
        precondition(before == after && valid)
        _ = try await store.prepare { message in precondition(message == "Checking Qwen…") }
        print("OK same-size corruption repaired, weights retained, warm cache reused")
        try fm.removeItem(at:base)
    }
}
