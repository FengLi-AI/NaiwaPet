import AppKit
import QuartzCore

final class Desktop:NSObject,NSApplicationDelegate,NSMenuDelegate {
    var panel:DesktopPanel!
    var pet:CompanionView!
    var tray:NSStatusItem?
    let menu=NSMenu()
    static let sizeOptions:[(Int,String)]=[(180,"迷你"),(240,"标准"),(300,"大"),(360,"最大")]
    static func preferredSize(_ old:Int)->CGFloat {
        let width=old>0 ? min(360,old):240
        return CGFloat(sizeOptions.min {abs($0.0-width)<abs($1.0-width)}!.0)
    }
    var size:CGFloat = 240
    var pinned=true
    var pilot=Pilot()
    var trial:TrialWindow? { didSet { refreshUpdateVisibility() } }
    var previous=Mode.demo
    var priorToTrial=Mode.demo
    var suspended=false
    var fullScreenHidden=false
    let fullScreen=FullScreenMonitor()
    let media=MediaMonitor()
    let signals=SystemSignals()
    var mediaChoice=MediaChoice.automatic
    var timer:Timer?
    var measuredFrame:((Double,Int)->Void)?
    var coarse=CoarseInput()
    let test:Bool
    let zones:KeyboardSource
    let defaults:PetPreferences
    var keyboardStatus=KeyboardStatus.idle
    var retryDelay=2.0
    var observing=false
    var permissionGuide:PermissionWindow? { didSet { refreshUpdateVisibility() } }
    var updates:PetUpdates?
    // All window transitions are synchronous on AppKit's main run loop.
    func refreshUpdateVisibility() {
        MainActor.assumeIsolated { updates?.driver.refreshVisibility() }
    }
    var welcomePending=false
    var requestingMusic=false
    var musicNeedsHelp=false
    let permissions:PermissionService
    var tipPanel:NSPanel?
    var tipTimeout:DispatchWorkItem?
    var beforeTrialAngle:CGFloat=108
    var beforeTrialTarget:CGFloat=108
    var trialClock=PreviewClock()
    var wasClosed=false
    override init() {
        let testing=CommandLine.arguments.contains("--test-desktop")
        test=testing
        defaults=PetPreferences(isolated:testing)
        zones=testing ? LocalKeyboard():RegionInput()
        permissions=testing ? LocalPermissions():SystemPermissions()
        super.init()
    }
    var wantsLive=false
    var mouseEnabled=true
    var followLid=true
    var preset:CGFloat=108
    var sensed:Int?
    var hingeCheck=0.0,hingeMotion=0.0,permissionCheck=0.0
    var targetView:CompanionView { trial?.figure ?? pet }
    func remember(_ object:Any,_ key:String) {defaults.set(object,forKey:key)}
    func applicationDidFinishLaunching(_ n:Notification) {
        do {
            let rig=Theatre(try SourceArt(Bundle.main.resourceURL!))
            if test && CommandLine.arguments.contains("--restore-session") {
                try defaults.loadFixture(Data(contentsOf:Self.sessionFixture))
            }
            // Only isolated session and interaction checks simulate a fresh install.
            if test && !usesTestPreferences {defaults.set(false,forKey:"askedToFollow")}
            loadPreferences()
            if !test || usesTestPreferences {
                welcomePending=defaults.needsWelcome(inputAllowed:zones.permitted)
            }
            let rect=startupFrame()
            let w=DesktopPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
            panel=w
            w.colorSpace = .sRGB
            w.title="奶蛙桌宠"
            w.isReleasedWhenClosed=false
            w.backgroundColor = .clear
            w.isOpaque=false;w.hasShadow=false;w.hidesOnDeactivate=false
            w.level=pinned ? .floating:.normal
            w.isMovableByWindowBackground=false
            w.collectionBehavior=[.canJoinAllSpaces,.fullScreenNone,.ignoresCycle]
            w.acceptsMouseMovedEvents=true
            w.ignoresMouseEvents=false
            let v=CompanionView(frame:NSRect(origin:.zero,size:rect.size),rig:rig)
            pet=v
            v.logoLights = !defaults.bool(forKey:"noBreathing")
            v.keyLights = !defaults.bool(forKey:"noLighting")
            v.testKeys={ [weak self] in self?.beginTrial() }
            v.firstHover={ [weak self] in self?.showFirstTip() }
            v.hideTip={ [weak self] in self?.dismissTip() }
            zones.deliver={ [weak self] zone in
                guard let self=self,self.pilot.mode == .live,self.observing,!self.blocked else {return}
                let now=CACurrentMediaTime()
                self.pilot.tap(zone,now)
                self.permissionGuide?.receivedLiveInput(at:now)
                self.wantFrame()
            }
            zones.unavailable={ [weak self] in
                guard let self=self,self.pilot.mode == .live else{return}
                self.refreshKeyboard(CACurrentMediaTime(),force:true,disconnected:true)
            }
            v.tapped={ [weak self] region in self?.hit(region) }
            v.carried={ [weak self] delta,ended in self?.carry(delta,ended:ended) }
            v.hoverAt={ [weak self] at in
                guard let self=self,!self.blocked,self.observing,self.mouseEnabled else{return}
                self.pilot.director.hover(pt(at.x/max(self.pet.bounds.width,1),at.y/max(self.pet.bounds.height,1)),CACurrentMediaTime())
            }
            v.toggle={ [weak self] in self?.toggle() }
            v.quit={ [weak self] in self?.quit() }
            v.constrain={ [weak self] point in self?.constrain(point);self?.savePlacement() }
            v.showMenu={ [weak self] event in
                if let self=self {self.dismissTip();NSMenu.popUpContextMenu(self.menu,with:event,for:self.pet)}
            }
            w.contentView=v
            menu.delegate=self
            let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
            item.button?.image=NSImage(systemSymbolName:"headphones",accessibilityDescription:"奶蛙桌宠")
            item.button?.toolTip="奶蛙桌宠"
            item.menu=menu
            tray=item
            let center=NSWorkspace.shared.notificationCenter
            for name in [NSWorkspace.willSleepNotification,NSWorkspace.screensDidSleepNotification] {
                center.addObserver(self,selector:#selector(sleep),name:name,object:nil)
            }
            for name in [NSWorkspace.didWakeNotification,NSWorkspace.screensDidWakeNotification] {
                center.addObserver(self,selector:#selector(wake),name:name,object:nil)
            }
            if !test {
                center.addObserver(self,selector:#selector(updateDragHelp),
                                   name:NSWorkspace.didActivateApplicationNotification,object:nil)
            }
            let initial:Mode=test && !usesTestPreferences ? .demo:defaults.initialMode
            if !test {fullScreen.begin{[weak self] in self?.setFullScreen($0)}}
            switchTo(initial)
            showIfAllowed()
            if test {runTest()}
            else {
                let service=PetUpdates()
                service.driver.canPresent={ [weak self] manual in
                    guard let self=self,!self.blocked else{return false}
                    return manual || (self.permissionGuide==nil && self.trial==nil)
                }
                service.driver.preferredScreen={ [weak self] in self?.panel?.screen }
                updates=service
            }
        } catch {
            if test {print(error);exit(3)}
            NSAlert(error:error).runModal()
            NSApp.terminate(nil)
        }
    }
    func applicationWillTerminate(_ n:Notification) {
        updates?.driver.dismissUpdateInstallation()
        permissionGuide?.dismissed=nil;permissionGuide?.close()
        dismissTip();fullScreen.stop();stopObservers();timer?.invalidate();closeHinge()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let item=tray {NSStatusBar.system.removeStatusItem(item)}
    }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool)->Bool {
        if !test {fullScreen.recheck()}
        if !blocked {
            if let guide=permissionGuide {guide.makeKeyAndOrderFront(nil)}
            else if let t=trial {t.makeKeyAndOrderFront(nil)}
            else if panel != nil {constrain();showIfAllowed()}
        }
        return false
    }
    func applicationDidChangeScreenParameters(_ n:Notification) {
        screensChanged()
    }
    @objc func sleep(){
        guard !suspended else{return}
        suspended=true;freezeActivity()
    }
    @objc func wake(){
        guard suspended else{return}
        fullScreen.recheck();suspended=false;restoreActivity()
        if !blocked && pilot.mode.observes && pilot.targetAngle>=72 {
            pilot.director.systemCue(.wake,CACurrentMediaTime(),open:true,night:pilot.director.night,lowPower:pilot.director.lowPower)
            wantFrame()
        }
    }
    @objc func quit(){NSApp.terminate(nil)}
    @objc func home(){
        if trial==nil {
            dismissTip()
            panel.setFrame(corner(panel.screen),display:!blocked)
            savePlacement()
        }
        showIfAllowed()
    }
    func corner(_ screen:NSScreen?=nil) -> NSRect {
        let available=(screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x:0,y:0,width:1200,height:800)
        let w=min(size,available.width,available.height*stage.width/stage.height)
        let h=(w*stage.height/stage.width).rounded()
        return NSRect(x:max(available.minX,available.maxX-w-12),y:available.minY+min(5,available.height-h),width:w,height:h)
    }
    func constrain(_ pointer:CGPoint?=nil) {
        let candidates=NSScreen.screens
        guard !candidates.isEmpty else {return}
        let box=panel.frame
        func area(_ s:NSScreen)->CGFloat {let r=box.intersection(s.visibleFrame);return r.isNull ? 0:r.width*r.height}
        let atRelease=pointer.flatMap {p in candidates.first{$0.frame.contains(p)}}
        let screen=atRelease ?? candidates.max{area($0)<area($1)}!
        if area(screen)==0 {panel.setFrame(corner(screen),display:!blocked);return}
        let f=screen.visibleFrame
        let x=max(f.minX,min(box.minX,f.maxX-box.width))
        let y=max(f.minY,min(box.minY,f.maxY-box.height))
        panel.setFrameOrigin(NSPoint(x:x,y:y))
    }
    @objc func resizePet(_ it:NSMenuItem) {
        let old=panel.frame
        size=Self.preferredSize(it.tag);remember(Int(size),"size")
        var r=corner(panel.screen)
        r.origin=NSPoint(x:old.maxX-r.width,y:old.minY)
        dismissTip();panel.setFrame(r,display:!blocked);constrain();savePlacement()
    }
    @objc func pin(){pinned.toggle();remember(!pinned,"unpinned");panel.level=pinned ? .floating : .normal}
    @objc func movePet(_ it:NSMenuItem) {
        guard let screen=it.representedObject as? NSScreen,NSScreen.screens.contains(screen) else {return}
        dismissTip();panel.setFrame(corner(screen),display:!blocked);savePlacement();showIfAllowed()
    }
    @objc func choose(_ it:NSMenuItem) {
        guard let mode=Mode(rawValue:it.tag) else{return}
        switch mode {
        case .live:askFollow()
        case .beat:updateFollowPreference(false)
        case .rest:toggle()
        case .demo,.slow:
            previewActions()
            trial?.setSlow(mode == .slow)
            trial?.startTypingDemo()
        case .trial:beginTrial()
        }
    }
    @objc func askFollow() {
        guard !blocked else{return}
        if !zones.permitted {showPermissions();return}
        retryDelay=2
        updateFollowPreference(true)
    }
    func switchTo(_ requested:Mode) {
        stopObservers()
        timer?.invalidate();timer=nil
        let now=CACurrentMediaTime()
        if requested != .rest && requested != .trial {previous=requested}
        pilot.set(requested,at:now)
        if requested == .trial {
            pilot.angle=108;pilot.targetAngle=108
            trialClock=PreviewClock()
        }
        if requested == .trial || requested == .rest {closeHinge()} else {hingeCheck=0}
        targetView.fineDetail=requested == .slow
        pet.setPaused(requested == .rest)
        if !blocked {step()}
        setTooltip()
    }
    @objc func toggle(){
        if trial != nil {trial?.close();return}
        dismissTip()
        let pausing=pilot.mode != .rest
        remember(pausing,"paused")
        if pausing {remember(Double(pilot.angle),"pausedAngle")}
        let resume=wantsLive ? Mode.live:previous
        if !pausing {remember(String(resume.rawValue),"mode")}
        switchTo(pausing ? .rest:resume)
    }
    func hit(_ region:PetPart) {
        guard !blocked,pilot.mode != .trial,pilot.mode != .rest,pilot.readyForInput else{return}
        let now=CACurrentMediaTime()
        if region == .other {pilot.plainTap(now)}
        else {
            pilot.clock=now+2.5;pilot.showcaseSpace=false
            pilot.director.touch(region,now)
        }
        step()
    }
    func carry(_ delta:CGPoint,ended:Bool) {
        guard !blocked,pilot.mode != .trial,pilot.mode != .rest else{return}
        let now=CACurrentMediaTime()
        if ended {pilot.director.endDrag(now);pilot.clock=now+2.8;coarse.reset()}
        else {
            if !pilot.director.dragged {
                pilot.nearStrike=Strike(.near);pilot.farStrike=Strike(.far)
                pilot.padLevel=0;pilot.waitingClick=false;pilot.showcaseSpace=false
                pilot.lastMove = -100;pilot.lastHit = -100;pilot.lastClick = -100
            }
            pilot.director.drag(delta,now)
        }
        wantFrame()
    }
    @objc func beginTrial() {
        fullScreen.recheck();guard !blocked else{return}
        permissionGuide?.close()
        dismissTip()
        remember(true,"discovered")
        if let t=trial {
            if !test {NSApp.activate(ignoringOtherApps:true)}
            t.makeKeyAndOrderFront(nil);return
        }
        pet.cancelGestures()
        priorToTrial=pilot.mode
        beforeTrialAngle=pilot.angle;beforeTrialTarget=pilot.targetAngle
        let paused=priorToTrial == .rest
        let connected=keyboardStatus == .connected || (wantsLive && !paused && !observing && pilot.targetAngle>=72 && zones.permitted)
        let screen=panel.screen ?? NSScreen.main
        let t=TrialWindow(pet.rig,available:screen?.visibleFrame.size ?? CGSize(width:900,height:800),
                          live:connected,pending:wantsLive && !connected,reconnecting:keyboardStatus == .reconnecting,
                          paused:paused,closed:pilot.targetAngle<72)
        t.figure.keyLights=pet.keyLights;t.figure.logoLights=pet.logoLights
        t.picked={ [weak self] z in
            guard let self=self,self.pilot.mode == .trial,!self.blocked else{return}
            self.pilot.tap(z,self.trialClock.now(CACurrentMediaTime()),manual:true)
            self.wantFrame()
        }
        t.playAction={ [weak self] action,typing,slow in
            guard let self=self,self.pilot.mode == .trial,!self.blocked else{return}
            let time=CACurrentMediaTime()
            self.trialClock.setSlow(slow,at:time)
            self.pilot.changePreview(action,typing:typing,at:self.trialClock.now(time))
            self.wantFrame()
        }
        t.speedChanged={ [weak self] slow in
            self?.trialClock.setSlow(slow,at:CACurrentMediaTime())
        }
        t.dismissed={ [weak self] in
            guard let self=self else{return}
            self.trial=nil
            self.permissionGuide?.close()
            self.pilot.angle=self.beforeTrialAngle;self.pilot.targetAngle=self.beforeTrialTarget
            self.switchTo(self.wantsLive && self.priorToTrial.observes ? .live:self.priorToTrial)
            self.showIfAllowed()
            if !self.test && NSApp.isActive {NSApp.deactivate()}
        }
        t.follow={ [weak self] in self?.askFollow() }
        if let safe=screen?.visibleFrame {t.fit(to:safe,center:true)}
        trial=t
        switchTo(.trial)
        panel.orderOut(nil)
        if !test {NSApp.activate(ignoringOtherApps:true);t.makeKeyAndOrderFront(nil)}
        else {t.orderFrontRegardless()}
    }
    @objc func previewActions(){
        beginTrial();trial?.showActions(true)
    }
    @objc func toggleLogo() {
        pet.logoLights.toggle();remember(!pet.logoLights,"noBreathing")
        trial?.figure.logoLights=pet.logoLights
    }
    @objc func toggleLight() {
        pet.keyLights.toggle();remember(!pet.keyLights,"noLighting")
        step()
    }
    @objc func togglePointer() {
        mouseEnabled.toggle()
        remember(!mouseEnabled,"ignoreMouse")
        coarse.reset();pilot.clearPointer();setTooltip()
    }
    @objc func adjustAngle(_ it:NSMenuItem) {
        followLid=it.tag<0
        if !followLid {preset=CGFloat(it.tag);remember(it.tag,"lid");closeHinge()}
        remember(!followLid,"fixedLid")
        hingeCheck=0
        if pilot.mode != .rest {step()}
        setTooltip()
    }
    func readAngle(_ t:Double) {
        if pilot.mode == .rest || pilot.mode == .trial {return}
        if !followLid {pilot.targetAngle=preset;return}
        if t<hingeCheck {return}
        let sample=Int(currentHinge())
        if (0...180).contains(sample) {
            if sensed != sample {hingeMotion=t+1.1}
            sensed=sample
            pilot.targetAngle=clamp(CGFloat(sample),0,135)
            hingeCheck=t+(t<hingeMotion ? 0.067:0.22)
        } else {
            sensed=nil;hingeCheck=t+6
            pilot.targetAngle=108
        }
    }
    // Keep event-tap callbacks short. The next run-loop turn does the drawing.
    func wantFrame() {
        guard !blocked else{return}
        if let t=timer,t.fireDate.timeIntervalSinceNow < 0.009 {return}
        schedule(0.001)
    }
    func schedule(_ delay:Double) {
        timer?.invalidate()
        let t=Timer(timeInterval:delay,repeats:false) { [weak self] _ in self?.step() }
        t.tolerance=delay>0.06 ? 0.005:0.0007
        timer=t;RunLoop.main.add(t,forMode:.common)
    }
    func step() {
        timer?.invalidate();timer=nil
        if blocked {return}
        let now=CACurrentMediaTime()
        readAngle(now)
        refreshObservers(now)
        if observing {
            refreshKeyboard(now)
            if !test {
                coarse.check(now,pilot:&pilot,pointer:mouseEnabled,overPet:panel.frame.contains(NSEvent.mouseLocation),swipe:media.front == .shortVideo || media.front == .browser || mediaChoice == .video)
            }
        }
        let state=pilot.step(pilot.mode == .trial ? trialClock.now(now):now)
        if pilot.mode.observes {
            refreshObservers(now)
            if wasClosed == pilot.readyForInput {setTooltip()}
        }
        targetView.display(state)
        measuredFrame?(CACurrentMediaTime(),targetView.changes)
        if !pilot.director.previewing && !pilot.previewTyping {trial?.endPreview()}
        if welcomePending && observing && panel.isVisible {presentWelcomeIfNeeded()}
        if state.still {return}
        let closed=pilot.angle<=45 && pilot.targetAngle==pilot.angle
        let reduced=pilot.director.lowPower
        let precision=state.near.active != nil || state.far.active != nil || pilot.director.dragged || (state.acting.progress>0 && state.acting.progress<1)
        let fastRate:Double=pilot.mode == .slow || pilot.mode == .demo ? 30:(precision ? (reduced ? 36:48):(reduced ? 24:32))
        let calm:Double=pilot.mode.observes ? (reduced ? 18:(pilot.director.inBed ? 14:(pilot.mode == .live ? 20:24))):16
        let fps:Double=closed ? 12:(state.moving ? fastRate:calm)
        let elapsed=CACurrentMediaTime()-now
        schedule(max(0.002,1/fps-elapsed))
    }
}

@main struct LaunchPet {
    @MainActor static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        let desktop=Desktop()
        app.delegate=desktop
        withExtendedLifetime(desktop){app.run()}
    }
}
