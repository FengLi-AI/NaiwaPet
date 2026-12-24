import AppKit
import QuartzCore

private final class GuideSurface:NSView {
    var header:CGFloat=139
    override var isFlipped:Bool {true}
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance();needsDisplay=true
    }
    override func draw(_ dirtyRect:NSRect) {
        let dark=effectiveAppearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua
        func tone(_ hex:Int)->NSColor {NSColor(cgColor:ink(hex))!}
        (dark ? tone(0x252529):tone(0xfafafc)).setFill()
        bounds.fill()
        let top=NSRect(x:0,y:0,width:bounds.width,height:header)
        NSGradient(starting:dark ? tone(0x353238):tone(0xfffbef),ending:dark ? tone(0x2b2b34):tone(0xefeff8))?.draw(in:top,angle:8)
        NSColor.separatorColor.withAlphaComponent(0.19).setFill()
        NSRect(x:0,y:header-0.5,width:bounds.width,height:0.5).fill()
    }
}
private final class GuidePage:NSView {
    override var isFlipped:Bool {true}
}
private final class GuideButton:NSButton {
    override var acceptsFirstResponder:Bool {true}
}

final class PermissionWindow:NSWindow {
    private let body=GuideSurface(frame:.zero)
    private let successColor=NSColor(name:nil) { appearance in
        appearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua ? .systemGreen :
            NSColor(srgbRed:0.08,green:0.45,blue:0.25,alpha:1)
    }
    private let page=GuidePage(frame:.zero)
    private let scroll=NSScrollView(frame:.zero)
    private let art=NSImageView()
    private let product=NSTextField(labelWithString:"奶蛙桌宠  ·  权限设置")
    private let heading=NSTextField(labelWithString:"一起敲键盘吧")
    private let subhead=NSTextField(labelWithString:"你按 Q，奶蛙用左手。按 P，换右手。")
    private let inputIcon=NSImageView(),musicIcon=NSImageView()
    private let inputTitle=NSTextField(labelWithString:"输入监控")
    private let musicTitle=NSTextField(labelWithString:"Apple Music 自动化")
    private let inputText=NSTextField(wrappingLabelWithString:"")
    private let musicText=NSTextField(wrappingLabelWithString:"")
    private let divider=NSBox(),footLine=NSBox()
    private let privacy=NSTextField(wrappingLabelWithString:"无需录屏、麦克风或辅助功能权限。")
    let inputStatus=NSTextField(labelWithString:"")
    let musicStatus=NSTextField(labelWithString:"")
    let primary:NSButton=GuideButton(title:"",target:nil,action:nil)
    let repair:NSButton=GuideButton(title:"修复授权…",target:nil,action:nil)
    let check:NSButton=GuideButton(title:"重新检查",target:nil,action:nil)
    let music:NSButton=GuideButton(title:"",target:nil,action:nil)
    let retry:NSButton=GuideButton(title:"重试",target:nil,action:nil)
    let preview:NSButton=GuideButton(title:"试按键区",target:nil,action:nil)
    let done:NSButton=GuideButton(title:"",target:nil,action:nil)
    var keyboardAction:(()->Void)?,musicAction:(()->Void)?,musicRetry:(()->Void)?
    var recheck:(()->Void)?,poll:(()->Void)?,trial:(()->Void)?,dismissed:(()->Void)?
    var repairAction:(()->Void)?
    var recovering=false,repairing=false,repairFailed=false
    var sentInput=false,inputOpenFailed=false,musicOpenFailed=false
    private var heartbeat:Timer?
    private(set) var dragHelp:InputDragPanel?
    func offerDragHelp() {
        guard !finished,dragHelp==nil else{return}
        let url=Bundle.main.bundleURL
        guard url.isFileURL,url.pathExtension=="app",FileManager.default.fileExists(atPath:url.path) else{return}
        let panel=InputDragPanel(application:url)
        panel.dismissed={ [weak self] in self?.dragHelp=nil }
        panel.dropped={ [weak self] in self?.poll?() }
        dragHelp=panel
    }
    func stopDragHelp(){dragHelp?.close()}
    private var activityUntil = -1.0
    // A transient confirmation from the live listener, never the local trial
    // or the aggregate counter. Keep no key identity, text or input log.
    func receivedLiveInput(at time:Double) {
        guard inputState == .connected,isVisible else{return}
        if activityUntil<0 {inputStatus.stringValue="已接通 · 已收到按键"}
        activityUntil=time+1.4
    }
    func clearExpiredActivity(at time:Double) {
        guard activityUntil>=0,time>=activityUntil else{return}
        activityUntil = -1
        if inputState == .connected {inputStatus.stringValue="已接通"}
    }
    private var finished=false
    var polling:Bool {heartbeat?.isValid==true}
    private(set) var inputState:InputGuideState?
    private(set) var musicState:MusicGuideState?
    private var trialActive=false,liveSelected=false,autoSelected=false
    private var header:CGFloat=139,foot:CGFloat=68

