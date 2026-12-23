import AppKit
import QuartzCore

extension Desktop {
    func testPermissionSetup(_ mock:LocalKeyboard) {
        guard let access=permissions as? LocalPermissions,let guide=permissionGuide,let view=guide.contentView else {
            expect(false,"fresh installation should present permission guide");return
        }
        func chooseItem(_ i:Int)->NSMenuItem {let it=NSMenuItem();it.tag=i;return it}
        let clean=PetPreferences(isolated:true)
        expect(clean.initialMode == .live && clean.needsWelcome(inputAllowed:false),"fresh preference")
        expect(clean.needsWelcome(inputAllowed:true),"first install with access still explains music")
        clean.set(false,forKey:"askedToFollow")
        expect(clean.resumeMode == .beat && !clean.needsWelcome(inputAllowed:false),"explicit legacy opt out is quiet")
        clean.set(true,forKey:"askedToFollow")
        expect(clean.resumeMode == .live && !clean.needsWelcome(inputAllowed:true),"authorized upgrade remains quiet")
        expect(clean.needsWelcome(inputAllowed:false),"upgrade can help after permission loss")
        expect(wantsLive && keyboardStatus == .waiting && pilot.mode == .beat && !mock.listening,"beat fallback without permission")
        expect(guide.isVisible && guide.polling && guide.inputState == .missing,"guide visible at first launch")
        expect(access.panes.isEmpty && access.requested==0 && access.askedMusic==0 && access.launched==0,"launch is passive")
        menuNeedsUpdate(menu)
        let follow=menu.items.first{$0.title=="跟随设置"}!.submenu!
        expect(follow.items.contains{$0.title.hasPrefix("按键区跟打") && $0.state == .on},"zones selected by default")
        expect(follow.items.contains{$0.title=="只跟打字节奏" && $0.state == .off},"fallback is not a preference")
        expect(defaults.bool(forKey:"permissionGuideSeen"),"first presentation is recorded")
        let restarted=PetPreferences(isolated:true)
        try! restarted.loadFixture(defaults.fixture())
        expect(restarted.initialMode == .live && !restarted.needsWelcome(inputAllowed:false),"no prompt on relaunch")
        let safe=panel.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
        guide.appearance=NSAppearance(named:.aqua)
        shot(view,"setup",0xfafafc,2)
        guide.appearance=NSAppearance(named:.darkAqua)
        shot(view,"setup-dark",0x252529,2)
        guide.appearance=NSAppearance(named:.aqua)
        setFullScreen(true)
        expect(!guide.isVisible && !guide.polling && !observing && !mock.listening,"no guide in fullscreen")
        showPermissions()
        expect(!guide.isVisible,"cannot force guide into fullscreen")
        setFullScreen(false)
        expect(permissionGuide===guide && guide.isVisible && guide.polling,"restore just one guide")
        showPermissions();expect(permissionGuide===guide,"single guide instance")
        guide.done.performClick(nil)
        expect(permissionGuide==nil && !guide.polling && wantsLive && !mock.listening,"skip does not change mode")
        showIfAllowed()
        expect(permissionGuide==nil && access.requested==0,"not nagging after skip")
        welcomePending=true
        setFullScreen(true);presentWelcomeIfNeeded()
        expect(permissionGuide==nil && welcomePending,"defer while blocked")
        setFullScreen(false)
        guard let setup=permissionGuide,let surface=setup.contentView else{expect(false,"deferred welcome");return}
        setup.appearance=NSAppearance(named:.aqua)
        access.accessible=false
        setup.primary.performClick(nil)
        expect(access.requested==1 && access.panes==[.keyboard] && setup.inputState == .manual,"manual fallback for a failed settings URL")
        access.accessible=true
        setup.primary.performClick(nil)
        expect(access.requested==1 && access.panes==[.keyboard,.keyboard] && setup.inputState == .waiting,"never spam system requests")
        expect(wantsLive && pilot.mode == .beat && !mock.listening,"declining keeps fallback")
        shot(surface,"setup-wait",0xfafafc,2)
        func checkBounds(_ parent:NSView) {
            let buttons=parent.subviews.compactMap{$0 as? NSButton}.filter{!$0.isHidden}
            for (i,b) in buttons.enumerated() {
                expect(parent.bounds.insetBy(dx:-1,dy:-1).contains(b.frame),"button outside \(b.title) \(b.frame) \(parent.bounds)")
                for other in buttons.dropFirst(i+1) {
                    expect(!b.frame.intersects(other.frame),"overlap \(b.title) \(other.title)")
                }
            }
            for child in parent.subviews where !child.isHidden {
                if let scroll=child as? NSScrollView,let doc=scroll.documentView {checkBounds(doc)}
                if let label=child as? NSTextField, label.maximumNumberOfLines==1 {
                    expect(label.intrinsicContentSize.width <= label.frame.width+1,"text clipped \(label.stringValue) \(label.intrinsicContentSize.width) > \(label.frame.width)")
                }
            }
        }
        for dims in [(1024,738),(680,540),(520,470),(465,400),(420,371),(390,345),(360,300)] {
            let area=CGRect(origin:safe.origin,size:CGSize(width:dims.0,height:dims.1))
            setup.fit(to:area,center:true)
            expect(area.contains(setup.frame),"permission guide fits \(dims)")
            checkBounds(surface)
            if dims.0==420 {shot(surface,"setup-small",0xfafafc,2)}
        }
        setup.fit(to:safe,center:true)
        mock.permitted=true
        mock.openSucceeds=false
        setup.check.performClick(nil)
        expect(keyboardStatus == .reconnecting && setup.inputState == .reconnecting && !mock.listening,"TCC is not a connection")
        mock.openSucceeds=true
        setup.primary.performClick(nil)
        expect(mock.listening && keyboardStatus == .connected && pilot.mode == .live && setup.inputState == .connected,"retry success")
        shot(surface,"setup-connected",0xfafafc,2)
        toggle()
        expect(!observing && !mock.listening && setup.inputState == .ready && setup.musicState == .unavailable,"paused guide")
        setup.poll?()
        expect(!mock.listening && pilot.mode == .rest,"polling never unpauses")
        toggle()
        expect(mock.listening && setup.inputState == .connected,"reconnect after pause")
        mock.permitted=false
        setup.poll?()
        expect(!mock.listening && keyboardStatus == .waiting && pilot.mode == .beat,"revocation detected")
        mock.permitted=true
        applicationDidBecomeActive(Notification(name:NSApplication.didBecomeActiveNotification))
        expect(mock.listening && pilot.mode == .live,"returning from settings connects automatically")
        expect(access.askedMusic==0 && setup.musicState == .launch,"music optional")
        access.allowLaunch=false
        setup.music.performClick(nil)
        expect(access.launched==1 && access.askedMusic==0 && setup.musicState == .manual,"failed Music launch never requests access")
        access.allowLaunch=true
        setup.music.performClick(nil)
        expect(setup.musicState == .launch && access.launched==1,"manual retry only checks state")
        setup.music.performClick(nil)
        expect(access.launched==2 && access.askedMusic==0 && setup.musicState == .request,"launch and authorization are separate")
        setup.music.performClick(nil)
        expect(access.askedMusic==1 && !media.useMusicState && setup.musicState == .failed,"automation declined")
        setup.music.performClick(nil)
        expect(access.panes.last == .automation && !media.useMusicState,"settings recovery")
        access.grantMusic=true
        setup.retry.performClick(nil)
        expect(access.askedMusic==2 && media.useMusicState && setup.musicState == .connected,"automation success")
        setup.music.performClick(nil)
        expect(!media.useMusicState && !defaults.bool(forKey:"readMusic") && mock.listening,"turning off Music never disconnects typing")
        selectMedia(chooseItem(MediaChoice.video.rawValue))
        expect(setup.musicState == .unavailable && !setup.music.isEnabled,"manual mode cannot ask for Music")
        selectMedia(chooseItem(MediaChoice.automatic.rawValue))
        choose(chooseItem(Mode.beat.rawValue))
        expect(!mock.listening && setup.inputState == .approvedOff,"authorized but explicitly disabled")
        setup.primary.performClick(nil)
        expect(mock.listening && wantsLive,"manual re-enable")
        setup.primary.performClick(nil)
        expect(permissionGuide==nil && trial != nil && !mock.listening,"try Q/P from success")
        trial?.close()
        expect(mock.listening && pilot.mode == .live,"return from trial")
        mock.permitted=false;recheckAccess()
        showPermissions();permissionGuide?.preview.performClick(nil)
        expect(permissionGuide==nil && trial?.enable.title.contains("检查")==true && !mock.listening,"try without granting")
        trial?.requestMode()
        mock.permitted=true;permissionGuide?.poll?()
        expect(permissionGuide?.primary.isHidden==true && permissionGuide?.done.title=="返回试按","single return button")
        expect(trial?.enable.isHidden==true && !mock.listening && permissionGuide?.inputState == .ready,"preflight while trial is local")
        permissionGuide?.cancelOperation(nil)
        expect(trial != nil && permissionGuide==nil,"escape returns to trial")
        trial?.close()
        expect(mock.listening && pilot.mode == .live,"delayed permission takes effect")
        choose(chooseItem(Mode.beat.rawValue))
        mock.permitted=false;access.musicRunning=false
        remember(false,"discovered")
        expect(!wantsLive && !mock.listening && !defaults.needsWelcome(inputAllowed:false),"explicit opt-out survives")
        print("PASS first launch, one-time dismissal, fullscreen deferral, settings fallback, denial, revocation, grant, retry, private trial, 7 work areas and optional Music")
    }
}
