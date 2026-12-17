import Cocoa

extension Bridge {
    var systemVoice: Bool { engines.selectedSegment == 0 }

    func configureEngines() {
        engines.setAccessibilityLabel("Default engine")
        engines.target = self
        engines.action = #selector(saveChoice)
        engines.toolTip = appName + " remembers this choice the next time you open it"
        voices.addItems(withTitles:["Serena","Vivian","Ryan","Aiden"])
        voices.setAccessibilityLabel("Qwen voice")
        voices.target = self
        voices.action = #selector(saveChoice)
        voices.selectItem(withTitle:preferences.string(forKey:"qwenVoice") ?? "Serena")
        if voices.indexOfSelectedItem < 0 { voices.selectItem(at:0) }
        engines.selectedSegment = preferences.string(forKey:"engine") == "macOS" ? 0 : 1
        replay.title = "Replay"
        replay.target = self
        replay.action = #selector(repeatLast)
        replay.bezelStyle = .rounded
        replay.toolTip = "Replay the last response with the selected voice"
        refreshControls()
    }

    @objc func saveChoice() {
        guard !busy else {return}
        preferences.set(systemVoice ? "macOS" : "qwen",forKey:"engine")
        preferences.set(voices.titleOfSelectedItem,forKey:"qwenVoice")
        selected()
    }

    func refreshControls() {
        let mode = systemVoice ? "macOS" : "Qwen · " + (voices.titleOfSelectedItem ?? "")
        window.title = appName + " · " + mode
        engines.isEnabled = !busy
        for view:NSView in [engines,replay,play,stopButton] { view.isHidden = compact }
        voices.isHidden = compact || systemVoice
        voices.isEnabled = !busy && !systemVoice
        systemLabel.isHidden = compact || !systemVoice
        play.isEnabled = !busy && (systemVoice || neural.ready)
        replay.isEnabled = play.isEnabled && !previous.text.string.isEmpty && input.string.isEmpty
        stopButton.isEnabled = busy
        #if NATIVE_MLX
        stopButton.title = setupTask == nil ? "Stop" : "Cancel"
        if setupTask != nil {
            engines.isEnabled = false
            voices.isEnabled = false
            stopButton.isEnabled = true
        }
        #endif
    }

    @objc func repeatLast() {
        guard replay.isEnabled else {return}
        submit(previous.text.string)
    }
}

extension Bridge {
    // Run in separate processes against a test-only preference suite.
    func testPreferences(_ step: String) {
        precondition(silent)
        switch step {
        case "choose":
            precondition(!systemVoice && !voices.isHidden && voices.titleOfSelectedItem == "Serena" && neural.process == nil)
            voices.selectItem(withTitle:"Ryan")
            engines.selectedSegment = 1
            saveChoice()
        case "restore":
            precondition(!systemVoice && !voices.isHidden && voices.titleOfSelectedItem == "Ryan")
            engines.selectedSegment = 0
            saveChoice()
        case "verify":
            precondition(systemVoice && voices.titleOfSelectedItem == "Ryan" && neural.process == nil)
            preferences.removeObject(forKey:"engine")
            preferences.removeObject(forKey:"qwenVoice")
        default: exit(2)
        }
        neural.stop()
        precondition(preferences.synchronize())
        print("OK preferences",step)
        NSApp.terminate(nil)
    }
}
