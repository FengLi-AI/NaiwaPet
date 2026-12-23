import CoreGraphics
import Foundation

struct Features:Equatable {
    var heavy:CGFloat=0, stern:CGFloat=0, startled:CGFloat=0
    var blush:CGFloat=0, gap:CGFloat=0, smile:CGFloat=0
    var purse:CGFloat=0, crooked:CGFloat=0, squint:CGFloat=0
    var grit:CGFloat=0
}

// Per-angle registration in atlas coordinates. Project the pupil onto its
// eyeball before clipping both with the moving lids. This avoids a second
// pupil or open-eye texture showing through a blink.
private struct Eye {
    let center:CGPoint, rx:CGFloat, ry:CGFloat, roll:CGFloat
    let far:Bool, skin:Int
    init(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat,_ roll:CGFloat=0,far:Bool=false,skin:Int=0xffd354) {
        center=pt(x,y);self.rx=rx;self.ry=ry;self.roll=roll;self.far=far;self.skin=skin
    }
    // Replace the baked iris once, at atlas resolution. A moving lid can
    // then reveal uninterrupted skin without a dark circular seam.
    func prepare(_ c:CGContext) {
        c.scoped {
            c.translateBy(x:center.x,y:center.y)
            c.rotate(by:roll)
            c.scaleBy(x:rx/40,y:ry/40)
            let rim:CGFloat=far ? 50:54
            let area=CGPath(ellipseIn:CGRect(x:-rim,y:-rim,width:2*rim,height:2*rim),transform:nil)
            c.cel(area,feather:rim-42) {
                c.ramp(area,[ink(skin),ink(skin),ink(far ? 0xffd965:0xfac43c)],[0,0.29,1],pt(-20,-45),pt(16,46))
                c.haze(CGRect(x:-49,y:-62,width:83,height:85),0xffec86,0.5)
            }
        }
    }
    func paint(_ c:CGContext,_ f:Expression) {
        let m=f.features
        let shut=clamp(f.shut),heavy=clamp(m.heavy)*(1-shut)
        let turn=f.bearing
        let tilt=clamp(m.stern,-1,1)*heavy*(far ? 1.0 : -1.0)
        let up=clamp(m.squint)
        let k=1+0.08*m.startled
        c.scoped {
            c.translateBy(x:center.x,y:center.y)
            c.rotate(by:roll)
            c.scaleBy(x:rx*k/40,y:ry*k/40)
            let socket=CGPath(ellipseIn:CGRect(x:-40,y:-40,width:80,height:80),transform:nil)
            let dim=0.18*(1-shut)
            c.haze(CGRect(x:-48,y:-46,width:97,height:98),0x7d430b,dim)
            c.within(socket) {
                let upper=mix(-44+62*heavy,5,shut)
                let bow=(10-39*up)*shut+4*heavy
                let low=mix(45,5,shut)
                let aperture=path {p in
                    p.m(-45,upper-tilt*20)
                    p.q(-1,upper+bow,45,upper+tilt*20)
                    p.l(45,low);p.q(-1,low+bow,-45,low);p.z()
                }
                if shut<0.985 {
                    c.within(aperture) {
                        let green=CGGradient(colorsSpace:space,colors:[
                            ink(0xd2eb9d),ink(0xb2d870),ink(0x87bc4b),ink(0x6c9f37),ink(0x45651d)
                        ] as CFArray,locations:[0,0.38,0.67,0.91,1])!
                        c.drawRadialGradient(green,startCenter:pt(-10,-13),startRadius:0,endCenter:.zero,endRadius:40.8,options:[.drawsAfterEndLocation])
                        if heavy>0 {
                            c.haze(CGRect(x:-57,y:upper-24,width:114,height:48),0x463507,heavy*0.46)
                        }
                        let front=turn == .front
                        let x0:CGFloat=front ? (far ? 1:-1):(turn == .desk ? -7:-13)
                        let y0:CGFloat=front ? 0:(turn == .desk ? 5:3)
                        let x=clamp(x0+clamp(f.look.x,-1,1)*14,-17.5,17.5)
                        let y=clamp(y0+clamp(f.look.y,-1,1)*14+3.8*heavy,-17,17)
                        let radius=22.5-5.2*m.startled
                        let pupil=CGPath(ellipseIn:CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius),transform:nil)
                        c.ramp(pupil,[ink(0x20231e),ink(0x060b0d),ink(0x0d1110)],[0,0.57,1],pt(x-7,y-radius),pt(x+4,y+radius))
                        c.haze(CGRect(x:x-16,y:y-17,width:19,height:12),0xd3e8ef,0.10,-30)
                    }
                }
                if shut>0.01 || heavy>0.01 {
                    let width=40-8*shut
                    let thickness=shut*(5.8+up*4.5)+4*heavy
                    let rim=path {p in
                        p.m(-width,upper-tilt*18+1)
                        p.q(-2,upper+bow-0.6*thickness,width,upper+tilt*18+1)
                        p.q(-2,upper+bow+thickness,-width,upper-tilt*18+1);p.z()
                    }
                    c.fillShape(rim,ink(0x572706,clamp((heavy+shut)*1.4)))
                }
            }
        }
    }
}

