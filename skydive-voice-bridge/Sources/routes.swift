import Cocoa

func attr<T>(_ e: AXUIElement, _ key: String) -> T? {
    var v: CFTypeRef?
    guard AXUIElementCopyAttributeValue(e,key as CFString,&v) == .success else { return nil }
    return v as? T
}
let args = CommandLine.arguments
guard args.count >= 2, let pid = Int32(args[1]), let app = NSRunningApplication(processIdentifier:pid),
      let id = app.bundleIdentifier, ["com.openai.sky.dive","com.openai.sky.dive.agent"].contains(id),
      let path = app.bundleURL?.path,
      ["/Applications/ChatGPT.app/Contents/Resources/Skydive.app", NSHomeDirectory()+"/.codex/skydive/Skydive.app"].contains(where: {
          path == $0 + (id.hasSuffix(".agent") ? "/Contents/SharedSupport/SkydiveHelper.app" : "")
      })
else { print("Expected Skydive or SkydiveHelper PID"); exit(2) }
guard AXIsProcessTrusted() else { print("Accessibility permission required"); exit(3) }
let root = AXUIElementCreateApplication(pid)
AXUIElementSetMessagingTimeout(root,0.4)
func snapshot(){
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],0) as? [[String:Any]] ?? []
    for w in list where w["kCGWindowOwnerPID"] as? Int32 == pid {
        guard let number = w["kCGWindowNumber"] as? Int,
              let layer = w["kCGWindowLayer"] as? Int,
              let bounds = w["kCGWindowBounds"] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation:bounds) else {continue}
        print(number,layer,frame)
    }
    let windows:[AXUIElement] = attr(root,"AXWindows") ?? []
    for w in windows {
        var names:CFArray?
        AXUIElementCopyAttributeNames(w,&names)
        var size = CGSize.zero
        if let value:AXValue = attr(w,"AXSize") {AXValueGetValue(value,.cgSize,&size)}
        let children:[AXUIElement] = attr(w,"AXChildren") ?? []
        print(size,children.count,names as? [String] ?? [])
    }
}
snapshot()
