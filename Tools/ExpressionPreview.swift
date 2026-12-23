import AppKit
import QuartzCore

// A local viewer built from the production renderer and TrialWindow only.
// The executable has no keyboard tap, system observers or shared preferences.
@main final class ExpressionPreview:NSObject,NSApplicationDelegate {
    private var pilot=Pilot()
    private var clock=PreviewClock()
    private var window:TrialWindow!
    private var timer:Timer?

    static func main() {
        let app=NSApplication.shared
        let delegate=ExpressionPreview()
        app.setActivationPolicy(.regular)
        app.delegate=delegate
        withExtendedLifetime(delegate) {app.run()}
    }

    func applicationDidFinishLaunching(_ notification:Notification) {
        let resources=Bundle.main.resourceURL!
        let rig:Theatre
        do {rig=Theatre(try SourceArt(resources))}
        catch {NSAlert(error:error).runModal();NSApp.terminate(nil);return}
        let menu=NSMenu(),item=NSMenuItem(),actions=NSMenu()
        menu.addItem(item);item.submenu=actions
        actions.addItem(withTitle:"关闭预览",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        actions.addItem(withTitle:"退出奶蛙动作预览",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        NSApp.mainMenu=menu
        let frame=NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:900,height:760)
        let w=TrialWindow(rig,available:frame.size,live:false,pending:false,paused:false,closed:false)
        window=w
        pilot.set(.trial,at:CACurrentMediaTime())
        w.picked={ [weak self] zone in
            guard let self=self else{return}
            self.pilot.tap(zone,self.clock.now(CACurrentMediaTime()),manual:true)
            self.render()
        }
        w.playAction={ [weak self] action,typing,slow in
            guard let self=self else{return}
            let now=CACurrentMediaTime()
            self.clock.setSlow(slow,at:now)
            self.pilot.changePreview(action,typing:typing,at:self.clock.now(now))
            self.render()
        }
        w.speedChanged={ [weak self] slow in self?.clock.setSlow(slow,at:CACurrentMediaTime()) }
        w.dismissed={ [weak self] in
            self?.timer?.invalidate()
            NSApp.terminate(nil)
        }
        w.prepareArtPreview()
        w.fit(to:frame,center:true)
        w.makeKeyAndOrderFront(nil)
        if CommandLine.arguments.contains("--check") {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.32) { [weak self] in self?.checkViewer() }
            return
        }
        NSApp.activate(ignoringOtherApps:true)
        let timer=Timer(timeInterval:1.0/48,repeats:true) { [weak self] _ in
            guard let self=self,self.window.occlusionState.contains(.visible) else{return}
            self.render()
        }
        self.timer=timer
        RunLoop.main.add(timer,forMode:.common)
        if let cell=w.scenes.first(where:{$0.actionKind == .glance}) {w.choosePreview(cell)}
    }

    private func render() {
        let state=pilot.step(clock.now(CACurrentMediaTime()))
        window.figure.display(state)
        if !pilot.director.previewing && !pilot.previewTyping {window.endPreview()}
    }

    private func checkViewer() {
        let w=window!
        precondition(w.enable.isHidden && w.viewingActions && w.figure.hasAtlas)
        let content=w.contentView!
        let sizes=content.subviews.compactMap{$0 as? NSSegmentedControl}.first{$0.segmentCount==3}!
        for (i,width) in [180,240,360].enumerated() {
            sizes.selectedSegment=i
            sizes.sendAction(sizes.action,to:sizes.target)
            content.layoutSubtreeIfNeeded()
            precondition(w.figure.frame.width<=CGFloat(width+7))
            if content.bounds.height>650 {precondition(w.figure.frame.width>=CGFloat(width-7))}
        }
        let cell=w.scenes.first{$0.actionKind == .laugh}!
        w.choosePreview(cell)
        var frame=ActionState()
        let start=pilot.director.preview!.start
        for i in 0...151 {frame=pilot.step(start+Double(i)/60)}
        precondition(frame.laugh?.cel == .doubled)
        w.figure.display(frame)
        content.layoutSubtreeIfNeeded();content.displayIfNeeded();CATransaction.flush()
        let shot=drawScene(content.bounds,scale:2,background:0xf5f5f8) {c in
            c.translateBy(x:0,y:content.bounds.height);c.scaleBy(x:1,y:-1)
            content.layer!.render(in:c)
        }
        exportPNG(shot,".build/Tests/viewer.png")
        let data=shot.dataProvider!.data!
        let bytes=CFDataGetBytePtr(data)!
        var yellow=0
        for y in stride(from:0,to:shot.height,by:4) {
            for x in stride(from:0,to:shot.width,by:4) {
                let p=bytes+y*shot.bytesPerRow+x*4
                if p[2]>200 && p[1]>130 && p[0]<118 {yellow+=1}
            }
        }
        guard yellow>180 else {print("FAIL preview has no visible pet");exit(7)}
        w.setSlow(true);precondition(clock.slow)
        w.activate(.qw)
        precondition(!clock.slow && !w.viewingActions && !pilot.director.previewing && pilot.recent == .qw)
        print("PASS isolated trial, preview sizes, bend, time switch, Q and dismissal")
        w.close()
    }
}
