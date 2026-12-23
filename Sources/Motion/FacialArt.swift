import Foundation
import CoreGraphics

// Reading order in each 2 × 2 sheet. Registration is in the original
// 1536 × 1024 stage, independent of the pet's on-screen magnification.
enum FaceCel:Int,CaseIterable {
    case blank,aside,sigh,alert
    case secret,fill,puff,snicker
    case fond,hum,song,yawn
    case muffle,wince,glare,clench
    case peek,sink,dismiss,upward
    case pinch,snap,freeze,settle

    private var registration:(CGFloat,CGFloat,CGFloat) {
        switch self {
        case .blank,.aside: return (544,127,0.92)
        case .sigh: return (544,123,0.92)
        case .alert: return (543,137,0.92)
        case .secret,.fill,.puff,.snicker:return (565,130,0.89)
        case .fond,.hum,.song:return (546,136,0.92)
        case .yawn:return (546,147,0.92)
        case .muffle,.wince,.clench:return (536,96,0.95)
        case .glare:return (536,89,0.95)
        case .peek,.sink,.dismiss:return (562,132,0.875)
        case .upward:return (557,135,0.89)
        case .pinch,.snap,.freeze,.settle:return (545,142,0.866)
        }
    }

    // Trace only the outside profile of the cheek, from the forehead to
    // the chin. Its silhouette can pass in front of the far headphone.
    private var rim:CGPath {
        let p=CGMutablePath()
        p.m(560,86);p.l(256,106)
        switch self {
        case .blank,.aside,.sigh,.alert:
            p.q(219,124,210,176)
            if self == .aside {
                p.c(201,186,193,202,210,207)
            } else if self == .sigh {
                p.c(213,180,193,219,210,219)
            } else {
                p.q(208,190,209,211)
            }
            p.c(211,257,225,291,244,318)
            p.c(265,351,302,382,362,389)
        case .secret,.fill,.puff,.snicker:
            p.q(200,140,195,190)
            switch self {
            case .secret:
                p.c(193,268,211,336,280,383);p.q(315,405,382,411)
            case .fill:
                p.q(194,208,195,242);p.c(195,258,178,271,190,302)
                p.c(205,344,271,406,357,410)
            case .puff:
                p.c(185,207,204,209,191,237)
                p.c(154,280,163,320,204,355);p.c(256,405,311,411,378,419)
            default:
                p.c(185,207,208,210,193,231)
                p.c(155,276,183,320,227,354);p.c(266,397,313,409,379,416)
            }
        case .fond,.hum,.song,.yawn:
            p.q(210,125,210,174);p.q(198,201,211,216)
            if self == .yawn {
                p.c(204,263,219,295,249,331);p.c(283,389,307,391,365,393)
            } else {
                p.c(214,272,249,326,289,350);p.q(334,373,374,377)
            }
        case .peek,.sink,.dismiss,.upward:
            p.c(226,124,199,149,195,182)
            if self == .sink || self == .dismiss {
                p.c(185,196,183,212,195,216)
            }
            p.c(193,318,258,397,373,404)
        case .pinch,.snap,.freeze,.settle:
            p.c(235,124,217,156,216,190)
            if self == .pinch {p.c(210,201,205,208,217,221)}
            p.c(217,304,266,383,373,394)
        case .muffle,.wince,.glare,.clench:
            p.q(209,133,207,192)
            if self == .wince {
                p.q(194,207,208,237)
            }
            p.c(216,287,239,341,273,365);p.q(304,400,375,405)
        }
        p.l(560,456);p.z()
        let (x,y,k)=registration
        var m=CGAffineTransform(a:k,b:0,c:0,d:k,tx:x,ty:y)
        return p.copy(using:&m)!
    }

    func cut(_ sheet:CGImage)->PaintedFace {
        let (x,y,k)=registration
        let bounds=CGRect(x:rawValue%2*768,y:rawValue%4/2*512,width:768,height:512)
        let tile=sheet.cropping(to:bounds)!
        let target=CGRect(x:x,y:y,width:768*k,height:512*k)
        let patch=drawScene(PaintedFace.field){c in
            c.cel(rim,feather:1.4){c.paint(tile,target)}
            c.overlap(from:pt(866,292),to:pt(866,237))
            c.overlap(from:pt(958,348),to:pt(978,348))
            let jaw:CGFloat
            switch self {
            case .yawn:jaw=487
            case .puff,.snicker,.fill:jaw=473
            default:jaw=441
            }
            c.overlap(from:pt(856,jaw),to:pt(854,jaw+36))
            switch self {
            case .puff,.snicker,.fill,.yawn:break
            default:
                // At the projecting lip expose the original rim and its
                // contact shadow gradually. A second chin reads as a seam.
                let cheek=path {p in
                    p.m(682,229);p.l(1010,229);p.l(1010,538)
                    p.l(879,522);p.c(787,478,759,429,738,368)
                    p.q(706,341,683,339);p.z()
                }
                c.setBlendMode(.destinationIn)
                c.beginTransparencyLayer(auxiliaryInfo:nil)
                c.cel(cheek,feather:16){c.fillShape(cheek,ink(0xffffff))}
                c.endTransparencyLayer()
            }
        }
        return PaintedFace(image:patch)
    }
}

struct PaintedFace {
    // Only this part survives decoding. None of the source head
    // silhouettes, white backgrounds or silver headbands are swapped.
    static let field=CGRect(x:695,y:234,width:298,height:292)
    private static let lipBox=CGRect(x:756,y:385,width:148,height:91)
    private static let lip=path {p in
        p.m(763,401);p.c(777,382,842,398,868,408)
        p.c(896,418,891,462,863,465)
        p.c(811,467,775,438,763,401);p.z()
    }
    let image:CGImage
    private let lip:CGImage
    init(image:CGImage) {
        self.image=image
        lip=drawScene(Self.lipBox){c in
            c.cel(Self.lip,feather:9){c.paint(image,Self.field)}
        }
    }
    func apply(_ c:CGContext) {c.paint(image,Self.field)}
    func mouth(_ c:CGContext) {c.paint(lip,Self.lipBox)}
}

struct FaceLibrary {
    private let cels:[PaintedFace]
    init(_ asset:(String)throws->CGImage)throws {
        var pieces=[PaintedFace]()
        for (row,file) in ["FaceStill","FaceChuckle","FaceMelody","FaceTension","FaceGlance","FaceSnap"].enumerated() {
            let sheet=try asset(file)
            for cel in FaceCel.allCases where cel.rawValue/4==row {
                pieces.append(cel.cut(sheet))
            }
        }
        cels=pieces
    }
    subscript(_ cel:FaceCel)->PaintedFace {cels[cel.rawValue]}
}
