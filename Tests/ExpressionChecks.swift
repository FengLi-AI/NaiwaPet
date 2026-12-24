import Foundation
import CoreGraphics

@main struct ExpressionChecks {
    static func main() throws {
        func check(_ condition:Bool,_ message:@autoclosure ()->String) {
            if !condition {print("FAIL",message());exit(5)}
        }
        func live() -> Pilot {
            var pilot=Pilot()
            pilot.set(.live,at:0);pilot.director.randomSeed=45
            pilot.nextBlink=100;pilot.nextLook=100
            return pilot
        }
        let stare:[Bearing]=[.desk,.toward,.half,.front,.half,.toward,.desk]
        let turns:[Bearing]=[.desk,.threeQuarter,.profile,.threeQuarter]+stare
        let sequence:[LaughCel]=[.hold,.grin,.open,.leanBack,.back,.leanBack,.open,.leanForward,
                                  .forward,.low,.deep,.doubled,.deep,.low,.forward,.leanForward,
                                  .open,.leanBack,.back,.leanBack,.open,.leanForward,.exhale,.recover]
        for fps in [16,24,30,48,60] {
            var a=live(),b=live(),c=live()
            a.show(.glance,0);b.show(.laugh,0);c.show(.stare,0)
            var bearings=[Bearing](),facing=[Bearing](),samples=[LaughCel]()
            for i in 0...5*fps {
                let t=Double(i)/Double(fps)
                let aState=a.step(t),bState=b.step(t)
                let heading=aState.face.bearing
                if bearings.last != heading {bearings.append(heading)}
                let glare=c.step(t).face.bearing
                if facing.last != glare {facing.append(glare)}
                if let cel=bState.laugh?.cel {
                    check(bState.acting.peak==1 && bState.acting.pose == .belly,"competing arm layers")
                    if samples.last != cel {samples.append(cel)}
                }
                if t>4.2 {check(bState.laugh == nil,"laugh did not release")}
            }
            check(bearings==turns,"turn cadence at \(fps) fps \(bearings)")
            check(facing==stare,"stare cadence at \(fps) fps \(facing)")
            check(samples==sequence,"laugh cadence at \(fps) fps \(samples)")
        }
        print("PASS glance and stare via six bearings, twelve seated drawings and two laugh peaks at 16–60 fps")
        var count=0
        for action in [PreviewAction.glance,.laugh,.holdChin,.stare] {
            var origin=live()
            origin.show(action,0)
            for i in 0...253 {
                let t=Double(i)/60
                let frame=origin.step(t)
                if i%3 != 0 || (frame.laugh==nil && frame.face.bearing == .desk && frame.acting.pose != .chin) {continue}
                for z in [Zone.qw,.op] {
                    var p=origin
                    p.tap(z,t)
                    var peak:CGFloat=0
                    for j in 1...11 {
                        let s=p.step(t+Double(j)/60),hand=z.side == .near ? s.near:s.far
                        check(s.face.bearing == .desk && s.laugh==nil,"first input blocked \(action) \(t)")
                        if s.acting.progress<0.01 && hand.active==z {peak=max(peak,hand.strike)}
                    }
                    check(peak>0.85,"missing strike \(z), \(action) at \(t) \(peak)")
                    count+=1
                }
                var pointer=origin
                pointer.mouse(pt(0.3,-0.6),t,clicked:true)
                for j in 1...22 {
                    let s=pointer.step(t+Double(j)/60)
                    check(s.laugh == nil && s.face.bearing == .desk,"stale mouse pose")
                }
                check(!pointer.director.previewing && pointer.padLevel>0.90 && pointer.director.progress==0,
                      "pad did not recover \(action) at \(t)")
                count+=1
            }
        }
        check(count>320,"missing samples")
        print("PASS",count,"interruptions with the first Q, P or trackpad input")
        var glance=live()
        func pass(_ p:inout Pilot,_ t:Double,_ length:CGFloat=0.68) {
            for i in 0...56 {p.director.hover(pt(0.14+CGFloat(i)*length/56,0.45),t+Double(i)/200)}
        }
        pass(&glance,0.10,0.08);_=glance.step(0.62)
        check(glance.director.current==nil,"cursor jitter")
        pass(&glance,1.0);_=glance.step(1.32)
        check(glance.director.current==nil,"early glance")
        _=glance.step(1.53)
        check(glance.director.nowPlaying == .glance,"fine trackpad pass")
        _=glance.step(4);pass(&glance,4.2);_=glance.step(4.71)
        check(glance.director.current==nil,"repeated glance")
        for scene in [MediaScene.music,.video] {
            var p=live();p.director.setScene(scene,0)
            pass(&p,1.0);_=p.step(1.5)
            check(p.director.current==nil,"hover disrupted media")
        }
        var key=live();pass(&key,1);key.tap(.qw,1.34);_=key.step(1.54)
        check(key.director.current==nil,"stale turn after key")
        var folded=live();pass(&folded,1);folded.angle=20;folded.targetAngle=20;_=folded.step(1.33)
        folded.angle=108;folded.targetAngle=108;_=folded.step(1.56)
        check(folded.director.current==nil,"stale turn after closing")
        var linger=live();linger.nextBlink=14;linger.blinkIndex=2
        check(linger.step(14.29).face.shut>0.98,"unhurried blink")
        linger.tap(.op,14.31)
        check(linger.step(14.34).face.shut<0.04,"slow blink on first input")
        var think=live()
        for i in 0...18 {let t=Double(i)*0.34;think.tap(.qw,t);_=think.step(t)}
        _=think.step(11.01)
        check(think.director.nowPlaying == .think,"pause after ordinary typing")
        let narrow=think.step(11.92),awake=think.step(13.41)
        check(narrow.face.features.heavy>0.60 && narrow.face.features.drawing == .lips(.aside) && awake.face.features.startled>0.9,"think timing")
        print("PASS hover, cooldown, cancellation, media, slow blink and thinking pause")
        func moment(_ action:PreviewAction,_ elapsed:Double)->Expression {
            var p=live()
            p.show(action,0)
            let t=p.director.preview!.cue!.started+elapsed
            for tick in 0...Int(t*60) { _=p.step(Double(tick)/60) }
            return p.step(t).face
        }
        let lead=moment(.glance,0.13),settle=moment(.stare,0.54),hold=moment(.stare,1.05)
        check(lead.bearing == .desk && lead.look.x < -0.7,"eyes should lead the turn")
        check(settle.bearing == .front && settle.features.heavy<0.05 &&
            hold.bearing == .front && hold.features.heavy>0.67 && hold.features.lidBias>0.07,"stare timing")
        let press=moment(.drum,0.31).features,clench=moment(.drum,0.76).features
        check(press.stern>0.9 && press.drawing == .pose(.glare) && clench.drawing == .pose(.clench),"effort should precede teeth")
        let suspicion=moment(.doubt,0.36).features,sneer=moment(.doubt,0.85).features
        check(suspicion.drawing == .pose(.sink) && sneer.drawing == .pose(.dismiss),"sidelong look")
        check(moment(.sing,0.50).features.drawing == .pose(.song) && moment(.sing,2.68).features.drawing == .pose(.fond),"breath between notes")
        var normal=live()
        for tick in 0...60 {
            let t=Double(tick)/60
            if tick%12==0 {normal.tap(.qw,t)}
            _=normal.step(t)
        }
        let focused=normal.step(1.05).face.features
        check(focused.heavy>0.15 && focused.heavy<0.25 && focused.drawing == .lips(.blank),"normal typing expression")
        normal.tap(.enter,1.12)
        for tick in 0...24 {_=normal.step(1.12+Double(tick)/60)}
        check(normal.step(1.53).face.features.drawing == .lips(.secret),"missing Return release")
        for tick in 0...90 {_=normal.step(1.55+Double(tick)/60)}
        check(normal.step(3.1).face.features==Features(),"ordinary expression failed to settle")
        for i in 0..<3 {let t=3.2+0.26*Double(i);normal.tap(.erase,t);_=normal.step(t)}
        let erase=normal.step(3.96).face.features
        check(erase.heavy>0.63 && erase.drawing == .lips(.alert),"typing masked delete expression")
        print("PASS gaze, delayed lids, clench, breath, concentration, Return and repeated delete")

        let art=try SourceArt(URL(fileURLWithPath:"Assets",isDirectory:true))
        let rig=Theatre(art)
        // Compare only the painted joints. The eyes, mouth, arm movement
        // and keyboard are intentionally different from the original.
        func difference(_ a:CGImage,_ b:CGImage)->Double {
            let first=a.dataProvider!.data!,second=b.dataProvider!.data!
            let pa=CFDataGetBytePtr(first)!,pb=CFDataGetBytePtr(second)!
            var delta=0
            for y in 0..<a.height {
                for x in 0..<a.width {
                    for channel in 0..<3 {
                        let av=Int(pa[y*a.bytesPerRow+4*x+channel])
                        let bv=Int(pb[y*b.bytesPerRow+4*x+channel])
                        delta+=abs(av-bv)
                    }
                }
            }
            return Double(delta)/Double(a.width*a.height*3)
        }
        let joints:[(String,CGRect,Double)]=[
            ("far shoulder",CGRect(x:698,y:413,width:50,height:51),7),
            ("chin",CGRect(x:800,y:443,width:160,height:65),6),
            ("ear contact",CGRect(x:1040,y:449,width:90,height:56),5),
            ("near shoulder",CGRect(x:986,y:514,width:190,height:43),8)
        ]
        for (name,rect,limit) in joints {
            let painted=drawScene(rect){$0.paint(art.source.portrait)}
            let idle=drawScene(rect){rig.perform($0,ActionState())}
            let error=difference(painted,idle)
            check(error<limit,"\(name) drifted from the original, mean RGB difference \(error)")
        }
        // A lifted cup exposes the skin where the original silver pad was.
        // In particular, check the thin crescent next to its upper rim.
        for amount:CGFloat in [0.75,0.9,1] {
            var s=ActionState()
            s.face.earRelease=amount
            s.acting.pose = .headphone;s.acting.progress=1
            let rim=drawScene(CGRect(x:1047,y:293,width:5,height:3)){rig.perform($0,s)}
            let data=rim.dataProvider!.data!,bytes=CFDataGetBytePtr(data)!
            for y in 0..<rim.height {
                for x in 0..<rim.width {
                    let p=bytes+y*rim.bytesPerRow+4*x
                    check(Int(p[2])-Int(p[0])>80 && p[3]>250,"stationary ear rim at \(amount)")
                }
            }
        }
        print("PASS original neckline, ear contact, lifted cup and both shoulders")
        // Compare small patches on the gold cheek, avoiding the moving
        // silver edge. Green tracks the warm shadow even where red saturates.
        func underPad(_ lift:CGFloat)->CGImage {
            var s=ActionState()
            s.face.earRelease=lift
            return drawScene(CGRect(x:982,y:416,width:42,height:8)){rig.perform($0,s)}
        }
        func light(_ im:CGImage,_ x:Int)->Int {
            let data=im.dataProvider!.data!,bytes=CFDataGetBytePtr(data)!
            var sum=0
            for y in 0..<im.height {
                for i in x..<(x+3) {sum+=Int(bytes[y*im.bytesPerRow+4*(i-982)+1])}
            }
            return sum/(im.height*3)
        }
        let seated=underPad(0),opening=underPad(0.22),half=underPad(0.51),open=underPad(1)
        check(abs(light(underPad(0.01),994)-light(seated,994))<5,"contact flashed on first lift")
        check(light(opening,994)>light(seated,994)+8 && light(open,994)>light(opening,994)+7,
              "original cushion shadow stayed on the cheek")
        check(light(half,1006)+10<light(open,1006) && light(open,1018)+8<light(open,1006),
              "contact shadow did not travel with the pad")
        print("PASS stationary cheek relit, moving pad shadow and soft first lift")
        var keyboard:Data?
        for cel in LaughCel.allCases {
            let r=cel.placement
            check(r.maxY==870 && stage.contains(r),"seat or drawing clipped \(cel)")
            var s=ActionState()
            s.laugh=LaughSample(cel:cel,angle:0.01,lift:1)
            let rect=CGRect(x:563,y:769,width:80,height:48)
            let keys=drawScene(rect){rig.perform($0,s)}
            let pixels=keys.dataProvider!.data! as Data
            if let previous=keyboard {check(previous==pixels,"keyboard moved in \(cel)")}
            keyboard=pixels
        }
        print("PASS laugh seat and keyboard position")
        // The mouth and irises on each bearing are now part of the original
        // drawing. Never clear a rectangle of skin or stack a mobile mouth on
        // a profile. The control points below are in stage space.
        let landmarks:[Bearing:(CGPoint,CGPoint)]=[
            .desk:(pt(907,358),pt(817,426)),.threeQuarter:(pt(813,335),pt(762,398)),
            .profile:(pt(734,298),pt(714,388)),.toward:(pt(930,334),pt(849,406)),
            .half:(pt(966,331),pt(877,414)),.front:(pt(1020,316),pt(936,399))]
        for turn in Bearing.allCases {
            let (eye,tip)=landmarks[turn]!
            let lid=CGRect(x:eye.x-42,y:eye.y-43,width:84,height:86)
            let lip=CGRect(x:tip.x-24,y:tip.y-14,width:48,height:30)
            let open=Expression(bearing:turn)
            var closed=open;closed.shut=1
            var narrowed=open;narrowed.features.heavy=0.79
            func crop(_ rect:CGRect,_ f:Expression)->CGImage {
                drawScene(rect){c in
                    c.paint(rig.heads[turn.rawValue],headFrame);rig.eyes.paint(c,f)
                }
            }
            func mass(_ image:CGImage,lip:Bool=false)->Int {
                let data=image.dataProvider!.data!,bytes=CFDataGetBytePtr(data)!
                var total=0
                for y in 0..<image.height {
                    for x in 0..<image.width {
                        let p=bytes+y*image.bytesPerRow+x*4
                        let b=Int(p[0]),g=Int(p[1]),r=Int(p[2])
                        let iris=(g>=r-14 && g-b>=26 && r<220) || (g<80 && r<90 && b<80)
                        if p[3]>230 && (lip ? g<98 && r<204 && r>b+16:iris) {total+=1}
                    }
                }
                return total
            }
            let on=mass(crop(lid,open)),off=mass(crop(lid,closed)),middle=mass(crop(lid,narrowed))
            check(on>1900 && off<18,"iris mask \(turn) \(on) / \(off)")
            check(middle>60 && middle<on/2,"upper lid \(turn) \(middle)/\(on)")
            let rest=crop(lip,open)
            check(mass(rest,lip:true)>30,"lost original mouth in \(turn)")
            check(difference(rest,crop(lip,closed))<0.15,"blink moved lip \(turn)")
            var parted=open;parted.features.drawing = .lips(.hum)
            let delta=difference(rest,crop(lip,parted))
            check(turn == .desk ? delta>8:delta<0.15,"lip registration at \(turn) \(delta)")
        }
        print("PASS intact original eyes and mouths, partial lids and blink at all six angles")
    }
}
