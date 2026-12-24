import AppKit
import QuartzCore

extension Desktop {
    func runTest() {
        if CommandLine.arguments.contains("--interaction-test") {runInteractionChecks();return}
        if usesTestPreferences {runSessionCheck();return}
        func require(_ ok:Bool,_ what:String) {
            if !ok {print("FAIL",what);exit(6)}
        }
        func preview(_ name:String,_ bg:Int,_ view:NSView?=nil,scale:CGFloat=2) {
            let v=view ?? targetView
            v.layoutSubtreeIfNeeded()
            v.displayIfNeeded()
            let box=v.bounds
            let pic=drawScene(box,scale:scale,background:bg){c in
                c.translateBy(x:0,y:box.height);c.scaleBy(x:1,y:-1)
                v.layer!.render(in:c)
            }
            exportPNG(pic,".build/Tests/"+name+".png")
        }
        func local(_ p:CGPoint,_ type:NSEvent.EventType,_ count:Int=1)->NSEvent {
            NSEvent.mouseEvent(with:type,location:p,modifierFlags:[],timestamp:CACurrentMediaTime(),windowNumber:self.panel.windowNumber,context:nil,eventNumber:2,clickCount:count,pressure:1)!
        }
        func simulatedPress(_ k:UInt16,_ w:TrialWindow) {
            let e=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:CACurrentMediaTime(),windowNumber:w.windowNumber,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:k)!
            w.sendEvent(e)
        }
        func after(_ delay:Double,_ body:@escaping ()->Void) {
            DispatchQueue.main.asyncAfter(deadline:.now()+delay,execute:body)
        }
        if CommandLine.arguments.contains("--soak") {practice();return}
        if CommandLine.arguments.contains("--gesture-test") {
            switchTo(.beat)
            followLid=false;preset=108
            func onPanel(_ point:CGPoint,_ angle:CGFloat=108)->CGPoint {
                let fit=Fold(degrees:angle).fit
                let w=self.panel.frame.width,h=self.panel.frame.height
                return pt(w*((1-fit)+(point.x-stage.minX)*fit/stage.width),
                          h*((1-fit)*0.4+(stage.maxY-point.y)*fit/stage.height))
            }
            func testMenu(_ choice:MediaChoice,_ want:MediaScene) {
                let item=NSMenuItem();item.tag=choice.rawValue
                self.selectMedia(item)
                require(self.pilot.director.scene==want && self.pilot.mode == .beat,"media \(choice)")
            }
            func click(_ point:CGPoint,_ count:Int=1){
                self.pet.mouseDown(with:local(point,.leftMouseDown,count))
                self.pet.mouseUp(with:local(point,.leftMouseUp,count))
            }
            after(0.5) { [self] in
                for width in [180,240,300,360,240] {
                    let item=NSMenuItem();item.tag=width;resizePet(item)
                    pet.layoutSubtreeIfNeeded();pet.display(ActionState())
                    for (point,expected) in [(pt(922,225),PetPart.head),(pt(1105,360),.headphone),(pt(815,570),.belly),(pt(666,828),.other),(pt(332,645),.logo)] {
                        let hit=pet.partAt(onPanel(point))
                        require(hit==expected,"part \(point) \(width) expect \(expected) got \(hit)")
                    }
                    for (bearing,eye,cup) in [(Bearing.desk,pt(907,358),pt(1096,380)),
                                               (.threeQuarter,pt(190,316),pt(418,350)),
                                               (.profile,pt(137,905),pt(342,949)),
                                               (.toward,pt(294,937),pt(474,952)),
                                               (.half,pt(332,304),pt(480,328)),
                                               (.front,pt(841,928),pt(1134,943))] {
                        var s=ActionState();s.face.bearing=bearing
                        pet.display(s)
                        require(pet.partAt(onPanel(eye.applying(bearing.toStage))) == .head,"head hit \(bearing) at \(width)")
                        require(pet.partAt(onPanel(cup.applying(bearing.toStage))) == .headphone,"ear hit \(bearing) at \(width)")
                        if width == 240 {preview("angle-\(bearing)",0xeff3fb,pet)}
                    }
                    for lift:CGFloat in [0,0.51,1,0.51,0] {
                        var s=ActionState();s.face.earRelease=lift
                        pet.display(s)
                        let cup=pt(1008,390).applying(s.face.unseat)
                        require(pet.partAt(onPanel(cup)) == .headphone,"moving cup hit at \(lift), \(width)")
                        let released=pet.partAt(onPanel(pt(1008,390))) != .headphone
                        require(released == (lift>0),"headphone contact did not follow lift at \(lift), \(width)")
                    }
                    if width == 360 {
                        var demo=Pilot();demo.set(.trial,at:0);demo.show(.headset,0)
                        let start=demo.director.preview!.cue!.started
                        for tick in 0...Int((start+0.91)*60) {_=demo.step(Double(tick)/60)}
                        let raised=demo.step(start+0.91)
                        require(raised.face.earRelease>0.97,"missing headset lift")
                        pet.display(raised)
                        preview("desktopHeadset",0xfaf8f5,pet,scale:4)
                    }
                    for cel in LaughCel.allCases {
                        var s=ActionState()
                        s.laugh=LaughSample(cel:cel,angle:0.01,lift:1)
                        pet.display(s)
                        require(pet.singleFoldPose,"extra layers at \(cel) \(width)")
                        if width == 240 {preview("laugh-\(cel)",0xeff3fb,pet)}
                        if cel == .doubled {
                            require(pet.partAt(onPanel(pt(982,563))) == .headphone,"lowered ear \(width)")
                            require(pet.partAt(onPanel(pt(786,488))) == .head,"lowered head \(width)")
                            require(pet.partAt(onPanel(pt(654,808))) == .other,"desk masks belly \(width)")
                        }
                    }
                    pet.display(ActionState())
                    require(pet.singleFoldPose,"laugh layers remained over typing hands")
                    for amount:CGFloat in [0.08,0.45,0.72,0.888,0.900,0.909,0.91,0.92,0.96,1,0.90,0.42] {
                        var s=ActionState();s.acting.pose = .crossed
                        s.acting.progress=amount
                        pet.display(s)
                        require(pet.singleFoldPose,"duplicate fold arms at \(width) / \(amount)")
                        if amount==1 {preview("desktopFold\(width)",0x292734,pet)}
                    }
                    for direction:CGFloat in [1,-1] {
                        for step in 0...14 {
                            let u=direction>0 ? CGFloat(step)/14:1-CGFloat(step)/14
                            var s=ActionState()
                            s.acting.pose=u<0.5 ? .crossed:.belly
                            s.acting.chestMix=ease(u)
                            s.acting.progress=1-0.28*sin(.pi*u)
                            pet.display(s)
                            require(pet.singleFoldPose,"duplicate chest pose \(width) / \(u)")
                        }
                    }
                    pet.display(ActionState())
                    require(pet.singleFoldPose,"fold layers remained after returning to keyboard")
                    for degrees in [0,40,75,90,108,120,130,135] {
                        var s=ActionState();s.fold=Fold(degrees:CGFloat(degrees))
                        pet.display(s)
                        let point=onPanel(lampCenter.applying(s.fold.plane),s.fold.degrees)
                        let hit=pet.partAt(point)
                        require(degrees==135 ? hit != .logo:hit == .logo,"projected logo \(degrees) \(point) got \(hit)")
                    }
                }
                print("PASS projected headset and face in six views, twelve laugh cels and keyboard recovery")
                print("PASS single visible arm pair through entering, laughing, recrossing and releasing at 180, 240, 300 and 360 pt")
                print("PASS touch regions and projected lamp at 8 hinge angles and all sizes")
                pet.display(ActionState())
                testMenu(.music,.music);testMenu(.video,.video)
                setFullScreen(true)
                require(timer==nil && !panel.isVisible && !media.running && !signals.running,"hidden system stop")
                setFullScreen(false)
                require(pilot.director.scene == .video && pilot.director.nextReaction-CACurrentMediaTime()>24.6,"watch restarts fresh")
                testMenu(.off,.quiet);testMenu(.automatic,.quiet)
                let pause=NSMenuItem();pause.tag=Mode.rest.rawValue
                choose(pause);menuNeedsUpdate(menu)
                require(pilot.mode == .rest && menu.items.contains{$0.title=="继续动作"},"pause menu")
                choose(pause);require(pilot.mode == .beat,"resume last mode from menu")
                sleep();wake()
                require(pilot.director.nowPlaying == .wake,"fresh wake")
                print("PASS menu, forced media, screen priority and fresh wake")
                click(onPanel(pt(815,570)))
                after(NSEvent.doubleClickInterval+0.09) { [self] in
                    require(pilot.director.nowPlaying == .tickle,"belly single tap")
                    click(onPanel(pt(815,570)))
                    after(NSEvent.doubleClickInterval+0.07) { [self] in
                        require(pilot.director.nowPlaying == .guardBelly,"second belly tap")
                        let box=panel.frame
                        let point=onPanel(pt(332,645))
                        let dest=NSScreen.screens.first(where:{$0 != panel.screen}) ?? NSScreen.screens.first!
                        pet.mouseDown(with:local(point,.leftMouseDown))
                        pet.mouseDragged(with:local(point+pt(2,2),.leftMouseDragged))
                        require(!pilot.director.dragged && panel.frame==box,"drag threshold")
                        let target=pt(dest.visibleFrame.midX-box.width/2,dest.visibleFrame.midY-box.height/2)
                        pet.mouseDragged(with:local(point+target-box.origin,.leftMouseDragged))
                        require(pilot.director.dragged && abs(panel.frame.minX-target.x)<1.1 && abs(panel.frame.minY-target.y)<1.1,"real cross-display drag target \(target), \(panel.frame)")
                        after(0.56) { [self] in
                            let checkFrame=panel.frame
                            preview("desktopGrab",0x262637)
                            require(pilot.director.progress>0.99 && pilot.director.position == .lifted,"lift")
                            let edge=pt(dest.visibleFrame.maxX-point.x-14,dest.visibleFrame.minY-15)
                            pet.mouseDragged(with:local(point+edge-checkFrame.origin,.leftMouseDragged))
                            pet.mouseUp(with:local(point,.leftMouseUp))
                            print("DROP",dest.visibleFrame,panel.frame,checkFrame,"dragging",pilot.director.dragged,"trial",trial != nil)
                            require(dest.visibleFrame.insetBy(dx:-1,dy:-1).contains(panel.frame) && !pilot.director.dragged && trial==nil,"edge drag constrained")
                            let finalFrame=panel.frame
                            after(0.75) { [self] in
                                require(pilot.director.nowPlaying == .adjust && panel.frame==finalFrame,"settle without drift/stray tap")
                                print("PASS single, repeated, threshold, drag across screens, clamp, no phantom key")
                                home()
                                click(point);click(point,2)
                                require(trial != nil && pilot.mode == .trial,"double trial")
                                trial?.close()
                                after(NSEvent.doubleClickInterval+0.1) { [self] in
                                    require(pilot.mode == .beat && pilot.director.current==nil,"cancel delayed tap")
                                    print("PASS double click wins over pending single")
                                    quit()
                                }
                            }
                        }
                    }
                }
            }
            return
        }
        if CommandLine.arguments.contains("--screen") {
            let start=CACurrentMediaTime()
            showPermissions()
            guard let guide=permissionGuide,guide.isVisible,guide.polling else{require(false,"guide at start");return}
            var transitions=[Bool]()
            let original=panel.frame
            fullScreen.begin { [self] hidden in
                setFullScreen(hidden)
                print(String(format:"%5.2f",CACurrentMediaTime()-start),"hidden",hidden,"visible",panel.isVisible,"timers",timer != nil)
                fflush(stdout)
                require(hidden != panel.isVisible && hidden==(timer==nil) && !zones.listening,"native visibility")
                require(hidden != guide.isVisible && hidden != guide.polling && guide===permissionGuide,"permission panel visibility")
                transitions.append(hidden)
            }
            after(9.6) { [self] in
                require(transitions==[true,false,true,false] && !blocked,"native and other-display fullscreen \(transitions)")
                require(panel.isVisible && panel.frame==original,"restore original position")
                print("PASS desktop and permission guide, native + borderless full-screen on actual displays, no zoomed false positive.")
                quit()
            }
            return
        }
        if CommandLine.arguments.contains("--measure") {
            // Measure this app's local scripted mode. No keyboard observer.
            panel.level = .normal
            panel.orderBack(nil)
            if let item=tray {NSStatusBar.system.removeStatusItem(item);tray=nil}
            after(0.45) { [self] in
                let start=clock(),time=CACurrentMediaTime(),first=pet.changes
                after(8.0) { [self] in
                    let cpu=Double(clock()-start)/Double(CLOCKS_PER_SEC)
                    let elapsed=CACurrentMediaTime()-time
                    print("Demo mean CPU",100*cpu/elapsed,"seconds",elapsed,"fps",Double(pet.changes-first)/elapsed,"cel hits",pet.cacheHits,"draws",pet.handDraws)
                    switchTo(.beat)
                    let next=clock(),nk=pet.changes
                    after(3.0) { [self] in
                        let spent=Double(clock()-next)/Double(CLOCKS_PER_SEC)
                        print("Idle mean CPU",100*spent/3,"frames",pet.changes-nk)
                        let rapidStart=clock(),rapidTime=CACurrentMediaTime(),initialCount=pet.changes
                        let oldHits=pet.cacheHits,oldDraws=pet.handDraws
                        var n=0
                        let rapid=Timer(timeInterval:1.0/12,repeats:true){[self] token in
                            let stamp=CACurrentMediaTime()
                            pilot.tap(Zone.allCases[(5*n)%16],stamp)
                            wantFrame()
                            n+=1
                            if n==60 {
                                token.invalidate()
                                let d=stamp-rapidTime
                                print("Rapid typing (simulated) mean CPU",100*Double(clock()-rapidStart)/Double(CLOCKS_PER_SEC)/d,"fps",Double(pet.changes-initialCount)/d,"cel hits",pet.cacheHits-oldHits,"draws",pet.handDraws-oldDraws)
                                quit()
                            }
                        }
                        RunLoop.main.add(rapid,forMode:.common)
                    }
                }
            }
            return
        }
        after(0.62) { [self] in
            print("Desktop",panel.frame,"screens",NSScreen.screens.count,"frames",pet.changes,"hinge",sensed ?? -1)
            require(panel.isVisible && !panel.ignoresMouseEvents && !panel.isOpaque && !panel.canBecomeKey,"non-activating pet")
            print("Cache hits",pet.cacheHits,"fallback drawings",pet.handDraws)
            require(pet.hasAtlas && pet.cacheHits>=1,"gesture atlas")
            require(pet.changes>4 && !zones.listening,"demo without global input")
            menuNeedsUpdate(menu)
            require(menu.items.contains{$0.title.contains("退出")} && !menu.items.contains{$0.title.contains("穿透")} && menu.items.contains{$0.title.contains("试按")},"menu")
            require(tray?.button?.image != nil,"menu bar")
            preview("desktopMove",0x2b2b3b)
            switchTo(.rest)
            require(pet.still && timer==nil,"pause at original")
            preview("desktopStill",0xf4f3fb)
            let it=NSMenuItem()
            for width in [180,240,300,360,240] {
                it.tag=width;resizePet(it);pet.layoutSubtreeIfNeeded()
                require(pet.bounds.size==panel.frame.size && panel.frame.width==CGFloat(width),"resize \(width)")
            }
            require([0,240,280,360,480,640].map(Desktop.preferredSize)==[240,240,300,360,360,360],"size migration")
            toggleLogo();require(!pet.logoLights,"logo light independent");toggleLogo()
            pin();pin();require(panel.level == .floating,"pin")
            if let monitor=NSScreen.screens.first {it.representedObject=monitor;movePet(it)}
            home();toggle()
            require(pilot.mode == .demo,"resume")
            let savedBox=panel.frame
            require(!panel.collectionBehavior.contains(.fullScreenAuxiliary),"do not join full-screen")
            let screenRect=CGRect(x:1440,y:-45,width:1700,height:1000)
            func covers(_ rect:CGRect,_ pid:pid_t=99991)->Bool {FullScreenWindow(rect:rect,layer:0,alpha:1,owner:pid).covers(screenRect,excluding:getpid())}
            require(covers(screenRect) && !covers(screenRect.insetBy(dx:0,dy:13)) && !covers(screenRect,getpid()),"second display fullscreen vs zoomed")
            setFullScreen(true)
            require(!panel.isVisible && !zones.listening && timer==nil,"hide panel, release local input")
            let oldFrameCount=pet.changes;step();wantFrame();showIfAllowed()
            require(pet.changes==oldFrameCount && timer==nil && !panel.isVisible,"no drawing or reopening when hidden")
            setFullScreen(false)
            require(panel.frame==savedBox && panel.isVisible && pilot.mode == .demo && timer != nil,"fullscreen restore")
            toggle();setFullScreen(true);sleep();wake()
            require(!panel.isVisible && !zones.listening && timer==nil,"remain hidden after wake")
            setFullScreen(false)
            require(panel.isVisible && pilot.mode == .rest && timer==nil,"user pause preserved")
            toggle()
            let center=pt(150,123)
            pet.mouseDown(with:local(center,.leftMouseDown,2));pet.mouseUp(with:local(center,.leftMouseUp,2))
            require(trial != nil && pilot.mode == .trial && !panel.isVisible && !zones.listening,"double-click trial")
            let t=trial!
            simulatedPress(12,t)
            require(pilot.recent == .qw && pilot.nearStrike.key == .qw && t.label.stringValue.hasPrefix("左手") && t.keys[0].hot && t.keys[0].active,"Q maps to upper left")
            after(0.21) { [self] in
                preview("desktopTrial",0xf9f9f9,t.contentView!,scale:1.5)
                preview("desktopQ",0x252438)
                let codes:[UInt16]=[12,15,16,31,0,3,4,37,6,9,45,43,49,36,51,126]
                for (z,k) in zip(Zone.allCases,codes) {
                    if let down=CGEvent(keyboardEventSource:nil,virtualKey:k,keyDown:true),
                       let up=CGEvent(keyboardEventSource:nil,virtualKey:k,keyDown:false) {
                        require(RegionInput.position(of:down)==z && RegionInput.position(of:up)==nil,"local decoder")
                    } else {require(false,"local event construction")}
                    simulatedPress(k,t)
                    require(pilot.recent==z && t.last==z && t.keys[z.rawValue].hot,"zone \(z.name)")
                    let near:[UInt16]=[12,15,0,3,6,9,49]
                    require(t.label.stringValue.hasPrefix(near.contains(k) ? "左手":"右手"),"anatomical hand, physical code \(k)")
                }
                t.showActions(true)
                require(Set(t.scenes.map(\.actionKind))==Set(PreviewAction.allCases) && t.keys.allSatisfy{$0.isHidden},"action palette")
                t.choosePreview(t.scenes[2])
                require(pilot.director.preview?.action == .sing && t.scenes[2].playing,"manual singing")
                var demo=Pilot();demo.set(.trial,at:0);demo.show(.sing,0)
                for i in 0...64 {t.figure.display(demo.step(Double(i)/48))}
                preview("desktopActs",0xf9f9f9,t.contentView!,scale:1.5)
                simulatedPress(12,t)
                require(!t.viewingActions && !pilot.director.previewing && pilot.recent == .qw,"first key interrupts")
                for (code,key) in [(UInt16(12),Zone.qw),(31,.op)] {
                    let watch=t.scenes.first{$0.actionKind == .watch}!
                    t.choosePreview(watch)
                    require(watch.playing && pilot.director.preview?.action == .watch,"watch preview")
                    var scene=Pilot();scene.set(.trial,at:0);scene.show(.watch,0)
                    for i in 0...50 {t.figure.display(scene.step(Double(i)/48))}
                    require(t.figure.singleFoldPose,"watch preview is a single pose")
                    preview("desktopWatchTrial",0xf9f9f9,t.contentView!,scale:1.5)
                    simulatedPress(code,t)
                    require(!t.viewingActions && !pilot.director.previewing && pilot.recent==key,"preview releases to \(key)")
                }
                for _ in 0..<8 {
                    t.showActions(true);t.contentView!.displayIfNeeded()
                    t.showActions(false);t.contentView!.displayIfNeeded()
                }
                print("PASS folded preview, Q and P in the trial window and 8 tab cycles")
                t.clicked(t.keys[8])
                require(pilot.recent == .zc,"on-screen press")
                require(!zones.listening && t.keys.count==16,"local-only trial")
                simulatedPress(53,t)
                require(trial==nil && panel.isVisible && pilot.mode == .demo,"close and restore")
                togglePointer();require(!mouseEnabled,"pointer preference");togglePointer()
                toggleLight();require(!pet.keyLights,"light preference");toggleLight()
                switchTo(.live)
                require(!zones.listening && pilot.mode == .beat,"no permission fallback")
                switchTo(.demo)
                let hd=NSMenuItem();hd.tag=0;adjustAngle(hd)
                after(1.12) { [self] in
                    require(pilot.angle<3,"manual lid")
                    preview("desktopClosed",0x30303a)
                    hd.tag=135;adjustAngle(hd)
                    after(1.25) { [self] in
                        require(pilot.angle>132,"open lid")
                        preview("desktopOpen",0x33313f)
                        hd.tag=108;adjustAngle(hd)
                        sleep();require(timer==nil && !zones.listening,"sleep")
                        wake();require(timer != nil,"wake")
                        switchTo(.slow);toggle()
                        require(pet.still && pilot.mode == .rest,"freeze")
                        let spot=pet.pausePoint
                        pet.mouseMoved(with:local(spot,.mouseMoved))
                        preview("desktopControls",0x2c3949)
                        for mode in [Mode.slow,.rest] {
                            pet.mouseDown(with:local(spot,.leftMouseDown));pet.mouseUp(with:local(spot,.leftMouseUp))
                            require(pilot.mode==mode,"hover button \(mode)")
                        }
                        let exitPoint=pet.quitPoint
                        pet.mouseMoved(with:local(exitPoint,.mouseMoved))
                        print("PASS CG key-down decoding + local key events for all 16 regions, keyboard trial, menu, window levels, sizes, lid, wake and pause. No global input. Checking exit.")
                        pet.mouseDown(with:local(exitPoint,.leftMouseDown));pet.mouseUp(with:local(exitPoint,.leftMouseUp))
                        after(0.4){print("FAIL exit");exit(7)}
                    }
                }
            }
        }
    }
}
