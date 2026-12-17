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
let seconds = min(180,max(0,Int(args.dropFirst(2).first ?? "") ?? 0))
var observer: AXObserver?
var events = 0
if AXObserverCreate(pid,{_,_,_,_ in events += 1}, &observer) == .success, let observer {
    for name in ["AXWindowCreated","AXUIElementDestroyed","AXValueChanged","AXLayoutChanged","AXCreated"] {
        print(name,AXObserverAddNotification(observer,root,name as CFString,nil).rawValue)
    }
    CFRunLoopAddSource(CFRunLoopGetCurrent(),AXObserverGetRunLoopSource(observer),.defaultMode)
}
let start = ProcessInfo.processInfo.systemUptime
// Numeric fixtures are diagnostic markers only, never a source classifier.
let fixtures = ["83", "57", "72", "91", "64", "38", "76", "53", "89"]
var last = "", count = 0
func scan(_ e: AXUIElement,_ path:String,_ depth:Int) -> String {
    var owner:pid_t = 0
    guard depth < 18, count < 250, !app.isTerminated,
          AXUIElementGetPid(e,&owner) == .success, owner == pid else { return "" }
    count += 1
    let role:String = attr(e,"AXRole") ?? "?"
    let sub:String = attr(e,"AXSubrole") ?? ""
    var s = "\n\(path) \(role) \(sub)"
    if ["AXTextArea","AXTextField","AXComboBox"].contains(role) || sub == "AXSecureTextField" { return s }
    for key in ["AXTitle","AXDescription","AXValue"] {
        if let v:String = attr(e,key), !v.isEmpty {
            s += " \(key):\(v.count)"
            if role == "AXStaticText", let i = fixtures.firstIndex(of:v) {
                s += " exact-fixture-\(i+1)"
            }
        }
    }
    let children:[AXUIElement] = attr(e,"AXChildren") ?? []
    for (i,c) in children.prefix(250).enumerated() { s += scan(c,path+".\(i)",depth+1) }
    return s
}
print(id,pid)
repeat {
    if app.isTerminated { print("process exited"); break }
    var result:CFTypeRef?
    let status = AXUIElementCopyAttributeValue(root,"AXWindows" as CFString,&result)
    let windows = result as? [AXUIElement] ?? []
    var tree = "AXWindows status=\(status.rawValue) count=\(windows.count)"
    count = 0
    for (i,w) in windows.enumerated() { tree += scan(w,"w\(i)",0) }
    if tree != last {
        print(Date(), "events",events,tree)
        fflush(stdout)
        last = tree
    }
    if seconds == 0 {break}
    RunLoop.current.run(until:Date(timeIntervalSinceNow:0.25))
} while ProcessInfo.processInfo.systemUptime-start < Double(seconds)
print("events total",events)
