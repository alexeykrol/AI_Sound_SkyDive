import Cocoa
import ScreenCaptureKit
import Vision

@main struct Probe {
    static func main() async throws {
        _ = NSApplication.shared
        // ScreenCaptureKit callbacks may stall beyond the polling deadline.
        alarm(CommandLine.arguments.contains("--watch") ? 165 : 20)
        guard CGPreflightScreenCaptureAccess() else { print("Screen Recording unavailable"); return }
        let end = ProcessInfo.processInfo.systemUptime + (CommandLine.arguments.contains("--watch") ? 150 : 0)
        var last = [CGWindowID:String]()
        repeat {
        let content = try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
        for w in content.windows {
            guard let owner = w.owningApplication, owner.bundleIdentifier == "com.openai.sky.dive",
                  let app = NSRunningApplication(processIdentifier:owner.processID),
                  let path = app.bundleURL?.path,
                  [NSHomeDirectory()+"/.codex/skydive/Skydive.app","/Applications/ChatGPT.app/Contents/Resources/Skydive.app"].contains(path),
                  [102,104].contains(w.windowLayer) else { continue }
            let filter = SCContentFilter(desktopIndependentWindow:w)
            let config = SCStreamConfiguration()
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true
            config.width = Int(w.frame.width * filter.pointPixelScale.asCGFloat)
            config.height = Int(w.frame.height * filter.pointPixelScale.asCGFloat)
            do {
                let img = try await SCScreenshotManager.captureImage(contentFilter:filter,configuration:config)
                let req = VNRecognizeTextRequest()
                req.recognitionLevel = .accurate
                req.minimumTextHeight = 0.004
                req.recognitionLanguages = ["en-US","ru-RU"]
                req.usesLanguageCorrection = false
                try VNImageRequestHandler(cgImage:img).perform([req])
                var summary = "lines=\(req.results?.count ?? 0)"
                for r in req.results ?? [] {
                    guard let t = r.topCandidates(1).first else {continue}
                    summary += " len=\(t.string.count) exact83=\(t.string == "83") contains83=\(t.string.contains("83"))"
                }
                if last[w.windowID] != summary {
                    print(Date(),w.windowID,img.width,img.height,summary)
                    fflush(stdout)
                    last[w.windowID] = summary
                }
            } catch {print("window",w.windowID,"error",(error as NSError).code)}
        }
        try await Task.sleep(nanoseconds:250_000_000)
        } while ProcessInfo.processInfo.systemUptime < end
    }
}
extension Float { var asCGFloat: CGFloat { CGFloat(self) } }
