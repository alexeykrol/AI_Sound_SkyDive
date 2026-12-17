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
        let screen = (initial ? NSScreen.main : window.screen) ?? NSScreen.main!
        let bounds = screen.visibleFrame.insetBy(dx:14,dy:14)
        let width = min(460,bounds.width)
        let limit = floor(bounds.height * 0.46)
        let showAnswer = input.string.isEmpty && !previous.text.string.isEmpty
        let draftHeight = draft.fit(width:width-28,limit:limit-110)
        let answerHeight = showAnswer ? previous.fit(width:width-28,limit:limit-158)+8 : 0
        let h = 98 + draftHeight + answerHeight
        let old = window.frame
        var f = window.frameRect(forContentRect:NSRect(x:0,y:0,width:width,height:h))
        f.origin.x = initial ? bounds.maxX-f.width : min(max(old.minX,bounds.minX),bounds.maxX-f.width)
        let y = initial ? bounds.minY : (old.midY > bounds.midY ? old.maxY-f.height : old.minY)
        f.origin.y = min(max(y,bounds.minY),bounds.maxY-f.height)
        if old != f {window.setFrame(f,display:true)}
        previous.scroll.isHidden = !showAnswer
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
        precondition(NSScreen.main!.visibleFrame.contains(window.frame))
        print("Layout heights",small.height,medium.height,window.frame.height)
        accepted("Коротко")
        precondition(window.frame.height < medium.height+50 && previous.text.string == "Коротко")
        print("OK: wrap, scroll, retain, replace, shrink")
        exit(0)
    }
}
