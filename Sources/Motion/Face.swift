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

// The upper lid is a piece of the sleepy painting, with the opening cut
// along the original contact line. The pupil stays on the globe as it moves.
private struct UpperLid {
    let far:Bool
    let image:CGImage
    let line,socket:CGPath
    let rect:CGRect
    init(_ sheet:PaintedFace,far:Bool) {
        self.far=far
        let box=far ? CGRect(x:719,y:258,width:79,height:77):CGRect(x:837,y:284,width:143,height:95)
        let edge=path {p in
            if far {
                p.m(729,303);p.q(731,312,737,317.4)
                p.c(749,322,761,323,776,325.2)
                p.l(790,328);p.l(790,252);p.l(729,252)
            } else {
                p.m(838,336);p.c(877,353,905,359.8,952,360.3)
                p.l(972,359);p.l(972,280);p.l(838,280)
            }
            p.z()
        }
        rect=box;line=edge
        let eye=far ? farEye:nearEye
        let border=eye.copy(strokingWithWidth:5,lineCap:.round,lineJoin:.round,miterLimit:1)
        socket=eye.union(border,using:.winding)
        image=drawScene(box){c in
            c.within(edge){sheet.apply(c)}
            if far {
                c.overlap(from:pt(775,316),to:pt(788,316))
            } else {
                c.overlap(from:pt(862,335),to:pt(841,335))
                c.overlap(from:pt(952,344),to:pt(969,344))
            }
            c.overlap(from:pt(883,box.minY+24),to:pt(883,box.minY))
        }
    }
    func lower(_ c:CGContext,_ amount:CGFloat) {
        guard amount>0.002 else{return}
        let y=(far ? 67:72)*clamp(amount)-(far ? 37:39)
        c.scoped {
            let weight=ease((amount-0.04)/0.17)
            c.setAlpha(weight)
            c.within(socket) {
                c.translateBy(x:0,y:y)
                c.setShadow(offset:CGSize(width:0,height:-1.6),blur:5,color:ink(0x44220a,0.78))
                c.fillShape(line,ink(far ? 0xffeb8d:0xffdc54))
                c.setShadow(offset:.zero,blur:0,color:nil)
                c.paint(image,rect)
            }
            // A sliver of lid starts on the globe. Its soft outer fold
            // only becomes visible as the opening narrows.
            if amount>0.19 {
                c.setAlpha(ease((amount-0.19)/0.28))
                c.translateBy(x:0,y:y)
                c.paint(image,rect)
            }
        }
    }
}

// Only one drawing can be active. A cheek pose owns both eyes and the
// mouth. A lip alone can follow a glance or lag it by a few frames.
enum FaceDrawing:Equatable {
    case original
    case lips(FaceCel)
    case pose(FaceCel)
}
struct Features:Equatable {
    var heavy:CGFloat=0, stern:CGFloat=0, startled:CGFloat=0
    var lidBias:CGFloat=0
    var drawing=FaceDrawing.original
}

