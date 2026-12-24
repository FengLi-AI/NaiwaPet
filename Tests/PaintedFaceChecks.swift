import Foundation
import CoreGraphics

// Exercise the shipped clock and drawing path. Synthetic keys and cursor
// positions never leave this process.
@main struct PaintedFaceChecks {
    static func check(_ good:Bool,_ why:@autoclosure ()->String) {
        if !good {print("FAIL",why());exit(6)}
    }

    static func player(_ action:PreviewAction)->Pilot {
        var p=Pilot()
        p.set(.live,at:0)
        p.director.randomSeed=923
        p.show(action,0)
        p.nextBlink=99;p.nextLook=99
        return p
    }

    static func testTiming() {
        let runs:[(PreviewAction,[FaceDrawing])]=[
            (.doubt,[.pose(.peek),.pose(.sink),.pose(.dismiss),.pose(.sink),.pose(.peek)]),
            (.hands,[.lips(.blank),.pose(.sigh),.lips(.blank)]),
            (.surprise,[.pose(.pinch),.pose(.snap),.pose(.freeze),.pose(.settle)]),
            (.giggle,[.lips(.secret),.pose(.fill),.pose(.puff),.pose(.fill),.pose(.puff),
                      .pose(.snicker),.pose(.puff),.pose(.fill),.lips(.secret)]),
            (.earmuffs,[.pose(.alert),.pose(.muffle),.pose(.wince),.pose(.muffle),.lips(.alert)]),
            (.yawn,[.pose(.hum),.pose(.song),.pose(.yawn),.pose(.song),.pose(.hum)]),
            (.drum,[.pose(.glare),.pose(.clench),.pose(.glare),.pose(.clench),.pose(.glare)])]
        var covered=Set<FaceCel>()
        for fps in [16,24,30,48,60] {
            for action in PreviewAction.allCases {
                var p=player(action)
                let end=p.director.preview!.end
                var seen=[FaceDrawing]()
                for i in 0...Int((end+0.6)*Double(fps)) {
                    let t=Double(i)/Double(fps)
                    let frame=p.step(t)
                    let draw=frame.face.features.drawing
                    if draw != .original && seen.last != draw {seen.append(draw)}
                    switch draw {
                    case .original:break
                    case .lips(let key),.pose(let key):covered.insert(key)
                    }
                    if t>end+0.25 {
                        check(draw == .original && frame.face.bearing == .desk && frame.laugh==nil,
                              "didn't settle after \(action) at \(fps) fps")
                    }
                }
                if let (_,order)=runs.first(where:{$0.0==action}) {
                    check(order==seen,"cadence \(action) at \(fps) fps \(seen)")
                }
                if action == .sing {
                    check(seen.filter{$0 == .pose(.song)}.count==3,"vowel peaks at \(fps) fps")
                    check(seen.filter{$0 == .pose(.fond)}.count>=4,"missing breaths at \(fps) fps")
                }
                if action == .drag {
                    check(seen.contains(.pose(.upward)) && seen.last == .lips(.alert),"missing drag glance")
                }
            }
        }
        check(covered==Set(FaceCel.allCases),"unused drawings \(Set(FaceCel.allCases).subtracting(covered))")
        print("PASS",covered.count,"drawings across",PreviewAction.allCases.count,"actions, timing and return to rest at 16–60 fps")
    }

    static func testInputs() {
        var count=0
        for action in [PreviewAction.doubt,.surprise,.hands,.head,.drag,.sing,.giggle,.earmuffs,.drum,.yawn] {
            var p=player(action)
            let end=p.director.preview!.end
            for i in 0...Int(end*60) {
                let t=Double(i)/60
                let frame=p.step(t)
                if i%3 != 0 || frame.face.features.drawing == .original {continue}
                for zone in [Zone.qw,.op,nil] {
                    var copy=p
                    if let key=zone {copy.tap(key,t)} else {copy.mouse(pt(0.4,-0.6),t,clicked:true)}
                    var hit:CGFloat=0
                    for j in 1...24 {
                        let f=copy.step(t+Double(j)/60)
                        check(!copy.director.previewing,"ongoing preview after input")
                        check(f.face.bearing == .desk && f.laugh==nil,"head not released \(action)")
                        if case .pose(let key)=f.face.features.drawing {
                            check(false,"stale expression \(key) after \(action) at \(t)")
                        }
                        if let key=zone {
                            let hand=key.side == .near ? f.near:f.far
                            if hand.active==key && f.acting.progress<0.01 {hit=max(hit,hand.strike)}
                        } else {hit=max(hit,copy.padLevel)}
                    }
                    check(hit>0.85,"missing first input after \(action) \(t) \(String(describing:zone)) hit \(hit)")
                    count+=1
                }
            }
        }
        var p=Pilot()
        p.set(.live,at:0);p.director.startDrag(0)
        for i in 0...60 {
            let t=Double(i)/60
            p.director.drag(pt(-4,2),t)
            let f=p.step(t)
            if i==13 {check(f.face.features.drawing == .pose(.upward),"did not find hand")}
            if i==53 {check(f.face.look.y>0.5 && f.face.look.x<0.35,"not following swing")}
        }
        p.director.endDrag(1.03)
        check(p.step(1.06).face.features.drawing == .original,"drag expression after landing")
        p.director.touch(.head,1.2)
        check(p.step(1.31).face.look.y < -0.65,"pat should look up before closing eyes")
        check(p.step(1.79).face.features.drawing == .pose(.fond),"pat did not relax")
        print("PASS",count,"additional input interruptions, live lifting, landing and gentle pat")
    }

