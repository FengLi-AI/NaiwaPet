import Foundation
import CoreGraphics

// Every turn has a painted cheek, upper chest and both contact shadows.
// Register on the ears and shoulders; the resting view uses Master directly.
enum Bearing: Int, CaseIterable {
    case desk, threeQuarter, profile, toward, half, front

    var toStage:CGAffineTransform {
        switch self {
        case .desk:return .identity
        case .threeQuarter:return CGAffineTransform(a:1.04,b:0,c:0,d:0.99,tx:615,ty:22)
        case .profile:return CGAffineTransform(a:1.055,b:0,c:0,d:1,tx:588,ty:-607)
        case .toward:return CGAffineTransform(a:1.01,b:0,c:0,d:1.015,tx:633,ty:-617)
        case .half:return CGAffineTransform(a:1.00,b:0,c:0,d:1.015,tx:634,ty:22)
        case .front:return CGAffineTransform(a:0.984,b:0,c:0,d:1,tx:25,ty:-612)
        }
    }

    func portrait(_ art:SourceArt)->CGImage {
        let tile=627
        let image:CGImage
        let x,y:Int
        switch self {
        case .desk:return art.seatedHead()
        case .profile:(image,x,y)=(art.arc,0,tile)
        case .threeQuarter:(image,x,y)=(art.shoulders,0,0)
        case .toward:(image,x,y)=(art.shoulders,0,tile)
        case .half:(image,x,y)=(art.arc,0,0)
        case .front:(image,x,y)=(art.shoulders,tile,tile)
        }
        let bounds=CGRect(x:x,y:y,width:tile,height:tile)
        let sample=image.cropping(to:bounds)!
        let face=drawScene(headFrame){c in
            c.paint(sample,bounds.applying(toStage))
            if self == .profile {
                // Connect the two painted lips under the projecting tip.
                c.scoped {
                    c.concatenate(toStage);c.setBlendMode(.destinationOver)
                    let tip=path {p in
                        p.m(101,981);p.c(99.8,988,103.8,998,113,1006)
                        p.l(127,1006);p.l(127,979);p.z()
                    }
                    c.ramp(tip,[ink(0xffdc84),ink(0xe8aa49)],[0,1],pt(102,985),pt(110,1002))
                }
            }
            blendShoulders(c)
        }
        return drawScene(headFrame) {c in
            contactShadows(c)
            c.paint(face,headFrame)
        }
    }

    // These landmarks are measured in stage space, where the ears meet
    // the shoulders. Mask out the outer edge of each painted shoulder.
    // Preserve the ear pads and jaw in front of that taper.
    private func blendShoulders(_ c:CGContext) {
        let left,right:CGPoint
        let rim=CGMutablePath()
        rim.m(623,5);rim.l(1250,5)
        switch self {
        case .desk:return
        case .threeQuarter:
            left=pt(795,454);right=pt(1110,462)
            rim.l(1250,416);rim.l(1158,431)
            rim.c(1100,510,1025,519,970,473)
            rim.l(876,409);rim.q(808,462,776,446);rim.l(698,407);rim.l(623,387)
        case .profile:
            left=pt(759,450);right=pt(1063,443)
            rim.l(1250,193);rim.l(1100,366)
            rim.c(1055,498,950,515,861,455)
            rim.l(822,425);rim.q(780,457,747,452);rim.l(623,389)
        case .toward:
            left=pt(819,445);right=pt(1112,463)
            rim.l(1250,388);rim.l(1157,455)
            rim.q(1103,506,1019,440)
            rim.l(908,382);rim.q(814,442,792,444);rim.l(623,414)
        case .half:
            left=pt(808,461);right=pt(1091,464)
            rim.l(1250,398);rim.l(1120,474)
            rim.c(1072,486,1042,484,1011,430)
            rim.l(908,383);rim.q(807,464,794,459);rim.l(623,435)
        case .front:
            left=pt(806,440);right=pt(1077,439)
            rim.l(1250,438);rim.l(1105,459);rim.q(1082,459,1075,437)
            rim.l(938,386);rim.l(806,437);rim.q(794,464,773,451)
            rim.l(623,440)
        }
        rim.z()
        c.scoped {
            c.setBlendMode(.destinationIn)
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            let bib=path { p in
                p.m(610,0);p.l(1280,0);p.l(1280,272)
                p.q(right.x+27,341,right.x,right.y-2)
                p.c(right.x-24,562,left.x+28,562,left.x,left.y-2)
                p.q(left.x-26,330,610,273);p.z()
            }
            c.cel(bib,feather:46){c.setFillColor(ink(0xffffff));c.fill(headFrame)}
            c.cel(rim,feather:12){c.setFillColor(ink(0xffffff));c.fill(headFrame)}
            c.endTransparencyLayer()
        }
        if self == .toward || self == .half || self == .front {
            // The original shoulder extends just below the moving shell.
            // Trim its reflected rim before compositing our contact shadow.
            let edge=path {p in
                if self == .front {
                    p.m(1066,480);p.l(1077,431);p.q(1095,451,1106,447);p.l(1124,490)
                } else {
                    let x:CGFloat=self == .toward ? 1110:1094
                    let y:CGFloat=self == .toward ? 466:468
                    p.m(x-32,y+41);p.l(x-2,y-1);p.q(x+13,y+1,x+27,y-7)
                    p.l(x+38,y+40)
                }
                p.z()
            }
            c.scoped {
                c.setBlendMode(.destinationOut)
                c.cel(edge,feather:3) {c.setFillColor(ink(0xffffff));c.fill(headFrame)}
            }
        }
    }

