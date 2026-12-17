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
func check()->String{
 guard let e:AXUIElement=attr(root,"AXFocusedUIElement"),let role:String=attr(e,"AXRole") else{return "no focus"}
 guard role=="AXTextArea" || role=="AXWebArea" else{return role}
 guard let s:String=attr(e,"AXValue"),s.count<1200 else{return role+" unavailable"}
 let rows=s.split(whereSeparator:{$0.isNewline}).map{$0.trimmingCharacters(in:.whitespaces)}
 let series=Array(rows.suffix(whileNumeric: true))
 guard series.count>=2,primes.starts(with:series) else{return role+" unconfirmed"}
 return "prefix \(series.count) \(series.last!)"
}
extension Array where Element==String {
 func suffix(whileNumeric:Bool)->[String] {Array(reversed().prefix{!$0.isEmpty && $0.allSatisfy{$0.isNumber}}.reversed())}
}
repeat{
 let state=check()
 if state != last {print(Date(),Int((ProcessInfo.processInfo.systemUptime-start)*1000),state);fflush(stdout);last=state}
 if state=="prefix 95 499" {break}
 Thread.sleep(forTimeInterval:0.12)
}while ProcessInfo.processInfo.systemUptime-start<165 && !app.isTerminated
