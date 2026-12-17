import Cocoa

guard AXIsProcessTrusted() else {exit(3)}
let start = ProcessInfo.processInfo.systemUptime
func tick()->Int {Int((ProcessInfo.processInfo.systemUptime-start)*1000)}
let primes = [2,3,5,7,11,13,17,19,23,29,31,37,41,43,47,53,59,61,67,71].map(String.init)
let signals = ["AXValueChanged","AXTitleChanged","AXLayoutChanged","AXCreated","AXWindowCreated","AXUIElementDestroyed","AXAnnouncementRequested","AXMoved","AXResized"]
var observers = [pid_t:AXObserver]()
// Broader metadata collection requires explicit opt-in for comparison runs.
let allVisible = CommandLine.arguments.contains("--all-visible")
var owners = [pid_t:NSRunningApplication]()
var counts = [String:Int]()
func record(_ pid:pid_t,_ name:String){
    let key = "\(pid) \(name)"
    counts[key,default:0] += 1
}
func inspect(_ element:AXUIElement, _ pid:pid_t, _ info:CFDictionary) {
    func string(_ key:String)->String? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element,key as CFString,&value)
        return value as? String
    }
    func match(_ value:String?,_ key:String) {
        guard let s = value?.trimmingCharacters(in:.whitespacesAndNewlines),primes.contains(s) else {return}
        print("prime",tick(),pid,key,s)
    }
    match((info as NSDictionary)["AXAnnouncementKey"] as? String,"announcement")
    AXUIElementSetMessagingTimeout(element,0.05)
    guard let role = string("AXRole"),["AXStaticText","AXGroup","AXWindow","AXHeading"].contains(role) else {return}
    for k in ["AXValue","AXTitle","AXDescription"] {match(string(k),role+k)}
}
func subscribe(_ pid:pid_t) {
    if let known = owners[pid], !known.isTerminated {return}
    guard pid > 0, let app = NSRunningApplication(processIdentifier:pid) else {return}
    let id = app.bundleIdentifier ?? ""
    let helper = id == "com.openai.sky.dive.agent"
    let trusted = (helper || id == "com.openai.sky.dive") &&
        [NSHomeDirectory()+"/.codex/skydive/Skydive.app","/Applications/ChatGPT.app/Contents/Resources/Skydive.app"].contains {
            app.bundleURL?.path == $0 + (helper ? "/Contents/SharedSupport/SkydiveHelper.app" : "")
        }
    guard trusted || allVisible else {return}
    owners[pid] = app
    let tag = trusted ? id : "other"
    var o:AXObserver?
    let result:AXError
    if trusted && !helper {
        result = AXObserverCreateWithInfoCallback(pid,{observer,e,n,d,ctx in
            guard let ctx else {return}
            let p = pid_t(Int(bitPattern:ctx))
            guard owners[p]?.isTerminated == false, observers[p] === observer else {return}
            record(p,n as String)
            var owner:pid_t = 0
            if n as String != "AXUIElementDestroyed" && AXUIElementGetPid(e,&owner) == .success && owner == p {inspect(e,p,d)}
        },&o)
    } else {
        // Count notifications without requesting announcement payloads.
        result = AXObserverCreate(pid,{observer,_,n,ctx in
            guard let ctx else {return}
            let p = pid_t(Int(bitPattern:ctx))
            guard owners[p]?.isTerminated == false, observers[p] === observer else {return}
            record(p,n as String)
        },&o)
    }
    guard result == .success, let o else {return}
    let root = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(root,0.08)
    let accepted = signals.filter{AXObserverAddNotification(o,root,$0 as CFString,UnsafeMutableRawPointer(bitPattern:Int(pid))).rawValue == 0}
    print("pid",pid,tag,accepted.count)
    observers[pid] = o
    CFRunLoopAddSource(CFRunLoopGetCurrent(),AXObserverGetRunLoopSource(o),.defaultMode)
}
struct Win:Equatable {let pid:pid_t;let rect:CGRect;let alpha:Double}
var previous = [Int:Win]()
func sample(_ baseline:Bool=false) {
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],0) as? [[String:Any]] else {return}
    for (pid,app) in owners where app.isTerminated {
        if let observer = observers.removeValue(forKey:pid) {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(),AXObserverGetRunLoopSource(observer),.defaultMode)
        }
        owners.removeValue(forKey:pid)
    }
    var now = [Int:Win]()
    for w in list {
        guard let p = w["kCGWindowOwnerPID"] as? pid_t,let i = w["kCGWindowNumber"] as? Int,
              let b = w["kCGWindowBounds"] as? NSDictionary,let r = CGRect(dictionaryRepresentation:b) else {continue}
        subscribe(p)
        guard owners[p]?.isTerminated == false else {continue}
        let v = Win(pid:p,rect:r,alpha:w["kCGWindowAlpha"] as? Double ?? 1)
        now[i] = v
        if !baseline && previous[i] != v {record(p,previous[i] == nil ? "show":"geometry")}
    }
    if !baseline {for (i,v) in previous where now[i] == nil {record(v.pid,"hide")}}
    previous = now
}
for a in NSWorkspace.shared.runningApplications where ["com.openai.sky.dive","com.openai.sky.dive.agent","com.openai.codex"].contains(a.bundleIdentifier ?? "") {subscribe(a.processIdentifier)}
sample(true)
print("ready",Date(),tick());fflush(stdout)
let duration = CommandLine.arguments.contains("--test") ? 2000:240000
while tick() < duration {
    RunLoop.current.run(until:Date(timeIntervalSinceNow:0.1))
    sample()
    let t = tick()
    for (key,count) in counts {print("event",t,key,count)}
    counts.removeAll(keepingCapacity:true)
    fflush(stdout)
}
print("done",Date())
