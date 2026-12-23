import CoreGraphics
import Foundation

struct Features:Equatable {
    var heavy:CGFloat=0, stern:CGFloat=0, startled:CGFloat=0
    var blush:CGFloat=0, gap:CGFloat=0, smile:CGFloat=0
    var purse:CGFloat=0, crooked:CGFloat=0, squint:CGFloat=0
    var grit:CGFloat=0, lidBias:CGFloat=0
}

// The head owns the unbroken skin below the eyes. The animated aperture
// and its rim share the same quadratic, including at a partial blink.
private struct Eye {
    let center:CGPoint, rx:CGFloat, ry:CGFloat, roll:CGFloat
    let far:Bool
    let light,shade:Int
    init(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat,_ roll:CGFloat=0,
         far:Bool=false,light:Int=0xffdb70,shade:Int=0xfcc549) {
        center=pt(x,y);self.rx=rx;self.ry=ry;self.roll=roll
        self.far=far;self.light=light;self.shade=shade
    }
    private func place(_ c:CGContext,_ scale:CGFloat=1) {
        c.translateBy(x:center.x,y:center.y)
        c.rotate(by:roll)
        c.scaleBy(x:rx*scale/40,y:ry*scale/40)
    }
    func prepare(_ c:CGContext) {
        c.scoped {
            place(c)
            c.setBlendMode(.sourceAtop)
            let spot=CGPath(ellipseIn:CGRect(x:-55,y:-55,width:110,height:110),transform:nil)
            c.cel(spot,feather:11) {
                c.ramp(spot,[ink(light),ink(shade)],[0,1],pt(-18,-42),pt(18,49))
                c.haze(CGRect(x:-45,y:-46,width:84,height:76),0xffec97,0.37)
            }
        }
    }
    private static let socket=path {p in
        p.m(-40,-1);p.c(-40,-24,-24,-40,-2,-40)
        p.c(22,-40,40,-22,40,0);p.c(40,23,22,40,0,40)
        p.c(-24,40,-40,22,-40,-1);p.z()
    }
    // A warm reflected edge and a small cool highlight sit in the same
    // studio light as the original shells, even when the pupil is moving.
    private static let iris=CGGradient(colorsSpace:space,colors:[
        ink(0xc6db86),ink(0xb1ce6d),ink(0x93b14b),ink(0x82983b),ink(0x586b25)
    ] as CFArray,locations:[0,0.40,0.77,0.93,1])!
    private func pupil(_ c:CGContext,_ f:Expression,_ heavy:CGFloat) {
        let origin:CGPoint
        switch f.bearing {
        case .desk:origin=far ? pt(-16.8,8.3):pt(-4.6,14.1)
        case .threeQuarter:origin=far ? pt(-7,6):pt(-14.5,7)
        case .profile:origin=pt(-16.8,4.5)
        case .toward:origin=far ? pt(-12,8.9):pt(-4.2,10)
        case .half:origin=far ? pt(-7,6.4):pt(-2,6.3)
        case .front:origin=far ? pt(1.4,1):pt(-1.4,1)
        }
        let focus=pt(clamp(f.look.x,-1,1),clamp(f.look.y,-1,1))
        let gaze=focus.rotated(-roll,around:.zero)
        let px=clamp(origin.x+(gaze.x>0 ? 19:15)*gaze.x,-18.9,18.9)
        let py=clamp(origin.y+(gaze.y<0 ? 21:11)*gaze.y,-18,17)
        let depth=mix(py,9+5*gaze.y,0.8*heavy)
        let k=19.4/max(19.4,hypot(px,depth))
        let x=px*k,y=depth*k
        let size=21.1-5.1*f.features.startled+0.6*heavy
        let pupil=CGPath(ellipseIn:CGRect(x:x-size,y:y-size,width:2*size,height:2*size),transform:nil)
        c.scoped {
            c.setShadow(offset:CGSize(width:0,height:-0.5),blur:1.5,color:ink(0x484016,0.48))
            c.ramp(pupil,[ink(0x252621),ink(0x101311),ink(0x121311),ink(0x392f1e)],[0,0.38,0.73,1],
                   pt(x-5,y-size),pt(x+7,y+size))
        }
        c.within(pupil) {
            c.haze(CGRect(x:x-21,y:y-22,width:26,height:22),0xd6e6ed,0.15,-35)
            c.haze(CGRect(x:x-10,y:y+9,width:37,height:16),0xffbc47,0.09,-28)
        }
    }
    func paint(_ c:CGContext,_ f:Expression) {
        let m=f.features
        let side:CGFloat=far ? 1:-1
        let shut=clamp(f.shut),laugh=clamp(m.squint)
        let heavy=clamp(m.heavy+side*m.lidBias)
        let pressure=clamp(m.stern,-1,1)
        let active=max(shut,heavy)
        c.scoped {
            place(c,1+0.065*m.startled)
            // Two lids meet at rounded corners, not at a pair of vertical
            // cuts through the eyeball. The lower lid rises as the eye narrows.
            let width=mix(67-29*ease(heavy/0.76),34,shut)
            let corner=mix(6+heavy*3,5+8*laugh,shut)
            let closed=corner+12-29*laugh
            let up=mix(-46+(44+5*pressure)*heavy,closed,shut)
            let low=mix(48-31*heavy,closed,shut)
            let tilt=(side*pressure*19-roll*rx*0.89)*heavy*(1-shut)
            let pen=0.75+2.3*shut+1.8*laugh*shut+0.95*heavy*(1-shut)
            func arch(_ top:CGFloat,_ bottom:CGFloat)->CGPath {
                // Choose the Bézier controls by the required centre heights.
                let a=(top*4-corner)/3,b=(bottom*4-corner)/3
                let handle=width*(0.62+0.12*(1-active))
                return path{p in
                    p.m(-width,corner-tilt)
                    p.c(-handle,a-tilt*0.65,handle,a+tilt*0.65,width,corner+tilt)
                    p.c(handle,b+tilt*0.65,-handle,b-tilt*0.65,-width,corner-tilt)
                    p.z()
                }
            }
            c.haze(CGRect(x:-53,y:-52,width:106,height:105),0x9c560a,0.27*(1-active))
            if shut<0.987 {
                c.within(Self.socket) {
                    c.within(arch(up,low)) {
                        c.drawRadialGradient(Self.iris,startCenter:pt(-10,-11),startRadius:0,
                                             endCenter:pt(0,1),endRadius:42,options:[.drawsAfterEndLocation])
                        c.haze(CGRect(x:-39,y:-44,width:46,height:53),0xfff5b0,far ? 0.27:0.11)
                        pupil(c,f,heavy)
                        c.haze(CGRect(x:-65,y:up-16,width:130,height:36),0x432707,0.44*active,tilt)
                    }
                }
            }
            guard active>0.002 else{return}
            c.haze(CGRect(x:-39,y:up-4,width:78,height:24),0xb9610b,0.23*shut)
            c.haze(CGRect(x:-34,y:up-23,width:62,height:20),0xffef90,0.33*active)
            c.within(Self.socket) {
                c.setShadow(offset:CGSize(width:0,height:-1.2),blur:2.4,color:ink(0x814408,0.47*active))
                c.fillShape(arch(up-pen,up+pen),ink(0x73370c,clamp(active*1.75)))
            }
        }
    }
}

