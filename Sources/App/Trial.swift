import AppKit
import QuartzCore
import CoreText

// A cap's title is fixed. Lay it out once, keeping the dynamic AppKit
// foreground colour out of the text attributes and measuring no strings
// while the view is drawing or changing its appearance.
private struct CapLegend {
    let line:CTLine
    let origin:CGPoint
    init(_ title:String,_ font:NSFont) {
        let attrs:[NSAttributedString.Key:Any]=[
            .init(kCTFontAttributeName as String):font as CTFont,
            .init(kCTForegroundColorFromContextAttributeName as String):true
        ]
        line=CTLineCreateWithAttributedString(NSAttributedString(string:title,attributes:attrs))
        var ascent:CGFloat=0,descent:CGFloat=0
        let width=CTLineGetTypographicBounds(line,&ascent,&descent,nil)
        origin=pt(-width/2,(descent-ascent)/2)
    }
    func draw(_ rect:CGRect,in view:NSView,color:NSColor) {
        guard let c=NSGraphicsContext.current?.cgContext else{return}
        c.scoped {
            c.textMatrix = .identity
            c.translateBy(x:rect.midX,y:rect.midY)
            if view.isFlipped {c.scaleBy(x:1,y:-1)}
            c.textPosition=origin
            c.setFillColor(color.cgColor)
            CTLineDraw(line,c)
        }
    }
}

