import Foundation
import CoreGraphics

// Coordinates in HeadTurns.png. The headset, lip silhouette, and far eye
// must all change perspective together. Each cel registers at the neck.
enum Bearing: Int, CaseIterable {
    case desk, threeQuarter, profile, front

    var toStage:CGAffineTransform {
        switch self {
        case .desk: return CGAffineTransform(a:1.04,b:0,c:0,d:1.026,tx:604,ty:23)
        case .threeQuarter: return CGAffineTransform(a:1.04,b:0,c:0,d:1.026,tx:-51,ty:23)
        case .profile: return CGAffineTransform(a:1.04,b:0,c:0,d:1,tx:588,ty:-589)
        case .front: return CGAffineTransform(a:0.975,b:0,c:0,d:0.995,tx:39,ty:-594)
        }
    }
    private var bounds:CGRect {
        switch self {
        case .desk: return CGRect(x:74,y:38,width:504,height:544)
        case .threeQuarter: return CGRect(x:720,y:38,width:445,height:544)
        case .profile: return CGRect(x:87,y:648,width:442,height:560)
        case .front: return CGRect(x:656,y:658,width:548,height:550)
        }
    }
    func portrait(_ atlas:CGImage)->CGImage {
        let sample=atlas.cropping(to:bounds)!
        return drawScene(headFrame){c in
            c.paint(sample,bounds.applying(toStage))
            Eyes().prepare(c,self)
            // Feather only the overlap of the two yellow necks. Keep the
            // hard silhouette of the lower headphone rim on its own side.
            let stop:CGFloat=self == .front ? 466:482
            c.overlap(from:pt(0,stop),to:pt(0,547))
            // Remove the narrow highlight of the cropped neck where it
            // would otherwise leave a second diagonal line on the shoulder.
            let neckJoin=path {p in
                p.m(780,414);p.c(864,402,957,386,1036,435)
                p.q(1150,449,1186,506);p.l(1157,562);p.l(733,562);p.z()
            }
            c.within(neckJoin){
                c.overlap(from:pt(0,478),to:pt(0,516))
            }
        }
    }
    func isCup(_ p:CGPoint)->Bool {
        let q=p.applying(toStage.inverted())
        func oval(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat)->Bool {
            hypot((q.x-x)/rx,(q.y-y)/ry)<1
        }
        switch self {
        case .front:return oval(718,942,55,116) || oval(1143,942,58,116)
        case .profile:return oval(367,958,129,128)
        case .threeQuarter:return oval(1041,346,114,116)
        case .desk:return oval(114,281,36,92) || oval(467,348,101,112)
        }
    }
    func isFace(_ p:CGPoint)->Bool {
        let q=p.applying(toStage.inverted())
        let center:CGPoint
        switch self {
        case .front:center=pt(927,889)
        case .profile:center=pt(257,875)
        case .threeQuarter:center=pt(896,266)
        case .desk:center=pt(305,269)
        }
        return hypot((q.x-center.x)/181,(q.y-center.y)/180)<1
    }
}
