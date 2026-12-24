import Foundation
import CoreGraphics
@main struct BehaviorChecks {
    static func main() {
        func check(_ b: Bool, _ why: @autoclosure ()->String){
            if !b {print("FAIL",why());exit(5)}
        }
        func make(_ scene:MediaScene = .quiet,_ seed:UInt64=160)->Pilot {
            var p=Pilot();p.set(.live,at:0)
            p.director.randomSeed=seed;p.director.reset(0);p.director.setScene(scene,0)
            return p
        }
        for fps in [16,24,30,48,60] {
            for gap in [0.004,0.015,0.05,0.12,0.16,0.24] {
                var trial=Pilot();trial.set(.trial,at:0)
                trial.tap(.arrows,0,manual:true)
                var pressed=false,landed=false
                for i in 0...fps {
                    let t=Double(i)/Double(fps)
                    if !pressed && t>=gap {trial.tap(.op,gap,manual:true);pressed=true}
                    let s=trial.step(t)
                    if s.far.active == .op && s.far.strike>0.55 {landed=true}
                }
                check(landed,"rapid trial same hand at \(fps) fps + \(gap)")
            }
        }
        print("PASS rapid arrow to P in 30 trials with 4–240 ms gaps at 16–60 fps")
        var counts=[Int](),laughs=0,seen=Set<Int>()
        var firstFew=[Double]()
        for seed in 1...100 {
            var d=make(.video,UInt64(seed)).director
            var last:Beat?,t0=0.0,prevLaugh = -120.0
            for i in 0...(seed==1 ? 18000:1800) {
                let t=Double(i)/10,n=d.reactCount
                d.process(t,allowAuto:true,open:true)
                if n<d.reactCount {
                    if seed==1 && t<=180 {firstFew.append(t)}
                    check(t-t0>=24.99 && t-t0<35.11,"video pacing \(t) \(t0)")
                    check(d.lastReaction != last,"repeated beat")
                    last=d.lastReaction;t0=t
                    if let l=last {seen.insert(l.rawValue)}
                    if last == .laugh {
                        check(t-prevLaugh>=90,"repeated laugh")
                        prevLaugh=t;laughs+=1
                    }
                }
                if i==1800 {counts.append(d.reactCount)}
            }
        }
        check(counts.allSatisfy{(5...7).contains($0)} && laughs>3 && seen.count==6,"reaction variety \(counts) \(laughs) \(seen)")
        print("PASS 100 × 3 min video and 30 min long run, min",counts.min()!,"max",counts.max()!,"actions",seen.count,"example times",firstFew)
        var afterDrift=[Int]()
        for seed in 1...8 {
            var f=make(.video,UInt64(seed)*1069)
            for j in 0...5400 {
                let time=Double(j)/30
                if j%60==0 {f.mouse(pt(0.15,0.1),time,travel:j%120==0 ? 2:1)}
                _=f.step(time)
                check(f.lastMove<0 && f.padLevel==0 && f.director.lastInteraction<0,"cursor drift interrupted watching")
            }
            check((5...7).contains(f.director.reactCount),"drift blocked reactions \(f.director.reactCount)")
            afterDrift.append(f.director.reactCount)
            let tiny=pt(0.155,0.1)
            f.mouse(tiny,181,clicked:true,travel:0)
            check(f.lastMove==181 && f.director.lastInteraction==181 && f.waitingClick,"click must act immediately")
            f.clearPointer()
            f.mouse(pt(0.41,0.32),184,travel:15)
            check(f.lastMove==184 && f.director.lastInteraction==184,"deliberate cursor movement must interrupt")
            f.clearPointer()
            for step in 0...5 {
                f.mouse(pt(0.42+0.002*CGFloat(step),0.32),190+Double(step)/30,travel:1.3)
            }
            check(f.lastMove>190 && f.director.lastInteraction>190,"continuous slow cursor movement")
            f.clearPointer()
            f.mouse(tiny,193,travel:2)
            f.tap(.qw,193.05)
            check(f.nearStrike.key == .qw && f.director.lastInteraction==193.05,"typing after drift")
        }
        print("PASS 8 x 180s video, 1–2 point cursor drift every two seconds, reactions",afterDrift,"click, sustained motion, fast motion and typing interrupt")
        var sw=make(.video)
        var recent = -100.0
        for i in 0...3600 {
            let t=Double(i)/20,initial=sw.director.reactCount
            if i%40<11 {sw.director.itemChanged(t)}
            _=sw.step(t)
            if sw.director.reactCount>initial {
                check(t-recent>21.95,"swiping can spam \(t) \(recent)");recent=t
            }
        }
        check((5...8).contains(sw.director.reactCount) && (85...91).contains(sw.director.switchCount),"swipes \(sw.director.switchCount) / reactions \(sw.director.reactCount)")
        print("PASS 991 scroll events ->",sw.director.switchCount,"moves,",sw.director.reactCount,"reactions")
        for start in PreviewAction.allCases {
            for z in [Zone.qw,.op] {
                var p=make()
                p.show(start,0)
                for i in 0..<60 {_=p.step(Double(i)/48)}
                p.tap(z,1.25)
                var peak:CGFloat=0
                for i in 60...76 {
                    let s=p.step(Double(i)/48)
                    let hand=z.side == .near ? s.near:s.far
                    if hand.active==z && s.acting.progress<0.01 {peak=max(peak,hand.strike)}
                }
                check(!p.director.previewing && peak>0.75,"first key lost in \(start) \(z), peak \(peak)")
            }
        }
        print("PASS first Q or P after",PreviewAction.allCases.count,"previews")
        var watching=make(.video)
        for i in 0...60 {_=watching.step(Double(i)/60)}
        watching.director.play(.laugh,1.02)
        var crossed=false,belly=false
        for i in 61...291 {
            let s=watching.step(Double(i)/60)
            check(s.acting.pose != .keys && s.acting.progress>0.69,"arms dropped to keys during a laugh")
            if s.acting.pose == .belly && s.acting.peak==1 {belly=true}
            if belly && s.acting.pose == .crossed && s.acting.peak==1 {crossed=true}
        }
        check(crossed && belly,"crossed to belly and back")
        watching.director.play(.laugh,4.88)
        for i in 292...302 {_=watching.step(Double(i)/60)}
        watching.tap(.qw,5.04)
        let fresh=watching.step(5.17)
        check(fresh.near.strike>0.95 && fresh.acting.progress<0.01,"first hit during handoff")
        print("PASS continuous crossed / belly transition and immediate interruption")
        var music=make(.music)
        var ys=[CGFloat](),xs=[CGFloat](),shoulder=[CGFloat]()
        for i in 0...480 {
            let s=music.step(Double(i)/48)
            ys.append(s.face.y);xs.append(s.face.x);shoulder.append(s.acting.shoulder)
        }
        let dx=xs.max()!-xs.min()!,dy=ys.max()!-ys.min()!
        check(dy>12 && dy>dx*1.7 && shoulder.max()!>3.5,"insufficient movement \(dx) / \(dy)")
        let a=ys[0..<35].firstIndex(of:ys[0..<35].max()!)!,b=shoulder[0..<35].firstIndex(of:shoulder[0..<35].max()!)!
        check(b>a && b-a<10,"shoulder timing \(a) -> \(b)")
        music.tap(.qw,10.1)
        let whileTyping=music.step(10.23)
        check(whileTyping.near.strike>0.8 && whileTyping.acting.shoulder==0,"music interrupted key")
        music.director.setScene(.quiet,10.26)
        let release=music.step(10.26)
        check(abs(release.face.y-whileTyping.face.y)<0.1 && release.acting.shoulder==0,"music snap")
        print("PASS downward nod, excursion",String(format:"x %.1f y %.1f, shoulder delay %.3f s",dx,dy,Double(b-a)/48))
        for speed in [1,3,5,6,9,12,20,25,32,45] {
            var p=make()
            let seconds=Double(speed<6 ? 64:16)
            var early = -1.0,heavy=0.0,lift=0.0
            var n=0
            var maxGap=0.0
            for frame in 0..<Int(seconds*60) {
                let t=Double(frame)/60
                if t>=Double(n)/Double(speed) {
                    p.tap(n%2==0 ? .qw:.op,t);n+=1
                }
                let s=p.step(t)
                check(p.director.inputTimes.count<=64,"history")
                if p.director.finishBurst && early<0 {early=t}
                if s.face.features.stern>0.9 {
                    heavy=max(heavy,s.face.features.stern)
                    for hand in [s.near,s.far] {
                        if let z=hand.active {
                            lift=max(lift,hand.height)
                            if hand.strike>0.8 {
                                let finger=(hand.side == .near ? nearTips:farTips)[z.landing.finger]
                                let delta=hand.world(finger)-z.landing.point
                                maxGap=max(maxGap,hypot(delta.x,delta.y))
                            }
                        }
                    }
                }
            }
            if speed<6 {check(early>=59.99 && early<61.1,"early or late long press \(speed) \(early)")}
            else {check(abs(early-11/Double(speed))<0.02,"missed rapid press \(speed) \(early)")}
            check(heavy>0.9 && lift>66 && maxGap<5.1,"drumming \(speed) \(heavy) lift \(lift) gap \(maxGap)")
            for i in 0...36 {_=p.step(seconds+Double(i)/60)}
            let done=p.director.nowPlaying
            check(done == .wrist || done == .stare,"missed reaction after burst, \(speed) \(String(describing:done))")
            print(String(format:"PASS %2d hits/s first burst %.2fs high %.1fpx gap %.2f",speed,early,lift,maxGap))
        }
        for mode in [Mode.live,.beat,.trial] {
            var rapid=make()
            rapid.set(mode,at:0)
            for i in 0..<12 {
                let t=Double(i)*0.08
                if mode == .beat {rapid.plainTap(t)} else {rapid.tap(.qw,t,manual:mode == .trial)}
                _=rapid.step(t)
                check(rapid.director.finishBurst == (i==11),"threshold in \(mode)")
            }
            var clenched=false
            var sides=Set<String>()
            for frame in 0...60 {
                let state=rapid.step(0.88+Double(frame)/60)
                if state.face.features.drawing == .pose(.clench) {clenched=true}
                if frame>15 && state.far.strike>0.5 {sides.insert("far")}
                if frame>15 && state.near.strike>0.5 {sides.insert("near")}
            }
            check(clenched && sides.count==2 && rapid.director.nowPlaying == .wrist,"short burst must be visible in \(mode)")
            check(rapid.director.inputTimes.count==12 && rapid.director.lastKey==0.88,"flourish is not keyboard input")
            for i in 0..<20 {rapid.plainTap(2.0+Double(i)*0.08)}
            check(!rapid.director.finishBurst,"cooldown")
            for i in 0..<12 {rapid.plainTap(10+Double(i)*0.08)}
            check(rapid.director.finishBurst,"cooldown expired")
        }
        var separated=make()
        for start in [1.0,2.1,3.2] {
            for i in 0..<6 {separated.plainTap(start+Double(i)*0.04)}
        }
        check(!separated.director.finishBurst && separated.director.inputTimes.count==6,"short separated phrases")
        print("PASS short 12-hit flourish, full clench, alternating hands, cooldown, gaps and three input modes")
        var p=make()
        for i in 0..<3 {p.tap(.erase,Double(i)*0.4);_=p.step(Double(i)*0.4)}
        check(p.director.nowPlaying == .delete,"backspace")
        p.tap(.enter,1.5);check(p.director.lastReturn==1.5,"return")
        p.set(.beat,at:10)
        for i in 0...41 {
            p.plainTap(10+Double(i)/6)
            check(p.recent?.side == (i%2==0 ? .near:.far),"alternating beats")
        }
        check(p.director.lastReturn<0 && p.director.eraseCount==0,"anonymous rhythm")
        print("PASS delete/enter and rhythm only")
        var poses=Set<Int>()
        for seed in 1...80 {
            var p=make(.quiet,UInt64(seed))
            var first = -1.0,n=0
            for i in 0...1850 {
                let t=Double(i)/10
                let s=p.step(t)
                if let cue=p.director.current,cue.started==t {
                    if first<0 {first=t};n+=1
                    poses.insert(cue.beat.rawValue)
                }
                if i==1850 {check(p.director.inBed && s.face.shut>0.98,"not asleep")}
            }
            check(first>=45 && first<=90.1 && n<=4,"idle pace")
            p.mouse(pt(0.03,0),185.1)
            for i in 0...20 {_=p.step(185.1+Double(i)/48)}
            check(!p.director.inBed && p.padLevel>0.9,"pointer wake")
        }
        check(poses.count==7,"idle variety \(poses)")
        var mouse=make()
        for i in 0...2900 {
            let t=Double(i)/10
            if i%3==0 {mouse.mouse(pt(0,0.01),t)}
            _=mouse.step(t)
            check(!mouse.director.inBed && mouse.director.current==nil,"idle while in use")
        }
        print("PASS 80 independent idle sessions, hum, nap and mouse wake, no idle while active")
        for shake in [true,false] {
            var p=make(.video);var hang=0.0,tilt=0.0,land=0.0
            for i in 0..<100 {
                let t=Double(i)/48
                if i>=48 {p.director.drag(pt(shake && i%4==1 ? -15:14,1),t)}
                let s=p.step(t)
                hang=max(hang,s.acting.hang);tilt=max(tilt,abs(s.acting.angle))
            }
            check(hang>0.98 && tilt>0.005 && tilt<0.055,"no drag \(hang) \(tilt)")
            p.tap(.qw,2.08)
            check(p.nearStrike.key==nil,"drag typed")
            p.director.endDrag(2.1)
            for i in 0...32 {let s=p.step(2.10+Double(i)/48);land=max(land,s.acting.squash)}
            check(land>0.63 && p.director.nowPlaying==(shake ? .dizzy:.adjust),"release \(land) \(String(describing:p.director.nowPlaying))")
        }
        p=make()
        for (i,item) in [(PetPart.head,Beat.pat),(.belly,.tickle),(.belly,.guardBelly),(.headphone,.turnEar),(.logo,.lookLamp)].enumerated() {
            p.director.touch(item.0,Double(i));check(p.director.nowPlaying==item.1,"hit \(item)")
        }
        for i in 0...5 {p.director.hover(pt(i%2==0 ? 0.5:0.86,0.3),8+0.10*Double(i))}
        check(p.director.forcedLook>=8 && p.director.nowPlaying == .delete,"suspicious swerves")
        print("PASS drag, shake, landing, touch feedback and hover")
        p=make(.video)
        p.targetAngle=0
        for i in 0...300 {
            let t=Double(i)/15
            p.tap(.op,t)
            let s=p.step(t)
            if i>15 {check(s.face.shut==1 && s.acting.progress==0 && s.far.active==nil,"folded input")}
        }
        p.targetAngle=108
        for i in 0...120 {_=p.step(20.1+Double(i)/30)}
        check(p.director.nextReaction>44 && p.director.reactCount==0 && p.director.progress>0.99,"defer on reopen")
        print("PASS folded release and fresh watch timer")
    }
}
