import AppKit
import QuartzCore

enum InputGuideState:Equatable {
    case missing, waiting, manual, approvedOff, connected, ready, reconnecting
}
enum MusicGuideState:Equatable {
    case unavailable, launch, request, requesting, failed, manual, pending, connected
}

extension Desktop {
    func presentWelcomeIfNeeded() {
        guard welcomePending,!blocked,observing,trial==nil,panel?.isVisible==true else{return}
        showPermissions()
    }
    @objc func showPermissions() {
        if !test {fullScreen.recheck()}
        guard !blocked,let pet=pet else{return}
        dismissTip()
        if let current=permissionGuide {
            recheckAccess()
            current.present(activate:!test)
            return
        }
        let screen=trial?.screen ?? panel.screen ?? NSScreen.main
        guard let area=screen?.visibleFrame else{return}
        let guide=PermissionWindow(illustration:pet.rig.guidePortrait,area:area)
        permissionGuide=guide
        guide.keyboardAction={ [weak self] in self?.configureInput() }
        guide.musicAction={ [weak self] in self?.configureMusic() }
        guide.musicRetry={ [weak self] in self?.requestMusicFromGuide() }
        guide.recheck={ [weak self] in self?.recheckAccess(force:true) }
        guide.poll={ [weak self] in self?.recheckAccess() }
        guide.trial={ [weak self] in self?.beginTrial() }
        guide.dismissed={ [weak self] in
            guard let self=self else{return}
            self.permissionGuide=nil
            self.updateTrialPermissions()
            guard !self.blocked else{return}
            if let t=self.trial,!self.test,NSApp.isActive {t.makeKeyAndOrderFront(nil)}
            else if self.trial==nil && NSApp.isActive && !self.test {NSApp.deactivate()}
        }
        refreshPermissionGuide()
        guide.present(activate:!test)
        if guide.isVisible {
            welcomePending=false
            remember(true,"permissionGuideSeen")
        }
    }
    func applicationDidBecomeActive(_ notification:Notification) {
        guard panel != nil,!blocked else{return}
        recheckAccess()
    }
    func recheckAccess(force:Bool=false) {
        guard !blocked else{return}
        if observing && wantsLive {
            let changed=zones.permitted ? keyboardStatus == .waiting : keyboardStatus != .waiting
            if force || changed || (keyboardStatus == .connected && !zones.listening) {
                if force {retryDelay=2}
                refreshKeyboard(CACurrentMediaTime(),force:true)
            }
        }
        updateTrialPermissions()
        refreshPermissionGuide()
    }
    func updateTrialPermissions() {
        guard let t=trial else{return}
        let enabled=wantsLive && zones.permitted
        t.setAccess(live:enabled,pending:wantsLive && !enabled,reconnecting:false,
                    paused:priorToTrial == .rest,closed:beforeTrialTarget<72)
    }
    private var inputGuideState:InputGuideState {
        if !zones.permitted {
            if permissionGuide?.inputOpenFailed==true {return .manual}
            return permissionGuide?.sentInput==true ? .waiting:.missing
        }
        if !wantsLive {return .approvedOff}
        if !observing {return .ready}
        return zones.listening && keyboardStatus == .connected ? .connected:.reconnecting
    }
    private var musicGuideState:MusicGuideState {
        if requestingMusic {return .requesting}
        guard mediaChoice == .automatic,observing else{return .unavailable}
        if permissionGuide?.musicOpenFailed==true {return .manual}
        if !permissions.musicRunning {return .launch}
        if musicNeedsHelp {return .failed}
        if media.useMusicState {
            if media.explicitAvailable || test {return .connected}
            return media.hasCheckedDirectState ? .failed:.pending
        }
        return .request
    }
    func refreshPermissionGuide() {
        guard let guide=permissionGuide,!blocked else{return}
        guide.update(input:inputGuideState,music:musicGuideState,inTrial:trial != nil,
                     live:wantsLive,automatic:mediaChoice == .automatic)
    }
    private func configureInput() {
        guard let guide=permissionGuide,!blocked else{return}
        if inputGuideState == .connected || inputGuideState == .ready {beginTrial();return}
        retryDelay=2
        // Explicitly opting in here must not dismiss an in-progress local trial.
        updateFollowPreference(true,keepTrial:true)
        if !zones.permitted {
            if !guide.sentInput {
                guide.sentInput=true
                permissions.requestInput()
            }
            if !zones.permitted && !blocked {
                guide.inputOpenFailed = !permissions.openSettings(.keyboard)
            }
        }
        recheckAccess()
    }
    private func configureMusic() {
        guard let guide=permissionGuide,!blocked else{return}
        switch musicGuideState {
        case .launch:
            requestingMusic=true
            refreshPermissionGuide()
            permissions.launchMusic { [weak self,weak guide] ok in
                guard let self=self else{return}
                self.requestingMusic=false
                guide?.musicOpenFailed = !ok
                self.refreshPermissionGuide()
            }
        case .request:requestMusicFromGuide()
        case .failed:
            guide.musicOpenFailed = !permissions.openSettings(.automation)
            refreshPermissionGuide()
        case .manual:
            guide.musicOpenFailed=false
            refreshPermissionGuide()
        case .connected:
            media.useMusicState=false
            remember(false,"readMusic");musicNeedsHelp=false
            updateMedia();setTooltip()
        case .unavailable,.requesting,.pending:break
        }
    }
    private func requestMusicFromGuide() {
        guard permissionGuide != nil,!blocked,observing,mediaChoice == .automatic,
              !requestingMusic,permissions.musicRunning else{refreshPermissionGuide();return}
        beginMusicRequest()
    }
    func beginMusicRequest() {
        guard !requestingMusic && !blocked && observing && mediaChoice == .automatic else{return}
        let hadGuide=permissionGuide != nil
        requestingMusic=true
        refreshPermissionGuide()
        permissions.requestMusic(media) { [weak self] ok in
            guard let self=self else{return}
            self.requestingMusic=false
            self.musicNeedsHelp = !ok
            self.media.useMusicState=ok
            self.remember(ok,"readMusic")
            if self.mediaChoice == .automatic {self.updateMedia();self.setTooltip()}
            if !ok && !hadGuide && !self.blocked && self.permissionGuide==nil && !self.test {
                self.showPermissions()
            }
            self.refreshPermissionGuide()
        }
    }
}