struct Eyes {
    private func visible(_ turn:Bearing)->[Eye] {
        switch turn {
        case .desk:return [Eye(756.7,325.7,16.6,37.0,-0.31,far:true,light:0xffeb95,shade:0xffd763),Eye(907.5,358.2,40.7,35.9,0.27,light:0xffdc57,shade:0xffc539)]
        case .threeQuarter:return [Eye(120.1,286.5,6.35,27.4,0.061,far:true,light:0xffe6a4,shade:0xffda7f),Eye(190.1,316.4,32.6,37.8,-0.1)]
        case .profile:return [Eye(137.3,904.5,24.4,39.8,0.09)]
        case .toward:return [Eye(154.3,921.7,22.3,35.3,-0.12,far:true),Eye(294.3,937.2,39.2,36.5,0.1)]
        case .half:return [Eye(174.1,300.3,34.7,39,far:true),Eye(332.3,304.6,41.2,39.6)]
        case .front:return [Eye(840.9,928.5,38.8,38.6,far:true),Eye(1011.8,928.5,38.5,38.6)]
        }
    }
    func prepare(_ c:CGContext,_ turn:Bearing) {
        c.scoped {
            c.concatenate(turn.toStage)
            if turn == .threeQuarter {
                // The far eye is seen almost edge-on. Give it one continuous
                // cheek with the rest of the face in front of the silver pad.
                let cheek=path {p in
                    p.m(139,228);p.c(105,263,109,301,116,352)
                    p.l(146,348);p.z()
                }
                c.scoped {
                    c.beginTransparencyLayer(auxiliaryInfo:nil)
                    c.cel(cheek,feather:2.6){
                        c.ramp(cheek,[ink(0xffedad),ink(0xffdd85)],[0,1],pt(113,250),pt(133,316))
                    }
                    c.overlap(from:pt(122,286),to:pt(138,286))
                    c.endTransparencyLayer()
                }
            }
            for eye in visible(turn) {eye.prepare(c)}
            Lip.at(turn).prepare(c)
        }
    }
    static func laugh(_ c:CGContext,_ cel:LaughCel) {
        var f=Expression()
        let pair:[Eye]
        switch cel {
        case .hold:
            pair=[Eye(220,204,16,28,0.10,far:true),Eye(323,219,31,30,0.10)]
            f.look=pt(-0.35,-0.17);f.features.startled=0.46
        case .recover:
            pair=[Eye(775,916,16,27,-0.49,far:true),Eye(876,913,32,28,0.12)]
            f.look=pt(0.52,0.79)
        default:return
        }
        for eye in pair {eye.prepare(c);eye.paint(c,f)}
    }
    func paint(_ c:CGContext,_ f:Expression) {
        c.scoped {
            c.concatenate(f.bearing.toStage)
            for eye in visible(f.bearing) {
                if f.features.blush>0.003 {
                    let w=2.9*eye.rx
                    c.haze(CGRect(x:eye.center.x-w/2+8,y:eye.center.y+eye.ry-9,
                                  width:w,height:56),0xf47830,0.64*f.features.blush,9)
                }
                eye.paint(c,f)
            }
            Lip.at(f.bearing).paint(c,f.features)
        }
    }
}

