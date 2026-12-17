import Foundation
import CryptoKit

/// An ephemeral session never needs the user's browser cookies or credentials.
private final class Transfer: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let limit: Int64
    let progress: @Sendable (Int64) -> Void

    init(limit: Int64, progress: @escaping @Sendable (Int64) -> Void) {
        self.limit = limit
        self.progress = progress
    }

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(request.url?.scheme == "https" ? request : nil)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesWritten <= limit else { downloadTask.cancel(); return }
        if totalBytesWritten / 1048576 != (totalBytesWritten - bytesWritten) / 1048576 {
            progress(totalBytesWritten)
        }
    }

    // One task per delegate. Only the serial delegate queue accesses the result
    // after resume, including the cancellation and error paths.
    private var continuation: CheckedContinuation<Void, Error>?
    private var stored = false
    private let lock = NSLock()
    private var started = false
    private let staging = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    func fetch(_ url: URL, configuration: URLSessionConfiguration) async throws -> URL {
        let session = URLSession(configuration:configuration, delegate:self, delegateQueue:nil)
        defer { session.finishTasksAndInvalidate() }
        let task = session.downloadTask(with:url)
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (result: CheckedContinuation<Void,Error>) in
                lock.withLock {
                    continuation = result
                    started = true
                    task.resume()
                    if Task.isCancelled { task.cancel() }
                }
            }
        } onCancel: {
            lock.withLock { if started { task.cancel() } }
        }
        return staging
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        guard let response = downloadTask.response as? HTTPURLResponse,
              response.statusCode == 200, response.url?.scheme == "https" else { return }
        stored = rename(location.path, staging.path) == 0
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            if stored { try? FileManager.default.removeItem(at:staging) }
            continuation?.resume(throwing:error)
        } else if stored {
            continuation?.resume()
        } else {
            continuation?.resume(throwing:URLError(.badServerResponse))
        }
        continuation = nil
    }
}

struct ModelStore {
    enum Issue: LocalizedError {
        case manifest, directory, integrity, space
        var errorDescription: String? {
            switch self {
            case .manifest: return "The bundled model manifest is invalid."
            case .directory: return "The private model folder is unavailable. Check its permissions."
            case .integrity: return "A model file failed verification. Please retry the download."
            case .space: return "Free up at least 2.1 GB of disk space and try again."
            }
        }
    }

    struct Manifest: Decodable {
        struct File: Decodable {
            let size: Int64
            let sha256: String

            func valid(_ url: URL) throws -> Bool {
                let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
                guard fd >= 0 else {
                    if errno == ENOENT { return false }
                    throw Issue.directory
                }
                let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
                defer { try? file.close() }
                var info = stat()
                guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { throw Issue.directory }
                guard info.st_size == size else { return false }
                var digest = SHA256()
                while let data = try file.read(upToCount: 1048576), !data.isEmpty {
                    try Task.checkCancellation()
                    digest.update(data: data)
                }
                return digest.finalize().map { String(format:"%02x", $0) }.joined() == sha256
            }
        }
        let repository, revision: String
        let files: [String:File]
    }

    let base: URL
    let manifest: URL
    var root: URL { base.appendingPathComponent("Models") }

    private func ensureDirectory(_ url: URL) throws {
        if mkdir(url.path, 0o700) != 0 && errno != EEXIST { throw Issue.directory }
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
              info.st_uid == getuid(), info.st_mode & 0o022 == 0 else { throw Issue.directory }
    }

    func prepare(report: @escaping @Sendable (String) -> Void) async throws -> URL {
        let model = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: manifest))
        guard model.repository == "mlx-community/Qwen3-TTS-12Hz-0.6B-CustomVoice-8bit",
              model.revision == "049ef77fe8816b536193c0c25f9a214d17921282",
              !model.files.isEmpty, model.files.values.allSatisfy({ (1...2_000_000_000).contains($0.size) })
        else { throw Issue.manifest }
        let dir = root.appendingPathComponent(model.revision)
        for folder in [base, root, dir, dir.appendingPathComponent("speech_tokenizer")] {
            try ensureDirectory(folder)
        }
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 7200
        var missing = [(String, Manifest.File)]()
        report("Checking Qwen…")
        for name in model.files.keys.sorted() {
            try Task.checkCancellation()
            guard name.range(of: #"^(speech_tokenizer/)?[A-Za-z0-9_][A-Za-z0-9_.-]*$"#,
                             options:.regularExpression) != nil, let file = model.files[name]
            else { throw Issue.manifest }
            if try !file.valid(dir.appendingPathComponent(name)) { missing.append((name,file)) }
        }
        let total = missing.reduce(Int64(0)) { $0 + $1.1.size }
        guard total > 0 else { return root }
        let space = try dir.resourceValues(forKeys:[.volumeAvailableCapacityForImportantUsageKey])
        if let free = space.volumeAvailableCapacityForImportantUsage, free < total + 64_000_000 {
            throw Issue.space
        }
        var complete: Int64 = 0
        for (name, file) in missing {
            try Task.checkCancellation()
            let target = dir.appendingPathComponent(name)
            let source = URL(string:"https://huggingface.co/\(model.repository)/resolve/\(model.revision)/\(name)")!
            let delegate = Transfer(limit:file.size) { [complete] count in
                let percent = (complete + count) * 100 / total
                report(total < 10_000_000 ? "Qwen \(percent)%" :
                    String(format:"Qwen %lld%% · %.2f GB", percent, Double(total)/1e9))
            }
            delegate.progress(0)
            let tmp = try await delegate.fetch(source, configuration:config)
            defer { try? FileManager.default.removeItem(at:tmp) }
            if file.size > 10_000_000 { report("Verifying Qwen…") }
            guard try file.valid(tmp) else { throw Issue.integrity }
            try Task.checkCancellation()
            // The app's private cache and URLSession temporary directory share the system volume.
            // Only a complete, verified file can replace a cached entry.
            guard chmod(tmp.path, 0o600) == 0, rename(tmp.path, target.path) == 0 else { throw Issue.directory }
            complete += file.size
        }
        return root
    }
}
