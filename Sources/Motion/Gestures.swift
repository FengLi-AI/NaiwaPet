import Foundation
import CoreGraphics

let gripFrame=CGRect(x:915,y:467,width:155,height:95)
let holdBox=CGRect(x:554,y:217,width:696,height:576)
let flightBox=CGRect(x:340,y:185,width:944,height:792)
struct Hold {
    let below:CGImage?
    let above:CGImage?
    init(_ below:CGImage?=nil,_ above:CGImage?=nil){self.below=below;self.above=above}
}

// Only the actual contact cels come from the registered illustrations.
// The permanent body, keyboard, eyes and moving lid never change plates.
struct GestureBank {
    let folded,ear,both,chin,belly:Hold
    let restingFingers:CGImage
    func frame(_ pose:Stance)->Hold {
        switch pose {
        case .crossed:return folded
        case .headphone:return ear
        case .bothEars:return both
        case .chin:return chin
        case .belly:return belly
        default:return Hold()
        }
    }
    init(_ art:SourceArt) {
        let fold=art.foldedArms
        let curled=path {p in
            p.m(932,507.7);p.c(956,494,985,471,1015,476.4)
            p.c(1047,481,1066,517,1039,514)
            p.q(1036,531,1013,525)
            p.q(1011,536,980,525.6)
            p.q(960,520,932,507.7);p.z()
        }
        func colorGrip(_ c:CGContext) {
            c.within(curled){c.shadeDigits(from:pt(1041,501),to:pt(905,484))}
        }
        restingFingers=drawScene(gripFrame){c in
            c.within(curled){c.paint(fold)}
            colorGrip(c)
            c.overlap(from:pt(971,510),to:pt(926,525))
        }
        let crossing=path { p in
            // Follow the painted outer radius just inside the light background.
            p.m(744,391);p.c(685,422,644.9,477,644.7,527)
            p.c(644.3,557,659.5,581.4,680,592.1)
            p.c(702,605,721,613,755,618)
            p.l(884,657);p.l(975,679);p.l(1124,642)
            p.l(1160,468);p.l(1150,433);p.l(881,454);p.l(744,391);p.z()
        }
        let boundary=path { p in
            p.m(689,398);p.l(777,371);p.l(852,425);p.l(1174,423)
            p.l(1200,552);p.l(1181,683);p.l(1026,729);p.l(899,702)
            p.l(683,652);p.l(677,595);p.z()
        }
        let crossed=drawScene(holdBox){ c in
            c.within(emptyBody) {c.cel(boundary,feather:40){c.paint(fold)}}
            c.within(crossing){c.paint(fold)}
            colorGrip(c)
        }
        // Only the tips and top of the folded wrist pass in front of a
        // nodding chin. Dissolve their lower edge inside the opaque arm so
        // texture filtering at small desktop sizes cannot outline the mask.
        let forearm=path {p in
            p.m(739.8,499.5)
            p.c(746,480,769,468.5,797,468.9)
            p.c(839,469,884,490,928,507)
            p.c(957,493,984,469,1017,476.5)
            p.c(1044,481,1066,511,1040,514.4)
            p.q(1037,530,1013,525);p.q(1013,536,981,534)
            p.c(964,552,963,576,895,589)
            p.l(803,566);p.q(770,523,739.8,499.5);p.z()
        }
        folded=Hold(crossed,drawScene(holdBox){c in
            c.cel(forearm,feather:2.4) {c.paint(fold)}
            colorGrip(c)
            c.overlap(from:pt(0,516),to:pt(0,565))
        })
        belly=Hold(drawScene(holdBox){c in c.paint(art.tucked(),tuckFrame)})
        func lowerArm(_ im:CGImage,_ area:CGPath,extraDraw:((CGContext)->Void)?=nil)->CGImage {
            drawScene(holdBox){ c in
                c.within(emptyBody){c.cel(area,feather:40) {c.paint(im)}}
                extraDraw?(c)
            }
        }
        func fingers(_ im:CGImage,_ shape:CGPath,feather:CGFloat=1.5)->CGImage {
            drawScene(holdBox){ c in
                c.scoped {
                    c.setShadow(offset:CGSize(width:-3,height:-4),blur:12,color:ink(0x4b2608,0.39))
                    c.beginTransparencyLayer(auxiliaryInfo:nil)
                    c.cel(shape,feather:feather){c.paint(im)}
                    c.endTransparencyLayer()
                }
                c.within(shape) {c.paint(im)}
            }
        }
        let earUnder=path {p in
            p.m(946,463);p.l(1118,446);p.l(1214,510);p.l(1212,687)
            p.l(1086,742);p.l(957,682);p.z()
        }
        let liftedHand=path {p in
            p.m(1024,569);p.c(1042,517,1069,480,1103,446)
            p.c(1116,437,1109,409,1122,404)
            p.c(1134,399,1138,414,1135,444)
            p.c(1151,420,1137,400,1151,392)
            p.c(1159,388,1166,400,1166,421)
            p.c(1168,412,1162,386,1173,384.3)
            p.q(1183,381,1188,394)
            p.c(1197,402,1198,436,1187,457)
            p.c(1177,487,1150,494,1148,510)
            p.l(1149,569);p.l(1024,569);p.z()
        }
        // Fade the horizontal join of the forearm into the layer behind the head.
        func top(_ im:CGImage,_ shape:CGPath,_ y:CGFloat)->CGImage {
            let contact=fingers(im,shape)
            return drawScene(holdBox){ c in
                c.paint(contact,holdBox)
                c.shadeDigits(from:pt(0,y-135),to:pt(0,y-41))
                c.overlap(from:pt(0,y-42),to:pt(0,y-6))
            }
        }
        let forearmAtEar=lowerArm(art.atEar,earUnder) {c in
            // Keep the baked-in background behind this wrist inside the
            // silhouette as the whole arm follows the lifted ear pad.
            c.overlap(from:pt(1150,514),to:pt(1173,502))
        }
        ear=Hold(forearmAtEar,top(art.atEar,liftedHand,569))
        let nearElbow=path {p in
            p.m(783,445);p.l(985,429);p.l(1137,492)
            p.l(1141,618);p.l(1044,760);p.l(917,782)
            p.l(804,697);p.z()
        }
        let cheek=path {p in
            p.m(826,551);p.c(821,478,847,461,877,454)
            p.c(889,451,897,434,905,430);p.q(921,423,915,444)
            p.c(924,434,924,423,935,426)
            p.q(943,427,941,436);p.q(956,426,955,446)
            p.c(969,469,907,497,906,508);p.q(904,522,915,551);p.z()
        }
        chin=Hold(lowerArm(art.onChin,nearElbow),top(art.onChin,cheek,551))
        let bothUnder=path {p in
            p.m(663,419);p.l(743,391);p.l(821,405);p.l(824,535);p.l(684,615);p.l(648,586);p.z()
        }
        let nearArea=path {p in
            p.m(922,472);p.l(1109,427);p.l(1212,488)
            p.l(1244,597);p.l(1165,750);p.l(995,760);p.l(927,657);p.z()
        }
        let outside=path {p in
            p.m(699,239.8);p.c(675,243,661,265,650.7,296.4)
            p.c(637.5,325,654.6,358,646.8,378.2)
            p.c(635,407,586.3,442.7,585.6,497.5)
            p.c(583.4,548,628,587,688.5,569.2)
            p.l(768,454);p.l(755,402);p.q(735,402.5,713,416.9)
            p.l(720.5,377.5);p.l(699,239.8);p.z()
        }
        let farContact=path {p in
            p.m(656,360);p.l(657,311);p.c(669,282,680,269,689,274)
            p.c(697,279,685,302,686,312)
            p.c(689,338,703,366,719.7,378.8)
            p.q(719,391,713.1,414);p.l(655,411);p.z()
        }
        let nearContact=path {p in
            p.m(1013,564);p.c(1038,493,1074,468,1096,438)
            p.c(1107,425,1106,390,1121,391.4)
            p.c(1136,391,1132,417,1128,442)
            p.c(1143,423,1134,382,1149,379)
            p.q(1163,376,1163,398);p.c(1165,388,1166,375,1175,378)
            p.q(1185,379,1185,394);p.c(1200,404,1184,452,1163,476)
            p.c(1149,495,1128,499,1120,518);p.q(1116,534,1123,564);p.z()
        }
        let cover=art.coverBoth
        both=Hold(lowerArm(cover,nearArea){ c in
            c.within(emptyBody){c.cel(bothUnder,feather:32) {c.paint(cover)}}
            c.within(outside){
                c.paint(cover)
                c.shadeDigits(from:pt(0,300),to:pt(0,375))
            }
        },drawScene(holdBox){c in
            c.paint(top(cover,nearContact,564),holdBox)
            c.cel(farContact,feather:1.7){c.paint(cover)}
            c.shadeDigits(from:pt(0,300),to:pt(0,375))
        })
    }
}


