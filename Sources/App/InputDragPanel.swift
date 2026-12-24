import AppKit

// The draggable object is the running .app, never its icon file, an alias,
// the installer, or another build returned by Launch Services.
final class InputAppTile:NSView,NSDraggingSource {
    let applicationURL:URL
    private let icon:NSImage
    private var start:NSPoint?
    private(set) var dragging=false
    var finished:((Bool)->Void)?
    var reveal:(()->Void)?
    override var mouseDownCanMoveWindow:Bool {false}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func resetCursorRects(){addCursorRect(bounds,cursor:.openHand)}
    override func viewDidChangeEffectiveAppearance(){super.viewDidChangeEffectiveAppearance();needsDisplay=true}
    init(application:URL) {
        applicationURL=application
        icon=NSWorkspace.shared.icon(forFile:application.path)
        super.init(frame:.zero)
        toolTip="按住图标，拖入系统设置的「输入监控」列表"
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("奶蛙桌宠应用，可拖入输入监控列表")
        setAccessibilityHelp("按下可在访达中显示当前应用。")
    }
    required init?(coder:NSCoder){fatalError()}
    override func accessibilityPerformPress()->Bool {reveal?();return true}
    override func draw(_ dirtyRect:NSRect) {
        let border=NSBezierPath(roundedRect:bounds.insetBy(dx:1,dy:1),xRadius:15,yRadius:15)
        let accent=NSColor.controlAccentColor
        accent.withAlphaComponent(dragging ? 0.15:0.07).setFill();border.fill()
        accent.withAlphaComponent(0.52).setStroke()
        border.lineWidth=1.15
        border.setLineDash([4,3],count:2,phase:0)
        border.stroke()
        let r=CGRect(x:bounds.midX-33,y:bounds.midY-24,width:66,height:66)
        icon.draw(in:r,from:.zero,operation:.sourceOver,fraction:dragging ? 0.42:1)
        let name=NSAttributedString(string:"奶蛙桌宠.app",attributes:[
            .font:NSFont.systemFont(ofSize:12.5,weight:.semibold),.foregroundColor:NSColor.labelColor])
        name.draw(at:CGPoint(x:round(bounds.midX-name.size().width/2),y:8))
    }
    func dragItem(at p:NSPoint)->NSDraggingItem {
        let item=NSDraggingItem(pasteboardWriter:applicationURL as NSURL)
        item.setDraggingFrame(CGRect(x:p.x-28,y:p.y-28,width:56,height:56),contents:icon)
        return item
    }
    override func mouseDown(with event:NSEvent) {start=event.locationInWindow}
    override func mouseUp(with event:NSEvent) {start=nil}
    override func mouseDragged(with event:NSEvent) {
        let p=event.locationInWindow
        guard let origin=start,!dragging,hypot(p.x-origin.x,p.y-origin.y)>=3 else{return}
        start=nil;dragging=true;needsDisplay=true
        let item=dragItem(at:convert(p,from:nil))
        let session=beginDraggingSession(with:[item],event:event,source:self)
        session.animatesToStartingPositionsOnCancelOrFail=true
    }
    static func operations(_ context:NSDraggingContext)->NSDragOperation {
        context == .outsideApplication ? [.copy,.link,.generic]:[]
    }
    func draggingSession(_ session:NSDraggingSession,sourceOperationMaskFor context:NSDraggingContext)->NSDragOperation {
        Self.operations(context)
    }
    func ignoreModifierKeys(for session:NSDraggingSession)->Bool {true}
    func draggingSession(_ session:NSDraggingSession,endedAt point:NSPoint,operation:NSDragOperation) {
        dragging=false;needsDisplay=true
        finished?(!operation.isEmpty)
    }
}

// Separate nonactivating panel, so clicking and dragging from the background
// doesn't pull the full permission window in front of System Settings.
final class InputDragPanel:NSPanel {
    let tile:InputAppTile
    let instruction=NSTextField(wrappingLabelWithString:"")
    private let heading=NSTextField(labelWithString:"拖入输入监控")
    let showFile=NSButton(title:"在访达中显示",target:nil,action:nil)
    private var lastPlacement:CGRect?
    var dismissed:(()->Void)?
    var dropped:(()->Void)?
    override var canBecomeKey:Bool {false}
    override var canBecomeMain:Bool {false}

