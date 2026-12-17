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
let markers = ["83","Маяк","маяк","Маяк.","Lighthouse"]
func describe(_ text:String) -> String {
    "length=\(text.count) marker=\(markers.contains(text))"
}
func inspect(_ e:AXUIElement, depth:Int = 0) {
    var owner:pid_t = 0
    guard depth < 10, !app.isTerminated, AXUIElementGetPid(e,&owner) == .success, owner == pid else { return }
    let role:String = attr(e,"AXRole") ?? "?"
    let sub:String = attr(e,"AXSubrole") ?? ""
    if ["AXTextField","AXTextArea","AXComboBox","AXApplication"].contains(role) || sub == "AXSecureTextField" {return}
    var fields = [String]()
    for key in ["AXValue","AXTitle","AXDescription","AXHelp","AXLabel","AXIdentifier"] {
        if let v:String = attr(e,key), !v.isEmpty {fields.append(key+" "+describe(v))}
    }
    if !fields.isEmpty {print(role,fields)}
    let children:[AXUIElement] = attr(e,"AXChildren") ?? []
    for child in children.prefix(40) {inspect(child,depth:depth+1)}
}
// Scoped to Skydive, near a user-confirmed close control. No clicks.
guard args.count == 4, let x = Float(args[2]), let y = Float(args[3]) else {exit(2)}
for dx:Float in [-80,-35,35,80] {
    for dy:Float in [-22,0,22,48] {
        var hit:AXUIElement?
        let status = AXUIElementCopyElementAtPosition(root,x+dx,y+dy,&hit)
        var p:pid_t = 0
        guard let hit, AXUIElementGetPid(hit,&p) == .success, p == pid else {print(status.rawValue);continue}
        let role:String = attr(hit,"AXRole") ?? "?"
        print(dx,dy,role)
        inspect(hit,depth:9)
    }
}