extension Reach {
    // Keep the fingertips fixed on the deck while the elbow follows the beat.
    func shoulderTransform(_ amount:CGFloat)->CGAffineTransform {
        guard amount != 0,active==nil,onPad==0,raised == .keys,tucked==0 else{return .identity}
        let anchor:CGFloat=side == .near ? 825:668
        let scale=1-amount/(side == .near ? 270:245)
        return CGAffineTransform(a:1,b:0,c:0,d:scale,tx:0,ty:anchor*(1-scale))
    }
    func posed(_ arrangement:Arrangement)->Reach {
        let near=side == .near
        if let mixFactor=arrangement.chestMix {
            let held=Reach(side:side)
            var crossed=Arrangement();crossed.pose = .crossed;crossed.progress=1
            var arm=held.posed(crossed)
            var other=held.withdrawing(1)
            // In the new drawings the hands rest lower than when guarding
            // the tummy. Move both wrists there before exchanging silhouettes.
            if arrangement.loweringToLaugh {
                other.travel=other.travel+(near ? pt(-29,72):pt(-14,51))
            }
            let curve=sin(.pi*mixFactor)
            arm.travel=pointLerp(arm.travel,other.travel,mixFactor)+pt((near ? 13:-11)*curve,(near ? 13:-9)*curve)
            arm.height=0;arm.bend=[0,0,0,0];arm.angle=mix(arm.angle,near ? other.angle:-1.96,mixFactor)
            arm.liftAmount=1-mixFactor;arm.fromBelly=true
            return arm
        }
        let reach=arrangement.pose == .headphone || arrangement.pose == .bothEars || arrangement.pose == .chin
        let k=arrangement.pose == .lifted ? arrangement.progress:clamp(arrangement.progress/(reach ? 0.91:0.94))
        guard k>0, near ? arrangement.pose.raisesNear:arrangement.pose.raisesFar else {return self}
        switch arrangement.pose {
        case .keys:return self
        case .belly:return withdrawing(k)
        case .lifted:
            var r=self
            r.stamp=0;r.glow=0;r.active=nil
            let swing=arrangement.accent
            r.travel=r.travel+pt((near ? 38:12)+swing*13,near ? -2:-8)*k
            r.angle+=k*(near ? -0.19:0.15)
            r.height+=(near ? 83-10*swing:58+9*swing)*k
            r.bend=[5*k,3*k,6*k,4*k]
            return r
        default:break
        }
        var p=self
        let destination:CGPoint,turn:CGFloat,guide:CGPoint
        switch arrangement.pose {
        case .crossed:
            destination=near ? pt(832,522):pt(975,540)
            turn=near ? 0.84:-2.14
            guide=near ? pt(-70,23):pt(-78,12)
        case .chin:
            destination=pt(874,510);turn=2.37;guide=pt(-33,-9)
        case .bothEars,.headphone:
            destination=near ? pt(1137,473):pt(679,337)
            turn=near ? 2.12:2.56;guide=near ? pt(-33,-9):pt(-64,-12)
        default:return p
        }
        p.stamp=0;p.active=nil;p.glow=0;p.strike=0;p.onPad=0
        p.raised=arrangement.pose;p.liftAmount=k
        p.tucked=k
        let swing=sin(k*CGFloat.pi)
        p.travel=pointLerp(travel,destination-p.palm,k)+guide*swing
        p.angle=mix(angle,turn,ease((k-0.11)/0.89))
        if arrangement.pose == .crossed {
            let turnPhase=near ? ease((k-0.07)/0.91):ease(k/0.82)
            p.angle=mix(angle,turn,turnPhase)
        }
        if !near && arrangement.pose == .bothEars {p.angle=2.51*ease((k-0.03)/0.90)}
        p.height=mix(height,0,k)+swing*(near ? 43:28)
        p.bend=[3*swing,0,3*swing,2*swing]
        return p
    }
    func raisedSpan(_ old:Span)->Span {
        let t=liftAmount
        guard t>0,raised != .crossed else{return old}
        let a=old.upper.a,b=old.lower.a
        let hi,lo,hi2,lo2:CGPoint
        if side == .far {
            hi=pt(-60,143);lo=pt(-18,112)
            hi2=pt(526,609);lo2=pt(685,605)
        } else if raised == .chin {
            hi=pt(40,135);lo=pt(-1,236)
            hi2=pt(915,631);lo2=pt(1001,776)
        } else {
            hi=pt(-35,138);lo=pt(-93,185)
            hi2=pt(1021,604);lo2=pt(1180,742)
        }
        let f=ease(t)
        return Span(upper:StrokeEdge(a,pointLerp(a+((side == .near ? pt(109,-43):pt(46,-63)).rotated(angle,around:.zero)),a+hi,f),pointLerp(old.upper.c,hi2,f),old.upper.d),
            lower:StrokeEdge(b,pointLerp(b+((side == .near ? pt(113,-39):pt(50,-89)).rotated(angle,around:.zero)),b+lo,f),pointLerp(old.lower.c,lo2,f),old.lower.d))
    }
}

