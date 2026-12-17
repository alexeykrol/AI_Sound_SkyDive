import Cocoa
func attr<T>(_ e:AXUIElement,_ k:String)->T? {
 var v:CFTypeRef?
 guard AXUIElementCopyAttributeValue(e,k as CFString,&v) == .success else{return nil}
 return v as? T
}
func notesApp()->NSRunningApplication {
 guard let a=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.Notes").first else {exit(2)}
 return a
}
let app=notesApp()
let root=AXUIElementCreateApplication(app.processIdentifier)
let primes=(2...500).filter{ n in !(2..<n).contains{n % $0 == 0} }.map(String.init)
let start=ProcessInfo.processInfo.systemUptime
var last=""
func check()->String{
 guard let e:AXUIElement=attr(root,"AXFocusedUIElement"),let role:String=attr(e,"AXRole") else{return "no focus"}
 guard role=="AXTextArea" || role=="AXWebArea" else{return role}
 guard let s:String=attr(e,"AXValue"),s.count<1200 else{return role+" unavailable"}
 let rows=s.split(whereSeparator:{$0.isNewline}).map{$0.trimmingCharacters(in:.whitespaces)}
 let series=Array(rows.reversed().prefix{!$0.isEmpty && $0.allSatisfy{$0.isNumber}}.reversed())
 guard series.count>=2,primes.starts(with:series) else{return role+" unconfirmed"}
 return "prefix \(series.count) \(series.last!)"
}
var observer:AXObserver?
var target:AXUIElement?
func changed(_ e:AXUIElement) {
 var p:pid_t=0
 guard AXUIElementGetPid(e,&p) == .success,p==app.processIdentifier else{return}
 if let target,!CFEqual(target,e){return}
 guard let focused:AXUIElement=attr(root,"AXFocusedUIElement"),CFEqual(focused,e),
       let count:NSNumber=attr(e,"AXNumberOfCharacters"),count.intValue<=600 else{return}
 let state=check()
 guard state.hasPrefix("prefix "),last != state else{return}
 target=e
 print(Date(),Int((ProcessInfo.processInfo.systemUptime-start)*1000),state)
 fflush(stdout)
 last=state
}
func handleNote(_ o:AXObserver,_ element:AXUIElement,_ n:CFString,_ data:UnsafeMutableRawPointer?) {changed(element)}
let result=AXObserverCreate(app.processIdentifier,handleNote,&observer)
guard result == .success,
 let observer, AXObserverAddNotification(observer,root,"AXValueChanged" as CFString,nil) == .success else {exit(3)}
CFRunLoopAddSource(CFRunLoopGetCurrent(),AXObserverGetRunLoopSource(observer),.defaultMode)
while last != "prefix 95 499" && ProcessInfo.processInfo.systemUptime-start<180 && !app.isTerminated {
 RunLoop.current.run(until:Date(timeIntervalSinceNow:0.25))
}
