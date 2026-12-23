import CoreGraphics
import Foundation

// These twelve drawings contain BOTH arms, face, headset and trunk. Never
// composite the typing hands or the old folded forearm over them.
enum LaughCel:Int,CaseIterable {
    case hold, back, forward, doubled, grin, open, low, recover
    case leanBack, leanForward, deep, exhale
    // Visible silhouette in the three 2 x 2 sheets; align the seated contact line
    // and centre of gravity, not the centre of each transparent grid cell.
    var source:CGRect {
        switch self {
        case .hold: return CGRect(x:103,y:31,width:451,height:582)
        case .back: return CGRect(x:707,y:29,width:465,height:584)
        case .forward: return CGRect(x:78,y:681,width:493,height:545)
        case .doubled: return CGRect(x:665,y:810,width:517,height:418)
        case .grin: return CGRect(x:94,y:29,width:464,height:590)
        case .open: return CGRect(x:695,y:34,width:467,height:585)
        case .low: return CGRect(x:62,y:721,width:526,height:508)
        case .recover: return CGRect(x:701,y:669,width:481,height:560)
        case .leanBack: return CGRect(x:86,y:37,width:460,height:580)
        case .leanForward: return CGRect(x:700,y:46,width:476,height:571)
        case .deep: return CGRect(x:55,y:782,width:521,height:447)
        case .exhale: return CGRect(x:700,y:666,width:481,height:563)
        }
    }
    var placement:CGRect {
        switch self {
        case .hold: return CGRect(x:632,y:60,width:646,height:810)
        case .back: return CGRect(x:634,y:59,width:670,height:811)
        case .forward: return CGRect(x:584,y:113,width:699,height:757)
        case .doubled: return CGRect(x:534,y:281,width:742,height:589)
        case .grin: return CGRect(x:623,y:59,width:655,height:811)
        case .open: return CGRect(x:619,y:61,width:661,height:809)
        case .low: return CGRect(x:550,y:169,width:731,height:701)
        case .recover: return CGRect(x:606,y:80,width:670,height:790)
        case .leanBack: return CGRect(x:625,y:58,width:663,height:812)
        case .leanForward: return CGRect(x:605,y:81,width:678,height:789)
        case .deep: return CGRect(x:539,y:236,width:738,height:634)
        case .exhale: return CGRect(x:603,y:92,width:681,height:778)
        }
    }
}

// Time is in seconds after the cue, independent of timer cadence. The
// hesitation is deliberate: leave the small mouth shut before the outburst.
struct LaughSample {
    let cel:LaughCel
    let angle:CGFloat
    let lift:CGFloat
    static let seat=pt(971,854)
    static func sample(_ s:Double) -> LaughSample {
        // The recoil is shorter on the second laugh. Frames are ordered
        // by chest angle, so changes of direction never skip a drawing.
        let drawing:LaughCel
        switch s {
        case ..<0.60: drawing = .hold
        case ..<0.68: drawing = .grin
        case ..<0.75: drawing = .open
        case ..<0.82: drawing = .leanBack
        case ..<0.96: drawing = .back
        case ..<1.03: drawing = .leanBack
        case ..<1.10: drawing = .open
        case ..<1.17: drawing = .leanForward
        case ..<1.25: drawing = .forward
        case ..<1.33: drawing = .low
        case ..<1.41: drawing = .deep
        case ..<1.73: drawing = .doubled
        case ..<1.81: drawing = .deep
        case ..<1.89: drawing = .low
        case ..<1.97: drawing = .forward
        case ..<2.04: drawing = .leanForward
        case ..<2.11: drawing = .open
        case ..<2.18: drawing = .leanBack
        case ..<2.30: drawing = .back
        case ..<2.38: drawing = .leanBack
        case ..<2.46: drawing = .open
        case ..<2.53: drawing = .leanForward
        case ..<2.68: drawing = .exhale
        default: drawing = .recover
        }
        let lean=ease((s-1.02)/0.40)-ease((s-1.68)/0.41)
        let inhale=ease((s-0.42)/0.21)-ease((s-0.63)/0.17)
        let recoil=ease((s-0.67)/0.19)-ease((s-0.87)/0.26)
        let echo=ease((s-1.90)/0.23)-ease((s-2.23)/0.33)
        let release=ease((s-2.24)/0.30)-ease((s-2.54)/0.30)
        let shake=(0.004*sin(s*24)+0.003*sin(s*39))*ease((s-0.65)/0.20)*ease((2.7-s)/0.27)
        let turn=shake-0.016*inhale+0.022*recoil-0.025*lean+0.014*echo-0.014*release
        return LaughSample(cel:drawing,angle:turn,lift:3*inhale+4*recoil-3*lean+3*echo)
    }
    func originalPoint(_ point:CGPoint)->CGPoint {
        (point+pt(0,lift)).rotated(-angle,around:Self.seat)
    }
}