let handFrontRect=CGRect(x:668,y:255,width:565,height:362)
extension Arrangement {
    var showsNearHand:Bool {
        return (pose == .headphone || pose == .bothEars || pose == .chin) && progress>0.45 && peak<1
    }
}
extension Theatre {
    func upperPalm(_ c:CGContext,_ arm:Reach,_ movement:Arrangement) {
        guard movement.showsNearHand else{return}
        c.scoped {
            c.clip(to:handFrontRect)
            paws.draw(c,arm)
        }
    }
    func perform(_ c:CGContext,_ state:ActionState,glow:Bool=true,logo:Bool=true) {
        let movement=state.acting
        let h=gestures.frame(movement.pose)
        c.scoped {
            c.concatenate(movement.transform())
            let fold=state.fold
            if let sample=state.laugh {
                laughter.paint(c,sample)
                lidPanel(c,fold,light:logo ? state.light:0)
                return
            }
            c.paint(base,stage)
            let a=state.far.posed(movement).withdrawing(fold.closed)
            let b=state.near.posed(movement).withdrawing(fold.closed)
            func limb(_ hand:Reach,_ amount:CGFloat) {
                if amount>=1{return}
                if amount==0 {
                    c.scoped {c.concatenate(hand.shoulderTransform(movement.shoulder));arm(c,hand,glow:glow)}
                    return
                }
                c.scoped {
                    c.setAlpha(1-amount);c.beginTransparencyLayer(auxiliaryInfo:nil)
                    arm(c,hand,glow:glow);c.endTransparencyLayer()
                }
            }
            let k=movement.peak
            if fold.resting==0 {
                limb(a,movement.pose.raisesFar ? k:0);limb(b,k)
            } else {c.paint(folding(a,b,amount:fold.resting),tuckFrame)}
            let offset=movement.celOffset(state.face)
            func hold(_ part:CGImage?){
                guard k>0,let im=part else{return}
                c.scoped {
                    c.setAlpha(k)
                    c.translateBy(x:offset.x,y:offset.y)
                    c.paint(im,holdBox)
                }
            }
            hold(h.below)
            c.paint(neckline(state),neckFrame)
            let face=state.face
            c.scoped {
                c.translateBy(x:face.x,y:face.y)
                c.rotateAt(962,469,face.nod)
                c.paint(heads[face.bearing.rawValue],headFrame)
                eyes.paint(c,face)
                if face.cupRaised {
                    c.paint(cheek,contactRect)
                    c.concatenate(face.unseat)
                    c.scoped {c.setAlpha(face.contactOpacity);c.paint(cupContact,contactRect)}
                    c.paint(earPiece,cupRect)
                }
            }
            upperPalm(c,b,movement)
            hold(h.above)
            lidPanel(c,fold,light:logo ? state.light:0)
        }
    }
}
extension Arrangement {
    func celOffset(_ f:Expression)->CGPoint {
        switch pose {
        case .bothEars:
            // Both elbows brace against the body while the head tips between them.
            return pt(0,clamp(0.33*f.y,-3,3))
        case .headphone,.chin:
            let anchor=pose == .chin ? pt(910,442):pt(1128,442)
            let shift=anchor.rotated(f.nod,around:pt(962,469))-anchor+pt(f.x,f.y)
            // One motion for both sides of the same wrist. The head is
            // between these two cels in the stack, but the palm and elbow
            // must meet at the same point even with the ear cup fully open.
            let travel:CGFloat=pose == .chin ? 0:accent*4+f.earRelease*17
            return shift*0.79+pt(travel,0)
        case .belly:return pt(1.4*accent,3*accent)
        case .crossed:return pt(0,2.1*accent)
        default:return .zero
        }
    }
}