private func tone(_ value:Int,_ alpha:CGFloat=1)->NSColor {
    NSColor(cgColor:ink(value,alpha))!
}
private extension NSView {
    var night:Bool {effectiveAppearance.bestMatch(from:[.aqua,.darkAqua]) == .darkAqua}
}
private final class TrialBackground:NSView {
    var split:CGFloat=318
    var footer:CGFloat=66
    override func viewDidChangeEffectiveAppearance(){super.viewDidChangeEffectiveAppearance();needsDisplay=true}
    override func draw(_ dirtyRect:NSRect) {
        let dark=night
        (dark ? tone(0x242428):tone(0xf8f8fb)).setFill()
        bounds.fill()
        let upper=NSRect(x:0,y:split,width:bounds.width,height:bounds.height-split)
        NSGradient(starting:dark ? tone(0x353339):tone(0xfffcf2),ending:dark ? tone(0x28282e):tone(0xf0f0f6))?.draw(in:upper,angle:-88)
        NSColor.separatorColor.withAlphaComponent(0.16).setFill()
        NSRect(x:0,y:split,width:bounds.width,height:0.5).fill()
        NSRect(x:20,y:footer,width:bounds.width-40,height:0.5).fill()
    }
}
final class KeyCap:NSButton {
    let zone:Zone
    private let legend:CapLegend
    var active=false {didSet {needsDisplay=true}}
    var hot=false {didSet {needsDisplay=true}}
    init(_ z:Zone,frame:NSRect) {
        zone=z
        let typeface=z.rawValue<12 ? NSFont.monospacedSystemFont(ofSize:14,weight:.semibold):NSFont.systemFont(ofSize:13,weight:.medium)
        legend=CapLegend(z.label,typeface)
        super.init(frame:frame)
        isBordered=false
        title=z.label
        focusRingType = .none
        setAccessibilityLabel(z.rawValue<12 ? z.name+" "+z.label:z.label)
        toolTip=z.side.caption+"  ·  "+(z.rawValue<12 ? z.name+"区  "+z.label:z.label)
    }
    required init?(coder:NSCoder){fatalError()}
    override var acceptsFirstResponder:Bool {true}
    override func viewDidChangeEffectiveAppearance(){super.viewDidChangeEffectiveAppearance();needsDisplay=true}
    override func draw(_ dirtyRect:NSRect) {
        let dark=night, down=hot || isHighlighted
        let depth:CGFloat=down ? 0:1.8
        let body=NSRect(x:1,y:3-depth,width:bounds.width-2,height:bounds.height-4)
        func rounded(_ rect:NSRect)->NSBezierPath {NSBezierPath(roundedRect:rect,xRadius:9,yRadius:9)}
        (active ? tone(0xdf9d27):(dark ? tone(0x151518):tone(0xd6d7df))).setFill()
        rounded(body.offsetBy(dx:0,dy:depth)).fill()
        let cap=rounded(body)
        let fill=down ? tone(0xffcc41) : (active ? (dark ? tone(0x584428):tone(0xffedb6)):(dark ? tone(0x39393f):.white))
        fill.setFill();cap.fill()
        (active ? tone(0xe0a019):(dark ? tone(0x525258):tone(0xdadbe2))).setStroke()
        cap.lineWidth=0.75;cap.stroke()
        let fg=down ? tone(0x492a05):active ? (dark ? tone(0xffdc7d):tone(0x704307)):(dark ? tone(0xe9e9ef):tone(0x33343d))
        legend.draw(body,in:self,color:fg)
    }
}
final class ActionCap:NSButton {
    let actionKind:PreviewAction
    private let normalLegend,activeLegend:CapLegend
    var playing=false {didSet {needsDisplay=true}}
    init(_ demo:PreviewAction,frame:NSRect) {
        actionKind=demo
        normalLegend=CapLegend(demo.title,.systemFont(ofSize:13,weight:.medium))
        activeLegend=CapLegend(demo.title,.systemFont(ofSize:13,weight:.semibold))
        super.init(frame:frame)
        title=demo.title;isBordered=false;focusRingType = .none;setAccessibilityLabel("预览"+title)
    }
    required init?(coder:NSCoder){fatalError()}
    override var acceptsFirstResponder:Bool {true}
    override func viewDidChangeEffectiveAppearance(){super.viewDidChangeEffectiveAppearance();needsDisplay=true}
    override func draw(_ dirtyRect:NSRect) {
        let dark=night,active=isHighlighted || playing
        let rect=bounds.insetBy(dx:1,dy:1)
        let p=NSBezierPath(roundedRect:rect,xRadius:8,yRadius:8)
        (active ? tone(0xffce48):(dark ? tone(0x39393f):NSColor.white)).setFill();p.fill()
        (active ? tone(0xd59416):tone(dark ? 0x505056:0xdcdce4)).setStroke()
        p.lineWidth=0.7;p.stroke()
        let legend=active ? activeLegend:normalLegend
        legend.draw(rect,in:self,color:active ? tone(0x4b3302):NSColor.labelColor)
    }
}
// The virtual clock is continuous at speed changes. Input and window events
// always use real time. Only the isolated animation preview receives this clock.
struct PreviewClock {
    private var anchor=0.0
    private var cursor=0.0
    private(set) var slow=false
    func now(_ t:Double)->Double {cursor+(t-anchor)*(slow ? 0.5:1)}
    mutating func setSlow(_ value:Bool,at t:Double) {
        guard value != slow else{return}
        cursor=now(t);anchor=t;slow=value
    }
}
private final class TrialButton:NSButton {
    override var acceptsFirstResponder:Bool {true}
}
private final class TrialSwitch:NSSegmentedControl {
    override var acceptsFirstResponder:Bool {true}
}

