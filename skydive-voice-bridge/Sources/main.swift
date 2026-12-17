import Cocoa
import NaturalLanguage

final class Bridge: NSObject, NSApplicationDelegate, NSWindowDelegate {
    #if NATIVE_MLX
    let appName = "Voice Bridge Native"
    var setupTask: Task<Void,Never>?
    var setupID: UUID?
    #else
    let appName = "Voice Bridge"
    #endif
    let window = SpeechWindow(contentRect: NSRect(x:0,y:0,width:620,height:289),
                          styleMask:[.titled,.closable,.miniaturizable], backing:.buffered,defer:false)
    let draft = Bubble(editable:true)
    let previous = Bubble(editable:false)
    var input: NSTextView {draft.text}
    let hint = NSTextField(labelWithString:"Enter to speak")
    let stopButton = NSButton()
    let play = NSButton()
    let status = NSTextField(labelWithString:"Ready")
    var player: Process?
    var sequence = 0
    let engines = NSSegmentedControl(labels:["macOS","Qwen"], trackingMode:.selectOne,target:nil,action:nil)
    let systemLabel = NSTextField(labelWithString:"Milena / Samantha")
    let voices = NSPopUpButton()
    let replay = NSButton()
    var compareTest: Bool { clipboardTest || (silent && CommandLine.arguments.contains("--compare-test")) }
    let preferences: UserDefaults = {
        if CommandLine.arguments.contains("--silent-test") || CommandLine.arguments.contains("--layout-test") {
            let token = ProcessInfo.processInfo.environment["VB_TEST_ID"].flatMap(UUID.init(uuidString:)) ?? UUID()
            return UserDefaults(suiteName:"local.aisound.tests."+token.uuidString)!
        }
        return .standard
    }()
    let neural = Neural()
    var busy = false
    var tray: NSStatusItem?
    var closing = false
    var voiceCheck = CommandLine.arguments.contains("--voice-check")
    var cancelTest = CommandLine.arguments.contains("--cancel-test")
    let shortcut = Shortcut()
    let speechShortcut = Shortcut(speech:true)
    let speechStatus = NSMenuItem(title:"Speak VOICE: clipboard · ⌃⌥⌘S",action:nil,keyEquivalent:"")
    var lastCopy: Int?
    var clipboardTest: Bool { silent && CommandLine.arguments.contains("--clipboard-test") }
    lazy var speechBoard = clipboardTest ? NSPasteboard.withUniqueName() : NSPasteboard.general
    let placement = NSMenu(title:"Panel Position")
    var shortcutHint = "⌃⌥⌘V"
    var compact = false
    var returnTo: NSRunningApplication?
    @objc func showPanel() {
        compact = false
        refreshControls()
        resizePanel(initial:true)
        NSApp.unhide(nil)
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
        window.makeFirstResponder(input)
        indicateFocus()
    }
    func installMenu() {
        let item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        tray = item
        item.button?.image = NSImage(systemSymbolName:"waveform",accessibilityDescription:appName)
        let menu = NSMenu()
        for (title,action) in [("Show " + appName,#selector(showPanel)),("Stop Speaking",#selector(stop))] {
            let entry = menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            entry.target = self
        }
        updatePlacementMenu()
        menu.addItem(withTitle:placement.title,action:nil,keyEquivalent:"").submenu = placement
        #if NATIVE_MLX
        if ProcessInfo.processInfo.environment["VB_NATIVE_MODEL_ROOT"] == nil {
            menu.addItem(withTitle:"Choose Qwen Model…",action:#selector(chooseModel),keyEquivalent:"").target = self
        }
        #else
        menu.addItem(speechStatus)
        #endif
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.menu = menu
    }
    #if NATIVE_MLX
    @objc func chooseModel() {
        guard !busy, setupTask == nil, let manifest = Bundle.main.url(forResource:"model-manifest", withExtension:"json") else { return }
        do {
            _ = try neural.modelRoot(manifest:manifest, silent:false, choose:true)
            neural.managedRoot = nil
            neural.stop()
            engines.selectedSegment = 1
            saveChoice()
        } catch CocoaError.userCancelled {
            return
        } catch {
            status.stringValue = "Model unavailable"
        }
    }
    #endif
    let silent = CommandLine.arguments.contains("--silent-test")
    func setBusy(_ value: Bool) {
        busy = value
        tray?.button?.title = value ? " #\(sequence)" : ""
        refreshControls()
    }
    func selected() {
        defer { refreshControls() }
        if systemVoice {
            // Keep an already loaded model warm for repeated A/B comparisons.
            status.stringValue = "Ready"
        } else if !neural.ready {
            #if NATIVE_MLX
            if prepareQwenIfNeeded() { return }
            #endif
            status.stringValue = "Loading model…"
            do { try neural.start(silent:silent) }
            catch {
                status.stringValue = "Qwen unavailable"
                if silent { exit(1) }
            }
        } else { status.stringValue = "Ready" }
        window.makeFirstResponder(input)
    }
    func receive(_ line:String) {
        let fields = line.split(separator:" ")
        if silent || CommandLine.arguments.contains("--voice-check") {
            print(line);fflush(stdout)
        }
        if systemVoice { return }
        if line == "ready" {
            refreshControls()
            if compareTest {
                precondition((clipboardTest || replay.isEnabled) && preferences.string(forKey:"engine") == "qwen")
                if clipboardTest { checkClipboard() } else { repeatLast() }
                return
            }
            status.stringValue = "Ready"
            if voiceCheck && !silent {
                voiceCheck = false
                if input.string.isEmpty && voices.titleOfSelectedItem == "Serena" {
                    print("voice Serena")
                    input.string = "Привет, Алекс! Говорит Серена. Проверим, как звучит мой голос. Слышишь ли ты каждое слово, или речь всё ещё прерывается?"
                    input.doCommand(by:#selector(NSResponder.insertNewline(_:)))
                }
            }
            if silent {
                input.string="Проверка связи."
                input.doCommand(by:#selector(NSResponder.insertNewline(_:)))
                precondition(input.string.isEmpty && previous.text.string == "Проверка связи.")
            }
        } else if line == "exited" {
            setBusy(false)
            status.stringValue = "Qwen error"
            if silent {exit(1)}
        } else if fields.count >= 2, Int(fields[1]) == sequence, busy {
            if fields[0] == "pcm", silent, cancelTest {
                cancelTest = false
                stop()
                print("cancelled",sequence)
                return
            }
            if fields[0] == "pcm" {status.stringValue = "Speaking #\(sequence)"}
            if fields[0] == "done" || fields[0] == "error" {
                setBusy(false)
                status.stringValue = fields[0] == "done" ? "Done · #\(sequence)" : "Speech synthesis failed"
                if silent {
                    if fields[0] == "error" {exit(1)}
                    if compareTest {
                        precondition(sequence == 2 && (clipboardTest || replay.isEnabled))
                        engines.selectedSegment = 0
                        saveChoice()
                        precondition(neural.ready && systemVoice)
                        if clipboardTest { checkClipboard() } else { repeatLast() }
                        return
                    }
                    if sequence == 1 {
                        input.string = "Hello, Alex!"
                        input.doCommand(by:#selector(NSResponder.insertNewline(_:)))
                        precondition(previous.text.string == "Hello, Alex!")
                    }
                    else {NSApp.terminate(nil)}
                }
            }
        }
    }

    func applicationDidFinishLaunching(_ notification:Notification) {
        window.title = appName + " · macOS / Qwen"
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        applyLevel()
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        let menu = NSMenu()
        NSApp.mainMenu = menu
        let appMenu = NSMenu()
        menu.addItem(withTitle:appName,action:nil,keyEquivalent:"").submenu = appMenu
        appMenu.addItem(withTitle:"Quit " + appName,action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = NSMenu()
        menu.addItem(withTitle:"Edit",action:nil,keyEquivalent:"").submenu = edit
        for (label,selector,k) in [("Select All","selectAll:","a"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v")] {
            edit.addItem(withTitle:label,action:NSSelectorFromString(selector),keyEquivalent:k)
        }
        signal(SIGPIPE, SIG_IGN)
        neural.onEvent = { [weak self] in self?.receive($0) }
        #if NATIVE_MLX
        neural.preferences = preferences
        #endif
        configureEngines()
        systemLabel.font = .systemFont(ofSize:12)
        systemLabel.textColor = .secondaryLabelColor
        input.delegate = self
        hint.font = .systemFont(ofSize:12)
        hint.textColor = .secondaryLabelColor
        status.font = .systemFont(ofSize:12,weight:.medium)
        status.alignment = .right
        status.lineBreakMode = .byTruncatingTail
        for (button,title,action) in [(stopButton,"Stop",#selector(stop)), (play,"Speak",#selector(speak))] {
            button.title = title
            button.bezelStyle = .rounded
            button.target = self
            button.action = action
        }
        for view:NSView in [engines,systemLabel,voices,replay,status,previous.scroll,draft.scroll,hint,stopButton,play] {
            window.contentView!.addSubview(view)
        }
        resizePanel(initial:true)
        if CommandLine.arguments.contains("--layout-test") {checkLayout()}
        _ = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] e in
            if e.keyCode == 53 { self?.stop(); return nil }
            return e
        }
        if silent && CommandLine.arguments.contains("--hotkey-test") {
            installShortcut()
            return
        }
        if silent {
            if let step = ProcessInfo.processInfo.environment["VB_PREF_STEP"] {
                testPreferences(step)
                return
            }
            if compareTest {
                engines.selectedSegment = 0
                precondition(systemVoice && neural.process == nil)
                selected()
                if clipboardTest {
                    precondition(installSpeechShortcut() == noErr)
                    checkClipboard()
                } else {
                    input.string = "Проверяем голос на одной и той же фразе."
                    speak()
                }
                precondition(busy && !engines.isEnabled)
            } else {
                engines.selectedSegment = 1
                selected()
            }
            return
        }
        installMenu()
        #if !NATIVE_MLX
        installShortcut()
        #endif
        showPanel()
        if voiceCheck {
            voices.selectItem(withTitle:"Serena")
            engines.selectedSegment = 1
            saveChoice()
            return
        }
        if CommandLine.arguments.contains("--demo") { engines.selectedSegment = 0 }
        selected()
        if CommandLine.arguments.contains("--demo") {
            input.string = "Алекс, привет! Это проверка русского голоса."
            speak()
        }
    }

    @objc func speak() {
        submit(input.string)
    }
    func submit(_ raw:String, background:Bool = false) {
        let text = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else {return}
        guard player == nil, !busy else {return}
        guard text.utf8.count <= 3000 else {status.stringValue="Please shorten the text";return}
        let voice = NLLanguageRecognizer.dominantLanguage(for:text) == .english ||
            text.range(of:"[А-Яа-яЁё]",options:.regularExpression) == nil ? "Samantha" : "Milena"
        if !systemVoice {
            guard neural.ready else {selected(); return}
            sequence += 1
            do {
                try neural.send(text,id:sequence,voice:voices.titleOfSelectedItem!,language:voice=="Milena" ? "Russian":"English")
                setBusy(true)
                status.stringValue = "Synthesizing #\(sequence)"
                accepted(text, background:background)
            } catch {
                neural.stop()
                refreshControls()
                status.stringValue = "Failed to send text"
            }
            return
        }
        guard !silent || compareTest else {exit(2)}
        let process = Process()
        process.executableURL = URL(fileURLWithPath:"/usr/bin/say")
        process.environment = ["PATH":"/usr/bin:/bin","HOME":NSHomeDirectory(),"LANG":"en_US.UTF-8"]
        process.arguments = ["-v",voice,"-f","-"]
        let testFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".aiff")
        if silent {process.arguments! += ["-o",testFile.path]}
        let pipe = Pipe()
        process.standardInput = pipe
        process.terminationHandler = { [weak self] p in
            DispatchQueue.main.async {
                guard let self, self.player === p else {return}
                self.player = nil
                self.setBusy(false)
                self.status.stringValue = p.terminationStatus == 0 ? "Done · #\(self.sequence) · \(voice)" : "Speech synthesis failed"
                if self.compareTest {
                    let bytes = (try? Data(contentsOf:testFile).count) ?? 0
                    try? FileManager.default.removeItem(at:testFile)
                    precondition(p.terminationStatus == 0 && bytes > 1000)
                    print("system",voice,bytes)
                    if self.sequence == 1 {
                        self.voices.selectItem(withTitle:"Vivian")
                        self.engines.selectedSegment = 1
                        self.saveChoice()
                    } else {
                        precondition(self.sequence == 3 && self.preferences.string(forKey:"engine") == "macOS")
                        precondition(self.preferences.string(forKey:"qwenVoice") == "Vivian")
                        self.preferences.removeObject(forKey:"engine")
                        self.preferences.removeObject(forKey:"qwenVoice")
                        print("OK macOS -> Qwen -> macOS")
                        NSApp.terminate(nil)
                    }
                }
                if CommandLine.arguments.contains("--demo") {
                    print("Playback status",p.terminationStatus,voice); fflush(stdout)
                }
            }
        }
        do {
            try process.run()
            player = process
            sequence += 1
            setBusy(true)
            status.stringValue = "Speaking #\(sequence) · \(voice)"
            try pipe.fileHandleForWriting.write(contentsOf:Data(text.utf8))
            try pipe.fileHandleForWriting.close()
            accepted(text, background:background)
        } catch {
            stop()
            status.stringValue = "Couldn’t start synthesis"
        }
    }
    @objc func stop() {
        #if NATIVE_MLX
        if setupTask != nil { cancelSetup(); return }
        #endif
        let restart = busy && !systemVoice && !closing
        if busy && !systemVoice {neural.stop()}
        setBusy(false)
        if let p = player, p.isRunning {p.terminate()}
        player = nil
        status.stringValue = "Stopped"
        if restart { selected() }
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        restoreFocus()
        return false
    }
    func applicationDidResignActive(_ notification: Notification) { returnTo = nil }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPanel()
        return false
    }
    func applicationWillTerminate(_ notification: Notification) {
        shortcut.unregister()
        speechShortcut.unregister()
        if clipboardTest { speechBoard.releaseGlobally() }
        closing = true
        neural.stop()
        stop()
    }
}
let app = NSApplication.shared
let bridge = Bridge()
app.setActivationPolicy(.regular)
app.delegate = bridge
app.run()