// Split the resting arm at the elbow. The two contours initially share
// exactly this line. As the arm bends, the forearm rolls over the upper arm.
private extension StrokeEdge {
    func parts(_ t:CGFloat)->(StrokeEdge,StrokeEdge) {
        let ab=pointLerp(a,b,t),bc=pointLerp(b,c,t),cd=pointLerp(c,d,t)
        let left=pointLerp(ab,bc,t),right=pointLerp(bc,cd,t)
        let centre=pointLerp(left,right,t)
        return (StrokeEdge(a,ab,left,centre),StrokeEdge(centre,right,cd,d))
    }
    func toward(_ end:StrokeEdge,_ k:CGFloat)->StrokeEdge {
        if k>=1 {return end}
        return StrokeEdge(pointLerp(a,end.a,k),pointLerp(b,end.b,k),pointLerp(c,end.c,k),pointLerp(d,end.d,k))
    }
}
private struct BentContours {
    let upper:CGPath
    let surface:CGPath
    init(_ r:Reach,_ outerWrist:StrokeEdge,_ innerWrist:StrokeEdge,
         _ outerShoulder:StrokeEdge,_ innerShoulder:StrokeEdge,
         upperCap:CGPoint,lowerCap:CGPoint,underPalm:CGPoint) {
        let near=r.side == .near
        let k=ease((r.liftAmount-0.13)/(near ? 0.32:0.24))
        let span=r.span
        let (a,b)=span.upper.parts(near ? 0.57:0.48)
        let (c,d)=span.lower.parts(near ? 0.57:0.48)
        let u=a.toward(outerWrist,k),v=c.toward(innerWrist,k)
        let inner=b.toward(outerShoulder,k),outer=d.toward(innerShoulder,k)
        let dir=pointLerp(b.b-b.a,d.b-d.a,0.5)
        let end=dir*(4/max(1,hypot(dir.x,dir.y)))
        let cap=pointLerp(end,lowerCap,k)
        let back=pointLerp(end*(-1),upperCap,k)
        upper=path {p in
            p.move(to:inner.d);inner.back(p)
            p.addCurve(to:outer.a,control1:inner.a+back,control2:outer.a+back)
            outer.forward(p);p.z()
        }
        surface=path {p in
            p.move(to:u.a);u.forward(p)
            p.addCurve(to:v.d,control1:u.d+cap,control2:v.d+cap)
            v.back(p)
            p.addQuadCurve(to:u.a,control:pointLerp(pointLerp(u.a,v.a,0.5),underPalm,k))
            p.z()
        }
    }
    func startLight(_ c:CGContext,_ r:Reach) {
        let weight=ease((0.254-r.liftAmount)/0.124)
        guard weight>0 else{return}
        c.scoped {
            c.addPath(upper.union(surface,using:.winding));c.clip()
            c.setAlpha(weight)
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            r.span.shade(c,r.side)
            c.endTransparencyLayer()
        }
    }
}