struct LaughArt {
    let drawings:[CGImage]
    let shadow,deck:CGImage
    init(_ atlas:CGImage,beats:CGImage,arc:CGImage,base:CGImage) {
        drawings=LaughCel.allCases.map{ cel in
            // Decode each cutout once and do not retain the entire sheet.
            let sheet:CGImage
            switch cel {
            case .hold,.back,.forward,.doubled:sheet=atlas
            case .grin,.open,.low,.recover:sheet=beats
            case .leanBack,.leanForward,.deep,.exhale:sheet=arc
            }
            let crop=sheet.cropping(to:cel.source)!
            return drawScene(cel.source){c in
                c.paint(crop,cel.source)
                Eyes.laugh(c,cel)
            }
        }
        deck=drawScene(stage){c in c.within(floorEdge){c.paint(base,stage)}}
        shadow=drawScene(stage){c in
            for (radius,offset,alpha) in [(CGFloat(55),CGFloat(16),CGFloat(0.16)),(22,9,0.24),(8,3,0.32)] {
                c.scoped {
                    c.setShadow(offset:CGSize(width:0,height:-offset),blur:radius,color:ink(0x1d1028,alpha))
                    c.fillShape(floorEdge,ink(0x686367))
                }
            }
            c.haze(CGRect(x:688,y:788,width:636,height:116),0x321805,0.54)
            c.haze(CGRect(x:746,y:824,width:510,height:63),0x301506,0.54)
        }
    }
    func paint(_ c:CGContext,_ sample:LaughSample) {
        c.paint(shadow,stage)
        c.scoped {
            c.translateBy(x:0,y:-sample.lift)
            c.rotateAt(LaughSample.seat.x,LaughSample.seat.y,sample.angle)
            c.paint(drawings[sample.cel.rawValue],sample.cel.placement)
        }
        c.paint(deck,stage)
    }
}

extension LaughSample {
    func part(at point:CGPoint)->PetPart {
        let r=cel.placement,src=cel.source,p=originalPoint(point)
        let u=src.minX+(p.x-r.minX)*src.width/r.width
        let v=src.minY+(p.y-r.minY)*src.height/r.height
        func ellipse(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat)->Bool {
            hypot((u-x)/a,(v-y)/b)<1
        }
        switch cel {
        case .leanBack:
            if ellipse(437,253,74,85) || ellipse(185,204,30,66) {return .headphone}
            if ellipse(311,192,129,142) {return .head}
        case .leanForward:
            if ellipse(1021,276,76,87) || ellipse(748,247,29,62) {return .headphone}
            if ellipse(883,246,136,147) {return .head}
        case .deep:
            if ellipse(372,968,73,93) {return .headphone}
            if ellipse(205,976,153,119) {return .head}
        case .exhale:
            if ellipse(1024,882,79,86) || ellipse(729,884,27,62) {return .headphone}
            if ellipse(868,849,133,148) {return .head}
        case .grin:
            if ellipse(435,255,73,83) || ellipse(173,229,29,67) {return .headphone}
            if ellipse(311,204,131,143) {return .head}
        case .open:
            if ellipse(1051,251,72,92) || ellipse(779,219,30,72) {return .headphone}
            if ellipse(902,211,130,139) {return .head}
        case .low:
            if ellipse(382,906,76,86) || ellipse(106,963,30,53) {return .headphone}
            if ellipse(219,919,122,143) {return .head}
        case .recover:
            if ellipse(1023,888,74,84) || ellipse(733,878,30,73) {return .headphone}
            if ellipse(878,852,130,141) {return .head}
        case .hold:
            if ellipse(445,256,73,86) || ellipse(189,217,26,62) {return .headphone}
            if ellipse(323,199,128,144) {return .head}
        case .back:
            if ellipse(1094,239,74,90) || ellipse(853,195,31,65) {return .headphone}
            if ellipse(983,168,125,144) {return .head}
        case .forward:
            if ellipse(386,865,72,90) || ellipse(113,889,35,63) {return .headphone}
            if ellipse(235,860,121,155) {return .head}
        case .doubled:
            if ellipse(975,1016,69,82) {return .headphone}
            if ellipse(815,992,146,119) {return .head}
        }
        return r.contains(p) && v>src.midY ? .belly:.other
    }
}
