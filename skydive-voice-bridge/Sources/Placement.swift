import Cocoa

final class SpeechWindow: NSWindow {
    @discardableResult override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        let changed = super.makeFirstResponder(responder)
        (delegate as? Bridge)?.indicateFocus()
        return changed
    }
}

extension NSScreen {
    var bridgeID: String {
        guard let n = deviceDescription[.init("NSScreenNumber")] as? NSNumber,
              let uuid = CGDisplayCreateUUIDFromDisplayID(n.uint32Value)?.takeRetainedValue()
        else { return localizedName }
        return CFUUIDCreateString(nil, uuid) as String
    }
}

enum Corner: String, CaseIterable {
    case bottomRight = "Bottom Right", bottomLeft = "Bottom Left"
    case topRight = "Top Right", topLeft = "Top Left"

    func origin(in bounds: NSRect, size: NSSize) -> NSPoint {
        let right = self == .bottomRight || self == .topRight
        let top = self == .topRight || self == .topLeft
        return NSPoint(x:right ? bounds.maxX-size.width : bounds.minX,
                       y:top ? bounds.maxY-size.height : bounds.minY)
    }
}

extension Bridge {
    var corner: Corner {
        Corner(rawValue:preferences.string(forKey:"corner") ?? "") ?? .bottomRight
    }

    func targetScreen() -> NSScreen? {
        let screens = NSScreen.screens
        if let id = preferences.string(forKey:"display"),
           let fixed = screens.first(where: { $0.bridgeID == id }) { return fixed }
        return screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main ?? screens.first
    }

    func updatePlacementMenu() {
        placement.removeAllItems()
        func add(_ title:String, _ value:String, _ selected:Bool, _ action:Selector) {
            let entry = placement.addItem(withTitle:title, action:action, keyEquivalent:"")
            entry.target = self
            entry.representedObject = value
            entry.state = selected ? .on : .off
        }
        let id = preferences.string(forKey:"display")
        add("Follow Pointer on Open", "", id == nil, #selector(chooseDisplay))
        for (index, screen) in NSScreen.screens.enumerated() {
            add("\(index+1) · \(screen.localizedName)", screen.bridgeID, id == screen.bridgeID, #selector(chooseDisplay))
        }
        if let id, !NSScreen.screens.contains(where: { $0.bridgeID == id }) {
            placement.addItem(withTitle:"Saved display disconnected", action:nil, keyEquivalent:"")
        }
        placement.addItem(.separator())
        for c in Corner.allCases { add(c.rawValue,c.rawValue,c == corner,#selector(chooseCorner)) }
        placement.addItem(.separator())
        add("Keep on Top","",window.level == .floating,#selector(toggleFloating))
    }

    @objc func chooseDisplay(_ sender:NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        if id.isEmpty { preferences.removeObject(forKey:"display") }
        else { preferences.set(id,forKey:"display") }
        updatePlacementMenu()
        showPanel()
    }

    @objc func chooseCorner(_ sender:NSMenuItem) {
        preferences.set(sender.representedObject,forKey:"corner")
        updatePlacementMenu()
        showPanel()
    }

    @objc func toggleFloating(_ sender:NSMenuItem) {
        preferences.set(window.level == .floating,forKey:"allowCover")
        applyLevel()
        updatePlacementMenu()
    }

    func applyLevel() {
        window.level = preferences.bool(forKey:"allowCover") ? .normal : .floating
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard tray != nil else { return }
        updatePlacementMenu()
        resizePanel(initial:true)
    }

    func windowDidBecomeKey(_ notification:Notification) {
        compact = false
        refreshControls()
        resizePanel()
        indicateFocus()
    }

    func windowDidResignKey(_ notification:Notification) {
        guard !closing else { return }
        compact = true
        refreshControls()
        resizePanel()
        indicateFocus()
    }


    func indicateFocus() {
        let focused = window.isKeyWindow && window.firstResponder === input
        draft.scroll.layer?.borderWidth = focused ? 2 : 0
        draft.scroll.layer?.borderColor = NSColor.controlAccentColor.cgColor
    }
}