// Each mouth is registered at the painted lip tip. In profile the hinge
// stays at that edge; only the near corner and the chin can move outwards.
private struct Lip {
    let origin:CGPoint,angle:CGFloat,half:CGFloat
    let top,under:Int
    let side:Bool,restCurve:CGFloat
    init(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ w:CGFloat,_ upper:Int,_ lower:Int,side:Bool=false,curve:CGFloat=0.028) {
        origin=pt(x,y);angle=a;half=w;top=upper;under=lower;self.side=side;restCurve=curve
    }
    static func at(_ view:Bearing)->Lip {
        switch view {
        case .desk:return Lip(817,425.8,0.216,43,0xffdf4e,0xefa932,curve:0.19)
        case .threeQuarter:return Lip(141,380,0.24,22,0xffd465,0xe5a644,side:true)
        case .profile:return Lip(117.5,991,0.115,14.2,0xffd579,0xeab55e,side:true)
        case .toward:return Lip(214,1007.8,0.13,38,0xffda68,0xe9b049)
        case .half:return Lip(243,386.5,0.04,42,0xffdb6a,0xecb34c)
        case .front:return Lip(925.5,1011,0,49,0xfdd665,0xf0bc42)
        }
    }
    private func place(_ c:CGContext) {
        c.translateBy(x:origin.x,y:origin.y);c.rotate(by:angle)
    }
    func prepare(_ c:CGContext) {
        c.scoped {
            place(c)
            c.setBlendMode(.sourceAtop)
            let width=half+(side ? 13:22)
            let field=CGPath(roundedRect:CGRect(x:-width,y:-22,width:width*2,height:48),
                             cornerWidth:24,cornerHeight:24,transform:nil)
            c.cel(field,feather:side ? 8:14) {
                c.ramp(field,[ink(top),ink(under)],[0,1],pt(0,-13),pt(4,24))
                c.haze(CGRect(x:-half*1.22,y:-15,width:half*0.88,height:25),0xffef99,0.32)
            }
        }
    }
    func paint(_ c:CGContext,_ m:Features) {
        c.scoped {
            place(c)
            let p=clamp(m.purse),g=clamp(m.grit),a=clamp(m.gap)
            let smile=clamp(m.smile,-1,1),sneer=clamp(m.crooked)
            let sx=half/43
            // A short idle line, a single lifted corner for the sidelong look
            // and a pinned far corner when a profile opens its mouth.
            let w=half*(0.88+0.20*max(smile,0)-0.07*max(-smile,0)+0.11*g-0.575*p)
            let weight=clamp(1.35*p+0.79*g)
            let centre=side ? w-half+1:3.8*sneer+1.2*p
            let arch=(smile+restCurve*(1-abs(smile)))*(1-p)*(1-0.32*g)
            let h=4.1+2.4*max(smile,0)+30*a+11*g
            let pivot=mix(1.1,0.3,weight)
            let leftY=pivot-12*arch*sx-1.4*sx+1.8*sneer
            let rightY=pivot-14*arch*sx+1.2*sx-10*sneer*sx
            c.translateBy(x:centre,y:0.8-2*smile+1.8*p+g)
            c.rotate(by:-0.08*sneer)
            let left=mix(leftY,h*0.02,weight)
            let right=mix(rightY,h*0.04-3*g,weight)
            let handle=w*(0.49+0.68*weight)
            let upper=mix(-1-h*0.24,-h*0.74,weight)
            let lower=mix(h*0.90,h*0.83,weight)
            let opening=path {r in
                r.m(-w,left)
                r.c(-handle,upper,handle,upper-0.8*g,w,right)
                r.c(handle,lower,-handle,lower+g,-w,left)
                r.z()
            }
            c.haze(CGRect(x:-w*1.1,y:-4,width:w*2.15,height:19+0.77*h),0xb55d08,0.41)
            c.haze(CGRect(x:-w*0.99,y:0.53*h,width:1.92*w,height:14+5*a),0xffeb86,0.61)
            c.haze(CGRect(x:-w*1.1,y:left-12,width:w*0.85,height:13),0xfff2af,0.46*(1-g))
            c.scoped {
                c.setShadow(offset:CGSize(width:0,height:-0.65),blur:1.2,color:ink(0x8a3d03,0.56))
                c.ramp(opening,[ink(0x351706),ink(0x50190b),ink(0x973710)],[0,0.51,1],pt(0,upper),pt(0,lower))
            }
            if g>0.003 {
                c.within(opening) {
                    c.setAlpha(g)
                    let teeth=path {r in
                        r.m(-w*0.91,-1);r.q(-w*0.78,-h*0.54,0,-h*0.47)
                        r.q(w*0.85,-h*0.56,w*0.91,-1)
                        r.q(w*0.8,h*0.48,0,h*0.39);r.q(-w*0.85,h*0.38,-w*0.91,-1)
                        r.z()
                    }
                    c.ramp(teeth,[ink(0xe1b487),ink(0xfff8e7),ink(0xf8d5a9)],[0,0.46,1],pt(0,-h*0.45),pt(0,h*0.39))
                    let bite=path {r in r.m(-w,0.5);r.q(0,-1,w,-1);r.q(0,1.7,-w,0.5);r.z()}
                    c.fillShape(bite,ink(0xad6434,0.78))
                }
            } else if a>0.12 {
                c.within(opening){
                    c.setAlpha(ease((a-0.12)/0.23)*(1-p*0.52))
                    let tongue=CGPath(ellipseIn:CGRect(x:-w*0.72,y:0.22*h,width:w*1.75,height:h),transform:nil)
                    c.ramp(tongue,[ink(0xf98c6e),ink(0xb44326)],[0,1],pt(0,h*0.17),pt(0,h))
                }
            }
        }
    }
}

