import AppKit
import QuartzCore

// A temporary regular macOS window for end-to-end tests on the real displays.
final class Probe:NSObject, NSApplicationDelegate {
    var window:NSWindow!
    var other:NSWindow!
    var process=Process()
    var started=0.0
    func after(_ t:Double,_ op:@escaping()->Void) {DispatchQueue.main.asyncAfter(deadline:.now()+t,execute:op)}
    func trace(_ v:String){print(String(format:"%5.2f",CACurrentMediaTime()-started),v);fflush(stdout)}
    func view(_ frame:CGRect,_ type:NSWindow.StyleMask,_ label:String)->NSWindow {
        let w=NSWindow(contentRect:frame,styleMask:type,backing:.buffered,defer:false)
        w.backgroundColor=NSColor(calibratedRed:0.12,green:0.128,blue:0.17,alpha:1)
        w.title="奶蛙 · 全屏显示检查"
        w.isReleasedWhenClosed=false
        w.hasShadow=false
        let text=NSTextField(labelWithString:label)
        text.textColor=NSColor(calibratedRed:1,green:0.84,blue:0.29,alpha:1)
        text.font = .systemFont(ofSize:23,weight:.semibold);text.sizeToFit()
        let v=w.contentView!
        text.setFrameOrigin(pt(v.bounds.midX-text.frame.width/2,v.bounds.midY-2))
        text.autoresizingMask=[.minXMargin,.maxXMargin,.minYMargin,.maxYMargin];v.addSubview(text)
        let note=NSTextField(labelWithString:"窗口将在几秒后自动关闭")
        note.textColor = .lightGray;note.font = .systemFont(ofSize:14);note.sizeToFit()
        note.setFrameOrigin(pt(v.bounds.midX-note.frame.width/2,v.bounds.midY-38))
        note.autoresizingMask=[.minXMargin,.maxXMargin,.minYMargin,.maxYMargin];v.addSubview(note)
        return w
    }
    func applicationDidFinishLaunching(_ n:Notification) {
        started=CACurrentMediaTime()
        let displays=NSScreen.screens
        guard let screen=displays.first else {exit(2)}
        let secondary=displays.last!
        trace("Displays \(displays.count), front \(screen.frame), secondary \(secondary.frame)")
        process.executableURL=URL(fileURLWithPath:"dist/奶蛙桌宠.app/Contents/MacOS/NaiwaPet")
        process.arguments=["--test-desktop","--screen"]
        do {try process.run()} catch {print(error);exit(3)}
        window=view(screen.visibleFrame.insetBy(dx:60,dy:70),[.titled,.closable,.resizable],"奶蛙  ·  全屏隐藏验证")
        window.collectionBehavior = [.fullScreenPrimary]
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
        window.setFrame(screen.visibleFrame,display:true)
        trace("zoomed control")
        after(1.65) { [self] in trace("enter native fullscreen");window.toggleFullScreen(nil)}
        after(3.6) { [self] in
            trace("native fullscreen actual \(window.styleMask.contains(.fullScreen)) \(window.frame)")
            if window.styleMask.contains(.fullScreen){window.toggleFullScreen(nil)}
        }
        after(5.6){ [self] in
            window.orderOut(nil)
            trace("enter borderless on last display")
            other=view(secondary.frame,.borderless,"奶蛙  ·  副屏全屏验证")
            other.setFrame(secondary.frame,display:true)
            other.orderFrontRegardless()
        }
        after(7.7){ [self] in
            trace("exit borderless \(other.frame)")
            other.orderOut(nil)
        }
        after(10.9) { [self] in
            if process.isRunning {trace("test timed out");process.terminate();exit(7)}
            trace("done");exit(process.terminationStatus)
        }
    }
    private func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint {CGPoint(x:x,y:y)}
}
@main struct ScreenCheck {
    static func main() {
        let app=NSApplication.shared,probe=Probe()
        app.setActivationPolicy(.regular);app.delegate=probe
        withExtendedLifetime(probe){app.run()}
    }
}
