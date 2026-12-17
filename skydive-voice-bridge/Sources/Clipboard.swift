import Cocoa

extension Bridge {
    func installSpeechShortcut() -> OSStatus {
        speechShortcut.action = { [weak self] in self?.speakCopy() }
        return speechShortcut.register(localTestOnly: clipboardTest)
    }

    // Read on explicit request only. A stale or unrelated clipboard must never be spoken.
    func speakCopy() {
        let board = speechBoard
        let version = board.changeCount
        guard !busy, player == nil, systemVoice || neural.ready else {
            speechStatus.title = "⌃⌥⌘S · Engine busy or unavailable"
            return
        }
        guard version != lastCopy, board.pasteboardItems?.count == 1,
              let raw = board.string(forType:.string), raw.hasPrefix("VOICE:"),
              board.changeCount == version else {
            speechStatus.title = "⌃⌥⌘S · Copy a new VOICE: message"
            return
        }
        let text = raw.dropFirst(6).trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 3000 else {
            speechStatus.title = "⌃⌥⌘S · Expected 1–3000 UTF-8 bytes"
            return
        }
        submit(text, background:true)
        if busy {
            lastCopy = version
            speechStatus.title = "⌃⌥⌘S · Accepted #\(sequence)"
        } else {
            speechStatus.title = "⌃⌥⌘S · Submission failed"
        }
    }

    func checkClipboard() {
        precondition(clipboardTest && !window.isVisible)
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let before = sequence
        let board = speechBoard
        func copy(_ value:String) {
            board.clearContents()
            precondition(board.setString(value,forType:.string))
            speechShortcut.testDispatch()
        }
        if before > 0 {
            speechShortcut.testDispatch()
            precondition(!busy && sequence == before)
        }
        input.string = "keep this draft"
        copy("unrelated")
        copy("VOICE: ")
        copy("VOICE:" + String(repeating:"Я", count:1501))
        precondition(!busy && sequence == before)
        let text = "Проверяем голос без окна."
        copy("VOICE: " + text)
        precondition(busy && sequence == before+1 && previous.text.string == text)
        precondition(board.string(forType:.string) == "VOICE: " + text)
        precondition(input.string == "keep this draft" && !window.isVisible)
        precondition(NSWorkspace.shared.frontmostApplication?.processIdentifier == front)
        print("OK background submission",sequence)
    }
}
