import AppKit
import CoreGraphics
import QuartzCore

// Inspect geometry only. Never request a picture, window title or text.
// The presentation flag covers native fullscreen on the active space.
// Screen-sized on-screen windows cover presentations, borderless players,
// or a different display while another app is active on the first display.
struct FullScreenWindow {
    let rect:CGRect
    let layer:Int
    let alpha:CGFloat
    let owner:pid_t
    func covers(_ screen:CGRect,excluding pid:pid_t)->Bool {
        guard owner>0,owner != pid,alpha>0.92,layer>=0,layer<=Int(CGWindowLevelForKey(.screenSaverWindow)),
              screen.width>1,screen.height>1 else {return false}
        let e:CGFloat=1.5
        return abs(screen.minX-rect.minX)<=e && abs(screen.minY-rect.minY)<=e &&
               abs(screen.maxX-rect.maxX)<=e && abs(screen.maxY-rect.maxY)<=e
    }
}

final class FullScreenMonitor {
    private var timer:Timer?
    private var hold:DispatchWorkItem?
    private var polling=false
    private var epoch=0
    private var lastSignal=false
    private var changed:((Bool)->Void)?
    private var tokens=[NSObjectProtocol]()
    static func screenRects()->[CGRect] {
        NSScreen.screens.flatMap { s -> [CGRect] in
            guard let num=s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else{return []}
            let r=CGDisplayBounds(CGDirectDisplayID(num.uint32Value))
            let top=s.safeAreaInsets.top
            if top<=0 {return [r]}
            // macOS regularly reserves just the sensor housing strip while a
            // window is in native fullscreen. This is different from visibleFrame
            // (which can also subtract the Dock and the ordinary menu bar).
            let y=top*r.height/max(1,s.frame.height)
            return [r,CGRect(x:r.minX,y:r.minY+y,width:r.width,height:r.height-y)]
        }
    }
    static func geometricOwners(_ screens:[CGRect],ignoring pid:pid_t)->Set<pid_t> {
        var possible=Set<pid_t>()
        guard !screens.isEmpty,let list=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] else{return possible}
        for row in list {
            guard let raw=row[kCGWindowBounds as String] as? NSDictionary,
                  let r=CGRect(dictionaryRepresentation:raw),
                  let id=(row[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  let z=(row[kCGWindowLayer as String] as? NSNumber)?.intValue else {continue}
            let opacity=(row[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            let frame=FullScreenWindow(rect:r,layer:z,alpha:opacity,owner:id)
            if screens.contains(where:{frame.covers($0,excluding:pid)}) {possible.insert(id)}
        }
        return possible
    }
    static func presenting()->Bool {
        NSApp.currentSystemPresentationOptions.contains(.fullScreen)
    }
    static func hasFullScreenOwner(_ owners:Set<pid_t>)->Bool {
        // Do not classify system-wide transparent utility panels and the Dock as video.
        for id in owners {
            guard let app=NSRunningApplication(processIdentifier:id) else{continue}
            if app.activationPolicy == .regular || app.isActive {return true}
            if app.bundleIdentifier=="com.apple.ScreenSaver.Engine" {return true}
        }
        return false
    }
    static func checkNow()->Bool {
        presenting() || hasFullScreenOwner(geometricOwners(screenRects(),ignoring:getpid()))
    }
    func begin(_ onChange:@escaping(Bool)->Void) {
        stop()
        changed=onChange
        let hub=NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.activeSpaceDidChangeNotification,NSWorkspace.didActivateApplicationNotification,NSWorkspace.didTerminateApplicationNotification] {
            tokens.append(hub.addObserver(forName:name,object:nil,queue:.main){[weak self] _ in self?.recheck()})
        }
        let t=Timer(timeInterval:0.55,repeats:true){[weak self] _ in self?.poll()}
        t.tolerance=0.08
        RunLoop.main.add(t,forMode:.common)
        timer=t
        recheck()
    }
    func stop() {
        epoch+=1
        polling=false
        timer?.invalidate();timer=nil
        hold?.cancel();hold=nil
        tokens.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
        tokens.removeAll();changed=nil
    }
    deinit {stop()}
    func recheck() {
        guard changed != nil else{return}
        epoch+=1;polling=false
        update(Self.checkNow())
    }
    private func poll() {
        if Self.presenting(){update(true);return}
        guard !polling else {return}
        polling=true
        let token=epoch,displays=Self.screenRects()
        DispatchQueue.global(qos:.utility).async { [weak self] in
            let owners=Self.geometricOwners(displays,ignoring:getpid())
            DispatchQueue.main.async { [weak self] in
                guard let self=self,self.epoch==token else{return}
                self.polling=false
                self.update(Self.presenting() || Self.hasFullScreenOwner(owners))
            }
        }
    }
    private func update(_ covered:Bool) {
        if covered {
            hold?.cancel();hold=nil
            if !lastSignal {lastSignal=true;changed?(true)}
        } else if lastSignal && hold==nil {
            // Let a Space transition finish before returning the pet. Never flash it
            // between two fullscreen windows or while the menu bar slides down.
            let finish=DispatchWorkItem{[weak self] in
                guard let self=self else{return}
                self.hold=nil
                if self.lastSignal && !Self.checkNow() {self.lastSignal=false;self.changed?(false)}
            }
            hold=finish
            DispatchQueue.main.asyncAfter(deadline:.now()+0.24,execute:finish)
        }
    }
}

extension Desktop {
    var blocked:Bool {suspended || fullScreenHidden}
    func setFullScreen(_ hidden:Bool) {
        guard hidden != fullScreenHidden else{return}
        fullScreenHidden=hidden
        if hidden {
            freezeActivity()
        } else if !suspended {
            restoreActivity()
        }
        setTooltip()
    }
    func freezeActivity() {
        refreshUpdateVisibility()
        permissionGuide?.hideForFullScreen()
        dismissTip();stopObservers()
        timer?.invalidate();timer=nil
        pet?.cancelGestures();trial?.clearPlayback();panel?.orderOut(nil);trial?.orderOut(nil)
        closeHinge()
        pilot.set(pilot.mode,at:CACurrentMediaTime())
    }
    func restoreActivity() {
        guard !blocked, panel != nil else{return}
        hingeCheck=0
        constrain()
        switchTo(pilot.mode)
        showIfAllowed()
    }
    func showIfAllowed() {
        if !test {fullScreen.recheck()}
        guard !blocked else{return}
        if let t=trial {
            if NSApp.isActive && !test {t.makeKeyAndOrderFront(nil)} else {t.orderFrontRegardless()}
        } else {panel.orderFrontRegardless()}
        if let guide=permissionGuide {guide.present(activate:false)}
        else {presentWelcomeIfNeeded()}
        refreshUpdateVisibility()
    }
}
