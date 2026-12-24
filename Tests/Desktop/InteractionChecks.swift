import AppKit
import QuartzCore

// Exercise allow, refusal and disconnect paths without reading or requesting
// any macOS permission, and without creating a session input monitor.
final class LocalKeyboard:KeyboardSource {
    var permitted=false
    var secure=false
    var listening=false
    var openSucceeds=true
    private(set) var attempts=0
    var deliver:((Zone)->Void)?
    var unavailable:(()->Void)?
    func open()->Bool {attempts+=1;listening=permitted && openSucceeds;return listening}
    func close(){listening=false}
}

func expect(_ good:Bool,_ message:@autoclosure ()->String) {
    if !good {print("FAIL",message());fflush(stdout);exit(8)}
}
private func item(_ tag:Int)->NSMenuItem {let it=NSMenuItem();it.tag=tag;return it}
private func key(_ code:UInt16,_ w:TrialWindow,_ modifiers:NSEvent.ModifierFlags=[]) {
    let event=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:modifiers,timestamp:CACurrentMediaTime(),windowNumber:w.windowNumber,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:code)!
    w.sendEvent(event)
}
func shot(_ view:NSView,_ name:String,_ bg:Int=0xf6f6fa,_ scale:CGFloat=1.5) {
    view.layoutSubtreeIfNeeded();view.displayIfNeeded();CATransaction.flush()
    let box=view.bounds
    guard box.width>0 && box.height>0,let layer=view.layer else{return}
    let pic=drawScene(box,scale:scale,background:bg) { c in
        if !view.isFlipped {c.translateBy(x:0,y:box.height);c.scaleBy(x:1,y:-1)}
        layer.render(in:c)
    }
    exportPNG(pic,".build/Tests/interaction-"+name+".png")
}
extension Desktop {
    private func mouseEvent(_ p:CGPoint,_ kind:NSEvent.EventType,_ count:Int=1)->NSEvent {
        NSEvent.mouseEvent(with:kind,location:p,modifierFlags:[],timestamp:CACurrentMediaTime(),windowNumber:panel.windowNumber,context:nil,eventNumber:2,clickCount:count,pressure:1)!
    }
    private func sampleHinge(_ n:Int) {
        adjustAngle(item(n))
        let time=CACurrentMediaTime()-1.6
        pilot.previous=time
        for i in 0...96 {_=pilot.step(time+Double(i)/60)}
        step()
        expect(pilot.angle==CGFloat(n),"hinge settle \(pilot.angle) expected \(n)")
    }
    private func testMenuDiscovery() {
        expect(pilot.mode == .beat && size==240 && mouseEnabled && !wantsLive,"start in rhythm")
        let prefs=PetPreferences(isolated:true)
        for previous in [Mode.demo,.slow,.beat] {
            prefs.set(String(previous.rawValue),forKey:"mode")
            expect(prefs.initialMode == .beat,"old demo can't usurp follow mode")
        }
        prefs.set(true,forKey:"askedToFollow");expect(prefs.initialMode == .live,"legacy keyed setting")
        prefs.set(String(Mode.rest.rawValue),forKey:"mode");expect(prefs.initialMode == .rest,"legacy pause")
        sampleHinge(108)
        menuNeedsUpdate(menu);menu.update()
        let top=menu.items.filter{!$0.isSeparatorItem}
        print("Menu",top.map{$0.title})
        expect(top.count==12 && top.contains{$0.title.hasPrefix("权限设置")} && top.filter{$0.submenu != nil}.count==4,"main menu sections")
        expect(menu.item(withTitle:"检查更新…")?.action == #selector(checkForUpdates) &&
               menu.item(withTitle:"每天自动检查更新")?.action == #selector(toggleUpdateChecks) &&
               updates == nil,"update actions without live networking in test mode")
        expect(!top.contains{$0.title.contains("慢动作") || $0.title.contains("日常")},"temporary modes only")
        let watch=top.first{$0.title.hasPrefix("媒体互动")}!.submenu!
        expect(watch.items.contains{$0.title.contains("Apple Music")},"automatic music option")
        let btn=pet.pausePoint
        pet.mouseMoved(with:mouseEvent(btn,.mouseMoved))
        if let tip=tipPanel {
            expect(tip.ignoresMouseEvents && !tip.isKeyWindow && !tip.frame.intersects(panel.frame),"non-blocking first tip")
            shot(tip.contentView!,"tip",0x3c3942,2)
        }
        expect(defaults.bool(forKey:"discovered"),"on first hover only")
        expect(pet.toolTip=="暂停动作","hover hint")
        dismissTip();showFirstTip()
        expect(tipPanel==nil,"tip won't repeat")
        for width in [180,240,300,360] {
            resizePet(item(width));pet.layoutSubtreeIfNeeded()
            let ear=pt(0.83*CGFloat(width),0.71*CGFloat(width)*0.75)
            pet.mouseMoved(with:mouseEvent(pet.quitPoint,.mouseMoved))
            expect(pet.toolTip?.contains("退出")==true && pet.quitPoint.x<ear.x-30,"quit hint outside ear at \(width)")
            if width<=240 {shot(pet,"hover\(width)",0x3c3942,2)}
        }
        resizePet(item(240));pet.layoutSubtreeIfNeeded()
        pet.mouseMoved(with:mouseEvent(pt(162,130),.mouseMoved))
        pet.mouseDown(with:mouseEvent(pt(162,130),.leftMouseDown))
        expect(pet.hasFeedback,"immediate press")
        pet.mouseDragged(with:mouseEvent(pt(171,139),.leftMouseDragged))
        expect(!pet.hasFeedback && pilot.director.dragged,"drag cancels press")
        pet.mouseUp(with:mouseEvent(pt(171,139),.leftMouseUp))
        expect(!pilot.director.dragged,"released")
        pet.cancelGestures()
        togglePointer()
        expect(!mouseEnabled && !keyboardSummary.contains("鼠标") && !pet.hintText.contains("鼠标"),"mouse disabled in label")
        togglePointer();home()
        print("PASS legacy migration, 4 hover sizes, first tip, press, drag, tooltip, grouped menu")
        if !CommandLine.arguments.contains("--no-popup") {
            let closeMenu=Timer(timeInterval:0.29,repeats:false){[self] _ in
                for win in NSApp.windows where win.isVisible && win !== panel {
                    guard let v=win.contentView,String(describing:type(of:win)).contains("PopupMenu") else{continue}
                    shot(v,"menu",0xf2f2f2,2)
                }
                menu.cancelTrackingWithoutAnimation()
            }
            RunLoop.main.add(closeMenu,forMode:.common)
            RunLoop.main.add(closeMenu,forMode:.eventTracking)
            pet.rightMouseDown(with:mouseEvent(pt(165,111),.rightMouseDown))
        }
    }
    private func testScreens() {
        for s in NSScreen.screens {
            let target=item(0);target.representedObject=s
            movePet(target)
            let f=s.visibleFrame
            let origin=pt(f.minX+floor(f.width*0.15),f.minY+floor(f.height*0.25))
            panel.setFrameOrigin(origin);savePlacement()
            let saved=panel.frame
            expect(saved==startupFrame() && panel.screen==s && f.contains(saved),"relaunch origin \(saved) \(startupFrame())")
            screensChanged()
            expect(panel.frame==saved,"screen recheck preserves position")
            home()
            expect(panel.frame==corner(s) && startupFrame()==panel.frame,"home on correct screen")
            print("Display",s.frame.size,"restore",saved,"home",panel.frame)
        }
        var missing=Placement(display:"detached",box:panel.frame,visible:panel.screen!.visibleFrame).value
        remember(missing,"placement");expect(startupFrame()==corner(),"detached display fallback")
        missing["x"]=Double.nan
        expect(Placement(missing)==nil,"malformed coordinate")
        let giant=CGRect(x:-2800,y:-220,width:2280,height:1322)
        let tiny=CGRect(x:100,y:-1100,width:480,height:356)
        let saved=Placement(display:"separate",box:CGRect(x:-865,y:925,width:240,height:180),visible:giant)
        expect(tiny.contains(saved.frame(in:tiny,size:panel.frame.size)),"scaled coordinates inside changed bounds")
        if let s=NSScreen.screens.first {let target=item(0);target.representedObject=s;movePet(target)}
        print("PASS \(NSScreen.screens.count) real screens, saved launch, home, synthetic resize and disconnect")
    }
    private func testPreviewWindow(_ mock:LocalKeyboard) {
        var clock=PreviewClock()
        clock.setSlow(true,at:11);expect(clock.now(13)==12,"slow time")
        clock.setSlow(false,at:13);expect(clock.now(16)==15,"no jump at speed change")
        beginTrial()
        guard let t=trial,let view=t.contentView else{expect(false,"no trial window");return}
        expect(!observing && !mock.listening && t.isVisible && !panel.isVisible,"private trial")
        expect(!t.enable.isHidden && !t.viewingActions && t.done.title=="返回节奏跟随","explains follow opt-in")
        let safe=panel.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
        key(48,t);expect(t.navigation===t.tabs && t.last==nil,"tab selects tabs, no Q")
        key(124,t);expect(t.viewingActions && t.navigation===t.tabs,"right arrow selects actions")
        key(48,t);expect(t.navigation===t.demo,"tab to demo")
        key(49,t);expect(t.typing && pilot.previewTyping,"space starts showcase")
        key(48,t);key(124,t)
        expect(t.slow && trialClock.slow && pilot.previewTyping,"slow preview")
        key(48,t);key(124,t)
        expect(t.navigation===t.scenes[1] && t.viewingActions,"navigate to watch")
        key(36,t)
        expect(pilot.director.preview?.action == .watch && !t.typing && !pilot.previewTyping,"return selects focused action")
        key(48,t,[.shift])
        expect(t.navigation===t.scenes[0] && pilot.director.previewing,"shift-tab moves back, keeps preview")
        key(12,t)
        expect(!t.viewingActions && !trialClock.slow && t.last == .qw && !pilot.director.previewing && t.navigation==nil,"Q interrupts slow watch")
        key(126,t);expect(t.last == .arrows,"arrow works without navigation")
        key(48,t,[.shift]);expect(t.navigation===t.done,"backwards tab from keyboard")
        key(48,t,[.shift]);expect(t.navigation===t.enable,"permission CTA keyboard focus")
        let owner=priorToTrial
        key(36,t)
        expect(permissionGuide?.isVisible==true,"trial opens permissions")
        permissionGuide?.close()
        expect(trial===t && t.isVisible && priorToTrial==owner && !wantsLive && !mock.listening,"cancel keeps exact trial window")
        key(31,t)
        expect(t.last == .op && pilot.recent == .op,"P still works after cancel")
        var resumed=pilot
        let time=trialClock.now(CACurrentMediaTime())
        var landed=false
        for i in 0...30 {
            let state=resumed.step(time+Double(i)/60)
            if state.far.active == .op && state.far.strike>0.72 {landed=true}
        }
        expect(landed,"P lands on the correct side after an arrow and cancelled opt-in")
        for (idx,scene) in t.scenes.enumerated() {
            t.choosePreview(scene)
            expect(t.viewingActions && pilot.director.previewing && t.scenes[idx].playing,"start \(idx)")
            key(idx%2==0 ? 12:31,t)
            expect(!t.viewingActions && !pilot.director.previewing && t.last==(idx%2==0 ? Zone.qw:Zone.op),"interrupt \(idx)")
        }
        func sample(_ action:PreviewAction,_ duration:Double) {
            var p=Pilot();p.set(.trial,at:0);p.show(action,0)
            var state=ActionState()
            for i in 0...Int(duration*60) {state=p.step(Double(i)/60)}
            t.figure.display(state)
        }
        t.appearance=NSAppearance(named:.aqua);t.setSlow(false);t.clearPlayback();key(12,t)
        var typing=Pilot();typing.set(.trial,at:0);typing.tap(.qw,0,manual:true)
        t.figure.display(typing.step(0.20))
        shot(view,"keys")
        t.choosePreview(t.scenes[1]);sample(.watch,1.25)
        shot(view,"watch")
        t.appearance=NSAppearance(named:.darkAqua)
        t.setSlow(true);t.choosePreview(t.scenes[2])
        key(125,t);key(124,t);key(124,t)
        sample(.sing,1.3)
        shot(view,"slow")
        expect(t.navigation===t.scenes[2] && t.scenes[2].playing,"focus on singing")
        for (index,dims) in [(1024,738),(800,600),(520,480),(468,400),(420,360),(800,300),(520,300),(640,400)].enumerated() {
            let r=CGRect(origin:safe.origin,size:CGSize(width:dims.0,height:dims.1))
            t.fit(to:r,center:true)
            expect(r.contains(t.frame),"outside small window \(dims) actual \(t.frame) in \(r)")
            for actions in [false,true] {
                t.showActions(actions)
                let controls=view.subviews.filter{!$0.isHidden && $0 is NSControl}
                for (i,c) in controls.enumerated() {
                    expect(view.bounds.contains(c.frame),"outside \(dims) \(c.frame)")
                    for other in controls.dropFirst(i+1) {
                        expect(!c.frame.insetBy(dx:1,dy:1).intersects(other.frame.insetBy(dx:1,dy:1)),"overlap \(dims) \(c.frame) \(other.frame)")
                    }
                }
                if index==3 || index==5 {
                    if actions {t.choosePreview(t.scenes[1]);sample(.watch,1.1)} else {t.activate(.op);t.figure.display(typing.step(1.2))}
                    shot(view,(index==3 ? "compact-":"wide-")+(actions ? "actions":"keys"))
                }
            }
            print("Window fit",dims,"actual",t.frame.size,"figure",t.figure.bounds.size)
        }
        t.fit(to:safe,center:true)
        t.startTypingDemo()
        setFullScreen(true)
        expect(!t.isVisible && !panel.isVisible && timer==nil && !mock.listening && !t.typing,"fullscreen clears preview")
        setFullScreen(false)
        expect(trial===t && t.isVisible && !panel.isVisible && !pilot.previewTyping,"return to trial only")
        key(12,t);key(53,t)
        expect(trial==nil && panel.isVisible && pilot.mode == .beat && observing,"Escape restores desktop")
        for mode in [Mode.demo,.slow] {
            choose(item(mode.rawValue))
            expect(trial?.typing==true && pilot.mode == .trial && trialClock.slow==(mode == .slow),"isolated demo \(mode)")
            trial?.close()
            expect(pilot.mode == .beat && defaults.initialMode == .beat,"preview not persisted")
        }
        print("PASS \(t.scenes.count) previews, Q/P interruption, keyboard focus, Esc, normal/slow clock, 8 window sizes, cancel and full screen")
    }
    private func testConnection(_ mock:LocalKeyboard) {
        beginTrial()
        trial?.requestMode()
        expect(permissionGuide?.isVisible==true && trial != nil,"private local trial stays until done")
        permissionGuide?.primary.performClick(nil)
        expect(trial?.enable.title.contains("检查")==true,"trial now awaiting permission")
        permissionGuide?.close()
        trial?.close()
        expect(trial==nil && wantsLive && keyboardStatus == .waiting && pilot.mode == .beat && !mock.listening && defaults.initialMode == .live,"deferred permission")
        menuNeedsUpdate(menu)
        expect(menu.items.contains{$0.title.contains("检查输入监控")},"pending permission recovery")
        beginTrial()
        expect(trial?.enable.isHidden==false && trial?.enable.title.contains("检查")==true,"recheck in trial")
        trial?.close()
        selectMedia(item(MediaChoice.video.rawValue))
        expect(mediaLabel=="一直陪看" && pilot.director.scene == .video && pilot.mode == .beat,"forced video")
        menuNeedsUpdate(menu)
        let forced=menu.items.first{$0.title.hasPrefix("媒体互动")}!.submenu!
        expect(!forced.items.contains{$0.title.contains("Apple Music")},"precise music hidden in manual mode")
        for _ in 0..<7 {pilot.plainTap(CACurrentMediaTime())}
        let due=pilot.director.nextReaction
        let taps=pilot.rhythmIndex
        mock.permitted=true;mock.openSucceeds=false
        let now=CACurrentMediaTime()
        var deadlines=[Int]()
        var t=now
        for delay in [2,4,8,16,30,30] {
            let n=mock.attempts
            refreshKeyboard(t,force:true)
            expect(mock.attempts==n+1 && keyboardStatus == .reconnecting && pilot.mode == .beat,"failed open")
            expect(pilot.director.nextReaction==due && pilot.rhythmIndex==taps,"no reset while reconnecting")
            expect(abs(permissionCheck-t-Double(delay))<0.001,"bad retry \(permissionCheck-t)")
            deadlines.append(delay)
            refreshKeyboard(permissionCheck-0.05)
            expect(mock.attempts==n+1,"premature retry")
            t=permissionCheck
        }
        mock.openSucceeds=true;refreshKeyboard(t)
        expect(pilot.mode == .live && keyboardStatus == .connected && mock.listening,"reconnected")
        expect(pilot.director.nextReaction==due && pilot.rhythmIndex==taps,"successful retry keeps context")
        mock.deliver?(.op);expect(pilot.recent == .op,"delivers local region")
        mock.unavailable?()
        expect(wantsLive && pilot.mode == .beat && !mock.listening && keyboardStatus == .reconnecting,"disconnect")
        mock.permitted=false;refreshKeyboard(now,force:true)
        expect(wantsLive && keyboardStatus == .waiting && !mock.listening,"permission revoked")
        choose(item(Mode.beat.rawValue));mock.permitted=true
        refreshKeyboard(now+100)
        expect(!wantsLive && pilot.mode == .beat && !mock.listening,"explicit cancel stops retry")
        askFollow();expect(mock.listening && pilot.mode == .live,"allow")
        for mode in MediaChoice.allCases {
            selectMedia(item(mode.rawValue))
            expect(pilot.mode == .live && mock.listening && mediaChoice==mode && defaults.initialMode == .live,"media preserves follow")
        }
        selectMedia(item(MediaChoice.automatic.rawValue))
        pilot.director.setScene(.video,now);expect(mediaLabel=="自动陪看","automatic label")
        selectMedia(item(MediaChoice.music.rawValue))
        expect(mediaLabel=="一直听歌","manual label")
        beginTrial()
        expect(trial?.enable.isHidden==true && !mock.listening,"no duplicate permission button")
        trial?.close()
        expect(mock.listening && pilot.mode == .live && mediaChoice == .music,"return to simultaneous modes")
        print("PASS local permission states, reconnect \(deadlines), countdown and \(taps) rhythm taps preserved, 4 media preferences")
    }
    private func testPauseAndLid(_ mock:LocalKeyboard) {
        let modes=[Mode.beat,.live]
        let angles=[-1,0,40,75,90,108,120,135]
        var count=0
        for base in [0,40,90,135] {
            sampleHinge(base)
            expect(observing == (base>=72) && mock.listening == observing,"stop input below 72°")
            if base<72 {
                expect(!media.running && !pilot.readyForInput && pilot.director.scene == .quiet,"no background media on closed lid")
                menuNeedsUpdate(menu)
                expect(menu.items.contains{$0.title.contains("打开至 108°")},"visible recovery")
                expect(mediaLabel=="休息中","closed caption")
                if base==0 {shot(pet,"closed",0x393a44,2)}
            }
            toggle()
            expect(defaults.initialMode == .rest && pet.still && pilot.mode == .rest,"paused")
            if base==0 {shot(pet,"paused",0x393a44,2)}
            for f in modes {
                choose(item(f.rawValue))
                for m in MediaChoice.allCases {
                    selectMedia(item(m.rawValue))
                    for angle in angles {
                        adjustAngle(item(angle))
                        expect(pilot.angle==CGFloat(base) && pilot.mode == .rest && pet.still && timer==nil,"pause and angle \(base) \(angle)")
                        expect(defaults.initialMode == .rest && !observing && !mock.listening && !media.running,"remain inactive")
                        expect(wantsLive == (f == .live) && mediaChoice==m,"independent choices")
                        count+=1
                    }
                }
            }
            togglePointer();toggleLight();toggleLogo()
            expect(timer==nil && !mock.listening && pet.still,"appearance paused")
            togglePointer();toggleLight();toggleLogo()
            menuNeedsUpdate(menu)
            expect(menu.items.first{$0.title=="继续动作"}?.state == .off,"resume is a command")
            beginTrial()
            expect(trial?.enable.isHidden==true && trial?.status.stringValue.contains("暂停")==true,"paused preview hint")
            trial?.activate(.qw);trial?.close()
            expect(pilot.angle==CGFloat(base) && pilot.mode == .rest && !observing,"preview preserves pause")
            setFullScreen(true);sleep();wake()
            expect(blocked && timer==nil && !panel.isVisible && !observing,"sleep during full screen")
            setFullScreen(false)
            expect(pilot.angle==CGFloat(base) && pilot.mode == .rest && timer==nil && panel.isVisible,"restore without unpausing")
            toggle()
            expect(pilot.targetAngle==135 && mediaChoice == .off && wantsLive && !defaults.bool(forKey:"paused"),"apply changes on resume")
            sampleHinge(135)
            expect(pilot.mode == .live && mock.listening,"restore listening")
        }
        sampleHinge(40);previewActions()
        expect(trial?.status.stringValue.contains("休息")==true && pilot.angle==108,"closed preview temporarily opens")
        trial?.close()
        expect(pilot.angle==40 && !observing && !mock.listening,"restore closed hinge")
        openComputer();expect(pilot.targetAngle==108 && !followLid,"direct open")
        sampleHinge(108)
        expect(observing && mock.listening,"resume after open")
        setFullScreen(true);expect(!mock.listening && !observing && timer==nil,"stop on full screen")
        setFullScreen(false);expect(mock.listening && observing,"return live after full screen")
        print("PASS \(count) combinations of paused hinge, follow, media, angle. Low hinge, full screen, sleep and warm resume")
    }
    func runInteractionChecks() {
        precondition(test && zones is LocalKeyboard)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.42) { [self] in
            let mock=zones as! LocalKeyboard
            print("Interaction tests. Isolated keyboard, permissions and preferences.")
            testPreferenceRoundTrip()
            testPermissionSetup(mock)
            testMenuDiscovery()
            testScreens()
            testPreviewWindow(mock)
            testConnection(mock)
            testPauseAndLid(mock)
            print("PASS all local interaction checks. No TCC requests or personal settings changed.")
            fflush(stdout)
            quit()
        }
    }
}