// The far arm folds through more than 140 degrees. A single ribbon turns
// inside out midway through that motion, so draw the radius and humerus
// as two articulated, overlapping rounded volumes instead.
extension Theatre {
    func bentRightArm(_ c:CGContext,_ r:Reach) {
        let t=r.liftAmount,e=pointLerp(pt(614,513),pt(646,508),t)+pt(-19*sin(.pi*t),7*sin(.pi*t))
        let wrist=r.world(pt(529,627))
        let a=e-wrist,len=max(1,hypot(a.x,a.y))
        let unit=a*(1/len),norm=pt(unit.y,-unit.x)
        let u=r.world(pt(491,610)),v=r.world(pt(568,654))
        let endA=e+norm*61,endB=e-norm*61
        let direction=pointLerp(pt(0.55,-0.835).rotated(r.angle,around:.zero),unit,0.54)
        let contours=BentContours(r,
            StrokeEdge(u,u+direction*(len*0.38),endA-unit*(len*0.38)+norm*3,endA),
            StrokeEdge(v,v+direction*(len*0.38),endB-unit*(len*0.35)-norm*3,endB),
            StrokeEdge(e+pt(-55,-20),e+pt(-39,-69),pt(666,407),pt(738,386)),
            StrokeEdge(e+pt(52,44),e+pt(87,12),pt(743,473),pt(769,442)),
            upperCap:pt(-39,45),lowerCap:unit*82,underPalm:wrist-unit*22)
        let upper=contours.upper,surface=contours.surface
        c.within(upper){c.paint(farRoot,collarBox)}
        c.ramp(upper,[ink(0xfffecb),ink(0xffdf5b),ink(0xffc326),ink(0xc68212),ink(0xa66109)],[0,0.25,0.58,0.9,1],pt(644,413),pt(733,521))
        c.within(upper) {
            c.haze(CGRect(x:wrist.x-58,y:wrist.y-37,width:206,height:222),0x603400,0.35,18)
        }
        // Fixed key light. Rotating a sampled gradient with a signed normal
        // used to flip the bright side in the middle of the reach.
        let centre=pointLerp(e,wrist,0.43)
        let axis=pointLerp(pt(-31,-77),pt(-75,-18),ease((t-0.20)/0.41))
        c.ramp(surface,[ink(0xfff2ac),ink(0xffe680),ink(0xffd54a),ink(0xffc337),ink(0xedab23),ink(0xce8d1f)],[0,0.21,0.4,0.64,0.90,1],centre+axis,centre-axis*1.18)
        c.within(surface) {
            c.haze(CGRect(x:wrist.x-76,y:wrist.y-77,width:152,height:151),0xe5924f,0.72)
            let tip=e+unit*62
            c.haze(CGRect(x:tip.x-83,y:tip.y-52,width:166,height:104),0xf6b32e,0.59)
        }
        contours.startLight(c,r)
        paws.draw(c,r)
    }
}

