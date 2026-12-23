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
        let turns:[Bearing]=[.desk,.threeQuarter,.profile,.threeQuarter,.desk,.front,.desk]
        let sequence:[LaughCel]=[.hold,.grin,.open,.leanBack,.back,.leanBack,.open,.leanForward,
                                  .forward,.low,.deep,.doubled,.deep,.low,.forward,.leanForward,
                                  .open,.leanBack,.back,.leanBack,.open,.leanForward,.exhale,.recover]
        for fps in [16,24,30,48,60] {
            var a=live(),b=live()
            a.show(.glance,0);b.show(.laugh,0)
            var bearings=[Bearing](),samples=[LaughCel]()
            for i in 0...5*fps {
                let t=Double(i)/Double(fps)
                let aState=a.step(t),bState=b.step(t)
                let heading=aState.face.bearing
                if bearings.last != heading {bearings.append(heading)}
                if let cel=bState.laugh?.cel {
                    check(bState.acting.peak==1 && bState.acting.pose == .belly,"competing arm layers")
                    if samples.last != cel {samples.append(cel)}
                }
                if t>4.2 {check(bState.laugh == nil,"laugh did not release")}
            }
            check(bearings==turns,"turn cadence at \(fps) fps \(bearings)")
            check(samples==sequence,"laugh cadence at \(fps) fps \(samples)")
        }
        print("PASS head turns, twelve seated drawings and two laugh peaks at 16–60 fps")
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
        check(narrow.face.features.heavy>0.74 && awake.face.features.startled>0.9,"think timing")
        print("PASS hover, cooldown, cancellation, media, slow blink and thinking pause")
        let rig=Theatre(try SourceArt(URL(fileURLWithPath:"Assets",isDirectory:true)))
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
        for turn in Bearing.allCases {
            var open=Expression();open.bearing=turn
            var closed=open;closed.shut=1
            func irisCount(_ f:Expression)->Int {
                let image=drawScene(faceFrame){c in
                    c.paint(rig.heads[turn.rawValue],headFrame);rig.eyes.paint(c,f)
                }
                let data=image.dataProvider!.data!
                let bytes=CFDataGetBytePtr(data)!
                var count=0
                for y in 0..<image.height {
                    for x in 0..<image.width {
                        let p=bytes+y*image.bytesPerRow+x*4
                        if Int(p[1])-Int(p[2])>19 && Int(p[1])-Int(p[0])>20 {count+=1}
                    }
                }
                return count
            }
            let on=irisCount(open),off=irisCount(closed)
            check(on>900 && off<16,"iris mask \(turn) \(on)/\(off)")
        }
        print("PASS stable seated edge, fixed keyboard and eyelid masks at all four angles")
    }
}
