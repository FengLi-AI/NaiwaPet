import Foundation
import CoreGraphics

// During the turn the right palm changes direction by ~120 degrees. Keep
// the elbow on its own arc, rather than twisting the two edges of a strip.
private struct CrossArm {
    let hand:Reach
    var t:CGFloat {clamp(hand.liftAmount)}
    var middle:CGFloat {sin(.pi*t)}
    func route(_ key:CGPoint,_ mid:CGPoint,_ belly:CGPoint,_ contact:CGPoint)->CGPoint {
        if hand.fromBelly {return pointLerp(belly,contact,t)}
        return pointLerp(key,contact,t)+(mid-pointLerp(key,contact,0.5))*middle
    }
    var elbow:CGPoint {
        route(pt(558,507),pt(566,526),pt(630,533),pt(645,527))
    }
    func arm() -> CGPath {
        let a=hand.world(pt(494,608)),b=hand.world(pt(563,648))
        let e=elbow
        if hand.fromBelly {
            // Keep the wrist inside the far forearm as the palm turns inwards.
            // At the low end of the laugh it can be below the elbow, so the
            // keyboard-to-chest control points would fold back on themselves.
            let lower=a+pt(23,-2),upper=b+pt(21,3)
            let crook=pointLerp(pt(692,539),pt(741,515),t)
            let span=max(15,upper.x-crook.x)
            return path {p in
                p.m(738,386.5)
                p.addCurve(to:e,control1:pt(677,418),control2:e+pt(0,-66))
                p.addCurve(to:lower,control1:e+pt(-1,79+max(0,lower.y-e.y-62)*0.5),
                           control2:pt(lower.x-min(65,(lower.x-e.x)*0.55),max(lower.y+2,e.y+71)))
                p.addLine(to:upper)
                p.addCurve(to:crook,control1:upper+pt(-0.46*span,-4),control2:crook+pt(span*0.34,0))
                p.addCurve(to:pt(777,421),control1:crook+pt(3,-57),control2:pt(754,469))
                p.l(773,401);p.z()
            }
        }
        let tip=route(pt(518,566),pt(596,585),pt(678,601),pt(718,604))
        let inside=route(pt(649,573),pt(710,500),pt(720,506),pt(741,515))
        let drop=ease(t/0.38)
        let normal=pt(-0.587,0.81).rotated(-0.63*drop,around:.zero)
        let corner=2.1*(1-ease(t/0.78))
        let turn=pt(cos(corner),sin(corner))
        let dir=pt(0.538,-0.843).rotated(hand.angle,around:.zero)
        let arc=hypot(tip.x-e.x,tip.y-e.y)
        let tail=hypot(tip.x-a.x,tip.y-a.y)
        let back=hypot(b.x-inside.x,b.y-inside.y)
        return path { p in
            p.m(738,386.5)
            p.addCurve(to:e,control1:pointLerp(pt(653,407),pt(686,418),t),
                       control2:e-normal*mix(82,59,t))
            p.addCurve(to:tip,control1:e+normal*(arc*0.41),control2:tip-turn*(arc*0.39))
            p.addCurve(to:a,control1:tip+turn*(tail*0.35),control2:a+dir*(tail*0.36))
            p.addLine(to:b)
            let backTurn=ease((t-0.36)/0.23)
            let behind=pointLerp((b-inside)*0.38,pt(back*0.42,-back*0.12),backTurn)
            p.addCurve(to:inside,control1:b+dir*(back*0.33),control2:inside+behind)
            p.addCurve(to:pt(777,421),control1:inside+pt(40*(1-backTurn)+4,-43),control2:pt(754,473))
            p.l(773,401);p.z()
        }
    }
}

extension Theatre {
    func crossingRight(_ c:CGContext,_ r:Reach) {
        let move=CrossArm(hand:r)
        let outline=move.arm(),e=move.elbow
        let wrist=r.world(r.palm)
        let light=pt(e.x+6,e.y-66)
        let rim=pt(e.x+114,e.y+59)
        c.scoped {
            c.addPath(occluding);c.clip()
            let scale=abs(c.ctm.a)
            c.translateBy(x:-1600,y:0)
            c.setShadow(offset:CGSize(width:1600*scale,height:-14*scale),blur:26*scale,color:ink(0x592808,0.62))
            c.fillShape(outline,ink(0x602e08))
        }
        let landing=ease((r.liftAmount-0.69)/0.19)
        if landing>0 {
            c.within(emptyBody) {
                c.haze(CGRect(x:678,y:370,width:168,height:168),0xffc12b,0.72*landing)
            }
        }
        c.ramp(outline,[ink(0xfffbd4),ink(0xffed97),ink(0xffdb5a),ink(0xffcb34),ink(0xf8b620),ink(0xbd7415)],
               [0,0.14,0.34,0.58,0.83,1.0],light,rim)
        c.within(outline) {
            c.haze(CGRect(x:636,y:356,width:182,height:161),0xffde63,0.87)
            c.haze(CGRect(x:e.x-33,y:e.y+42,width:234,height:93),0xb77716,0.35,-13)
            c.haze(CGRect(x:e.x+20,y:e.y-35,width:204,height:111),0xffcc2e,0.74,8)
            let weight:CGFloat=r.fromBelly ? 1:ease((r.liftAmount-0.31)/0.43)
            c.haze(CGRect(x:e.x+65,y:e.y-99,width:121,height:127),0xb55a03,0.52*weight,28)
            c.haze(CGRect(x:e.x-60,y:e.y-81,width:199,height:128),0xffe575,0.31)
            c.haze(CGRect(x:wrist.x-107,y:wrist.y-79,width:205,height:142),0xffc174,0.84)
            if r.fromBelly {
                c.haze(CGRect(x:wrist.x-85,y:wrist.y-117,width:192,height:235),0x86451c,0.75)
            }
        }
        c.scoped {
            let scale=abs(c.ctm.a)
            c.setShadow(offset:CGSize(width:scale,height:-5*scale),blur:10*scale,color:ink(0x60290a,0.43))
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            if r.liftAmount>0.79 {
                c.translateBy(x:wrist.x-975,y:wrist.y-540)
                let palm=path {p in
                    p.m(917,515);p.q(945,499,980,489);p.l(1004,530)
                    p.c(986,545,947,560,914,541);p.z()
                }
                c.cel(palm,feather:8) {
                    c.ramp(palm,[ink(0xffbf6d),ink(0xf5b36e),ink(0xcc8246),ink(0xb97337)],
                           [0,0.24,0.65,1],pt(963,497),pt(945,553))
                }
                c.paint(gestures.restingFingers,gripFrame)
            } else {paws.draw(c,r)}
            c.endTransparencyLayer()
        }
    }
}