    static func testPhrases() {
        for fps in [16,24,30,48,60] {
            var player=Pilot()
            player.set(.live,at:0)
            player.tap(.qw,0)
            var pursed=false,changes=0
            let gap=Int((Double(fps)*0.32).rounded())
            for i in 0...fps*4 {
                let t=Double(i)/Double(fps)
                if i>=fps && i<fps*3 && (i-fps)%gap==0 {
                    player.tap(i%2==0 ? .qw:.op,t)
                }
                let state=player.step(t)
                let now=state.face.features.drawing == .lips(.blank)
                if i<fps {check(!now,"one key should not purse lips at \(fps) fps")}
                if now != pursed {changes+=1;pursed=now}
            }
            check(changes==2 && !pursed,"mouth flicker in a phrase at \(fps) fps, \(changes)")
        }
        var p=Pilot()
        p.set(.trial,at:0)
        for i in 0...155 {
            let t=Double(i)/60
            if i%5==0 {p.tap(i%10==0 ? .qw:.op,t,manual:true)}
            _=p.step(t)
        }
        check(p.director.finishBurst,"trial burst did not start")
        p.changePreview(.surprise,typing:false,at:2.60)
        let start=p.director.preview!.cue!.started
        for i in 0...69 {
            let frame=p.step(2.60+Double(i)/60)
            if i==1 {check(!p.director.finishBurst,"angry typing leaked into selected action")}
            if abs(2.60+Double(i)/60-start-0.24)<0.009 {
                check(frame.face.features.drawing == .pose(.snap),"surprise replaced by typing")
            }
        }
        print("PASS isolated keystroke, one mouth hold per phrase and clean switch out of angry typing")
    }

