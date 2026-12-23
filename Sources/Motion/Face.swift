import CoreGraphics
import Foundation

private let darkNear = path{p in
    p.m(879.4,367.5);p.c(879,357.6,886.5,350.8,898.3,350.9)
    p.c(911.6,351,921.8,360.4,921.2,371.8)
    p.c(920.8,382.6,912.3,390.7,901.6,389.4)
    p.c(889.2,388,879.9,380,879.4,367.5);p.z()
}
private let darkFar = path{p in
    p.m(740.2,326.3);p.c(740.3,319.7,744,315.2,748.7,317.6)
    p.c(757.8,321.8,764.2,338,763.1,347.5);p.c(762.5,355.7,756.4,356.7,750.5,351.3)
    p.c(743.5,345,740,335,740.2,326.3);p.z()
}
private let nearEye = path{p in
    p.m(868,355.6);p.c(867.4,330.5,889,321.6,902.9,322.7)
    p.c(926,323,947,339,947.2,358.5);p.c(948,380.6,929.6,394.7,908,393.7)
    p.c(889,393,869,380,868,355.6);p.z()
}
private let farEye = path{p in
    p.m(738.5,319);p.c(739,290,748,285.4,756.5,293.6)
    p.c(775,311,782,360.1,765.8,360.5);p.c(755,360.1,739,344,738.5,319);p.z()
}
private let nearLids=CGPath(ellipseIn:CGRect(x:850,y:301,width:115,height:114),transform:nil)
private let farLids=CGPath(ellipseIn:CGRect(x:722,y:274,width:68,height:104),transform:nil)
struct Eyes {
    let open,shut,green:CGImage
    init(_ art:SourceArt) {
        let photo=spriteCrop(art.source.paper,faceFrame)
        let sleeping=spriteCrop(art.blink,faceFrame)
        open=photo
        shut=drawScene(faceFrame){c in
            for p in [nearLids,farLids] {c.cel(p,feather:9){c.paint(sleeping,faceFrame)}}
        }
        green=drawScene(faceFrame){c in
            c.paint(photo,faceFrame)
            c.within(nearEye) {
                let hole=CGPath(ellipseIn:CGRect(x:872.5,y:343.6,width:55.5,height:53),transform:nil)
                c.cel(hole,feather:5.5) {
                    c.ramp(hole,[ink(0xbec556),ink(0xa8ac3c),ink(0x8a8324),ink(0x756011)],[0,0.43,0.84,1],pt(893,345),pt(897,394))
                    c.haze(CGRect(x:873,y:327,width:56,height:49),0xe8e577,0.27)
                }
            }
            c.within(farEye) {
                let hole=path{p in p.m(736,306);p.l(756,306);p.l(774,357);p.l(747,365);p.z()}
                c.cel(hole,feather:4) {
                    c.ramp(hole,[ink(0xd4d990),ink(0xb2b950),ink(0x9e9c36),ink(0x857722)],[0,0.48,0.75,1],pt(745,311),pt(756,360))
                }
            }
        }
    }
    func paint(_ c:CGContext,_ emotion:Expression) {
        let look=emotion.look
        let detail=emotion.features
        defer {detail.finish(c,emotion.shut)}
        if abs(look.x)+abs(look.y)>0.001 || detail.startled>0.01 {
            for (back,eye,pupil) in [(false,nearEye,darkNear),(true,farEye,darkFar)] {
                let x=look.x * (back ? (look.x<0 ? 1.9:8.6) : (look.x<0 ? 10:18))
                let y=look.y * (back ? (look.y<0 ? 13.2:2.0) : (look.y<0 ? 21:2.4))*(1-detail.heavy*0.68)
                c.within(eye){
                    c.paint(green,faceFrame)
                    c.translateBy(x:x+(back ? y*0.16:0),y:y)
                    if detail.startled>0 {
                        let at=back ? pt(751,335):pt(900,370),s=1-detail.startled*0.29
                        c.translateBy(x:at.x,y:at.y);c.scaleBy(x:s,y:s)
                        c.translateBy(x:-at.x,y:-at.y)
                    }
                    c.within(pupil) {c.paint(open,faceFrame)}
                }
            }
        }
        let d=emotion.shut
        if detail.heavy>0.003 && d<0.97 {
            for (mask,x,y,width,slant,depth) in [(nearLids,CGFloat(858),CGFloat(304),CGFloat(99),CGFloat(-20),CGFloat(63)),(farLids,CGFloat(733),CGFloat(274),CGFloat(50),CGFloat(22),CGFloat(50))] {
                let l=detail.heavy
                let h=y+depth*l
                let skew=slant*detail.stern*l
                let edge=path {p in
                    p.m(x,y-15);p.l(x+width,y-15);p.l(x+width,h+skew*0.5)
                    p.q(x+width/2,h+5*l,x,h-skew*0.5);p.z()
                }
                let line=path { p in
                    p.m(x+4,h-skew*0.45);p.q(x+width/2,h+6*l,x+width-3,h+skew*0.45)
                    p.q(x+width/2,h+12*l,x+4,h-skew*0.45);p.z()
                }
                c.within(mask) {
                    c.within(edge){c.paint(shut,faceFrame)}
                    c.within(x>800 ? nearEye:farEye){c.fillShape(line,ink(0x9b5214,0.86*l))}
                }
            }
        }
        guard d>0.001 else {return}
        if d>0.97 {c.paint(shut,faceFrame);return}
        for (mask,a,b,top,bottom,bow) in [
            (farLids,CGFloat(733),CGFloat(780),CGFloat(282),CGFloat(339),CGFloat(15)),
            (nearLids,CGFloat(864),CGFloat(949),CGFloat(310),CGFloat(364),CGFloat(34))] {
            let edge=mix(top,bottom,d)
            let arch=bow*d
            let baseY = mix(a<800 ? 371:405,bottom,d)
            let cover=path {p in
                p.addRect(faceFrame)
                p.m(a,edge-2);p.q((a+b)*0.5,edge+arch,b,edge+3)
                p.l(b,baseY+3);p.q((a+b)*0.5,baseY+arch,a,baseY-2);p.z()
            }
            let rim=path{p in
                p.m(a+2,edge-2);p.q((a+b)*0.5,edge+arch,b-2,edge+3)
                p.q((a+b)*0.5,edge+arch+5.6*d,a+2,edge-2);p.z()
            }
            c.within(mask) {
                c.within(cover){c.paint(shut,faceFrame)}
                c.fillShape(rim,ink(0xa75506,0.88))
            }
        }

    }
}

