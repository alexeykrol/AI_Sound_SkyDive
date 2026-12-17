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
    guard depth < 10 else { return }
    let role:String = attr(e,"AXRole") ?? "?"
    if ["AXTextField","AXTextArea","AXComboBox","AXApplication"].contains(role) {return}
    var fields = [String]()
    for key in ["AXValue","AXTitle","AXDescription","AXHelp","AXLabel","AXSelectedText","AXIdentifier"] {
        if let v:String = attr(e,key), !v.isEmpty {fields.append(key+" "+describe(v))}
    }
    if !fields.isEmpty {print(role,fields)}
    let children:[AXUIElement] = attr(e,"AXChildren") ?? []
    for child in children.prefix(40) {inspect(child,depth:depth+1)}
}
var observer: AXObserver?
guard AXObserverCreateWithInfoCallback(pid,{ _,e,name,data,_ in
    print(Date(),name)
    if let s = (data as NSDictionary)["AXAnnouncementKey"] as? String {print("announcement",describe(s))}
    inspect(e)
    if name as String == "AXWindowCreated" || name as String == "AXLayoutChanged" {
        DispatchQueue.main.asyncAfter(deadline:.now()+0.18) {inspect(e);fflush(stdout)}
    }
    fflush(stdout)
},&observer) == .success, let observer else {exit(4)}
for n in ["AXAnnouncementRequested","AXWindowCreated","AXLayoutChanged","AXValueChanged","AXCreated","AXTitleChanged","AXUIElementDestroyed"] {
    print(n,AXObserverAddNotification(observer,root,n as CFString,nil).rawValue)
}
CFRunLoopAddSource(CFRunLoopGetCurrent(),AXObserverGetRunLoopSource(observer),.defaultMode)
fflush(stdout)
RunLoop.current.run(until:Date(timeIntervalSinceNow:120))