// A lifted hand, forearm and upper arm meet at two moving joints. Building
// separate contours lets the forearm turn through a large angle without
// making the inside of the elbow cross the outer silhouette.
extension Theatre {
    func bentLeftArm(_ c:CGContext,_ r:Reach) {
        let k=r.liftAmount,chin=r.raised == .chin
        let arc=sin(.pi*k)
        let goal=chin ? pt(937,643):r.raised == .bothEars ? pt(1050,634):pt(1086,593)
        let e=pointLerp(pt(978,694),goal,k)+pt(chin ? -4*arc:18*arc,9*arc)
        let top=pt(1096,514)
        let turn=e-top
        let shoulder=turn*(1/max(1,hypot(turn.x,turn.y)))
        let inward=pt(-shoulder.y,shoulder.x)
        let inner=e+inward*56,outer=e-inward*61
        let palm=r.world(r.palm)
        let wristA=r.world(pt(741.5,749.4)),wristB=r.world(pt(769,815.5))
        let wrist=pointLerp(wristA,wristB,0.5)
        let part=e-wrist,len=max(1,hypot(part.x,part.y))
        let arm=part*(1/len),normal=pt(-arm.y,arm.x)
        let endA=e-normal*61,endB=e+normal*62
        let tangent=pt(0.93,-0.38).rotated(r.angle,around:.zero)
        let reach=max(40,len*(chin ? 0.50:0.40))
        let contours=BentContours(r,
            StrokeEdge(wristA,wristA+tangent*reach,endA-arm*(len*0.38)-normal*6,endA),
            StrokeEdge(wristB,wristB+tangent*reach,endB-arm*(len*0.39)+normal*5,endB),
            StrokeEdge(inner,inner-shoulder*59,pt(998,556),pt(1006,514)),
            StrokeEdge(outer,outer-shoulder*55,pt(1179,620),pt(1177,550)),
            upperCap:shoulder*77,lowerCap:arm*82,underPalm:palm-tangent*13)
        let upper=contours.upper,surface=contours.surface
        let contact=ease((k-0.69)/0.31)
        let overlap=r.raised == .headphone ? 1-0.89*contact:1
        c.scoped {
            c.addPath(occluding);c.clip()
            let scale=abs(c.ctm.a)
            c.translateBy(x:-1600,y:0)
            c.setShadow(offset:CGSize(width:1600*scale,height:-13*scale),blur:30*scale,color:ink(0x622804,0.52))
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            c.fillShape(upper,ink(0x602e08,overlap));c.fillShape(surface,ink(0x602e08))
            c.endTransparencyLayer()
        }
        c.saveGState();c.setAlpha(overlap);c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.ramp(upper,[ink(0xffe882),ink(0xffdb50),ink(0xffcb33),ink(0xf1ae22)],[0,0.42,0.77,1],inner,outer)
        c.paint(nearRoot,collarBox)
        c.within(upper) {
            let centre=pointLerp(e,wrist,0.40)
            c.haze(CGRect(x:centre.x-93,y:centre.y-85,width:216,height:197),0x9c5204,0.57)
            c.haze(CGRect(x:e.x-76,y:e.y-71,width:152,height:148),0xffc632,0.86)
        }
        c.endTransparencyLayer();c.restoreGState()
        let tip=e+pt(21,52)
        c.ramp(surface,[ink(0xffe067),ink(0xffdb55),ink(0xffd13c),ink(0xffc330),ink(0xe59f1f)],
               [0,0.30,0.66,0.86,1],e-pt(22,106),tip+pt(9,20))
        c.within(surface) {
            let middle=pointLerp(wrist,e,0.46)
            c.haze(CGRect(x:middle.x-127,y:middle.y-121,width:198,height:198),0xffef96,0.76)
            c.haze(CGRect(x:wrist.x-72,y:wrist.y-70,width:144,height:140),0xf3ae65,0.83)
            c.haze(CGRect(x:e.x-104,y:e.y-96,width:178,height:173),0xffdb51,0.73)
            c.haze(CGRect(x:e.x-22,y:e.y-21,width:169,height:188),0xd07a0c,0.54*contact)
        }
        contours.startLight(c,r)
        paws.draw(c,r)
    }
}