    static func testPixels() throws {
        let art=try SourceArt(URL(fileURLWithPath:"Assets",isDirectory:true))
        let rig=Theatre(art)
        func picture(_ f:Expression)->CGImage {
            drawScene(faceFrame){c in
                c.paint(rig.head,headFrame)
                rig.eyes.paint(c,f)
            }
        }
        let idle=picture(Expression())
        let untouched=drawScene(faceFrame){$0.paint(rig.head,headFrame)}
        let a=idle.dataProvider!.data!,b=untouched.dataProvider!.data!
        for y in 0..<idle.height {
            let lhs=CFDataGetBytePtr(a)!+y*idle.bytesPerRow,rhs=CFDataGetBytePtr(b)!+y*untouched.bytesPerRow
            check(memcmp(lhs,rhs,idle.width*4)==0,"rest overlay changed the face at row \(y)")
        }
        let original=spriteCrop(art.source.paper,faceFrame)
        func count(_ image:CGImage,_ rect:CGRect,_ selected:(Int,Int,Int)->Bool)->Int {
            let bytes=image.dataProvider!.data!
            let p=CFDataGetBytePtr(bytes)!
            var n=0
            for y in Int(rect.minY-faceFrame.minY)..<Int(rect.maxY-faceFrame.minY) {
                for x in Int(rect.minX-faceFrame.minX)..<Int(rect.maxX-faceFrame.minX) {
                    let i=y*image.bytesPerRow+4*x
                    if selected(Int(p[i+2]),Int(p[i+1]),Int(p[i])) {n+=1}
                }
            }
            return n
        }
        let mouth=CGRect(x:769,y:404,width:98,height:44)
        let eye=CGRect(x:849,y:304,width:116,height:94)
        let far=CGRect(x:736,y:284,width:49,height:79)
        for rect in [mouth,eye,far] {
            let a=idle.dataProvider!.data!,b=original.dataProvider!.data!
            let pa=CFDataGetBytePtr(a)!,pb=CFDataGetBytePtr(b)!
            var peak=0,total=0,opaque=0
            let local=rect.offsetBy(dx:-faceFrame.minX,dy:-faceFrame.minY)
            for y in Int(local.minY)..<Int(local.maxY) {
                for x in Int(local.minX)..<Int(local.maxX) {
                    // The rectangular lip bounds also include some shoulder
                    // below the jaw, which is transparent on the head layer.
                    if pa[y*idle.bytesPerRow+4*x+3]<255 {continue}
                    opaque+=1
                    for channel in 0...2 {
                        let delta=abs(Int(pa[y*idle.bytesPerRow+4*x+channel])-Int(pb[y*original.bytesPerRow+4*x+channel]))
                        peak=max(peak,delta);total+=delta
                    }
                }
            }
            let area=Int(rect.width*rect.height)
            check(opaque>area*3/4 && peak<=3 && total<area/4,"idle face \(rect) \(peak) / \(total) / \(opaque)")
        }
        func paint(_ key:FaceCel)->CGImage {picture(Expression(features:Features(drawing:.pose(key))))}
        func iris(_ pic:CGImage,_ rect:CGRect)->Int {
            count(pic,rect){r,g,b in (r-g<16 && g-b>23 && r<218) || (r<90 && g<90 && b<90)}
        }
        func dark(_ pic:CGImage,_ rect:CGRect)->Int {
            count(pic,rect){r,g,b in r<84 && g<77 && b<77}
        }
        let shut=picture(Expression(shut:1))
        for rect in [eye,far] {
            let initial=iris(idle,rect)
            check(initial>1350 && iris(shut,rect)<10,"missing open or closed eye \(rect)")
            let open=iris(paint(.peek),rect),half=iris(paint(.sink),rect),low=iris(paint(.dismiss),rect)
            check(open>half && half>low && low>open/8 && low<open/2,"side eye \(open) \(half) \(low)")
            let tight=iris(paint(.pinch),rect),big=iris(paint(.snap),rect)
            check(tight<initial*3/4 && big>initial*13/10,"startle \(tight) \(big) \(initial)")
            // A painted crease runs across the shut green eyelid. Its
            // thin shadow occupies a small fraction of a dark pupil.
            let muffled=paint(.muffle)
            check(dark(muffled,rect)<dark(idle,rect)/7 && iris(muffled,rect)>initial*3/4,"green lid \(rect)")
            for key in [FaceCel.fond,.hum,.song,.wince] {
                check(dark(paint(key),rect)<10,"pupil leaking through \(key) at \(rect)")
            }
        }
        let down=picture(Expression(look:pt(0,0.7)))
        let upper=CGRect(x:868,y:308,width:82,height:43)
        let lower=CGRect(x:868,y:357,width:82,height:38)
        check(dark(paint(.upward),upper)>600 && dark(paint(.upward),lower)<10,"drag lost upper gaze")
        check(dark(down,lower)>780 && dark(down,upper)<35,"drag lost lower gaze")
        func gap(_ key:FaceCel)->Int {
            count(paint(key),mouth){r,g,b in r>b+18 && g<106 && r<183}
        }
        check(gap(.snap)<250 && gap(.sigh)>500,"sigh and startle should have different lip openings")
        check(gap(.song)>gap(.hum)*3/2 && gap(.hum)>gap(.fond)*6/5,"sung vowel sizes")
        let cheek=CGRect(x:708,y:367,width:51,height:42)
        let inflated=count(paint(.puff),cheek){r,g,b in r-b>98 && g>137}
        let regular=count(idle,cheek){r,g,b in r-b>98 && g>137}
        check(inflated>regular+850,"cheek did not rise")
        // Expose the shoulder behind a raised ear. The arm used to end
        // five pixels above the neck at (744,384), leaving an open notch.
        let margin=CGRect(x:730,y:362,width:56,height:46)
        let raised=drawScene(margin) {c in
            rig.perform(c,ActionState(face:Expression(y:-15,x:12,nod:0.094)))
        }
        let data=raised.dataProvider!.data!,p=CFDataGetBytePtr(data)!
        for x in 738...764 {
            let y=Int(386-0.30*Double(x-744))
            check(p[(y-362)*raised.bytesPerRow+4*(x-730)+3]>232,"gap at shoulder \(x), \(y)")
        }
        var crossing=player(.doubt)
        var folded=ActionState()
        for i in 0...96 {folded=crossing.step(Double(i)/60)}
        check(folded.acting.pose == .crossed && folded.acting.peak==1,"missing folded pose")
        let rim=drawScene(CGRect(x:712,y:397,width:10,height:4)){rig.perform($0,folded)}
        let edge=rim.dataProvider!.data!,pixels=CFDataGetBytePtr(edge)!
        for i in 0..<rim.width {
            check(pixels[4*i+3]<18,"neck protrudes above the folded shoulder")
        }
        print("PASS raised ear, shoulder continuity and clear folded silhouette")
        print("PASS unmodified resting face, drooping lids, blink, pupil direction, round stare, inflated cheeks and changing lips")
    }
    static func main() throws {
        testTiming()
        testInputs()
        testPhrases()
        try testPixels()
    }
}
