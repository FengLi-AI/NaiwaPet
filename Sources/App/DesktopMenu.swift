import AppKit
import QuartzCore

extension Desktop {
    var keyboardSummary:String {
        if keyboardStatus == .waiting {return "等待输入监控授权，暂跟节奏"}
        if keyboardStatus == .reconnecting {return "键区正在重连，暂跟节奏"}
        let keyboard=wantsLive ? "按键区跟打":"只跟打字节奏"
        return keyboard + (mouseEnabled ? " · 跟随鼠标":"")
    }
    var lidResting:Bool {pilot.mode.observes && !pilot.readyForInput}
    var statusText:String {
        if fullScreenHidden {return "全屏中，桌宠已隐藏"}
        if suspended {return "休眠中"}
        if pilot.mode == .rest {return "已暂停，点击继续动作恢复"}
        if pilot.mode == .trial {return "仅在试按窗口内响应"}
        if lidResting {return pilot.targetAngle<72 ? "合盖休息中，右键可打开至 108°":"正在打开电脑"}
        if !pilot.mode.observes {return pilot.mode.title}
        return keyboardSummary
    }
    func setTooltip() {
        wasClosed = !pilot.readyForInput
        let text=statusText
        refreshPermissionGuide()
        tray?.button?.toolTip="奶蛙  ·  "+text+(observing ? "  ·  "+mediaLabel:"")
        pet.hintText=text+"。双击试按，右键设置，按住可拖动。"
    }
    @objc func openComputer() {let it=NSMenuItem();it.tag=108;adjustAngle(it)}
    @MainActor @objc func checkForUpdates() {
        guard !blocked else{return}
        dismissTip()
        updates?.check()
    }
    @MainActor @objc func toggleUpdateChecks() {
        if let service=updates {service.daily.toggle()}
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        menu.autoenablesItems=false
        @discardableResult func option(_ title:String,_ action:Selector?=nil,tag:Int=0,on:Bool=false,
                                       enabled:Bool=true,in submenu:NSMenu?=nil)->NSMenuItem {
            let it=NSMenuItem(title:title,action:action,keyEquivalent:"")
            it.target=self;it.tag=tag;it.state=on ? .on:.off
            it.isEnabled=enabled && action != nil
            (submenu ?? menu).addItem(it)
            return it
        }
        func group(_ title:String,in parent:NSMenu?=nil)->NSMenu {
            let m=NSMenu(title:title);m.autoenablesItems=false
            let item=option(title,in:parent);item.submenu=m;item.isEnabled=true
            return m
        }
        func quitItem(){
            let version=Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? ""
            let (daily,active,ready)=MainActor.assumeIsolated {
                (updates?.daily ?? true,updates?.started ?? test,updates?.canCheck ?? test)
            }
            option(ready ? "检查更新…":"正在检查更新…",#selector(checkForUpdates),
                   enabled:!blocked && ready).toolTip="奶蛙桌宠 \(version)"
            option("每天自动检查更新",#selector(toggleUpdateChecks),on:daily,
                   enabled:active).toolTip="向 GitHub 检查新版本，仅在确认后下载和安装"
            menu.addItem(.separator())
            option("退出奶蛙桌宠",#selector(quit)).keyEquivalent="q"
        }
        if blocked {
            option(fullScreenHidden ? "全屏中，桌宠已自动隐藏":"桌宠已休眠")
            menu.addItem(.separator())
        }
        if trial != nil {
            if !blocked {option("权限设置…",#selector(showPermissions))}
            if !blocked {option("返回试按窗口",#selector(beginTrial))}
            option("完成试按",#selector(toggle))
            menu.addItem(.separator())
            quitItem()
            return
        }
        if !blocked {
            option("试按键区…",#selector(beginTrial)).toolTip="此窗口无需授权，试试 Q、A、Z 和 P"
            option("动作预览…",#selector(previewActions)).toolTip="可试播日常演示和慢动作"
            menu.addItem(.separator())
        }
        if !blocked && lidResting && pilot.targetAngle<72 {
            option("合盖休息中 · 打开至 108°",#selector(openComputer))
        }
        if !blocked {
            let needsAccess=observing && keyboardStatus == .waiting
            option(needsAccess ? "权限设置 · 检查输入监控…":"权限设置…",#selector(showPermissions))
                .toolTip="查看输入监控和可选的 Apple Music 自动化权限。"
            if keyboardStatus == .reconnecting {
                option("键区重连中 · 立即重试",#selector(askFollow))
            }
        }
        let follow=group("跟随设置")
        if pilot.mode == .rest || blocked || lidResting {
            option("以下选择在恢复后生效",in:follow)
        } else if keyboardStatus == .waiting || keyboardStatus == .reconnecting {
            option(keyboardSummary,in:follow)
        }
        option("只跟打字节奏",#selector(choose(_:)),tag:Mode.beat.rawValue,on:!wantsLive,in:follow)
            .toolTip="无需输入监控，双手按节奏交替，不区分具体键位。"
        option(keyboardStatus == .connected ? "按键区跟打":"按键区跟打…",#selector(choose(_:)),
               tag:Mode.live.rawValue,on:wantsLive,enabled:!blocked,in:follow)
            .toolTip="跨应用按键区跟打需要允许输入监控。"
        follow.addItem(.separator())
        option("跟随鼠标操作触控板",#selector(togglePointer),on:mouseEnabled,in:follow)
            .toolTip="陪看时轻移只转眼睛，连续移动或点击再操作触控板。"
        let watching=group("媒体互动 · "+mediaLabel)
        for choice in MediaChoice.allCases {
            option(choice.title,#selector(selectMedia(_:)),tag:choice.rawValue,on:mediaChoice == choice,in:watching)
        }
        if mediaChoice == .automatic {
            watching.addItem(.separator())
            var music="精确读取 Apple Music 状态"
            if media.useMusicState {
                if !observing {music+=" · 待恢复"}
                else if !media.explicitAvailable {music+=" · 暂不可用"}
                else {music+=" · 已接通"}
            } else {music+="…"}
            option(music,#selector(preferMusic),on:media.useMusicState,enabled:!requestingMusic && (observing || media.useMusicState),in:watching)
                .toolTip=media.useMusicState ? "取消勾选可停用精确读取。未接通时使用普通自动判断。":"需先打开 Apple Music，可选开启。"
        }
        let look=group("外观与位置")
        let sizes=group("桌宠大小",in:look)
        for (tag,name) in Self.sizeOptions {
            option(name+"　\(tag) 点",#selector(resizePet(_:)),tag:tag,on:Int(size)==tag,in:sizes)
        }
        option("按下时点亮键帽",#selector(toggleLight),on:pet.keyLights,in:look)
        option("苹果标志呼吸光",#selector(toggleLogo),on:pet.logoLights,in:look)
        look.addItem(.separator())
        option("保持置顶",#selector(pin),on:pinned,in:look)
        if NSScreen.screens.count>1 {
            let screens=group("移到显示器",in:look)
            for s in NSScreen.screens {
                option(s.localizedName,#selector(movePet(_:)),on:s==panel.screen,in:screens).representedObject=s
            }
        }
        let rotation=group("电脑开合角度")
        let angleStatus=followLid && !blocked && pilot.mode != .rest ? (sensed.map{"  ·  \($0)°"} ?? "  ·  未读到传感器"):""
        if pilot.mode == .rest {option("继续动作后应用新角度",in:rotation)}
        option("跟随 MacBook"+angleStatus,#selector(adjustAngle(_:)),tag:-1,on:followLid,in:rotation)
        rotation.addItem(.separator())
        for angle in [0,40,75,90,108,120,135] {
            let name=angle==0 ? "合上休息":angle==40 ? "40°  ·  休息":angle==108 ? "108°  ·  原画角度":"\(angle)°"
            option(name,#selector(adjustAngle(_:)),tag:angle,on:!followLid && Int(preset)==angle,in:rotation)
        }
        menu.addItem(.separator())
        option(pilot.mode == .rest ? "继续动作":"暂停动作",#selector(toggle))
        option("移回本屏右下角",#selector(home))
        menu.addItem(.separator())
        quitItem()
    }
    func dismissTip() {
        tipTimeout?.cancel();tipTimeout=nil
        tipPanel?.orderOut(nil);tipPanel=nil
    }
    func showFirstTip() {
        guard panel?.isVisible==true,trial==nil,permissionGuide==nil,!blocked,!defaults.bool(forKey:"discovered"),
              let screen=panel.screen else{return}
        let note=NSTextField(labelWithString:"双击试按 Q / P，右键设置跟随")
        note.font = .systemFont(ofSize:12.5,weight:.medium)
        note.textColor = .white
        note.sizeToFit()
        let bounds=screen.visibleFrame
        let size=CGSize(width:ceil(note.frame.width)+26,height:34)
        let x=min(max(bounds.minX,panel.frame.midX-size.width/2),bounds.maxX-size.width)
        let top=panel.frame.maxY+4
        let y=top+size.height<=bounds.maxY ? top:panel.frame.minY-4-size.height
        let rect=CGRect(origin:pt(x.rounded(),max(y,bounds.minY)),size:size)
        let tip=NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        tip.isReleasedWhenClosed=false;tip.ignoresMouseEvents=true
        tip.backgroundColor = .clear;tip.isOpaque=false;tip.hasShadow=true
        tip.level=panel.level;tip.hidesOnDeactivate=false
        tip.collectionBehavior=[.canJoinAllSpaces,.fullScreenNone,.ignoresCycle]
        let body=NSView(frame:CGRect(origin:.zero,size:size))
        body.wantsLayer=true;body.layer?.backgroundColor=ink(0x25252e,0.94)
        body.layer?.cornerRadius=12
        note.setFrameOrigin(pt(13,round((size.height-note.frame.height)/2)))
        body.addSubview(note);tip.contentView=body
        tipPanel=tip
        tip.orderFrontRegardless()
        remember(true,"discovered")
        let finish=DispatchWorkItem{[weak self] in self?.dismissTip()}
        tipTimeout=finish
        DispatchQueue.main.asyncAfter(deadline:.now()+4,execute:finish)
    }
}
