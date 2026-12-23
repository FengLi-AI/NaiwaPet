import CoreGraphics
import Foundation
private let hand = path { p in
    p.m(680,777.2)
    p.c(719,758,755,746,807,719.8)
    p.q(832,707,858,693.0)
    p.l(877,790.6)
    p.c(822,799,779,811,729,830)
    p.c(721,827,714,806,701,808);p.c(693,808,693,793,682,796)
    p.q(676,791,680,777.2);p.z()
}
private let fingertips:[CGPath] = [
    path { p in
        p.m(646.5,805.6)
        p.c(649.3,795,661.2,787.6,677.5,778.6)
        p.c(690.3,771.7,709,763,731,754.9)
        p.l(738,782.7)
        p.q(710,783,693,790.2)
        p.c(681.4,797.1,674,801.5,666.2,811.4)
        p.c(658,818.5,644.4,817,646.5,805.6);p.z()
    },
    path { p in
        p.m(661.5,822)
        p.c(661.3,807.8,680,799.2,693,790)
        p.q(703,782,738,776)
        p.l(749,805.6)
        p.q(717,801.6,705,813)
        p.q(693,820,685.5,825.6)
        p.c(677,837.5,661.4,835.7,661.5,822);p.z()
    },
    path { p in
        p.m(687.75,835)
        p.c(688,822.8,706,815.7,710,809)
        p.q(731,795,763,789.7)
        p.l(779,812.6)
        p.c(761,819,724,831.1,709.8,841)
        p.c(701,846.7,687,845,687.75,835);p.z()
    }
]
private let fulcrums=[pt(693,788),pt(711,797),pt(732,810)]