extension Theatre {
    func crossingLeft(_ c:CGContext,_ r:Reach) {
        let t=r.liftAmount
        let turn=ease((t-0.75)/0.215)
        let m=CrossArm(hand:r)
        let a=r.world(pt(743,749))-pt(9,16)*turn
        let b=r.world(pt(771,815))+pt(0,12)*turn
        let direction=pt(0.93,-0.38).rotated(r.angle,around:.zero)
        let crown=m.route(pt(973,651),pt(967,621),pt(1029,607),pt(1009,538))
        let lower=m.route(pt(1117,804),pt(1103,755),pt(1155,755),pt(1110,708))
        let shoulder=m.route(pt(1008,517),pt(1017,517),pt(1047,518),pt(1046,518))
        let outer=m.route(pt(1177,552),pt(1177,556),pt(1184,553),pt(1153,530))
        let upperCurve=StrokeEdge(a,a+direction*min(110,(shoulder.x-a.x)*0.48),crown,shoulder)
        let baseCurve=StrokeEdge(b,b+direction*109+pt(-3,56)*turn,lower,outer)
        let end=r.world(pt(660,840))
        let outline=path { p in
            p.move(to:a);upperCurve.forward(p)
            p.addCurve(to:outer,control1:shoulder+(shoulder-crown)*0.65,control2:outer+pt(13,-88))
            baseCurve.back(p)
            if turn>0 {
                let tip=pointLerp(pointLerp(a,b,0.53),end,turn)
                let endTangent=pointLerp(pt(0,-1),pt(0.08,-1),turn)
                p.addCurve(to:tip,control1:b-(baseCurve.b-b)*(0.32*turn),
                           control2:tip-endTangent*(12*turn*(1-turn)))
                p.addCurve(to:a,control1:tip+endTangent*(17+4*turn),
                           control2:a-(upperCurve.b-a)*(0.57*turn))
            }
            p.z()
        }
        // Curl the left fingers into the crook of the opposite elbow. The
        // silhouette hides each fingertip as it passes under the wrist.
        let u=upperCurve.point(0.43),v=baseCurve.point(0.47)
        let tangent=upperCurve.point(0.59)-upperCurve.point(0.27)
        let slope=atan2(tangent.y,tangent.x)
        let down=pt(-sin(slope),cos(slope))
        let depth=max(74,(v.x-u.x)*down.x+(v.y-u.y)*down.y)
        let center=r.world(r.palm)
        // At contact the left fingers turn behind the wrist. Draw them on
        // exactly one side of that contour until they are fully occluded.
        func drawTips(){
            c.scoped {
                let shift=direction*(76*turn*turn)
                c.translateBy(x:shift.x,y:shift.y)
                paws.draw(c,r)
            }
        }
        c.scoped {
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            c.scoped {
                c.addPath(occluding);c.clip()
                let scale=abs(c.ctm.a)
                c.translateBy(x:-1600,y:0)
                c.setShadow(offset:CGSize(width:1600*scale,height:-16*scale),blur:30*scale,color:ink(0x572504,0.54))
                c.fillShape(outline,ink(0x602e08))
            }
            if turn>0.42 && turn<0.78 {drawTips()}
            let stops=[0xfff5be,0xffe87c,0xffdd5d,0xffca32,0xedac22,0xc88412,0xc0801c]
            c.ramp(outline,stops.map{ink($0)},[0,0.19,0.38,0.60,0.79,0.91,1],
                   u-down*19,u+down*(depth+35))
            c.within(outline){
                c.haze(CGRect(x:914,y:367,width:343,height:337),0xffce3c,0.92)
                c.haze(CGRect(x:980,y:367,width:229,height:278),0xffd651,0.73)
                c.haze(CGRect(x:center.x-140,y:center.y-112,width:294,height:214),0xfeb368,0.96*(1-turn))
                c.haze(CGRect(x:center.x-124,y:center.y-108,width:293,height:213),0xffd851,0.80*turn,29)
                if r.fromBelly {
                    c.haze(CGRect(x:center.x-135,y:center.y-145,width:222,height:273),0x99562e,0.48*(1-turn))
                }
            }
            if turn<=0.42 {drawTips()}
            c.overlap(from:pt(1102,594),to:pt(1140,463))
            c.endTransparencyLayer()
        }
    }
}
