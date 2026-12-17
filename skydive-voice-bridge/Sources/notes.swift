import Cocoa
func attr<T>(_ e:AXUIElement,_ k:String)->T? {
 var v:CFTypeRef?
 guard AXUIElementCopyAttributeValue(e,k as CFString,&v) == .success else{return nil}
 return v as? T
}
guard let app=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.Notes").first else {exit(2)}
let root=AXUIElementCreateApplication(app.processIdentifier)
let primes=(2...500).filter{ n in !(2..<n).contains{n % $0 == 0} }.map(String.init)
let start=ProcessInfo.processInfo.systemUptime
var last=""
// Pin the editor before observing changes. Never follow focus into another field.
guard AXIsProcessTrusted() else {exit(3)}
guard let target:AXUIElement=attr(root,"AXFocusedUIElement") else {exit(2)}
func check()->String {
 var owner:pid_t=0
 guard !app.isTerminated, AXUIElementGetPid(target,&owner) == .success,
       owner == app.processIdentifier,
       let focused:AXUIElement=attr(root,"AXFocusedUIElement"),CFEqual(focused,target),
       let role:String=attr(target,"AXRole"),["AXTextArea","AXWebArea"].contains(role)
 else {exit(2)}
 guard let count:NSNumber=attr(target,"AXNumberOfCharacters"),(0...600).contains(count.intValue),
       let s:String=attr(target,"AXValue"),s.utf16.count<=600 else{return "unavailable"}
 let rows=s.split(whereSeparator:{$0.isNewline}).map{$0.trimmingCharacters(in:.whitespaces)}
 let series=Array(rows.reversed().prefix{!$0.isEmpty && $0.allSatisfy{$0.isNumber}}.reversed())
 guard series.count>=2,primes.starts(with:series) else{return "unconfirmed"}
 return "prefix \(series.count) \(series.last!)"
}
repeat{
 let state=check()
 if state != last {print(Date(),Int((ProcessInfo.processInfo.systemUptime-start)*1000),state);fflush(stdout);last=state}
 if state=="prefix 95 499" {break}
 Thread.sleep(forTimeInterval:0.12)
}while ProcessInfo.processInfo.systemUptime-start<165 && !app.isTerminated