    init(illustration:CGImage,area:CGRect) {
        super.init(contentRect:CGRect(x:0,y:0,width:526,height:555),
                   styleMask:[.titled,.closable,.fullSizeContentView],backing:.buffered,defer:false)
        title="奶蛙桌宠 · 权限设置"
        titleVisibility = .hidden;titlebarAppearsTransparent=true
        isReleasedWhenClosed=false;isExcludedFromWindowsMenu=true
        isMovableByWindowBackground=true
        collectionBehavior=[.fullScreenNone,.moveToActiveSpace]
        standardWindowButton(.miniaturizeButton)?.isHidden=true
        standardWindowButton(.zoomButton)?.isHidden=true
        colorSpace = .sRGB
        body.wantsLayer=true;contentView=body
        for v in [product,heading,subhead,art,scroll,footLine,privacy,preview,done] as [NSView] {body.addSubview(v)}
        scroll.automaticallyAdjustsContentInsets=false
        scroll.hasVerticalScroller=true;scroll.autohidesScrollers=true
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground=false;scroll.borderType = .noBorder;scroll.documentView=page
        for v in [inputIcon,inputTitle,inputStatus,inputText,primary,check,repair,divider,
                  musicIcon,musicTitle,musicStatus,musicText,music,retry] as [NSView] {page.addSubview(v)}
        divider.boxType = .separator;footLine.boxType = .separator
        art.image=NSImage(cgImage:illustration,size:NSSize(width:illustration.width,height:illustration.height))
        art.imageScaling = .scaleProportionallyUpOrDown
        art.setAccessibilityElement(false)
        func label(_ field:NSTextField,_ size:CGFloat,_ weight:NSFont.Weight,_ color:NSColor) {
            field.font = .systemFont(ofSize:size,weight:weight)
            field.textColor=color
        }
        label(product,12,.medium,.secondaryLabelColor)
        label(heading,24,.bold,.labelColor)
        label(subhead,13,.regular,.secondaryLabelColor)
        label(privacy,12,.regular,.secondaryLabelColor)
        for (icon,name) in [(inputIcon,"keyboard"),(musicIcon,"music.note")] {
            let config=NSImage.SymbolConfiguration(pointSize:16,weight:.medium)
            icon.image=NSImage(systemSymbolName:name,accessibilityDescription:nil)?.withSymbolConfiguration(config)
            icon.contentTintColor = .labelColor
            icon.setAccessibilityElement(false)
        }
        for field in [inputTitle,musicTitle] {label(field,16,.semibold,.labelColor)}
        for field in [inputStatus,musicStatus] {
            label(field,12.5,.medium,.secondaryLabelColor);field.alignment = .right
        }
        for field in [inputText,musicText] {
            label(field,13.5,.regular,.secondaryLabelColor)
            field.maximumNumberOfLines=0
            field.lineBreakMode = .byWordWrapping
        }
        for button in [primary,check,repair,music,retry,preview,done] {
            button.bezelStyle = .rounded;button.controlSize = .large;button.target=self
            button.font = .systemFont(ofSize:13,weight:.medium)
        }
        primary.action=#selector(enableInput)
        check.action=#selector(refreshInput)
        repair.action=#selector(repairInput)
        repair.toolTip="开关已打开却未接通时，可单独重置奶蛙的输入监控。重置前会再次确认。"
        music.action=#selector(enableMusic)
        retry.action=#selector(retryMusic)
        preview.action=#selector(tryKeys)
        done.action=#selector(finishSetup)
        done.toolTip="按 Esc 关闭。可在菜单栏的耳机图标中重新打开权限设置。"
        preview.toolTip="在桌宠自己的窗口里试按，无需开启输入监控。"
        check.toolTip="重新检查输入监控和键区连接，不会再次申请授权。"
        fit(to:area,center:true)
    }
    func update(input:InputGuideState,music state:MusicGuideState,inTrial:Bool,live:Bool,automatic:Bool) {
        guard inputState != input || musicState != state || trialActive != inTrial ||
              liveSelected != live || autoSelected != automatic else{return}
        activityUntil = -1
        inputState=input;musicState=state;trialActive=inTrial;liveSelected=live;autoSelected=automatic
        let granted=input == .connected || input == .ready || input == .approvedOff || input == .secure
        inputStatus.textColor=granted ? successColor:.secondaryLabelColor
        repair.isHidden = ![.waiting,.recovery,.manual,.repairFailed].contains(input)
        check.isHidden = input != .missing && repair.isHidden
        let needsHelp = !repair.isHidden || input == .repairing
        heading.stringValue=needsHelp ? "重新接通键区跟打":"一起敲键盘吧"
        subhead.stringValue=needsHelp ? "旧开关仍亮着？试试「修复授权」。":"你按 Q，奶蛙用左手。按 P，换右手。"
        primary.bezelColor = granted ? nil:NSColor.controlAccentColor
        primary.contentTintColor = granted ? nil:NSColor.controlAccentColor
        primary.isHidden = inTrial && input == .ready
        preview.isHidden = inTrial || input == .connected || input == .ready
        done.title=inTrial ? "返回试按":granted || !live ? "完成":"稍后设置"
        primary.isEnabled=true
        let route="在「系统设置 → 隐私与安全 → 输入监控」中打开「奶蛙桌宠」。"
        switch input {
        case .missing:
            inputStatus.stringValue=live ? "按键区跟打 · 待开启":"当前只跟节奏"
            inputText.stringValue=route+"\n列表里没有奶蛙时，可直接拖入浮窗图标。只判断键区，不读取或保存文字。"
            primary.title="打开输入监控…"
        case .recovery:
            let version=Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String
            inputStatus.stringValue=version.map{"v"+$0+" · 未授权"} ?? "当前版本未授权"
            inputText.stringValue="升级后，macOS 可能保留旧版的开关。请允许「应用程序」里的奶蛙桌宠使用输入监控。只在本机判断键区，不读取文字或保存按键。"
            primary.title="打开输入监控…"
        case .waiting,.manual,.repairFailed:
            inputStatus.stringValue=input == .waiting ? "等待当前版本授权":input == .manual ? "请手动打开设置":"请手动重新添加"
            let help=input == .repairFailed ?
                "点「−」移除旧条目，再打开设置，把浮窗里的奶蛙拖进列表。按系统提示退出并重开。":
                "列表里没有奶蛙？把浮窗图标拖进列表。若拖不进，点「＋」再拖入选择窗口。按系统提示退出并重开。"
            inputText.stringValue=route+"\n"+help
            primary.title="再去系统设置…"
        case .repairing:
            inputStatus.stringValue="正在修复"
            inputText.stringValue="正在清理奶蛙的旧输入监控记录。请在接下来的系统提示中选择是否允许。"
            primary.title="正在修复…";primary.isEnabled=false
        case .secure:
            inputStatus.stringValue="安全输入中"
            inputText.stringValue="macOS 正在保护键盘输入。离开密码框或结束安全输入后会自动恢复，无需重新授权。"
            primary.title="重新检查"
        case .approvedOff:
            inputStatus.stringValue="已授权 · 只跟节奏"
            inputText.stringValue="输入监控已允许。启用按键区跟打后，奶蛙会跟随你在其他应用中按键的位置。"
            primary.title="启用按键区跟打"
        case .connected,.ready:
            inputStatus.stringValue=input == .connected ? "已接通":"已授权"
            inputText.stringValue=input == .connected ? "在其他应用里敲几下，这里会短暂显示「已收到按键」。试试 Q 和 P 看奶蛙换手，或在两秒内连敲 12 次。":
                inTrial ? "试按时只响应窗口内的按键。回到桌面后会按你的设置跟打。":"恢复桌宠动作并打开小电脑后，奶蛙就会按键区跟打。"
            primary.title=inTrial ? "返回试按":"试按 Q 和 P"
        case .reconnecting:
            inputStatus.stringValue="已授权 · 正在重连"
            inputText.stringValue="暂时按节奏跟打。可立即重试。若仍未接通，请在「输入监控」确认当前应用已开启，再退出并重新打开奶蛙。"
            primary.title="立即重试"
        }
        musicStatus.textColor=state == .connected ? successColor:.secondaryLabelColor
        music.isEnabled=true
        retry.isHidden=state != .failed
        switch state {
        case .launch,.request:
            musicStatus.stringValue="可选"
            musicText.stringValue=state == .launch ?
                "先打开「音乐」，再点「允许读取状态」，奶蛙就能更快跟上播放和暂停。跳过也能听歌和陪看。":
                "仅询问「音乐」是否在播放，不读曲名、不控制播放。点击后请在系统的自动化提示中选「允许」。"
            music.title=state == .launch ? "打开「音乐」":"允许读取状态…"
        case .requesting,.pending:
            musicStatus.stringValue="可选 · 检查中"
            musicText.stringValue="正在连接「音乐」。若系统弹出自动化提示，请根据需要选择。"
            music.title="正在连接…";music.isEnabled=false
        case .failed:
            musicStatus.stringValue="可选 · 未接通"
            musicText.stringValue="在「隐私与安全 → 自动化 → 奶蛙桌宠」允许「音乐」后重试。暂时使用普通自动判断。"
            music.title="检查自动化…"
        case .manual:
            musicStatus.stringValue="可选 · 需手动设置"
            musicText.stringValue="请先打开「音乐」，在「系统设置 → 隐私与安全 → 自动化」检查奶蛙的权限。"
            music.title="重新检查"
        case .connected:
            musicStatus.stringValue="可选 · 已接通"
            musicText.stringValue="正在精确判断播放状态。关闭后恢复普通自动判断，系统授权仍由你在「自动化」中管理。"
            music.title="关闭精确读取"
        case .unavailable:
            musicStatus.stringValue="可选 · 待恢复"
            musicText.stringValue=automatic ? "回到桌面并恢复动作后，可在这里开启精确读取。普通听歌和陪看无需此权限。":
                "当前已手动选择媒体模式。切回「媒体互动 → 自动判断」后，可选用精确播放状态。"
            music.isEnabled=false;music.title="允许读取状态…"
        }
        layoutGuide()
    }
    func fit(to area:CGRect,center:Bool) {
        let w=min(530,max(1,area.width-(area.width>500 ? 26:0)))
        let h=min(556,max(1,area.height-(area.height>550 ? 22:0)))
        let x=center ? area.midX-w/2:frame.minX
        let y=center ? area.midY-h/2:frame.maxY-h
        let corner=pt(clamp(x.rounded(),area.minX,area.maxX-w),clamp(y.rounded(),area.minY,area.maxY-h))
        setFrame(CGRect(origin:corner,size:CGSize(width:w,height:h)),display:false)
        layoutGuide()
    }
    private func layoutGuide() {
        let w=body.bounds.width,h=body.bounds.height
        let narrow=w<465,short=h<460
        let inset:CGFloat=narrow ? 18:26
        header=short ? 91:narrow ? 119:139
        foot=short ? 54:66
        body.header=header;body.needsDisplay=true
        art.isHidden=short || w<395
        let aw:CGFloat=narrow ? 118:180
        art.frame=CGRect(x:w-aw-6,y:10,width:aw,height:header-15)
        let tw=w-inset-(art.isHidden ? inset:aw+5)
        product.isHidden=short
        product.frame=CGRect(x:inset,y:narrow ? 28:31,width:tw,height:19)
        heading.font = .systemFont(ofSize:short || narrow ? 20:24,weight:.bold)
        heading.frame=CGRect(x:inset,y:short ? 25:narrow ? 49:56,width:tw,height:32)
        subhead.font = .systemFont(ofSize:narrow ? 12:13)
        subhead.frame=CGRect(x:inset,y:header-32,width:tw,height:25)
        scroll.frame=CGRect(x:0,y:header,width:w,height:max(1,h-header-foot))
        let pw=scroll.contentSize.width,contentWidth=pw-2*inset
        func section(_ icon:NSImageView,_ title:NSTextField,_ badge:NSTextField,_ info:NSTextField,
                     _ action:NSButton,_ second:NSButton,_ y:CGFloat)->CGFloat {
            icon.frame=CGRect(x:inset,y:y,width:23,height:23)
            let badgeWidth=badge===inputStatus && inputState == .connected ? 157:ceil(badge.intrinsicContentSize.width)+4
            let titleStart=inset+30
            badge.frame=CGRect(x:pw-inset-badgeWidth,y:y+2,width:badgeWidth,height:21)
            title.frame=CGRect(x:titleStart,y:y,width:badge.frame.minX-titleStart-3,height:24)
            info.preferredMaxLayoutWidth=contentWidth
            let fitting=info.cell?.cellSize(forBounds:CGRect(x:0,y:0,width:contentWidth,height:1000)).height ?? 46
            let height=max(40,ceil(fitting)+3)
            info.frame=CGRect(x:inset,y:y+32,width:contentWidth,height:height)
            let bw=max(124,ceil(action.intrinsicContentSize.width)+10)
            if action.isHidden {return info.frame.maxY+20}
            action.frame=CGRect(x:inset-4,y:info.frame.maxY+9,width:bw,height:36)
            second.frame=CGRect(x:action.frame.maxX+4,y:action.frame.minY,width:96,height:36)
            if action === primary && !repair.isHidden {
                let width=max(102,ceil(repair.intrinsicContentSize.width)+10)
                let wrap=second.frame.maxX+4+width>pw-inset+4
                repair.frame=CGRect(x:wrap ? inset-4:second.frame.maxX+4,
                                    y:wrap ? second.frame.maxY+3:second.frame.minY,width:width,height:36)
                return repair.frame.maxY+20
            }
            return action.frame.maxY+20
        }
        let split=section(inputIcon,inputTitle,inputStatus,inputText,primary,check,22)
        divider.frame=CGRect(x:inset,y:split,width:contentWidth,height:1)
        let end=section(musicIcon,musicTitle,musicStatus,musicText,music,retry,split+21)
        page.frame=CGRect(x:0,y:0,width:pw,height:max(end,scroll.contentSize.height))
        footLine.frame=CGRect(x:0,y:h-foot,width:w,height:1)
        let cy=h-foot/2
        done.frame=CGRect(x:w-inset-90,y:cy-18,width:96,height:36)
        preview.frame=CGRect(x:done.frame.minX-98,y:cy-18,width:94,height:36)
        let privacyWidth=max(10,(preview.isHidden ? done:preview).frame.minX-inset-4)
        privacy.isHidden=privacyWidth<142
        let ph=ceil(privacy.cell?.cellSize(forBounds:CGRect(x:0,y:0,width:privacyWidth,height:90)).height ?? 18)+2
        privacy.frame=CGRect(x:inset,y:round(cy-ph/2),width:privacyWidth,height:ph)
        let order=[primary,check,repair,music,retry,preview,done].filter{!$0.isHidden && $0.isEnabled}
        for (index,button) in order.enumerated() {button.nextKeyView=order[(index+1)%order.count]}
        initialFirstResponder=order.first
    }
    func present(activate:Bool) {
        guard !finished else{return}
        if activate {NSApp.activate(ignoringOtherApps:true);makeKeyAndOrderFront(nil)}
        else {orderFrontRegardless()}
        if heartbeat==nil {
            let t=Timer(timeInterval:1,repeats:true){[weak self] _ in
                guard let self=self,self.isVisible else{return}
                self.clearExpiredActivity(at:CACurrentMediaTime())
                self.poll?()
            }
            t.tolerance=0.1
            heartbeat=t;RunLoop.main.add(t,forMode:.common)
        }
    }
    func hideForFullScreen() {
        dragHelp?.orderOut(nil)
        clearExpiredActivity(at:.infinity)
        heartbeat?.invalidate();heartbeat=nil;orderOut(nil)
    }
    @objc private func enableInput(){keyboardAction?()}
    @objc private func enableMusic(){musicAction?()}
    @objc private func retryMusic(){musicRetry?()}
    @objc private func repairInput(){repairAction?()}
    @objc private func refreshInput(){recheck?()}
    @objc private func tryKeys(){trial?()}
    @objc private func finishSetup(){close()}
    override func cancelOperation(_ sender:Any?) {close()}
    override func performKeyEquivalent(with event:NSEvent)->Bool {
        if event.type == .keyDown && (event.keyCode==53 ||
            (event.modifierFlags.contains(.command) && event.keyCode==13)) {close();return true}
        return super.performKeyEquivalent(with:event)
    }
    override func close() {
        guard !finished else{return}
        stopDragHelp()
        finished=true;heartbeat?.invalidate();heartbeat=nil
        let finish=dismissed
        dismissed=nil;poll=nil;repairAction=nil;keyboardAction=nil;musicAction=nil;musicRetry=nil;recheck=nil;trial=nil
        super.close();finish?()
    }
    deinit {heartbeat?.invalidate()}
}