    private func contactShadows(_ c:CGContext) {
        func pad(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat) {
            c.haze(CGRect(x:x-w/2,y:y-24,width:w,height:56),0xa85903,0.47)
            c.haze(CGRect(x:x-w*0.32,y:y-12,width:w*0.64,height:24),0x713501,0.63)
        }
        switch self {
        case .desk:break
        case .threeQuarter:pad(1050,486,174)
        case .profile:
            // Continue the back of the head into a single convex back.
            let back=path {p in
                p.m(936,308);p.l(1135.1,292)
                p.c(1136,342,1121,388,1143,420);p.l(1181,493)
                p.l(997,515);p.z()
            }
            c.scoped {
                c.beginTransparencyLayer(auxiliaryInfo:nil)
                c.ramp(back,[ink(0xf0ac39),ink(0xffc64d),ink(0xffdf79)],
                    [0,0.7,1],pt(1054,390),pt(1142,372))
                c.overlap(from:pt(1084,401),to:pt(1069,468))
                c.endTransparencyLayer()
            }
            pad(952,472,189)
        case .toward:pad(1098,464,153);pad(768,419,112)
        case .half:pad(1098,464,158);pad(769,438,122)
        case .front:pad(1115,439,147);pad(766,438,136)
        }
    }

    func isCup(_ p:CGPoint)->Bool {
        let q=p.applying(toStage.inverted())
        func oval(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat)->Bool {
            hypot((q.x-x)/rx,(q.y-y)/ry)<1
        }
        switch self {
        case .desk:return oval(708,299,34,89) || oval(1096,380,96,112)
        case .threeQuarter:return oval(418,350,118,118)
        case .profile:return oval(342,949,129,128)
        case .toward:return oval(92,926,34,96) || oval(474,952,94,111)
        case .half:return oval(97,317,39,96) || oval(480,328,82,111)
        case .front:return oval(724,943,59,108) || oval(1134,943,58,109)
        }
    }
    func isFace(_ p:CGPoint)->Bool {
        let q=p.applying(toStage.inverted())
        let center:CGPoint
        switch self {
        case .desk:center=pt(914,316)
        case .threeQuarter:center=pt(281,276)
        case .profile:center=pt(262,886)
        case .toward:center=pt(293,894)
        case .half:center=pt(291,277)
        case .front:center=pt(927,909)
        }
        return hypot((q.x-center.x)/180,(q.y-center.y)/173)<1
    }
}

extension SourceArt {
    // The native camera angle comes straight from the unbroken painting.
    // Keep the hard perimeter around the ear pads; feather only the cast
    // shadows, which slide over the chest with the head as it nods.
    func seatedHead()->CGImage {
        let outline=path {p in
            p.m(667,54);p.l(1210,54);p.l(1210,388);p.l(1168,442)
            p.c(1147,465,1135,493,1092,494)
            p.q(1055,496,1012,459)
            p.c(949,494,804,506,761,400.5)
            p.q(747,396,736,385.5)
            p.l(671,364);p.z()
        }
        let falloff=path {p in
            p.m(672,283);p.l(1208,283);p.l(1208,384);p.l(1169,444)
            p.l(1147,521);p.c(1090,548,1038,511,1000,496)
            p.c(942,527,812,541,749,424)
            p.l(736,385.3);p.l(669,371);p.z()
        }
        return drawScene(headFrame){c in
            c.within(outline){c.paint(source.portrait)}
            let contact=path { p in
                p.m(707,333);p.l(1027,338);p.l(1171,424);p.l(1150,539)
                // Once the far ear lifts, only the jaw still touches the
                // chest. Ease the contact shadow in below its contour.
                p.l(785,553);p.l(768,419);p.l(758,395);p.z()
            }
            c.cel(contact,feather:9){c.cel(falloff,feather:31){c.paint(source.portrait)}}
        }
    }
}
