import Cocoa
import ScreenCaptureKit
import Vision

final class Reader: NSObject, SCStreamOutput, SCStreamDelegate {
    var previous = ""
    var frames = 0
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        print("stream stopped",(error as NSError).code)
        fflush(stdout)
    }
    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let pixels = buffer.imageBuffer else { return }
        frames += 1
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["en-US","ru-RU"]
        request.minimumTextHeight = 0.004
        request.usesLanguageCorrection = false
        do {
            try VNImageRequestHandler(cvPixelBuffer:pixels).perform([request])
            let lines = (request.results ?? []).compactMap{$0.topCandidates(1).first?.string}
            let summary = "lengths=\(lines.map(\.count)) exact83=\(lines.contains("83")) contains83=\(lines.contains{$0.contains("83")})"
            if previous != summary || frames % 40 == 0 {
                print(Date(),frames,summary)
                fflush(stdout)
                previous = summary
            }
        } catch { print("Vision error",(error as NSError).code) }
    }
}
@main struct StreamProbe {
    static func main() async throws {
        _ = NSApplication.shared
        guard CGPreflightScreenCaptureAccess(), let pid = Int32(CommandLine.arguments.last ?? ""),
              let app = NSRunningApplication(processIdentifier:pid),
              app.bundleIdentifier == "com.openai.sky.dive",
              app.bundleURL?.path == NSHomeDirectory()+"/.codex/skydive/Skydive.app" else {exit(2)}
        alarm(150)
        let content = try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
        guard let w = content.windows.first(where:{$0.owningApplication?.processID == pid && $0.windowLayer == 102}) else {print("overlay missing");return}
        let filter = SCContentFilter(desktopIndependentWindow:w)
        let config = SCStreamConfiguration()
        config.showsCursor = false
        config.width = Int(w.frame.width)
        config.height = Int(w.frame.height)
        config.minimumFrameInterval = CMTime(value:1,timescale:4)
        config.pixelFormat = kCVPixelFormatType_32BGRA
        let reader = Reader()
        let stream = SCStream(filter:filter,configuration:config,delegate:reader)
        try stream.addStreamOutput(reader,type:.screen,sampleHandlerQueue:DispatchQueue(label:"vision"))
        print("starting",w.windowID); fflush(stdout)
        try await stream.startCapture()
        print("stream ready"); fflush(stdout)
        try await Task.sleep(nanoseconds:120_000_000_000)
        try await stream.stopCapture()
        withExtendedLifetime(reader) {}
    }
}