extension Desktop {
    static var sessionFixture:URL {URL(fileURLWithPath:".build/Tests/isolated-session-050.plist")}
    var usesTestPreferences:Bool {
        test && CommandLine.arguments.contains{["--interaction-test","--save-session","--restore-session"].contains($0)}
    }
    func runSessionCheck() {
        precondition(test && zones is LocalKeyboard)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.40) { [self] in
            guard let screen=NSScreen.screens.last else {exit(10)}
            let area=screen.visibleFrame
            let position=pt(area.minX+57,area.minY+82)
            let mock=zones as! LocalKeyboard
            do {
                if CommandLine.arguments.contains("--save-session") {
                    expect(wantsLive && pilot.mode == .beat && keyboardStatus == .waiting && !mock.listening,"isolated first launch")
                    expect(permissionGuide?.isVisible==true,"new process has a welcome window")
                    permissionGuide?.done.performClick(nil)
                    mock.permitted=true
                    askFollow();selectMedia(item(MediaChoice.video.rawValue))
                    sampleHinge(40);toggle()
                    adjustAngle(item(120))
                    togglePointer();toggleLight();toggleLogo();pin()
                    resizePet(item(300))
                    let to=item(0);to.representedObject=screen;movePet(to)
                    panel.setFrameOrigin(position);savePlacement()
                    previewActions();trial?.startTypingDemo();trial?.close()
                    expect(pilot.mode == .rest && !mock.listening,"before writing temporary preferences")
                    try defaults.fixture().write(to:Self.sessionFixture,options:.atomic)
                    print("PASS saved isolated session from pid",getpid(),"screen",screen.frame.size,"frame",panel.frame,"paused angle",pilot.angle,"future target",preset)
                } else {
                    expect(defaults.bool(forKey:"permissionGuideSeen") && welcomePending && permissionGuide==nil,"lost connection recovery deferred while paused")
                    expect(panel.frame.origin==position && panel.screen==screen && panel.frame.width==300,"restore position \(panel.frame)")
                    expect(pilot.mode == .rest && pet.still && !observing && timer==nil && !mock.listening,"relaunch retains pause")
                    expect(pilot.angle==40 && preset==120 && !followLid,"paused angle vs new angle")
                    expect(!pinned && !pet.logoLights && !pet.keyLights && !mouseEnabled,"appearance and pointer")
                    expect(wantsLive && mediaChoice == .video && previous == .live,"follow and media")
                    print("PASS loaded isolated session from pid",getpid(),"screen",screen.frame.size,"frame",panel.frame,"paused angle",pilot.angle,"future target",preset)
                    toggle()
                    expect(pilot.targetAngle==120,"new angle applies only on resume")
                    sampleHinge(120)
                    presentWelcomeIfNeeded()
                    expect(permissionGuide?.inputState == .recovery && !welcomePending,"lost access shown once after resume")
                    permissionGuide?.done.performClick(nil)
                    presentWelcomeIfNeeded()
                    expect(permissionGuide==nil && !defaults.needsWelcome(inputAllowed:false),"no nag after skip")
                    expect(keyboardStatus == .waiting && pilot.mode == .beat && pilot.director.scene == .video,"pending follow with video")
                    mock.permitted=true;refreshKeyboard(CACurrentMediaTime(),force:true)
                    expect(keyboardStatus == .connected && pilot.mode == .live && mock.listening,"resume with permission")
                    expect(!keyboardSummary.contains("鼠标") && !pet.hintText.contains("鼠标"),"live without mouse")
                    print("PASS resume, follow reconnection, appearance, mouse off and media survived full process restart")
                }
            } catch {print("FAIL isolated session",error);exit(10)}
            fflush(stdout)
            quit()
        }
    }
    private func testPreferenceRoundTrip() {
        // Round-trip the same property-list representation used on disk.
        var groups=0
        for original in [Mode.demo,.slow,.beat,.live] {
            for m in MediaChoice.allCases {
                let copy=PetPreferences(isolated:true)
                copy.set(String(original.rawValue),forKey:"mode")
                copy.set(original == .live,forKey:"askedToFollow")
                copy.set(m.rawValue,forKey:"mediaChoice")
                let new=PetPreferences(isolated:true)
                try! new.loadFixture(copy.fixture())
                let after=original == .live ? Mode.live:.beat
                expect(new.initialMode==after && new.resumeMode==after,"legacy \(original) to \(after)")
                expect(MediaChoice(rawValue:new.integer(forKey:"mediaChoice"))==m,"legacy media \(m)")
                groups+=1
            }
        }
        print("PASS",groups,"legacy mode x media property-list round trips")
    }
}
