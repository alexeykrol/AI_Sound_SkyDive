import Cocoa

guard AXIsProcessTrusted() else {exit(3)}
let start = ProcessInfo.processInfo.systemUptime
func tick()->Int {Int((ProcessInfo.processInfo.systemUptime-start)*1000)}
let primes = [2,3,5,7,11,13,17,19,23,29,31,37,41,43,47,53,59,61,67,71].map(String.init)
let signals = ["AXValueChanged","AXTitleChanged","AXLayoutChanged","AXCreated","AXWindowCreated","AXUIElementDestroyed","AXAnnouncementRequested","AXMoved","AXResized"]
var observers = [pid_t:AXObserver]()
var seen = Set<pid_t>()
var counts = [String:Int]()
var sky = Set<pid_t>()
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
    guard pid > 0,seen.insert(pid).inserted, let app = NSRunningApplication(processIdentifier:pid) else {return}
    let id = app.bundleIdentifier ?? ""
    let tag = id.hasPrefix("com.openai.") ? id : "other"
    if id == "com.openai.sky.dive",app.bundleURL?.path == NSHomeDirectory()+"/.codex/skydive/Skydive.app" {sky.insert(pid)}
    var o:AXObserver?
    guard AXObserverCreateWithInfoCallback(pid,{_,e,n,d,ctx in
        guard let ctx else {return}
        let p = pid_t(Int(bitPattern:ctx))
        record(p,n as String)
        var owner:pid_t = 0
        if sky.contains(p) && n as String != "AXUIElementDestroyed" && AXUIElementGetPid(e,&owner) == .success && owner == p {inspect(e,p,d)}
    },&o) == .success,let o else {return}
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
    var now = [Int:Win]()
    for w in list {
        guard let p = w["kCGWindowOwnerPID"] as? pid_t,let i = w["kCGWindowNumber"] as? Int,
              let b = w["kCGWindowBounds"] as? NSDictionary,let r = CGRect(dictionaryRepresentation:b) else {continue}
        subscribe(p)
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
