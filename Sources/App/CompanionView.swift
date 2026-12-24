import AppKit
import QuartzCore

final class DesktopPanel:NSPanel {
    override var canBecomeKey:Bool {false}
    override var canBecomeMain:Bool {false}
}

final class CompanionView:NSView {
    let rig:Theatre
    private let scene=CALayer(),base=CALayer(),front=CALayer(),rear=CALayer()
    private let laughing=CALayer(),desk=CALayer()
    private var laughCel:LaughCel?
    private let head=CALayer(),eyes=CALayer(),lid=CALayer(),lamp=CALayer(),tucked=CALayer()
    private let upperPalm=CALayer(),throat=CALayer(),holdBehind=CALayer(),holdFront=CALayer()
    private let cup=CALayer(),cupSkin=CALayer(),cupShadow=CALayer()
    private var last=ActionState()
    private var lastPose=Stance.keys
    private var lastBearing=Bearing.desk
    private var lastFeatures=Features()
    private var lastStage=CGAffineTransform.identity
    private var lastFrameBounds=[farRegion,nearRegion]
    private var lastMetal:CGFloat=0,lastStow:CGFloat = -1
    private var lastShoulder:CGFloat=0
    private let edgeLayers=[CAShapeLayer(),CAShapeLayer(),CAShapeLayer()]
    private var rested=[Int:CGImage]()
    private var activeStamp=[0,0]
    private let atlas=Atlas(Bundle.main.resourceURL!.appendingPathComponent("Gestures.cels"))
    var hasAtlas:Bool {atlas != nil}
    private(set) var cacheHits=0
    private(set) var handDraws=0
    var fineDetail=false {didSet {invalidatePoses();lastShut = -1}}
    private var resolution:CGFloat=0
    private var lastFront:Reach?,lastRear:Reach?
    private var lastGaze=CGPoint(x:99,y:99),lastShut:CGFloat = -1
    private var previousAngle:CGFloat = -1
    private(set) var changes=0
    private(set) var still=false
    var logoLights=true {didSet {display(last)}}
    var keyLights=true {didSet {invalidatePoses()}}
    var inTrial=false {didSet {cancelGestures();updateAccessibility()}}
    var firstHover:(()->Void)?
    var hideTip:(()->Void)?
    var hintText="" {didSet {updateHint()}}
    private let ripple=CAShapeLayer()
    var hasFeedback:Bool {ripple.animation(forKey:"tap") != nil}
    var pausePoint:CGPoint {pt(controls.frame.minX+15,controls.frame.midY)}
    var quitPoint:CGPoint {pt(controls.frame.minX+46,controls.frame.midY)}
    private func updateAccessibility() {
        setAccessibilityLabel(inTrial ? "奶蛙动作画面":"奶蛙桌宠。可摸头、点耳罩、戳肚子、点苹果标志，双击试按键区。拖动可移动，右键显示选项。")
        if inTrial {setAccessibilityCustomActions([]);return}
        let play=NSAccessibilityCustomAction(name:"试按键区") { [weak self] in self?.testKeys?();return true }
        let rest=NSAccessibilityCustomAction(name:paused ? "继续动作":"暂停动作") { [weak self] in self?.toggle?();return true }
        setAccessibilityCustomActions([play,rest])
    }
    private func updateHint() {
        let text=over && !moved && hover != nil ? (hover==1 ? "退出奶蛙桌宠":paused ? "继续动作":"暂停动作"):hintText
        let next:String?=inTrial || text.isEmpty ? nil:text
        if toolTip != next {toolTip=next;setAccessibilityHelp(next)}
    }
    private func feedback(at point:CGPoint) {
        // Acknowledge the press immediately while macOS disambiguates a double click.
        CATransaction.begin();CATransaction.setDisableActions(true)
        ripple.position=convert(point,from:nil)
        let dim=CABasicAnimation(keyPath:"opacity")
        dim.fromValue=0.98;dim.toValue=0
        let group=CAAnimationGroup()
        group.animations=[dim]
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let size=CABasicAnimation(keyPath:"transform.scale")
            size.fromValue=0.62;size.toValue=1.6
            group.animations=[dim,size]
        }
        group.duration=0.27
        ripple.add(group,forKey:"tap")
        CATransaction.commit()
    }
    var testKeys:(()->Void)?
    private var tracking:NSTrackingArea?
    private var tapLocation=NSPoint.zero
    private var origin=NSPoint.zero
    private var moved=false
    private var pressed:Int?
    private var over=false
    private var hover:Int?
    private var hideControls:DispatchWorkItem?
    private let controls=CALayer()
    private var paused=false
    var tapped:((PetPart)->Void)?
    var carried:((CGPoint,Bool)->Void)?
    var hoverAt:((CGPoint)->Void)?
    private var delayedTap:DispatchWorkItem?
    private var lastDragPoint=CGPoint.zero
    func cancelGestures() {
        delayedTap?.cancel();delayedTap=nil
        hideControls?.cancel();pressed=nil;moved=false;over=false;hover=nil;ripple.removeAllAnimations()
        updateControls()
    }
    // Reverse the actual CALayer transforms, including the perspective hinge,
    // before testing the original illustration coordinates.
    func partAt(_ point:NSPoint)->PetPart {
        guard let root=layer else{return .other}
        let local=convert(point,from:nil)
        let s=scene.convert(local,from:root)
        let p=pt(s.x+stage.minX,stage.maxY-s.y)
        let onLid=p.applying(last.fold.plane.inverted())
        if last.fold.gloss>0.25 && topPanel.contains(onLid) &&
            hypot((onLid.x-lampCenter.x)/67,(onLid.y-lampCenter.y)/87)<1.0 {return .logo}
        if let sample=last.laugh {
            guard !floorEdge.contains(p) && !topPanel.contains(onLid) else{return .other}
            return sample.part(at:p)
        }
        let localHead=head.convert(local,from:root)
        let h=pt(headFrame.minX+localHead.x,headFrame.maxY-localHead.y)
        let nearEar=h.applying(last.face.unseat.inverted())
        if last.face.bearing.isCup(nearEar) {
            return .headphone
        }
        if last.face.bearing.isFace(h) {return .head}
        if emptyBody.contains(p) && !floorEdge.contains(p) && !topPanel.contains(onLid) {return .belly}
        return .other
    }
    var toggle:(()->Void)?
    var quit:(()->Void)?
    var constrain:((NSPoint)->Void)?
    var showMenu:((NSEvent)->Void)?


    init(frame:NSRect,rig:Theatre) {
        self.rig=rig
        super.init(frame:frame)
        wantsLayer=true
        layer?.isOpaque=false
        layer?.backgroundColor=NSColor.clear.cgColor
        layer?.masksToBounds=true
        func part(_ l:CALayer,_ parent:CALayer,_ rect:CGRect,_ image:CGImage?=nil,_ anchor:CGPoint?=nil,container:CGRect=stage) {
            l.isOpaque=false
            l.actions=Dictionary(uniqueKeysWithValues:["position","anchorPoint","bounds","contents","hidden","opacity","transform","sublayers"].map{($0,NSNull())})
            l.contentsGravity = .resize
            l.minificationFilter = (l===front || l===rear || l===eyes) ? .linear:.trilinear
            l.magnificationFilter = .linear
            let a=anchor ?? pt(rect.minX,rect.maxY)
            l.anchorPoint=pt((a.x-rect.minX)/rect.width,(rect.maxY-a.y)/rect.height)
            l.position=pt(a.x-container.minX,container.maxY-a.y)
            l.bounds=CGRect(origin:.zero,size:rect.size)
            l.contents=image
            parent.addSublayer(l)
        }
        part(scene,layer!,stage)
        part(base,scene,stage,rig.base)
        part(rear,scene,farRegion)
        part(front,scene,nearRegion)
        part(tucked,scene,tuckFrame,rig.sleep)
        part(holdBehind,scene,holdBox)
        part(throat,scene,neckFrame,rig.throat)
        part(head,scene,headFrame,rig.head,pt(962,469))
        part(eyes,head,faceFrame,container:headFrame)
        part(cupSkin,head,contactRect,rig.cheek,container:headFrame)
        part(cupShadow,head,contactRect,rig.cupContact,cupPivot,container:headFrame)
        part(cup,head,cupRect,rig.earPiece,cupPivot,container:headFrame)
        part(upperPalm,scene,handFrontRect)
        part(holdFront,scene,holdBox)
        part(laughing,scene,stage,nil,LaughSample.seat)
        part(desk,scene,stage,rig.laughter.deck)
        laughing.isHidden=true;desk.isHidden=true
        for (i,l) in edgeLayers.enumerated(){
            part(l,scene,stage)
            l.fillColor=nil
            l.strokeColor=ink([0x747381,0xb7b7c5,0xeeeeff][i])
            l.lineJoin = .round
        }
        part(lid,scene,lidFrame,rig.lid,pt(224,666))
        part(lamp,lid,lampRect,rig.lamp,container:lidFrame)
        ripple.path=CGPath(ellipseIn:CGRect(x:-7,y:-7,width:14,height:14),transform:nil)
        ripple.fillColor=ink(0xffeeaa,0.36);ripple.lineWidth=1.6
        ripple.strokeColor=ink(0xffffff);ripple.opacity=0
        ripple.shadowColor=ink(0xa3560c);ripple.shadowOffset = .zero
        ripple.shadowRadius=1.2;ripple.shadowOpacity=0.66
        layer!.addSublayer(ripple)
        part(controls,layer!,CGRect(x:0,y:0,width:62,height:30))
        controls.isHidden=true
        autoresizingMask=[.width,.height]
        setAccessibilityElement(true)
        updateAccessibility()
        layoutLayers()
    }
    required init?(coder:NSCoder){fatalError()}
    override var isOpaque:Bool {false}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func layout(){super.layout();layoutLayers()}
    private func invalidatePoses(){lastFront=nil;lastRear=nil;activeStamp=[0,0]}
    private func layoutLayers() {
        guard bounds.width>1 else {return}
        let r=clamp((bounds.width/640*16).rounded(.up)/16,0.375,1)
        if resolution != r {resolution=r;invalidatePoses();rested.removeAll();lastShut = -1}
        CATransaction.begin();CATransaction.setDisableActions(true)
        controls.frame=CGRect(x:2,y:bounds.maxY-32,width:62,height:30)
        previousAngle = -1
        display(last)
        CATransaction.commit()
    }
    private func padCorrection(_ hand:Reach)->CGAffineTransform {
        // Align the exact fingertip and hold the shoulder fixed between two
        // adjacent, pre-painted pad locations. Rotation is about 1 degree.
        let shoulder=pt(1090,535)
        let baked=KeyFrames.pose(hand.stamp).world(nearTips[0])-shoulder
        let actual=hand.world(nearTips[0])-shoulder
        let d=baked.x*baked.x+baked.y*baked.y
        let a=(actual.x*baked.x+actual.y*baked.y)/d
        let b=(actual.x*baked.y-actual.y*baked.x)/d
        let u=shoulder.x-nearRegion.minX,v=nearRegion.maxY-shoulder.y
        return CGAffineTransform(a:a,b:b,c:-b,d:a,tx:u*(1-a)+v*b,ty:v*(1-a)-u*b)
    }
    private func showArm(_ r:Reach,_ l:CALayer) {
        let near=r.side == .near
        let slot=near ? 1:0
        let rect=r.raised != .keys ? flightBox:(near ? nearRegion:farRegion)
        if lastFrameBounds[slot] != rect {
            l.setAffineTransform(.identity)
            l.bounds=CGRect(origin:.zero,size:rect.size)
            l.position=pt(rect.minX-stage.minX,stage.maxY-rect.maxY)
            lastFrameBounds[slot]=rect;activeStamp[slot]=0
        }
        let useStrip=resolution<=KeyFrames.resolution && !fineDetail && atlas != nil
        if useStrip && r.stamp>0 {
            l.setAffineTransform(r.stamp>KeyFrames.totalKeys && r.stamp<=KeyFrames.lastCursor ? padCorrection(r):.identity)
            if activeStamp[slot]==r.stamp {return}
            if let im=atlas?.image(r.stamp,glow:keyLights) {
                cacheHits+=1;activeStamp[slot]=r.stamp
                l.contents=im
                return
            }
        }
        activeStamp[slot]=0
        l.setAffineTransform(.identity)
        let atRest=(useStrip && r.stamp == -1) || (r.active==nil && r.travel == .zero && r.height==0 && r.angle==0)
        if atRest,let buffered=rested[slot] {l.contents=buffered;return}
        let pose=atRest ? Reach(side:r.side):r
        let im=drawScene(rect,scale:resolution){c in rig.arm(c,pose,glow:keyLights)}
        if atRest {rested[slot]=im}
        handDraws+=1
        l.contents=im
    }
    // Used by the native window tests. At contact the moving arms must be
    // fully hidden and in flight neither contact cel may remain visible.
    var singleFoldPose:Bool {
        guard !still,!scene.isHidden,tucked.isHidden,upperPalm.isHidden else{return false}
        if let sample=last.laugh {
            return laughCel==sample.cel && !desk.isHidden && !laughing.isHidden &&
                [front,rear,holdBehind,holdFront,head,throat].allSatisfy{$0.isHidden}
        }
        guard desk.isHidden,laughing.isHidden,!head.isHidden,!throat.isHidden else{return false}
        if holdBehind.isHidden {
            return holdFront.isHidden && !front.isHidden && !rear.isHidden &&
                front.opacity==1 && rear.opacity==1
        }
        return front.isHidden && rear.isHidden && holdBehind.opacity==1 &&
            (holdFront.isHidden || holdFront.opacity==1)
    }
    // A single drawing owns the two arms at peak laughter. Keep the
    // original keyboard, hinge, edge highlights and lamp above the drawing.
    private func presentLaugh(_ sample:LaughSample?) -> Bool {
        guard let sample=sample else {
            if laughCel != nil {
                laughCel=nil;desk.isHidden=true;laughing.isHidden=true
                base.contents=rig.base;throat.isHidden=false;head.isHidden=false
            }
            return false
        }
        if laughCel==nil {
            base.contents=rig.laughter.shadow
            for layer in [upperPalm,tucked,front,rear,holdFront,holdBehind,throat,head] {layer.isHidden=true}
            desk.isHidden=false;laughing.isHidden=false
        }
        if sample.cel != laughCel {
            laughCel=sample.cel
            let r=sample.cel.placement,a=LaughSample.seat
            laughing.bounds=CGRect(origin:.zero,size:r.size)
            laughing.anchorPoint=pt((a.x-r.minX)/r.width,(r.maxY-a.y)/r.height)
            laughing.contents=rig.laughter.drawings[sample.cel.rawValue]
        }
        laughing.setAffineTransform(CGAffineTransform(translationX:0,y:sample.lift).rotated(by:-sample.angle))
        return true
    }
    func display(_ state:ActionState) {
        last=state;changes+=1
        still=state.still
        CATransaction.begin();CATransaction.setDisableActions(true)
        defer {CATransaction.commit()}
        let fold=state.fold
        lamp.opacity=logoLights ? Float(fold.lightLevel(state.light)):0
        let movement=state.acting
        let stageTransform=movement.transform()
        if previousAngle != fold.degrees || stageTransform != lastStage {
            lastStage=stageTransform
            previousAngle=fold.degrees
            if lastMetal != fold.metal {
                lid.contents=rig.surface(fold.metal);lastMetal=fold.metal
            }
            lid.opacity=Float(fold.gloss)
            let outline=fold.edge>0 ? fold.outline(CGAffineTransform(a:1,b:0,c:0,d:-1,tx:-stage.minX,ty:stage.maxY)):nil
            for (i,l) in edgeLayers.enumerated() {
                l.isHidden=outline==nil
                if outline != nil {
                    l.opacity=Float(fold.edge)
                    l.path=outline;l.lineWidth=[10,8,4.2][i]*fold.edge
                }
            }
            let m=fold.plane
            lid.setAffineTransform(CGAffineTransform(a:m.a,b:-m.b,c:-m.c,d:m.d,tx:0,ty:0))
            let fit=fold.fit
            let baseCorner=pt(stage.minX,stage.maxY).applying(stageTransform)
            let mirror=CGAffineTransform(a:stageTransform.a,b:-stageTransform.b,c:-stageTransform.c,d:stageTransform.d,tx:baseCorner.x-stage.minX,ty:stage.maxY-baseCorner.y)
            scene.setAffineTransform(mirror.concatenating(CGAffineTransform(scaleX:bounds.width/stage.width*fit,y:bounds.height/stage.height*fit)))
            scene.position=pt((1-fit)*bounds.width,(1-fit)*bounds.height*0.4)
        }
        if presentLaugh(state.laugh) {return}
        let neck=rig.neckline(state)
        if (throat.contents as AnyObject?) !== neck {throat.contents=neck}
        let resting=fold.resting
        let peak=resting>0 ? 0:movement.peak
        if lastPose != movement.pose {
            lastPose=movement.pose
            let pose=rig.gestures.frame(lastPose)
            holdBehind.contents=pose.below
            holdFront.contents=pose.above
        }
        let heldOffset=movement.celOffset(state.face)
        for hold in [holdBehind,holdFront] {
            hold.isHidden=peak<=0 || hold.contents==nil
            if !hold.isHidden {
                hold.opacity=Float(peak)
                hold.setAffineTransform(CGAffineTransform(translationX:heldOffset.x,y:-heldOffset.y))
            }
        }
        upperPalm.isHidden = !movement.showsNearHand || resting>0
        if upperPalm.isHidden {upperPalm.contents=nil}
        else {
            upperPalm.contents=drawScene(handFrontRect,scale:resolution){c in rig.upperPalm(c,state.near.posed(movement),movement)}
        }
        tucked.isHidden=resting==0
        front.isHidden=resting>0 || peak>=1
        rear.isHidden=resting>0 || (peak>=1 && movement.pose.raisesFar)
        front.opacity=Float(1-peak);rear.opacity=Float(movement.pose.raisesFar ? 1-peak:1)
        let rearPose=state.far.posed(movement).withdrawing(fold.closed)
        let frontPose=state.near.posed(movement).withdrawing(fold.closed)
        if resting>0 {
            if resting != lastStow || resting<1 && (lastRear != rearPose || lastFront != frontPose) {
                tucked.contents=rig.folding(rearPose,frontPose,amount:resting,scale:resolution)
            }
            invalidatePoses()
        } else {
            if !rear.isHidden && rearPose != lastRear {showArm(rearPose,rear);lastRear=rearPose}
            if !front.isHidden && frontPose != lastFront {showArm(frontPose,front);lastFront=frontPose}
        }
        if movement.shoulder != 0 || lastShoulder != 0 {
            for (l,arm,rect) in [(rear,rearPose,farRegion),(front,frontPose,nearRegion)] {
                guard !l.isHidden && arm.stamp==0 else {continue}
                let m=arm.shoulderTransform(movement.shoulder)
                l.setAffineTransform(CGAffineTransform(a:1,b:0,c:0,d:m.d,tx:0,ty:rect.maxY*(1-m.d)-m.ty))
            }
            lastShoulder=movement.shoulder
        }
        lastStow=resting
        let face=state.face
        let changed=lastBearing != face.bearing
        if changed {
            head.contents=rig.heads[face.bearing.rawValue]
            lastBearing=face.bearing
        }
        head.setAffineTransform(CGAffineTransform(translationX:face.x,y:-face.y).rotated(by:-face.nod))
        cup.isHidden = !face.cupRaised
        cupSkin.isHidden=cup.isHidden;cupShadow.isHidden=cup.isHidden
        if !cup.isHidden {
            let hinge=face.cupHinge
            cup.setAffineTransform(hinge)
            cupShadow.setAffineTransform(hinge)
            cupShadow.opacity=Float(face.contactOpacity)
        }
        // A held drawing owns the whole expression. Breathing, the
        // swinging body or a background gaze change only move its parent.
        let redraw:Bool
        if face.bearing == .desk,case .pose = face.features.drawing {
            redraw=lastShut<0 || lastFeatures.drawing != face.features.drawing
        } else {
            let travel=abs(face.look.x-lastGaze.x)+abs(face.look.y-lastGaze.y)
            redraw=lastFeatures != face.features || travel>0.012 || abs(face.shut-lastShut)>0.003
        }
        if changed || redraw {
            eyes.contents=drawScene(faceFrame,scale:fineDetail ? 1:max(0.625,resolution)){c in rig.eyes.paint(c,face)}
            lastGaze=face.look;lastShut=face.shut;lastFeatures=face.features
        }
    }
    func setPaused(_ p:Bool){paused=p;updateControls();updateAccessibility()}
    private func updateControls() {
        updateHint()
        controls.isHidden = inTrial || !over || moved
        if controls.isHidden {return}
        controls.contents=drawScene(CGRect(x:0,y:0,width:62,height:30),scale:3) { c in
            for n in 0...1 {
                let x:CGFloat=n==0 ? 15:46
                let color = n==1 && hover==n ? 0xc34236 : 0x18191e
                c.setFillColor(ink(color,hover==n ? 0.94:0.78))
                c.fillEllipse(in:CGRect(x:x-12,y:3,width:24,height:24))
                c.setLineWidth(0.65)
                c.setStrokeColor(ink(0xffffff,0.35))
                c.strokeEllipse(in:CGRect(x:x-12,y:3,width:24,height:24))
                c.setLineCap(.round);c.setLineJoin(.round)
                c.setStrokeColor(ink(0xffffff))
                c.setLineWidth(1.85)
                if n==1 {
                    c.move(to:pt(x-3.7,11.3));c.addLine(to:pt(x+3.7,18.7))
                    c.move(to:pt(x+3.7,11.3));c.addLine(to:pt(x-3.7,18.7));c.strokePath()
                } else if paused {
                    let tri=path {p in p.m(x-3,10);p.l(x-3,20);p.l(x+5,15);p.z()}
                    c.fillShape(tri,ink(0xffffff))
                } else {
                    c.setLineWidth(2.5)
                    for d in [-2.3,2.3] {c.move(to:pt(x+d,11.3));c.addLine(to:pt(x+d,18.7))}
                    c.strokePath()
                }
            }
        }
    }
    private func target(_ at:NSPoint)->Int? {
        let pos=convert(at,from:nil)
        let f=controls.frame
        for i in 0...1 {
            if hypot(pos.x-(f.minX+CGFloat(i==0 ? 15:46)),pos.y-f.midY)<14 {return i}
        }
        return nil
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t=tracking {removeTrackingArea(t)}
        let t=NSTrackingArea(rect:.zero,options:[.activeAlways,.mouseEnteredAndExited,.mouseMoved,.inVisibleRect],owner:self,userInfo:nil)
        tracking=t;addTrackingArea(t)
    }
    override func mouseEntered(with event:NSEvent) {
        hideControls?.cancel();over=true;hover=target(event.locationInWindow);updateControls()
        if !inTrial {firstHover?()}
    }
    override func mouseMoved(with event:NSEvent) {
        hideControls?.cancel()
        let part=target(event.locationInWindow)
        if !inTrial && !paused && part==nil {hoverAt?(convert(event.locationInWindow,from:nil))}
        if !over || part != hover {
            if !over && !inTrial {firstHover?()}
            over=true;hover=part;updateControls()
        }
    }
    override func mouseExited(with event:NSEvent) {
        hideControls?.cancel()
        // A short grace period lets the pointer cross the transparent gap.
        let hide=DispatchWorkItem { [weak self] in
            guard let self=self else {return}
            self.over=false;self.hover=nil;self.updateControls()
        }
        hideControls=hide
        DispatchQueue.main.asyncAfter(deadline:.now()+0.68,execute:hide)
    }
    override func rightMouseDown(with event:NSEvent) {delayedTap?.cancel();if !inTrial {showMenu?(event)}}
    override func mouseDown(with event:NSEvent) {
        guard !inTrial,let panel=window else {return}
        hideTip?()
        if event.clickCount>=2 {delayedTap?.cancel();ripple.removeAllAnimations()}
        if event.modifierFlags.contains(.control) {delayedTap?.cancel();showMenu?(event);return}
        moved=false;pressed=over ? target(event.locationInWindow) : nil
        if pressed==nil && event.clickCount==1 && !paused {feedback(at:event.locationInWindow)}
        tapLocation=panel.convertPoint(toScreen:event.locationInWindow);lastDragPoint=tapLocation;origin=panel.frame.origin
    }
    override func mouseDragged(with event:NSEvent) {
        guard !inTrial,pressed==nil,let panel=window else {return}
        let current=panel.convertPoint(toScreen:event.locationInWindow)
        let dx=current.x-tapLocation.x,dy=current.y-tapLocation.y
        if moved || hypot(dx,dy)>4 {
            delayedTap?.cancel();ripple.removeAllAnimations();moved=true;updateControls()
            carried?(current-lastDragPoint,false);lastDragPoint=current
            panel.setFrameOrigin(NSPoint(x:origin.x+dx,y:origin.y+dy))
        }
    }
    override func mouseUp(with event:NSEvent) {
        guard !inTrial else {return}
        defer {pressed=nil;moved=false;updateControls()}
        if moved {constrain?(lastDragPoint);carried?(.zero,true);return}
        if let v=pressed {
            guard v==target(event.locationInWindow) else {return}
            if v==0 {toggle?()} else {quit?()}
        } else if !event.modifierFlags.contains(.control) {
            if event.clickCount>=2 {delayedTap?.cancel();testKeys?()}
            else if !paused {
                let region=partAt(event.locationInWindow)
                delayedTap?.cancel()
                let task=DispatchWorkItem { [weak self] in
                    guard let self=self,!self.paused,!self.inTrial,!self.moved,self.window?.isVisible == true else{return}
                    self.tapped?(region)
                }
                delayedTap=task
                DispatchQueue.main.asyncAfter(deadline:.now()+NSEvent.doubleClickInterval,execute:task)
            }
        }
    }
}