extension CGContext {
    func overlap(from:CGPoint, to:CGPoint) {
        setBlendMode(.destinationIn)
        let shade=CGGradient(colorsSpace:space,colors:[ink(0xffffff),ink(0xffffff,0)] as CFArray,locations:[0,1])!
        drawLinearGradient(shade,start:from,end:to,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        setBlendMode(.normal)
    }
}

let nearBox=CGRect(x:630,y:675,width:267,height:195)
let farBox=CGRect(x:448,y:522,width:198,height:191)
private let palmBack=path {p in
    p.m(481,622.7);p.c(504,598.2,511,574,535,540)
    p.l(610,609);p.c(581,624,574,650,557,666)
    p.q(534,663,521,654);p.q(504,648,490,643);p.z()
}
private let farDigits:[CGPath]=[
    path{p in
        p.m(462.5,654);p.c(464,636,482,624,500,598.6);p.l(517,614)
        p.c(503,627,487,648,478.3,663)
        p.c(470,670,462.4,666.5,462.5,654);p.z()},
    path{p in
        p.m(478.7,666.5);p.c(479.1,647.5,504,630,510,610)
        p.l(536,629);p.q(523,643,514,656)
        p.c(503,675,498,680,489,679.3)
        p.c(482,679,478,674,478.7,666.5);p.z()},
    path{p in
        p.m(506.4,677.8);p.c(507.3,660.4,523,647.8,534,627)
        p.l(562,644);p.c(547,655.8,536.9,671.3,526.2,685.1)
        p.c(517,695.4,505.6,688.8,506.4,677.8);p.z()},
    path{p in
        p.m(539.2,670.8);p.c(538.5,653,560,629,577.3,638.9)
        p.c(569.3,657.2,564.8,668,558.4,674)
        p.c(551.8,683,540.3,679.6,539.2,670.8);p.z()}
]
private let farRoots=[pt(499,633),pt(512,637),pt(537,647),pt(567,634)]
// Resolve the little masks once. Runtime work is limited to the wrist
// transform and one local rotation per finger.
private struct InkPatch {
    let rect:CGRect
    let image:CGImage
    init(_ bounds:CGRect,_ draw:(CGContext)->Void) {
        rect=bounds.insetBy(dx:-2,dy:-2).integral
        image=drawScene(rect,draw)
    }
    func paint(_ c:CGContext){c.paint(image,rect)}
}
extension CGContext {
    // Tint in palm coordinates before the wrist and fingertips articulate.
    // Only darken opaque skin; the transparent space between fingers stays clear.
    func shadeDigits(from:CGPoint,to:CGPoint) {
        scoped {
            setBlendMode(.sourceAtop)
            let shade=CGGradient(colorsSpace:space,colors:[ink(0x442410,0.54),ink(0x684021,0.34),ink(0x934c23,0)] as CFArray,locations:[0,0.55,1])!
            drawLinearGradient(shade,start:from,end:to,options:[.drawsBeforeStartLocation])
        }
    }
}
struct Paws {
    private let nearBase,farBase:InkPatch
    private let front,back:[InkPatch]
    init(_ art:SourceArt) {
        let n=drawScene(nearBox){c in
            c.paint(art.source.paper)
            c.shadeDigits(from:pt(676,815),to:pt(778,758))
        }
        let f=drawScene(farBox){c in
            c.paint(art.deck)
            c.shadeDigits(from:pt(500,657),to:pt(565,573))
        }
        nearBase=InkPatch(nearBox){Self.nearPalm($0,n)}
        farBase=InkPatch(farBox){Self.farPalm($0,f)}
        front=fingertips.indices.map{i in
            InkPatch(fingertips[i].boundingBoxOfPath.insetBy(dx:-5,dy:-6)){Self.nearFinger($0,n,i)}
        }
        back=farDigits.indices.map{i in
            InkPatch(farDigits[i].boundingBoxOfPath){Self.farFinger($0,f,i)}
        }
    }
    private static func nearPalm(_ c:CGContext,_ nearPalm:CGImage) {
        c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.within(hand){c.paint(nearPalm,nearBox)}
        c.overlap(from:pt(761,778),to:pt(780,770))
        c.endTransparencyLayer()
        let inset=path { p in
            p.m(671.4,800.4)
            p.c(679,805.2,679,804.1,693.5,819.3)
            p.q(700.8,812.7,713,821.7)
            p.l(724,808);p.l(701,780);p.l(687,782);p.z()
        }
        c.ramp(inset,[ink(0x804423),ink(0x975022),ink(0xd58d55)],[0,0.56,1],pt(696,824),pt(713,806))
        c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.within(hand) {c.paint(nearPalm,nearBox)}
        c.overlap(from:pt(789,774),to:pt(821,762))
        c.endTransparencyLayer()

        let fingersMeet=path { p in
            p.m(677.5,797.5);p.c(691,795.6,684,805,694,807)
            p.q(706,808,709,818.8)
            p.q(719,825,728,817)
            p.l(706,791);p.l(687,785);p.z()
        }
        c.cel(fingersMeet,feather:5) {
            c.ramp(fingersMeet,[ink(0xc58147),ink(0xf7b673)],[0,1],pt(700,811),pt(708,803))
        }
    }
    private static func nearFinger(_ c:CGContext,_ nearPalm:CGImage,_ i:Int) {
        let pivot=fulcrums[i]
        // Hidden side of each knuckle, revealed when a neighboring
        // finger curls. It is tucked behind the painted fingertip.
        if i<2 {
            let bridge=path { p in
                if i==0 {
                    p.m(654,813.1);p.c(665,819,673,799,691,792)
                    p.l(688,792);p.l(670,800);p.z()
                } else {
                    p.m(675,831);p.c(683,832,696,818,710,810)
                    p.l(706,810);p.l(689,816);p.z()
                }
            }
            c.ramp(bridge,[ink(0x844e32),ink(0x542f18),ink(0xa2663e,0.16)],[0,0.62,1],pt(pivot.x-23,pivot.y+22),pt(pivot.x-3,pivot.y+8))
        }
        c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.within(fingertips[i]) {c.paint(nearPalm,nearBox)}
        c.overlap(from:pt(pivot.x-9,pivot.y+3),to:pt(pivot.x+14,pivot.y-7))
        c.endTransparencyLayer()
    }
    private static func farPalm(_ c:CGContext,_ farPalm:CGImage) {
        let web=path {p in
            p.m(478,646);p.q(488,651,499,661);p.q(508,658,522,670)
            p.q(536,661,551,673);p.l(566,636);p.l(506,611);p.z()
        }
        c.ramp(web,[ink(0xc27742),ink(0x5a2d1b)],[0,1],pt(527,642),pt(522,665))
        c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.within(palmBack){c.paint(farPalm,farBox)}
        c.overlap(from:pt(536,620),to:pt(546,600))
        c.endTransparencyLayer()
    }
    private static func farFinger(_ c:CGContext,_ farPalm:CGImage,_ i:Int) {
        let root=farRoots[i]
        c.beginTransparencyLayer(auxiliaryInfo:nil)
        c.within(farDigits[i]){c.paint(farPalm,farBox)}
        c.overlap(from:root+pt(-4,7),to:root+pt(8,-17))
        c.endTransparencyLayer()
    }
    func draw(_ c:CGContext,_ pose:Reach) {
        c.scoped {
            pose.apply(c)
            let near=pose.side == .near
            if !near && pose.fromBelly {
                c.beginTransparencyLayer(auxiliaryInfo:nil)
                farBase.paint(c)
                c.overlap(from:pt(523,644),to:pt(554,596))
                c.endTransparencyLayer()
            } else if near && (pose.fromBelly || pose.raised == .headphone || pose.raised == .chin || pose.raised == .bothEars) {
                c.beginTransparencyLayer(auxiliaryInfo:nil)
                nearBase.paint(c)
                c.overlap(from:pt(754,780),to:pt(781,771))
                c.endTransparencyLayer()
            } else {(near ? nearBase:farBase).paint(c)}
            for i in near ? [0,1,2]:[3,0,1,2] {
                let root=near ? fulcrums[i]:farRoots[i]
                let radius:CGFloat=near ? [40,42,36][i]:[35,32,33,29][i]
                c.scoped{
                    c.rotateAt(root.x,root.y,pose.bend[i]/radius)
                    (near ? front[i]:back[i]).paint(c)
                }
            }
        }
    }
}