final class TrialWindow:NSWindow {
    let figure:CompanionView
    let label=NSTextField(labelWithString:"")
    let prompt=NSTextField(labelWithString:"")
    let status=NSTextField(labelWithString:"")
    private let note=NSTextField(labelWithString:"")
    private let body=TrialBackground(frame:.zero)
    private let focusMark=CAShapeLayer()
    private(set) var keys=[KeyCap]()
    var picked:((Zone)->Void)?
    var playAction:((PreviewAction?,Bool,Bool)->Void)?
    var speedChanged:((Bool)->Void)?
    let tabs:NSSegmentedControl=TrialSwitch(labels:["试按键区","动作预览"],trackingMode:.selectOne,target:nil,action:nil)
    let speed:NSSegmentedControl=TrialSwitch(labels:["正常","慢动作"],trackingMode:.selectOne,target:nil,action:nil)
    private var sizes:NSSegmentedControl?
    let demo:NSButton=TrialButton(title:"日常演示",target:nil,action:nil)
    let enable:NSButton=TrialButton(title:"开启跨应用跟打…",target:nil,action:nil)
    let done:NSButton=TrialButton(title:"完成",target:nil,action:nil)
    private(set) var scenes=[ActionCap]()
    private(set) var navigation:NSControl?
    private var activeDemo:PreviewAction?
    private(set) var typing=false
    var slow:Bool {speed.selectedSegment==1}
    var viewingActions:Bool {tabs.selectedSegment==1}
    var follow:(()->Void)?
    var dismissed:(()->Void)?
    var last:Zone?
    private var fade:DispatchWorkItem?
    private var farFade:DispatchWorkItem?
    private var nearFade:DispatchWorkItem?
    private var finished=false
    private var shortStatus=""
    private struct TrialAccess:Equatable {
        let live,pending,reconnecting,paused,closed:Bool
    }
    private var lastAccess:TrialAccess?
    private static func dimensions(_ available:CGSize)->CGSize {
        let wide=available.width>=640 && available.height<450
        let width=min(wide ? 788:554,available.width-(available.width>490 ? 20:0))
        let height=min(674,available.height-(available.height>520 ? 28:0))
        return CGSize(width:max(1,width),height:max(1,height))
    }
    init(_ rig:Theatre,available:CGSize,live:Bool,pending:Bool,reconnecting:Bool=false,paused:Bool,closed:Bool) {
        let size=Self.dimensions(available)
        figure=CompanionView(frame:CGRect(x:0,y:0,width:360,height:270),rig:rig)
        super.init(contentRect:NSRect(origin:.zero,size:size),styleMask:[.titled,.closable,.fullSizeContentView],backing:.buffered,defer:false)
        colorSpace = .sRGB
        title="奶蛙 · 试按与动作"
        titleVisibility = .hidden;titlebarAppearsTransparent=true
        isReleasedWhenClosed=false
        isMovableByWindowBackground=true
        isExcludedFromWindowsMenu=true
        standardWindowButton(.miniaturizeButton)?.isHidden=true
        standardWindowButton(.zoomButton)?.isHidden=true
        body.frame=CGRect(origin:.zero,size:size);body.wantsLayer=true;contentView=body
        figure.inTrial=true;figure.autoresizingMask=[]
        body.addSubview(figure)
        func line(_ field:NSTextField,_ title:String,_ font:NSFont,_ color:NSColor,_ align:NSTextAlignment = .left) {
            field.stringValue=title;field.font=font
            field.textColor=color;field.alignment=align
            field.lineBreakMode = .byTruncatingTail
            body.addSubview(field)
        }
        for control in [tabs,speed] {
            control.selectedSegment=0;control.target=self
            control.segmentStyle = .rounded;control.focusRingType = .none
            body.addSubview(control)
        }
        tabs.setWidth(103,forSegment:0);tabs.setWidth(103,forSegment:1)
        tabs.action=#selector(switchTab);tabs.setAccessibilityLabel("试按或动作预览")
        speed.setWidth(57,forSegment:0);speed.setWidth(64,forSegment:1)
        speed.action=#selector(changeSpeed);speed.setAccessibilityLabel("动作预览速度")
        speed.toolTip="慢动作以一半速度预览，不影响桌面跟随"
        for button in [demo,enable,done] {
            button.bezelStyle = .rounded;button.target=self;button.focusRingType = .none
            body.addSubview(button)
        }
        demo.action=#selector(toggleDemo);demo.toolTip="循环演示键盘和触控板动作"
        done.action=#selector(doneTrial);done.toolTip="按 Esc 返回桌面"
        enable.action=#selector(requestMode)
        enable.toolTip="跨应用区分按键位置需要允许输入监控"
        line(prompt,"左手按 Q、A、Z，右手按 P",.systemFont(ofSize:15,weight:.semibold),.labelColor)
        line(label,"等待按键",.systemFont(ofSize:13,weight:.medium),.secondaryLabelColor,.right)
        line(status,"",.systemFont(ofSize:12.5,weight:.medium),.labelColor)
        line(note,"",.systemFont(ofSize:11.5),.secondaryLabelColor)
        for z in Zone.allCases {
            let cap=KeyCap(z,frame:.zero)
            cap.target=self;cap.action=#selector(clicked(_:))
            body.addSubview(cap);keys.append(cap)
        }
        let actions:[PreviewAction]=[.music,.watch,.sing,.drum,
            .approve,.giggle,.laugh,.doubt,
            .surprise,.holdChin,.sleep,.stretch,
            .head,.belly,.headset,.light,
            .drag,.spin,.earmuffs,.wake,
            .glance,.stare,.hands,.yawn]
        for a in actions {
            let cell=ActionCap(a,frame:.zero)
            cell.target=self;cell.action=#selector(choosePreview(_:))
            body.addSubview(cell);scenes.append(cell)
        }
        focusMark.fillColor=nil;focusMark.lineWidth=2.2;focusMark.zPosition=30
        focusMark.strokeColor=NSColor.controlAccentColor.cgColor
        focusMark.isHidden=true
        body.layer?.addSublayer(focusMark)
        switchTab()
        setAccess(live:live,pending:pending,reconnecting:reconnecting,paused:paused,closed:closed)
    }
    func setAccess(live:Bool,pending:Bool,reconnecting:Bool,paused:Bool,closed:Bool) {
        let current=TrialAccess(live:live,pending:pending,reconnecting:reconnecting,paused:paused,closed:closed)
        guard current != lastAccess else{return}
        lastAccess=current
        done.title=paused ? "返回暂停状态":closed ? "返回合盖休息":live ? "返回键区跟打":"返回节奏跟随"
        enable.isHidden=live || paused || closed
        enable.title=reconnecting ? "立即重试":pending ? "检查输入监控…":"开启跨应用跟打…"
        let state=paused ? "桌宠已暂停，预览不会解除暂停":closed ? "合盖休息中，预览时临时开盖":
            live ? "已允许输入监控，返回后跟打":reconnecting ? "已授权，正在重连键区":pending ? "等待输入监控授权，暂跟节奏":"仅在此窗口试按，无需授权"
        shortStatus=paused || closed || live ? state:reconnecting ? "键区正在重连":pending ? "等待输入监控授权":"窗口试按无需授权"
        status.toolTip=state
        if enable.isHidden && navigation===enable {focus(done)}
        layoutContents()
    }
    // Used only by the standalone, window-local art viewer. It links
    // neither the global input source nor the desktop application's settings.
    func prepareArtPreview() {
        title="奶蛙 · 原画表情预览"
        enable.isHidden=true
        done.title="关闭预览";done.toolTip="按 Esc 关闭预览"
        shortStatus="仅在窗口内试按"
        status.toolTip="按 Q 或 P，随时切回打字"
        let sizes=TrialSwitch(labels:["迷你","标准","放大"],trackingMode:.selectOne,
                              target:self,action:#selector(changeSize))
        sizes.segmentStyle = .rounded;sizes.focusRingType = .none
        sizes.selectedSegment=2
        sizes.setAccessibilityLabel("奶蛙预览尺寸")
        sizes.toolTip="迷你为 180 点，标准为 240 点。放大显示更多细节。"
        self.sizes=sizes;body.addSubview(sizes)
        layoutContents();showActions(true)
    }
    @objc private func changeSize() {layoutContents()}
    func fit(to rect:CGRect,center:Bool) {
        let size=Self.dimensions(rect.size)
        let x=center ? rect.midX-size.width/2:frame.minX
        let y=center ? rect.midY-size.height/2:frame.maxY-size.height
        let position=pt(clamp(x.rounded(),rect.minX,rect.maxX-size.width),clamp(y.rounded(),rect.minY,rect.maxY-size.height))
        setFrame(NSRect(origin:position,size:size),display:false)
        layoutContents()
    }
    private func layoutContents() {
        let w=body.bounds.width,h=body.bounds.height
        let compact=h<510,narrow=w<498
        let side:CGFloat=narrow ? 12:23
        let footer:CGFloat=h<360 ? 48:compact ? 54:66
        let row:CGFloat=compact ? 40:50
        let landscape=w>=620 && h<450
        let column:CGFloat=landscape ? min(round(w*0.36),w-438):0
        let left=side+column
        let panel=min(350,max(199,round(h*(h<360 ? 0.55:0.34)+(h<360 ? 25:125))))
        let split=landscape ? h-46:min(h-60,panel)
        body.split=split
        body.footer=footer
        tabs.frame=NSRect(x:round(w/2)-108,y:h-40,width:216,height:30)
        let maxHeight=landscape ? min(max(0,split-footer-6),column*0.75):min(max(0,h-split-50),(w-2*side)*0.75)
        let cap:CGFloat=sizes.map{[CGFloat(135),180,270][max(0,$0.selectedSegment)]} ?? maxHeight
        let fh=min(maxHeight,cap)
        let fx=landscape ? side/2+(column-fh*4/3)/2:(w-fh*4/3)/2
        let fy=landscape ? footer+(split-footer-fh)/2:split+4+(maxHeight-fh)/2
        figure.frame=NSRect(x:fx,y:fy,width:fh*4/3,height:fh)
        let bar=split-row/2
        demo.frame=NSRect(x:left-5,y:bar-16,width:101,height:32)
        speed.frame=NSRect(x:demo.frame.maxX+4,y:bar-15,width:132,height:30)
        let start=max(speed.frame.maxX+6,w-side-195)
        label.frame=NSRect(x:start,y:bar-10,width:w-side-start,height:19)
        prompt.frame=NSRect(x:left,y:bar-12,width:start-left-3,height:22)
        prompt.font = .systemFont(ofSize:narrow ? 13.5:15,weight:.semibold)
        func grid(_ controls:[NSButton],_ rows:CGFloat) {
            let extra:CGFloat=rows==4 ? 4:0
            let dx=(w-left-side-extra+4)/4
            let dy=(split-row-footer-(compact ? 3:8))/rows
            for (i,c) in controls.enumerated() {
                let x=left-2+dx*CGFloat(i%4)+(i%4>1 ? extra:0)
                let y=split-row-dy*CGFloat(i/4+1)
                c.frame=CGRect(x:x.rounded(),y:(y+2).rounded(),width:floor(dx-4),height:floor(dy-(compact ? 2:4)))
            }
        }
        grid(keys,4);grid(scenes,CGFloat((scenes.count+3)/4))
        let y=round(footer/2)
        let back:CGFloat=narrow ? 111:122
        let activate:CGFloat=narrow ? 138:148
        done.frame=NSRect(x:w-side-back+4,y:y-17,width:back,height:34)
        enable.frame=NSRect(x:done.frame.minX-activate-6,y:y-17,width:activate,height:34)
        sizes?.frame=enable.frame.insetBy(dx:0,dy:2)
        let textWidth=(enable.isHidden && sizes==nil ? done:enable).frame.minX-side-5
        status.stringValue=textWidth<195 ? shortStatus:status.toolTip ?? shortStatus
        status.frame=NSRect(x:side,y:y-1,width:textWidth,height:19)
        note.frame=NSRect(x:side,y:y-19,width:textWidth,height:18)
        updateNote()
        markFocus()
        body.needsDisplay=true
    }
    private func updateNote() {
        if sizes != nil {
            note.stringValue=note.frame.width>175 ? "⌘R 连播 8 个表情 · Esc 关闭":"⌘R 连播 · Esc 关闭"
            return
        }
        if note.frame.width<149 {note.stringValue="Esc 返回桌面";return}
        let small=note.frame.width<207
        note.stringValue=viewingActions ? (small ? "按字母试键 · Esc 返回":"按字母键试按 · Esc 返回桌面"):
            (small ? "Tab 选择 · Esc 返回":"Tab 选择控件 · Esc 返回桌面")
    }
    private func resetKeys() {
        fade?.cancel();farFade?.cancel();nearFade?.cancel();last=nil
        for k in keys {k.hot=false;k.active=false}
    }
    func clearPlayback() {
        resetKeys()
        typing=false;demo.title="日常演示";activeDemo=nil
        for a in scenes {a.playing=false}
        label.stringValue=viewingActions ? "选择动作":"等待按键"
        playAction?(nil,false,viewingActions && slow)
    }
    func showActions(_ show:Bool) {
        tabs.selectedSegment=show ? 1:0
        switchTab()
    }
    @objc func switchTab() {
        if navigation !== tabs {focus(nil)}
        for k in keys {k.isHidden=viewingActions}
        for a in scenes {a.isHidden = !viewingActions}
        prompt.isHidden=viewingActions
        speed.isHidden = !viewingActions;demo.isHidden = !viewingActions
        clearPlayback();updateNote()
    }
    @objc func changeSpeed(){speedChanged?(viewingActions && slow)}
    func setSlow(_ flag:Bool){speed.selectedSegment=flag ? 1:0;changeSpeed()}
    @objc func toggleDemo() {
        if typing {clearPlayback()} else {startTypingDemo()}
    }
    func startTypingDemo() {
        if !viewingActions {showActions(true)}
        resetKeys();activeDemo=nil;typing=true
        for a in scenes {a.playing=false}
        label.stringValue="正在演示 · 日常"
        demo.title="停止演示"
        playAction?(nil,true,slow)
    }
    @objc func choosePreview(_ item:ActionCap) {
        if !viewingActions {showActions(true)}
        resetKeys();typing=false;demo.title="日常演示"
        activeDemo=item.actionKind
        for a in scenes {a.playing=a===item}
        label.stringValue="正在预览 · "+item.actionKind.title
        playAction?(item.actionKind,false,slow)
    }
    func endPreview() {
        guard activeDemo != nil else{return}
        activeDemo=nil;scenes.forEach{$0.playing=false}
        label.stringValue="选择动作"
    }
    @objc func doneTrial(){close()}
    @objc func requestMode(){if !enable.isHidden && !finished {follow?()}}
    @objc func clicked(_ button:KeyCap){activate(button.zone)}
    func activate(_ z:Zone) {
        if viewingActions {showActions(false)}
        last=z
        for k in keys where k.zone.side==z.side {k.hot=false}
        for k in keys {k.active=k.zone==z}
        let cap=keys[z.rawValue];cap.hot=true
        label.stringValue=z.side.caption+"  ·  "+z.name
        let cool=DispatchWorkItem { [weak cap] in cap?.hot=false }
        if z.side == .far {farFade?.cancel();farFade=cool} else {nearFade?.cancel();nearFade=cool}
        DispatchQueue.main.asyncAfter(deadline:.now()+0.27,execute:cool)
        fade?.cancel()
        let expire=DispatchWorkItem { [weak self] in
            guard let self=self else{return}
            self.last=nil
            self.keys.forEach{$0.active=false}
            self.label.stringValue="等待按键"
        }
        fade=expire
        DispatchQueue.main.asyncAfter(deadline:.now()+1.5,execute:expire)
        picked?(z)
    }
    private func markFocus() {
        CATransaction.begin();CATransaction.setDisableActions(true)
        defer {CATransaction.commit()}
        guard let item=navigation,!item.isHidden else {focusMark.isHidden=true;return}
        focusMark.isHidden=false
        focusMark.frame=body.bounds
        let r=item.frame.insetBy(dx:item is ActionCap || item is KeyCap ? -0.5:1,dy:0)
        focusMark.path=CGPath(roundedRect:r,cornerWidth:10,cornerHeight:10,transform:nil)
    }
    private func focus(_ next:NSControl?) {
        navigation=next
        makeFirstResponder(next)
        markFocus()
    }
    private func traverse(_ dir:Int) {
        var order:[NSControl]=[tabs]
        if viewingActions {order.append(contentsOf:[demo,speed]);order.append(contentsOf:scenes)}
        else {order.append(contentsOf:keys)}
        if let sizes=sizes {order.append(sizes)}
        if !enable.isHidden {order.append(enable)}
        order.append(done)
        let current=order.firstIndex(where:{$0===navigation}) ?? (dir>0 ? -1:0)
        focus(order[(current+dir+order.count)%order.count])
    }
    private func navigate(_ code:UInt16) {
        let dx=code==123 ? -1:code==124 ? 1:0
        let dy=code==126 ? -1:code==125 ? 1:0
        if navigation===tabs && dx != 0 {showActions(dx>0);return}
        if navigation===speed && dx != 0 {setSlow(dx>0);return}
        if let sizes=sizes,navigation===sizes && dx != 0 {
            sizes.selectedSegment=max(0,min(2,sizes.selectedSegment+dx));changeSize();return
        }
        let grid:[NSControl]
        if viewingActions {grid=scenes} else {grid=keys}
        if let current=grid.firstIndex(where:{$0===navigation}) {
            let row=current/4,col=current%4
            let index=min(max(row+dy,0),grid.count/4-1)*4+min(max(col+dx,0),3)
            focus(grid[index])
        } else if navigation==nil || dy>0 && (navigation===tabs || navigation===speed || navigation===demo) {
            focus(grid.first)
        } else {traverse(dx+dy)}
    }
    override func sendEvent(_ event:NSEvent) {
        if event.type == .leftMouseDown && navigation != nil {focus(nil)}
        if event.type == .keyDown {
            let code=event.keyCode
            if event.modifierFlags.contains(.command) {
                if code==13 {close();return}
                if code==12 {NSApp.terminate(nil);return}
                super.sendEvent(event);return
            }
            if event.modifierFlags.contains(.control) {super.sendEvent(event);return}
            if code==53 {close();return}
            if code==48 {traverse(event.modifierFlags.contains(.shift) ? -1:1);return}
            if (123...126).contains(code) && (navigation != nil || viewingActions) {navigate(code);return}
            if (code==36 || code==49 || code==76) && (navigation != nil || viewingActions) {
                guard !event.isARepeat else{return}
                if navigation===tabs {showActions(!viewingActions)}
                else if navigation===speed {setSlow(!slow)}
                else if let sizes=sizes,navigation===sizes {sizes.selectedSegment=(sizes.selectedSegment+1)%3;changeSize()}
                else if let button=navigation as? NSButton {button.performClick(nil)}
                else if typing {toggleDemo()}
                else if let scene=scenes.first(where:{$0.playing}) ?? scenes.first {focus(scene);choosePreview(scene)}
                return
            }
            if !event.isARepeat,let z=Zone.physical(code){focus(nil);activate(z)}
            return
        }
        super.sendEvent(event)
    }
    override func close() {
        if finished{return}
        finished=true
        fade?.cancel();farFade?.cancel();nearFade?.cancel()
        super.close()
        dismissed?()
        dismissed=nil;picked=nil;follow=nil;playAction=nil;speedChanged=nil
    }
}