struct Eyes {
    private let desk=[Eye(148.5,288,19.6,37.5,0.13,far:true,skin:0xffdf72),Eye(281.5,307,41.3,39.1,0.12)]
    private let edge=[Eye(826.3,294.3,37.4,40,0.02)]
    private let profile=[Eye(161.5,901,29.6,42.6,0.15)]
    private let front=[Eye(837.8,913,40.8,40,far:true),Eye(1018,913,40.1,40)]
    private func visible(_ turn:Bearing)->[Eye] {
        switch turn {
        case .desk:return desk
        case .threeQuarter:return edge
        case .profile:return profile
        case .front:return front
        }
    }
    func prepare(_ c:CGContext,_ turn:Bearing) {
        c.scoped {
            c.concatenate(turn.toStage)
            for eye in visible(turn) {eye.prepare(c)}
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
            for eye in visible(f.bearing) {eye.paint(c,f)}
            if f.bearing == .desk {mouth(c,f.features)}
        }
    }
    // The reference lip is only a few pixels high. Keep its painted point on
    // the silhouette when the mouth opens, including the small singing O.
    private func mouth(_ c:CGContext,_ m:Features) {
        if m.blush>0.01 {
            c.haze(CGRect(x:242,y:342,width:99,height:56),0xf2713e,0.72*m.blush,9)
            c.haze(CGRect(x:154,y:320,width:35,height:43),0xfe8840,0.54*m.blush,-12)
        }
        let strength=clamp(max(abs(m.smile),m.gap*3,m.purse,m.crooked,m.grit)*3.6)
        if strength<0.002 {return}
        c.scoped {
            c.setAlpha(strength);c.beginTransparencyLayer(auxiliaryInfo:nil)
            let patch=path {p in
                p.m(148,345);p.l(247,359);p.l(251,404);p.l(175,401);p.l(153,380);p.z()
            }
            c.cel(patch,feather:9) {
                c.ramp(patch,[ink(0xffdb6a),ink(0xffce4a),ink(0xf1b638)],[0,0.45,1],pt(200,348),pt(205,405))
                c.haze(CGRect(x:154,y:356,width:29,height:28),0xffeb8b,0.45)
            }
            let purse=clamp(m.purse),grit=clamp(m.grit)
            let half=39-27*purse+9*max(0,m.smile)+4*grit
            let rise=(m.smile*17+1)*(1-purse)
            let h=3.5+m.gap*31+grit*11
            let round=clamp(purse*1.65+grit)
            c.translateBy(x:198+6*m.crooked+3*purse+6*grit,y:375+2*purse-3*m.smile)
            c.rotate(by:0.146-0.19*m.crooked)
            let opening=path {p in
                let left=mix(-rise,-0.05*h,round)
                let right=mix(-rise-5*m.crooked,-0.05*h,round)
                let w=half*(0.48+0.64*round)
                let top=mix(0.3*h * -1,-0.77*h,round)
                let bottom=mix(1.22*h,0.82*h,round)
                p.m(-half,left);p.c(-w,top,w,top,half,right)
                p.c(w,bottom,-w,bottom,-half,left);p.z()
            }
            c.haze(CGRect(x:-half-7,y:-10,width:2*half+14,height:23+h),0x9d490a,0.36)
            c.haze(CGRect(x:-half+2,y:h*0.57,width:2*half-3,height:16),0xffde7d,0.76)
            c.ramp(opening,[ink(0x391703),ink(0x56200c),ink(0x923915)],[0,0.6,1],pt(0,-7),pt(0,h))
            if grit>0.01 {
                c.within(opening){
                    c.setAlpha(grit)
                    let teeth=CGPath(roundedRect:CGRect(x:-half+3,y:-h*0.47,width:2*half-6,height:h*0.9),cornerWidth:6,cornerHeight:5,transform:nil)
                    c.ramp(teeth,[ink(0xe2bf98),ink(0xfff4e4),ink(0xfcebd6)],[0,0.47,1],pt(0,-h*0.55),pt(0,h*0.46))
                    let bite=path{p in p.m(-half,0);p.q(1,2,half,-2);p.q(1,4,-half,0);p.z()}
                    c.fillShape(bite,ink(0xa76636,0.76))
                }
            } else if m.gap>0.22 {
                c.within(opening){
                    c.setAlpha(ease((m.gap-0.22)/0.2)*(1-purse*0.71))
                    let tongue=CGPath(ellipseIn:CGRect(x:-half*0.67,y:0.32*h,width:half*1.67,height:h*1.12),transform:nil)
                    c.ramp(tongue,[ink(0xf89272),ink(0xb44225)],[0,1],pt(0,h*0.3),pt(0,h))
                }
            }
            c.endTransparencyLayer()
        }
    }
}

let cupRect=CGRect(x:966,y:235,width:248,height:288)
let cupMask=path {p in
    p.m(1100,261);p.c(1029,256,976,339,983,407)
    p.c(987,453,1025,484,1068,486)
    p.c(1110,515,1194,448,1195,374)
    p.q(1201,318,1160,292);p.l(1128,279);p.z()
}
extension SourceArt {
    func earPiece(_ head:CGImage)->CGImage {
        drawScene(cupRect){c in c.within(cupMask){c.paint(head,headFrame)}}
    }
    func cheekUnderCup()->CGImage {
        drawScene(cupRect){c in
            c.cel(cupMask,feather:5){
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