let cupRect=CGRect(x:977,y:235,width:248,height:289)
let cupMask=path {p in
    p.m(1111,268);p.c(1082,267,1057,279,1039,299)
    p.c(1016,322,999,367,998.5,402.6)
    p.c(997,447,1022,481,1056,482)
    p.c(1106,511,1171,465,1187,405)
    p.c(1199,361,1189,318,1172,304)
    p.q(1156,287,1137,292);p.l(1119.4,267.6);p.z()
}
extension SourceArt {
    func earPiece(_ head:CGImage)->CGImage {
        drawScene(cupRect){c in
            c.within(cupMask){c.paint(head,headFrame)}
        }
    }
    func cheekUnderCup()->CGImage {
        drawScene(cupRect){c in
            // Extend the painted skin past the stationary cushion; otherwise
            // the old white rim shines through when the shell pivots away.
            let cover=path{p in
                p.m(1129,260);p.c(1081,255,1049,275,1030,292)
                p.c(1006,316,989,364,988,402)
                p.c(986,460,1028,505,1088,496)
                p.l(1128,469);p.z()
            }
            c.cel(cover,feather:10){
                c.ramp(cover,[ink(0xffcc3f),ink(0xffc123),ink(0xe99c0e),ink(0xc27807)],[0,0.22,0.52,1],pt(989,341),pt(1097,420))
                c.haze(CGRect(x:1009,y:313,width:94,height:172),0x9e4e07,0.74)
            }
        }
    }
}
extension Expression {
    var unseat:CGAffineTransform {
        let k=earRelease
        return CGAffineTransform(translationX:1127+5*k,y:280-3*k).rotated(by:-k*0.141).translatedBy(x:-1127,y:-280)
    }
}
