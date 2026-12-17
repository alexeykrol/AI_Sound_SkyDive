import Cocoa

// Only geometry and process ownership. Never request window images or print titles.
guard let target = Int32(CommandLine.arguments.last ?? ""),
      let app = NSRunningApplication(processIdentifier:target),
      app.bundleIdentifier == "com.openai.sky.dive" else {exit(2)}
struct Shape: Equatable {
    let pid: Int32
    let layer: Int
    let frame: CGRect
    let alpha: Double
}
func windows() -> [Int:Shape] {
    var state = [Int:Shape]()
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],0) as? [[String:Any]] else {exit(2)}
    for w in list {
        guard let pid = w[kCGWindowOwnerPID as String] as? Int32, pid == target,
              let id = w[kCGWindowNumber as String] as? Int,
              let layer = w[kCGWindowLayer as String] as? Int,
              let bounds = w[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation:bounds) else {continue}
        state[id] = Shape(pid:pid,layer:layer,frame:frame,alpha:w[kCGWindowAlpha as String] as? Double ?? 1)
    }
    return state
}
func report(_ action:String,_ id:Int,_ shape:Shape) {
    let bundle = NSRunningApplication(processIdentifier:shape.pid)?.bundleIdentifier ?? ""
    let name = bundle.hasPrefix("com.openai.") ? bundle : "other"
    print(Date(),action,id,name,shape.pid,shape.layer,shape.frame,shape.alpha)
    fflush(stdout)
}
var before = windows()
for (id,w) in before where NSRunningApplication(processIdentifier:w.pid)?.bundleIdentifier?.hasPrefix("com.openai.") == true {report("baseline",id,w)}
let end = ProcessInfo.processInfo.systemUptime + 120
while !app.isTerminated && ProcessInfo.processInfo.systemUptime < end {
    Thread.sleep(forTimeInterval:0.1)
    let after = windows()
    for (id,w) in after where before[id] != w {report(before[id] == nil ? "show":"change",id,w)}
    for (id,w) in before where after[id] == nil {report("hide",id,w)}
    before = after
}
