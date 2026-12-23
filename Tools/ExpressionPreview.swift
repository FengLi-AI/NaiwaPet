import AppKit
import QuartzCore

// A local viewer built from the production renderer and TrialWindow only.
// The executable has no keyboard tap, system observers or shared preferences.
@main final class ExpressionPreview:NSObject,NSApplicationDelegate {
    private var pilot=Pilot()
    private var clock=PreviewClock()
    private var window:TrialWindow!
    private var timer:Timer?
    private let highlights:[PreviewAction]=[.doubt,.surprise,.giggle,.hands,.drag,.earmuffs,.head,.sing]
    private var queue=ArraySlice<PreviewAction>()
    private var advancing=false
    private var testTime:Double?
    private var now:Double {testTime ?? CACurrentMediaTime()}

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
        actions.addItem(withTitle:"连播八个表情",action:#selector(replay),keyEquivalent:"r").target=self
        actions.addItem(.separator())
        actions.addItem(withTitle:"关闭预览",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        actions.addItem(withTitle:"退出奶蛙动作预览",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        NSApp.mainMenu=menu
        let frame=NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:900,height:760)
        let w=TrialWindow(rig,available:frame.size,live:false,pending:false,paused:false,closed:false)
        window=w
        pilot.set(.trial,at:now)
        w.picked={ [weak self] zone in
            guard let self=self else{return}
            self.pilot.tap(zone,self.clock.now(self.now),manual:true)
            self.render()
        }
        w.playAction={ [weak self] action,typing,slow in
            guard let self=self else{return}
            if !self.advancing {self.queue=[]}
            let now=self.now
            self.clock.setSlow(slow,at:now)
            self.pilot.changePreview(action,typing:typing,at:self.clock.now(now))
            self.render()
        }
        w.speedChanged={ [weak self] slow in
            guard let self=self else{return}
            self.clock.setSlow(slow,at:self.now)
        }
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
        replay()
    }

    @objc private func replay() {
        window.showActions(true)
        queue=highlights[...]
        advance()
    }

    private func advance() {
        guard let action=queue.popFirst(),
              let cell=window.scenes.first(where:{$0.actionKind == action}) else{return}
        advancing=true
        defer {advancing=false}
        window.choosePreview(cell)
    }

    private func render() {
        display(pilot.step(clock.now(now)))
    }
    private func display(_ state:ActionState) {
        window.figure.display(state)
        if !pilot.director.previewing && !pilot.previewTyping {
            window.endPreview()
            if !queue.isEmpty {advance()}
        }
    }

    private func checkViewer() {
        // Even when the self-test advances a whole action in one tick, UI
        // callbacks must start the next one on the same monotonic timeline.
        testTime=now
        let w=window!
        precondition(w.enable.isHidden && w.viewingActions && w.figure.hasAtlas)
        let content=w.contentView!
        let sizes=content.subviews.compactMap{$0 as? NSSegmentedControl}.first{$0.segmentCount==3}!
        let peaks:[(Double,FaceCel)]=[(0.70,.dismiss),(0.25,.snap),(0.55,.puff),(0.64,.sigh),
                                     (0.21,.upward),(0.53,.wince),(0.57,.fond),(1.93,.song)]
        for (i,width) in [180,240,360].enumerated() {
            sizes.selectedSegment=i
            sizes.sendAction(sizes.action,to:sizes.target)
            content.layoutSubtreeIfNeeded()
            precondition(w.figure.frame.width<=CGFloat(width+7))
            if content.bounds.height>650 {precondition(w.figure.frame.width>=CGFloat(width-7))}
            let key=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.command,
                timestamp:now,windowNumber:w.windowNumber,context:nil,
                characters:"r",charactersIgnoringModifiers:"r",isARepeat:false,keyCode:15)!
            precondition(NSApp.mainMenu!.performKeyEquivalent(with:key))
            for (action,sample) in zip(highlights,peaks) {
                let run=pilot.director.preview!
                precondition(run.action==action && w.scenes.first{$0.playing}?.actionKind==action)
                let peak=run.cue!.started+sample.0
                for j in 0...Int((peak-run.start)*60) {_=pilot.step(run.start+Double(j)/60)}
                testTime=peak
                let state=pilot.step(peak)
                precondition(state.face.features.drawing == .pose(sample.1))
                display(state)
                content.layoutSubtreeIfNeeded();content.displayIfNeeded();CATransaction.flush()
                let figure=w.figure
                let pic=drawScene(figure.bounds,scale:2,background:0xf5f6fa){c in
                    if !figure.isFlipped {c.translateBy(x:0,y:figure.bounds.height);c.scaleBy(x:1,y:-1)}
                    figure.layer!.render(in:c)
                }
                exportPNG(pic,".build/Tests/viewer-\(width)-\(action).png")
                for j in 1...Int((run.end-peak)*60) {_=pilot.step(peak+Double(j)/60)}
                testTime=run.end+0.02
                display(pilot.step(now))
            }
            precondition(queue.isEmpty && !pilot.director.previewing)
        }
        print("PASS Command-R, eight expressions, three native sizes and no automatic restart")
        replay()
        let cell=w.scenes.first{$0.actionKind == .laugh}!
        w.choosePreview(cell)
        precondition(queue.isEmpty)
        var frame=ActionState()
        let start=pilot.director.preview!.start
        for i in 0...151 {frame=pilot.step(start+Double(i)/60)}
        testTime=start+151.0/60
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
        replay();w.setSlow(true);precondition(clock.slow && !queue.isEmpty)
        w.activate(.qw)
        precondition(queue.isEmpty && !clock.slow && !w.viewingActions && !pilot.director.previewing && pilot.recent == .qw)
        print("PASS isolated trial, preview sizes, bend, time switch, Q and dismissal")
        w.close()
    }
}