struct Eyes {
    private let library:FaceLibrary
    private let front,back:UpperLid
    private let open,shut,turnedLid,green:CGImage
    init(_ master:CGImage,asset:(String)throws->CGImage)throws {
        let pieces=try FaceLibrary(asset)
        library=pieces
        front=UpperLid(pieces[.aside],far:false)
        back=UpperLid(pieces[.aside],far:true)
        let photo=spriteCrop(master,faceFrame)
        let sleeping=spriteCrop(try asset("Blink"),faceFrame)
        open=photo
        shut=drawScene(faceFrame){c in
            for p in [nearLids,farLids] {c.cel(p,feather:9){c.paint(sleeping,faceFrame)}}
        }
        turnedLid=drawScene(faceFrame){c in
            let edge=CGPath(ellipseIn:CGRect(x:854,y:310,width:107,height:99),transform:nil)
            c.cel(edge,feather:10){pieces[.fond].apply(c)}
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
    private func gaze(_ c:CGContext,_ look:CGPoint,_ detail:Features) {
        if abs(look.x)+abs(look.y)>0.001 || detail.startled>0.01 {
            for (back,eye,pupil) in [(false,nearEye,darkNear),(true,farEye,darkFar)] {
                let x=look.x * (back ? (look.x<0 ? 1.9:8.6) : (look.x<0 ? 10:18))
                let y=look.y * (back ? (look.y<0 ? 13.2:2.0) : (look.y<0 ? 21:2.4))*(1-detail.heavy*0.68)
                c.within(eye){
                    c.paint(green,faceFrame)
                    c.translateBy(x:x+(back ? y*0.16:0),y:y)
                    if detail.startled>0 {
                        let at=back ? pt(751,335):pt(900,370),s=1-detail.startled*0.13
                        c.translateBy(x:at.x,y:at.y);c.scaleBy(x:s,y:s)
                        c.translateBy(x:-at.x,y:-at.y)
                    }
                    c.within(pupil) {c.paint(open,faceFrame)}
                }
            }
        }
    }
    private func blinkAt(_ c:CGContext,_ v:CGFloat,turned:Bool=false) {
        guard v>0.002 else{return}
        let lids=turned ? turnedLid:shut
        if v>0.93 {c.paint(lids,faceFrame);return}
        // The crest of the upper lid rolls over the globe. Its final curve
        // coincides with the painted crease in Blink. Both halves reveal
        // that single drawing, so there is never a second crease at release.
        for far in [false,true] where !far || !turned {
            let x:CGFloat=far ? 756:907
            let r:CGFloat=far ? 34:56
            let y:CGFloat=far ? 348:382
            let travel:CGFloat=far ? 66:70
            let upper=y-travel*(1-v),lower=y+23*(1-v)
            let depth:CGFloat=far ? 20:31
            let bend=mix(depth+6,-depth,ease((v-0.05)/0.81))
            let arch=depth+(far ? 27:36)*(1-v)
            let top=path{p in
                p.m(x-r,upper+bend);p.q(x,upper-bend,x+r,upper+bend)
                p.l(x+r,upper-122);p.l(x-r,upper-122);p.z()
            }
            let bottom=path{p in
                p.m(x-r,lower-arch);p.q(x,lower+arch,x+r,lower-arch)
                p.l(x+r,lower+110);p.l(x-r,lower+110);p.z()
            }
            c.within(far ? farLids:nearLids){
                c.within(far ? farEye:nearEye) {
                    c.setShadow(offset:CGSize(width:0,height:-2.0),blur:5.6,color:ink(0x482304,0.90))
                    c.fillShape(top,ink(0x9a5e17))
                }
                c.within(top){c.paint(lids,faceFrame)}
                // Only the part of the lower lid covering the globe can
                // meet the upper crease. Keep its ends inside the socket.
                c.within(bottom){
                    c.within(far ? back.socket:front.socket) {
                        c.setAlpha(ease(v/0.28))
                        c.paint(lids,faceFrame)
                    }
                }
            }
        }
    }
    // On a turn the plate itself provides the pupils and foreshortened
    // mouth. Only the lids travel, using eye landmarks local to that view.
    private func turned(_ c:CGContext,_ f:Expression) {
        guard f.shut>0.002 || f.features.heavy>0.002 else{return}
        c.scoped {
            c.concatenate(f.bearing.toStage)
            func lid(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat,_ roll:CGFloat,_ far:Bool=false) {
                c.scoped {
                    c.translateBy(x:x,y:y)
                    // Keep the moving lid within the orbital volume in
                    // profile, especially along the edge-on far retina.
                    if f.bearing == .profile || f.bearing == .threeQuarter && far {
                        let rim=CGRect(x:-rx-3,y:-ry-4,width:2*rx+6,height:2*ry+8)
                        c.addEllipse(in:rim);c.clip()
                    } else if f.bearing == .toward && far {
                        c.clip(to:CGRect(x:-rx-5,y:-ry*1.6,width:rx*2.6,height:ry*3.2))
                    }
                    c.rotate(by:roll-0.18)
                    c.scaleBy(x:rx/39.4,y:ry/35.4)
                    c.translateBy(x:-907.5,y:-358.2)
                    let weight=f.features.heavy+(far ? 1:-1)*f.features.lidBias
                    front.lower(c,weight*(1-f.shut))
                    if f.shut>0.002 {
                        blinkAt(c,f.shut,turned:true)
                    }
                }
            }
            switch f.bearing {
            case .threeQuarter:lid(117,286,7,31,0.05,true);lid(190,316,33,38,0.01)
            case .profile:lid(138,905,26,40,0.06)
            case .toward:lid(154,922,23,36,-0.10,true);lid(294,937,40,37,0.15)
            case .half:lid(174,300,35,40,0.03,true);lid(332,305,42,40,0.04)
            case .front:lid(841,929,39,39,0,true);lid(1012,929,39,39,0)
            case .desk:break
            }
        }
    }

    func paint(_ c:CGContext,_ f:Expression) {
        guard f.bearing == .desk else {turned(c,f);return}
        let m=f.features
        switch m.drawing {
        case .pose(let key):library[key].apply(c);return
        case .lips(let key):library[key].mouth(c)
        case .original:break
        }
        if f.shut<0.985 {
            gaze(c,f.look,m)
            front.lower(c,(m.heavy-m.lidBias)*(1-f.shut))
            back.lower(c,(m.heavy+m.lidBias)*(1-f.shut))
        }
        blinkAt(c,clamp(f.shut))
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
