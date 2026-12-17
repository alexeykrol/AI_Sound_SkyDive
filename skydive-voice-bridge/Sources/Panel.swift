import Cocoa

final class Bubble {
    let scroll = NSScrollView()
    let text = NSTextView(frame:NSRect(x:0,y:0,width:400,height:38))
    init(editable:Bool) {
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = false
        scroll.wantsLayer = true
        scroll.layer?.cornerRadius = 8
        scroll.layer?.masksToBounds = true
        text.isRichText = false
        text.isEditable = editable
        text.isSelectable = true
        text.allowsUndo = false
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.isAutomaticSpellingCorrectionEnabled = false
        text.isContinuousSpellCheckingEnabled = false
        text.isHorizontallyResizable = false
        text.isVerticallyResizable = true
        text.autoresizingMask = [.width]
        text.textContainerInset = NSSize(width:10,height:9)
        text.font = .systemFont(ofSize:editable ? 16 : 17)
        text.drawsBackground = editable
        text.setAccessibilityLabel(editable ? "Text to speak" : "Last response")
        text.textContainer?.widthTracksTextView = true
        text.textContainer?.lineBreakMode = .byWordWrapping
        scroll.documentView = text
    }
    func fit(width:CGFloat, limit:CGFloat) -> CGFloat {
        scroll.setFrameSize(NSSize(width:width,height:40))
        let container = text.textContainer!, layout = text.layoutManager!
        text.setFrameSize(NSSize(width:scroll.contentSize.width,height:40))
        layout.ensureLayout(for:container)
        let natural = max(40,ceil(max(layout.usedRect(for:container).maxY,
                                      layout.extraLineFragmentRect.maxY))+20)
        let height = min(natural,limit)
        scroll.setFrameSize(NSSize(width:width,height:height))
        text.setFrameSize(NSSize(width:scroll.contentSize.width,height:natural))
        return height
    }
}

extension Bridge: NSTextViewDelegate {
    func textDidChange(_ notification:Notification) {
        refreshControls()
        resizePanel()
        input.scrollRangeToVisible(input.selectedRange())
    }
    func textView(_ textView:NSTextView,doCommandBy selector:Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)) {
            if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
                textView.insertNewlineIgnoringFieldEditor(nil)
            } else { speak() }
            return true
        }
        return false
    }
    func accepted(_ text:String, background:Bool = false) {
        previous.text.string = text
        if !background { input.string = "" }
        refreshControls()
        resizePanel()
        previous.text.scrollRangeToVisible(NSRange(location:0,length:0))
        if !background {
            window.makeFirstResponder(input)
            restoreFocus()
        }
    }
    func resizePanel(initial:Bool = false) {
        guard let screen = (initial ? targetScreen() : window.screen) ?? targetScreen() else { return }
        let bounds = screen.visibleFrame.insetBy(dx:14,dy:14)
        let width = min(460,bounds.width)
        let limit = floor(bounds.height * 0.46)
        #if NATIVE_MLX
        hint.stringValue = "Enter to speak"
        #else
        hint.stringValue = compact ? "Open · " + shortcutHint : "Enter · " + shortcutHint
        #endif
        let showAnswer = input.string.isEmpty && !previous.text.string.isEmpty
        draft.scroll.isHidden = compact && showAnswer
        let draftHeight = draft.scroll.isHidden ? 0 : draft.fit(width:width-28,limit:compact ? 82 : max(40,limit-110))
        let answerHeight = showAnswer ? previous.fit(width:width-28,limit:compact ? 82 : max(40,limit-158))+8 : 0
        let h = (compact ? 39 : 98) + draftHeight + answerHeight
        let old = window.frame
        var f = window.frameRect(forContentRect:NSRect(x:0,y:0,width:width,height:h))
        let anchor = corner.origin(in:bounds,size:f.size)
        let y = old.midY > bounds.midY ? old.maxY-f.height : old.minY
        f.origin.x = initial ? anchor.x : min(max(old.minX,bounds.minX),bounds.maxX-f.width)
        f.origin.y = initial ? anchor.y : min(max(y,bounds.minY),bounds.maxY-f.height)
        if old != f {window.setFrame(f,display:true)}
        previous.scroll.isHidden = !showAnswer
        if compact {
            let origin = NSPoint(x:14,y:30)
            previous.scroll.setFrameOrigin(origin)
            draft.scroll.setFrameOrigin(origin)
            hint.frame = NSRect(x:15,y:6,width:width/2-15,height:18)
            status.frame = NSRect(x:width/2,y:5,width:width/2-14,height:21)
            return
        }
        previous.scroll.setFrameOrigin(NSPoint(x:14,y:53+draftHeight))
        draft.scroll.setFrameOrigin(NSPoint(x:14,y:49))
        engines.frame = NSRect(x:10,y:h-40,width:136,height:30)
        voices.frame = NSRect(x:150,y:h-40,width:120,height:30)
        systemLabel.frame = NSRect(x:152,y:h-35,width:118,height:20)
        status.frame = NSRect(x:274,y:h-35,width:width-288,height:21)
        hint.frame = NSRect(x:15,y:15,width:width-331,height:18)
        replay.frame = NSRect(x:width-320,y:9,width:102,height:31)
        stopButton.frame = NSRect(x:width-218,y:9,width:78,height:31)
        play.frame = NSRect(x:width-140,y:9,width:130,height:31)
    }
    func checkLayout() {
        let small = window.frame
        let paragraph = String(repeating:"Проверяем перенос слов в длинном русском ответе. ",count:4)
        input.string = paragraph
        refreshControls()
        resizePanel()
        let medium = window.frame
        precondition(medium.height > small.height && medium.minY == small.minY)
        accepted(paragraph)
        precondition(!previous.scroll.isHidden && input.string.isEmpty && previous.text.string == paragraph)
        let long = String(repeating:"Строка ответа\n",count:90)
        input.string = long
        refreshControls()
        resizePanel()
        precondition(previous.scroll.isHidden && input.bounds.height > draft.scroll.bounds.height)
        accepted(long)
        precondition(previous.text.bounds.height > previous.scroll.bounds.height)
        precondition(NSScreen.screens.contains { $0.visibleFrame.contains(window.frame) })
        print("Layout heights",small.height,medium.height,window.frame.height)
        accepted("Коротко")
        precondition(window.frame.height < medium.height+50 && previous.text.string == "Коротко")
        compact = true
        refreshControls()
        resizePanel()
        precondition(window.frame.height < small.height && draft.scroll.isHidden && !previous.scroll.isHidden)
        precondition(engines.isHidden && play.isHidden && window.level == .floating)
        compact = false
        refreshControls()
        for screen in NSScreen.screens {
            preferences.set(screen.bridgeID,forKey:"display")
            for c in Corner.allCases {
                preferences.set(c.rawValue,forKey:"corner")
                resizePanel(initial:true)
                let bounds = screen.visibleFrame.insetBy(dx:14,dy:14)
                precondition(bounds.contains(window.frame) && window.frame.origin == c.origin(in:bounds,size:window.frame.size))
                precondition(targetScreen()?.bridgeID == screen.bridgeID)
            }
        }
        preferences.set("disconnected",forKey:"display")
        precondition(targetScreen() != nil)
        preferences.removeObject(forKey:"display")
        preferences.removeObject(forKey:"corner")
        print("OK compact, corners, fallback, screens",NSScreen.screens.count)
        print("OK: wrap, scroll, retain, replace, shrink")
        exit(0)
    }
}
