import Cocoa
import Carbon.HIToolbox

final class Shortcut {
    private let identifier: EventHotKeyID
    private let keyCode: UInt32

    init(speech: Bool = false) {
        identifier = EventHotKeyID(signature: 0x56425247, id: speech ? 2 : 1)
        keyCode = UInt32(speech ? kVK_ANSI_S : kVK_ANSI_V)
    }
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?
    var action: (() -> Void)?

    func register(localTestOnly: Bool = false) -> OSStatus {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let target = GetApplicationEventTarget()
        let result = InstallEventHandler(target, { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            let shortcut = Unmanaged<Shortcut>.fromOpaque(context).takeUnretainedValue()
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size,
                    nil, &id) == noErr, id.signature == shortcut.identifier.signature,
                    id.id == shortcut.identifier.id else { return OSStatus(eventNotHandledErr) }
            shortcut.action?()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard result == noErr else { return result }
        // Local test dispatch uses the Carbon handler without taking a global shortcut.
        #if NATIVE_MLX
        return noErr
        #else
        if localTestOnly { return noErr }
        let status = RegisterEventHotKey(keyCode, UInt32(controlKey | optionKey | cmdKey),
                                         identifier, target, 0, &key)
        if status != noErr { unregister() }
        return status
        #endif
    }

    func unregister() {
        if let key { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
        key = nil
        handler = nil
    }

    // Exercise the registered handler locally, without posting keystrokes to other apps.
    func testDispatch() {
        var event: EventRef?
        precondition(CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed),
                                 GetCurrentEventTime(), 0, &event) == noErr)
        defer { ReleaseEvent(event) }
        var id = identifier
        precondition(SetEventParameter(event, EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id) == noErr)
        precondition(SendEventToEventTarget(event, GetApplicationEventTarget()) == noErr)
    }
}

extension Bridge {
    func installShortcut() {
        shortcut.action = { [weak self] in
            guard let self else { return }
            if let front = NSWorkspace.shared.frontmostApplication,
               front.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                self.returnTo = front
            }
            self.showPanel()
        }
        let speechCode = installSpeechShortcut()
        let code = shortcut.register()
        let label = code == noErr ? "⌃⌥⌘V" : "⌃⌥⌘V unavailable (\(code))"
        shortcutHint = code == noErr ? label : "Unavailable"
        hint.toolTip = label
        tray?.button?.toolTip = "Voice Bridge · " + label
        if speechCode != noErr {
            tray?.button?.toolTip = "⌃⌥⌘S unavailable (\(speechCode))"
            speechStatus.title = "⌃⌥⌘S unavailable (\(speechCode))"
        }
        if silent && CommandLine.arguments.contains("--hotkey-test") {
            precondition(code == noErr)
            checkShortcut()
        }
    }

    func restoreFocus() {
        defer { returnTo = nil }
        guard let app = returnTo, !app.isTerminated, NSApp.isActive else { return }
        if #available(macOS 14.0, *) { NSApp.yieldActivation(to: app) }
        app.activate(options: [])
    }

    func checkShortcut() {
        precondition(silent)
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            print("Start test from another foreground application")
            exit(1)
        }
        input.string = "draft"
        window.performClose(nil)
        precondition(!window.isVisible)
        shortcut.testDispatch()
        DispatchQueue.main.asyncAfter(deadline: .now()+0.6) { [self] in
            precondition(window.isKeyWindow && window.firstResponder === input && input.string == "draft")
            precondition(!compact && draft.scroll.layer?.borderWidth == 2)
            precondition(window.makeFirstResponder(nil))
            precondition(draft.scroll.layer?.borderWidth == 0)
            precondition(window.makeFirstResponder(input))
            precondition(draft.scroll.layer?.borderWidth == 2)
            precondition(returnTo?.processIdentifier == front.processIdentifier)
            submit("")
            precondition(returnTo != nil)
            accepted("draft")
            precondition(input.string.isEmpty && previous.text.string == "draft")
            DispatchQueue.main.asyncAfter(deadline: .now()+0.6) {
                precondition(NSWorkspace.shared.frontmostApplication?.processIdentifier == front.processIdentifier)
                precondition(self.compact && !self.previous.scroll.isHidden && self.draft.scroll.isHidden)
                print("OK registration, local event, focus, draft, acceptance, return", front.processIdentifier)
                NSApp.terminate(nil)
            }
        }
    }
}
