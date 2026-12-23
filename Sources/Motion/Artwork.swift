import Foundation
import CoreGraphics

// Registered to the actual 1536 × 1024 drawing. The inset replaces the
// interior of the generated cutout with the original, unchanged artwork.
// Only the outside antialiased contour is kept from the transparent cel.
private let interior: CGPath = path { p in
    p.m(121.5,377.0)
    p.q(116,354.3,138.3,365.2)
    p.l(428.0,591)
    p.q(438,598,444,606)
    p.l(508.5,588.5)
    p.c(532,541,548,513,578,481)
    p.c(619,436,688,400,741,388)
    p.c(669,346,670,249,738,198)
    p.q(737,185,746,174)
    p.q(742,164,758,144)
    p.c(783,96,841,68,901,70.5)
    p.c(1008,70,1120,157,1143,249)
    p.q(1145,257,1140,260)
    p.q(1147,271,1146,284)
    p.q(1167,294,1174,314)
    p.c(1199,350,1190,403,1165,441)
    p.c(1190,469,1225,531,1249,594)
    p.c(1281,675,1291,772,1254,805)
    p.c(1191,871,994,867,895,842)
    p.l(589,943.5)
    p.q(562,952,543,938)
    p.l(251.5,704.5)
    p.q(242,697,243.8,683)
    p.q(227,667,215,632)
    p.l(121.5,377)
    p.z()
    // The sliver between the far arm, the chest and the rear corner of the Mac.
    p.m(631,584)
    p.q(670,559,711,540)
    p.q(692,579,681,621.5)
    p.l(631,584);p.z()
}

final class Drawing {
    let plate:CGImage
    let portrait:CGImage
    let paper:CGImage
    init(_ root:URL) throws {
        let master=try loadPNG(root.appendingPathComponent("Master.png"))
        let base=try loadPNG(root.appendingPathComponent("Silhouette.png"))
        for im in [base,master] where im.width != Int(canvas.width) || im.height != Int(canvas.height) {
            throw NSError(domain:"NaiwaPet",code:2,userInfo:[NSLocalizedDescriptionKey:"原画尺寸不匹配。"])
        }
        paper=master
        let figure=drawScene(canvas) { c in
            c.paint(base)
            c.cel(interior,feather:10) {c.paint(master)}
        }
        portrait=figure
        plate=drawScene(canvas) { c in
            Drawing.contact(c)
            c.paint(figure)
        }
    }
    private static func contact(_ c:CGContext) {
        // A neutral, transparent penumbra. The clear desktop underneath always shows through.
        let support=path { p in
            p.m(246,696);p.l(526,896);p.l(924,760)
            p.c(1011,822,1212,725,1258,799)
            p.c(1201,869,1005,867,893,843)
            p.l(591,944.5);p.q(562,952,541,937)
            p.l(246,704);p.z()
        }
        for (blur,offset,a) in [(CGFloat(59),CGFloat(20),CGFloat(0.19)),(24,10,0.23),(9,5,0.36)] {
            c.scoped {
                c.setShadow(offset:CGSize(width:0,height:-offset),blur:blur,color:ink(0x170f22,a))
                c.fillShape(support,ink(0x281d2a))
            }
        }
        c.haze(CGRect(x:798,y:810,width:464,height:93),0x351706,0.10)
    }
}