struct Features:Equatable {
    var heavy:CGFloat=0, stern:CGFloat=0, startled:CGFloat=0
    var blush:CGFloat=0, gap:CGFloat=0, smile:CGFloat=0
    var purse:CGFloat=0, crooked:CGFloat=0, squint:CGFloat=0
    var strength:CGFloat {clamp(max(abs(smile),gap*3,purse,crooked)*3.8)}
    // Immutable paint under the lips, shared between all head movements.
    static let mouthRect=CGRect(x:758,y:388,width:128,height:76)
    static let mouthUnderlay:CGImage=drawScene(mouthRect) { c in
        let patch=path {p in
            p.m(768,395);p.c(785,394,863,411,875,422)
            p.q(877,439,855,449);p.q(830,454,792,437)
            p.q(773,429,768,413);p.z()
        }
        c.cel(patch,feather:7){
            c.ramp(patch,[ink(0xffde74),ink(0xffe44b),ink(0xffd33d),ink(0xffc531)],[0,0.31,0.71,1],pt(768,410),pt(856,430))
            c.haze(CGRect(x:770,y:418,width:97,height:55),0xf4a223,0.65,13)
        }
    }
    static let squintRect=CGRect(x:720,y:291,width:252,height:128)
    static let crescent:CGImage=drawScene(squintRect) { c in
        for (x,y,w,hue) in [(CGFloat(869),CGFloat(363),CGFloat(79),0xffd141),(CGFloat(739),CGFloat(330),CGFloat(36),0xffe27b)] {
            let patch=CGPath(ellipseIn:CGRect(x:x-16,y:y-33,width:w+32,height:72),transform:nil)
            c.cel(patch,feather:15) {
                c.ramp(patch,[ink(hue,1),ink(0xffc135,1)],[0,1],pt(x,y-10),pt(x,y+29))
            }
            let arc=path{p in
                p.m(x,y+3);p.c(x+w*0.22,y-22,x+w*0.82,y-16,x+w,y+5)
                p.c(x+w*0.58,y-7,x+w*0.35,y-9,x,y+3);p.z()
            }
            c.fillShape(arc,ink(0x873f0a,1))
        }
    }
    func finish(_ c:CGContext,_ blink:CGFloat) {
        if blush>0.005 {
            c.haze(CGRect(x:853,y:380,width:106,height:58),0xff843e,blush*0.62,8)
            c.haze(CGRect(x:750,y:350,width:46,height:53),0xff9242,blush*0.49,-16)
        }
        if squint>0 && blink>0.85 {
            let a=clamp((blink-0.85)*7)*squint
            c.scoped {c.setAlpha(a);c.paint(Self.crescent,Self.squintRect)}
        }
        guard strength>0.004 else{return}
        c.scoped {
            c.setAlpha(strength);c.beginTransparencyLayer(auxiliaryInfo:nil)
            c.paint(Self.mouthUnderlay,Self.mouthRect)
            let p=clamp(purse)
            let length:CGFloat=82-55*p+12*max(0,smile)-8*max(0,-smile)
            let pivot=pt(817+7*crooked,426-3*smile+2*p)
            c.translateBy(x:pivot.x,y:pivot.y)
            c.rotate(by:0.237-0.148*crooked)
            let a=length/2,h=2.2+gap*30
            let arch=(6+13*smile)*(1-p)
            let top=path {r in
                let round=clamp((p-0.32)/0.6)*ease(gap/0.26)
                let left=mix(-arch-1,2.4+h*0.17,round)
                let right=mix(-arch+2-5*crooked,1.8+h*0.19,round)
                let arcTop=mix(1.1-h*0.25,-1.6-h*0.57,round)
                let lower=mix(5.6+h*1.1,4.1+h*0.94,round)
                r.m(-a,left)
                r.c(-a*(0.48+0.56*round),arcTop,a*(0.65+0.36*round),arcTop-0.45,a,right)
                r.c(a*(0.50+0.48*round),lower,-a*(0.59+0.46*round),lower,-a,left)
                r.z()
            }
            c.haze(CGRect(x:-a-8,y:-12,width:length+12,height:30+h),0xc87a0a,0.36)
            c.haze(CGRect(x:-a-5,y:2+h*0.53,width:length+8,height:14),0xffef8b,0.50)
            c.ramp(top,[ink(0x461b0b),ink(0x6c210c),ink(0xa34011)],[0,0.4,1],pt(0,-10),pt(0,h+1))
            if gap>0.22 {
                c.within(top) {
                    c.setAlpha(ease((gap-0.22)/0.17)*(1-ease((purse-0.75)/0.20)*0.78))
                    let tongue=CGPath(ellipseIn:CGRect(x:-a*0.72,y:h*0.29,width:length*0.95,height:5+h*1.1),transform:nil)
                    c.ramp(tongue,[ink(0xe57650),ink(0xbd4128)],[0,1],pt(0,h*0.3),pt(0,h))
                }
            }
            c.endTransparencyLayer()
        }
    }
}

let cupRect=CGRect(x:977,y:235,width:248,height:289)
let cupMask=path {p in
    p.m(1119.4,267.6);p.q(1100,266.3,1084,273.8)
    p.c(1037,290.2,1004,348.8,998.5,402.6)
    p.c(994,452.6,1020.5,484.4,1062.6,484.7)
    p.c(1106,511,1171,465,1187,405)
    p.c(1199,361,1189,318,1172,304)
    p.q(1156,287,1137,292);p.l(1119.4,267.6);p.z()
}
extension SourceArt {
    func earPiece()->CGImage {
        drawScene(cupRect){c in
            c.within(cupMask){c.paint(source.portrait)}
        }
    }
    func cheekUnderCup()->CGImage {
        drawScene(cupRect){c in
            c.cel(cupMask,feather:4){
                c.ramp(cupMask,[ink(0xffcc3f),ink(0xffc123),ink(0xe99c0e),ink(0xc27807)],[0,0.22,0.52,1],pt(989,341),pt(1097,420))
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
