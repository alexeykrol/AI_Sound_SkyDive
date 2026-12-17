import Cocoa

extension Bridge {
    // Only silent tests with an explicit, isolated parent may exercise first run.
    func prepareQwenIfNeeded() -> Bool {
        guard setupTask == nil else { return true }
        let env = ProcessInfo.processInfo.environment
        guard neural.process == nil, neural.managedRoot == nil,
              env["VB_NATIVE_MODEL_ROOT"] == nil,
              preferences.string(forKey:"modelRoot") == nil else { return false }
        let base: URL
        if silent {
            guard let path = env["VB_TEST_SETUP_PARENT"], !path.isEmpty else { return false }
            base = URL(fileURLWithPath:path).appendingPathComponent("Voice Bridge Native")
        } else {
            base = FileManager.default.urls(for:.applicationSupportDirectory, in:.userDomainMask)[0]
                .appendingPathComponent("Voice Bridge Native")
        }
        guard let manifest = Bundle.main.url(forResource:"model-manifest", withExtension:"json")
        else { return false }
        let store = ModelStore(base:base, manifest:manifest)
        let token = UUID()
        setupID = token
        status.stringValue = "Checking Qwen…"
        let display: @MainActor @Sendable (String) -> Void = { [weak self] message in
            guard let self, self.setupID == token else { return }
            self.status.stringValue = message
        }
        setupTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let root = try await store.prepare { message in
                    DispatchQueue.main.async { display(message) }
                }
                guard self.setupID == token else { return }
                self.finishSetup()
                self.neural.managedRoot = root
                if self.silent { print("Verified Qwen cache"); fflush(stdout) }
                self.selected()
            } catch {
                guard self.setupID == token else { return }
                self.finishSetup()
                if self.silent { print("Setup failed",error.localizedDescription); exit(1) }
                self.useSystemVoice()
                let alert = NSAlert()
                alert.messageText = "Could not set up Qwen"
                alert.informativeText = error.localizedDescription +
                    "\n\nVerified files are saved. Retry now or choose Qwen later."
                alert.addButton(withTitle:"Retry")
                alert.addButton(withTitle:"Use macOS Voices")
                alert.beginSheetModal(for:self.window) { [weak self] result in
                    guard let self, result == .alertFirstButtonReturn, !self.closing else { return }
                    self.engines.selectedSegment = 1
                    self.saveChoice()
                }
            }
        }
        return true
    }

    func finishSetup() {
        setupID = nil
        setupTask = nil
    }

    func useSystemVoice() {
        engines.selectedSegment = 0
        saveChoice()
    }

    func cancelSetup() {
        setupTask?.cancel()
        finishSetup()
        if !closing { useSystemVoice() }
    }
}
