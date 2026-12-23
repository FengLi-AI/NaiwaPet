import Foundation
import CoreGraphics

// The lower angles reveal the top chamfer. Its perimeter is fitted to the
// deck painting. Build that cel in hinge coordinates once at launch.
private let closedOutline=path {p in
    p.m(246.2,667.9)
    p.c(238.8,671,238.6,679.3,246.8,686.4)
    p.l(537,920.2)
    p.c(548.5,929.3,562,931,580.6,925.4)
    p.l(902.6,820.8)
    p.c(921.4,814.6,922.6,804.1,907.4,792.7)
    p.l(607.6,573)
    p.c(593.6,563.9,577.6,563.1,556.7,569.1)
    p.l(258.4,663.5)
    p.q(251.6,665.7,246.2,667.9);p.z()
}
extension SourceArt {
    func closedCover()->CGImage {
        drawScene(lidFrame){ c in
            let fold=Fold(degrees:0)
            c.scoped {
                c.concatenate(fold.plane.inverted())
                for (offset,col) in [(CGFloat(4),0x73727f),(3.0,0xb3b3c2),(1.3,0xececf6)] {
                    c.scoped {
                        c.translateBy(x:0,y:offset)
                        c.fillShape(closedOutline,ink(col))
                    }
                }
                c.ramp(closedOutline,[ink(0xd1d1dd),ink(0xe1e1eb),ink(0xc3c3d1),ink(0xb2b3c1),ink(0xd2d3e1)],
                    [0,0.26,0.58,0.85,1],pt(374,600),pt(819,873))
                c.within(closedOutline) {
                    c.haze(CGRect(x:345,y:542,width:405,height:375),0xf9f9ff,0.43,7)
                    c.haze(CGRect(x:663,y:610,width:285,height:221),0x9799aa,0.32)
                    c.haze(CGRect(x:460,y:745,width:290,height:146),0xf8f8ff,0.35)
                    for (w,a) in [(7.0,0.16),(3.8,0.28),(1.5,0.6)] {
                        c.setLineJoin(.round);c.setLineWidth(w);c.addPath(closedOutline)
                        c.setStrokeColor(ink(0xffffff,a));c.strokePath()
                    }
                }
            }
            // Preserve the glowing mark painted on the approved laptop.
            let logoArea=CGPath(ellipseIn:CGRect(x:249,y:534,width:170,height:222),transform:nil)
            c.setBlendMode(.lighten)
            c.cel(logoArea,feather:41){c.paint(source.paper)}
        }
    }
}
extension Fold {
    var metal:CGFloat {1-ease((degrees-19)/35)}
    var edge:CGFloat {ease((degrees-116)/16)}
    var gloss:CGFloat {1-ease((degrees-132)/3.5)}
    var resting:CGFloat {ease((closed-0.81)/0.17)}
    func outline(_ extra:CGAffineTransform = .identity)->CGPath {
        var transform=plane.concatenating(extra)
        return topPanel.copy(using:&transform)!
    }
    func drawBorder(_ c:CGContext) {
        if edge<=0.001 {return}
        let shape=outline()
        c.scoped {
            c.setLineJoin(.round)
            for (w,col) in [(CGFloat(10),0x747381),(8,0xb7b7c5),(4.2,0xeeeeff)] {
                c.setStrokeColor(ink(col,edge));c.setLineWidth(w*edge)
                c.addPath(shape);c.drawPath(using:.stroke)
            }
        }
    }
}

extension Theatre {
    // Crossfading two premultiplied cels using source-over twice would expose
    // the background at mid travel. Mix their premultiplied colors offscreen.
    func surface(_ m:CGFloat)->CGImage {
        if m==0{return lid}
        if m==1{return metal}
        return drawScene(lidFrame){c in
            c.setAlpha(1-m);c.paint(lid,lidFrame)
            c.setBlendMode(.plusLighter)
            c.setAlpha(m);c.paint(metal,lidFrame)
        }
    }
    func folding(_ l:Reach,_ r:Reach,amount:CGFloat,scale:CGFloat=1)->CGImage {
        if amount==1 {return sleep}
        return drawScene(tuckFrame,scale:scale) { c in
            c.setAlpha(1-amount)
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            arm(c,l,glow:false);arm(c,r,glow:false)
            c.endTransparencyLayer()
            c.setBlendMode(.plusLighter);c.setAlpha(amount)
            c.paint(sleep,tuckFrame)
        }
    }
}


let lampRect=CGRect(x:228,y:525,width:211,height:238)
let lampCenter=pt(332,645)
extension SourceArt {
    // Lid-local light, projected once with the monitor. Keep the drawn white
    // silhouette intact; only the soft pool of reflected light breathes.
    func logoHalo()->CGImage {
        drawScene(lampRect) { c in
            c.within(topPanel) {
                c.haze(CGRect(x:259,y:532,width:146,height:226),0xf9f7ff,0.48,-34)
                c.haze(CGRect(x:292,y:561,width:80,height:171),0xfffefd,0.56,-34)
                c.haze(CGRect(x:296,y:580,width:58,height:58),0xfcfbff,0.29)
            }
        }
    }
}
extension Fold {
    func lightLevel(_ pulse:CGFloat)->CGFloat {clamp(pulse)*ease((degrees-12)/45)}
}