    init(application:URL) {
        tile=InputAppTile(application:application)
        super.init(contentRect:CGRect(x:0,y:0,width:224,height:224),
                   styleMask:[.titled,.closable,.nonactivatingPanel,.fullSizeContentView],
                   backing:.buffered,defer:false)
        isReleasedWhenClosed=false;isExcludedFromWindowsMenu=true
        title="奶蛙桌宠 · 拖入输入监控"
        titleVisibility = .hidden;titlebarAppearsTransparent=true
        isMovableByWindowBackground=true
        hidesOnDeactivate=false;becomesKeyOnlyIfNeeded=true;isFloatingPanel=true
        level = .floating
        collectionBehavior=[.moveToActiveSpace,.fullScreenNone,.ignoresCycle]
        standardWindowButton(.miniaturizeButton)?.isHidden=true
        standardWindowButton(.zoomButton)?.isHidden=true
        let surface=NSView(frame:CGRect(x:0,y:0,width:224,height:224))
        surface.wantsLayer=true;contentView=surface
        heading.alignment = .center;heading.font = .systemFont(ofSize:14,weight:.semibold)
        heading.frame=CGRect(x:30,y:192,width:164,height:21)
        tile.frame=CGRect(x:14,y:91,width:196,height:96)
        instruction.alignment = .center
        instruction.font = .systemFont(ofSize:12.5)
        instruction.textColor = .secondaryLabelColor
        instruction.maximumNumberOfLines=3
        instruction.frame=CGRect(x:10,y:37,width:204,height:46)
        instruction.preferredMaxLayoutWidth=204
        showFile.bezelStyle = .rounded;showFile.controlSize = .regular
        showFile.frame=CGRect(x:44,y:9,width:136,height:28)
        showFile.target=self;showFile.action=#selector(revealFile)
        for v in [heading,tile,instruction,showFile] as [NSView] {surface.addSubview(v)}
        tile.reveal={ [weak self] in self?.revealFile() }
        tile.finished={ [weak self] accepted in
            self?.explain(accepted);self?.dropped?()
        }
        explain(nil)
    }
    private func explain(_ accepted:Bool?) {
        switch accepted {
        case nil:instruction.stringValue="把上方图标拖进「输入监控」列表\n再打开奶蛙的开关"
        case true:instruction.stringValue="请打开奶蛙的开关\n按系统提示退出并重新打开"
        case false:instruction.stringValue="若列表不接收，点「＋」\n把图标拖进文件选择窗口"
        }
    }
    @objc private func revealFile() {
        NSWorkspace.shared.activateFileViewerSelecting([tile.applicationURL])
    }
    override func close(){
        let onClose=dismissed
        dismissed=nil;dropped=nil;tile.finished=nil
        super.close();onClose?()
    }
    // Prefer a free side, then an area below the settings window. With a
    // maximised window, cover only its left sidebar, away from the drop list.
    static func placement(by pane:CGRect,area:CGRect,size:CGSize)->CGRect {
        let gap:CGFloat=12
        let left=pane.minX-gap-size.width,right=pane.maxX+gap
        var x=left,y=pane.maxY-size.height-52
        if left<area.minX+4 {
            if right+size.width<=area.maxX-4 {x=right}
            else if pane.minY-gap-size.height>=area.minY {
                x=pane.midX-size.width/2;y=pane.minY-gap-size.height
            } else {
                x=pane.minX+7;y=pane.minY+14
            }
        }
        return CGRect(origin:CGPoint(x:clamp(x.rounded(),area.minX,max(area.minX,area.maxX-size.width)),
                                     y:clamp(y.rounded(),area.minY,max(area.minY,area.maxY-size.height))),size:size)
    }
    func align(to pane:CGRect?) {
        if tile.dragging {return}
        guard let pane=pane,let screen=NSScreen.screens.max(by:{ a,b in
            let l=a.frame.intersection(pane),r=b.frame.intersection(pane)
            return l.width*l.height<r.width*r.height
        }),screen.frame.intersects(pane) else{if isVisible {orderOut(nil)};return}
        let rect=Self.placement(by:pane,area:screen.visibleFrame,size:frame.size)
        // Keep a user's manual placement when only the one-second poll ran.
        if lastPlacement != rect {setFrame(rect,display:true);lastPlacement=rect}
        if !isVisible {orderFrontRegardless()}
    }
}
