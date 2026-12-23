import Foundation
import CoreGraphics

let neckFrame=CGRect(x:684,y:345,width:544,height:236)
let headFrame=CGRect(x:630,y:28,width:612,height:532)
let lidFrame=CGRect(x:90,y:331,width:480,height:608)
let faceFrame=CGRect(x:650,y:224,width:450,height:308)
let deckFrame=CGRect(x:218,y:555,width:736,height:416)
let topPanel=path { p in
    p.m(117,370)
    p.c(117,357,128,355,136.7,360.1)
    p.l(429.4,588.5);p.c(449,602,456,616,463.8,637.4)
    p.l(558.1,894.3);p.c(567,918,552,932.5,533.1,919.7)
    p.l(245,686.9);p.q(227,673.6,216,640.5)
    p.l(119.6,381);p.q(117,374,117,370);p.z()
}
let floorEdge = path { p in
    p.m(247.8,704.5);p.l(531.8,941.4);p.q(548.5,957.5,579.7,949.0)
    p.l(901,843.9);p.q(915,840,915,820);p.l(915,811.8);p.q(917,805.4,900,793)
    p.l(606,583.3);p.q(581,564.7,553,574.9);p.l(260,664.8)
    p.q(241.5,669.3,242.4,681.8);p.l(242.8,690.5);p.q(242.8,699,247.8,704.5);p.z()
}
let emptyBody = path { p in
    p.m(672.7,631.9);p.c(675,559,710,470,770,411)
    p.l(1142,418);p.c(1190,490,1245,580,1265.7,708)
    p.c(1279,801,1248,838,1124,856.9)
    p.c(1055,868.6,947,862.5,878,842)
    p.l(672.7,631.9);p.z()
}
let tuckFrame=CGRect(x:370,y:363,width:944,height:608)
struct SourceArt {
    let source:Drawing
    let eyes:Eyes
    let shoulders,arc,laughter,laughBeats,laughArc:CGImage
    let clear:CGImage
    let free:CGImage
    let deck:CGImage
    let foldedArms,atEar,onChin,coverBoth:CGImage
    init(_ root:URL) throws {
        source=try Drawing(root)
        func asset(_ file:String)throws->CGImage {
            let x=try loadPNG(root.appendingPathComponent(file+".png"))
            guard x.width==1536,x.height==1024 else {throw CocoaError(.fileReadCorruptFile)}
            return x
        }
        func sheet(_ name:String)throws->CGImage {
            let image=try loadPNG(root.appendingPathComponent(name+".png"))
            guard image.width == 1254, image.height == 1254 else {throw CocoaError(.fileReadCorruptFile)}
            return image
        }
        eyes=try Eyes(source.paper,asset:asset)
        shoulders=try sheet("TurnShoulders");arc=try sheet("TurnArc")
        laughter=try sheet("BellyLaugh");laughBeats=try sheet("LaughBeats")
        laughArc=try sheet("LaughArc")
        clear=try asset("Clear");free=try asset("Free")
        deck=try asset("Deck")
        foldedArms=try asset("Folded");atEar=try asset("Ear")
        onChin=try asset("Chin");coverBoth=try asset("Cover")
    }
    func basePlate() -> CGImage {
        drawScene(stage) { c in
            for (blur,y,opacity) in [(55.0,16.0,0.16),(22,9,0.24),(8,3.2,0.32)] {
                c.scoped {
                    c.setShadow(offset:CGSize(width:0,height:-y),blur:blur,color:ink(0x1d1028,opacity))
                    c.fillShape(emptyBody,ink(0xa66d0b))
                    c.fillShape(floorEdge,ink(0x686367))
                }
            }
            c.within(emptyBody){c.paint(clear)}
            c.within(floorEdge){
                c.paint(clear)
                let hingeTrim=path { p in
                    p.m(432,590);p.l(570,544);p.l(610,563)
                    p.l(617,647);p.l(535,660);p.l(439,617);p.z()
                }
                c.cel(hingeTrim,feather:13) {
                    c.ramp(hingeTrim,[ink(0xe7e7f0),ink(0xd2d2dd),ink(0xdad9e5)],[0,0.52,1],pt(452,608),pt(593,598))
                }
            }
            // Shade the trunk where it sits behind the far upper arm.
            c.within(emptyBody){
                c.haze(CGRect(x:619,y:401,width:171,height:195),0x9e580c,0.4,25)
            }
        }
    }
    // Continue the illuminated shoulder through the armpit, extending
    // well beyond the end of the procedural forearm. No seam along the rim.
    func rightShoulder()->CGImage {
        drawScene(collarBox){c in
            c.paint(source.portrait)
            c.overlap(from:pt(682,452),to:pt(609,483))
            c.overlap(from:pt(684,440),to:pt(674,416))
            c.overlap(from:pt(766,489),to:pt(793,489))
            c.overlap(from:pt(731,458),to:pt(750,507))
        }
    }

    func leftShoulder()->CGImage {
        drawScene(collarBox){c in
            c.paint(source.portrait)
            c.overlap(from:pt(995,503),to:pt(957,504))
            c.overlap(from:pt(1183,553),to:pt(1208,553))
            c.overlap(from:pt(1104,553),to:pt(1089,601))
            c.overlap(from:pt(1103,524),to:pt(1103,496))
        }
    }

    // Clean skin behind the chin and pads. Keep the occlusion shadows on
    // the moving portrait, not on the chest. A soft edge meets each arm.
    func neckBridge(tucked:Bool)->CGImage {
        drawScene(neckFrame){ c in
            let skin=path {p in
                if tucked {
                    // The raised-arm artwork draws its own narrower shoulder.
                    p.m(697,430);p.c(747,381,795,356,871,354)
                } else {
                    // Continue the tangent of the extended arm behind the ear.
                    p.m(697,416);p.c(711,395,724,390,738,385.5)
                    p.c(777,374,809,355.5,871,354)
                }
                p.c(985,352,1093,344,1144,418)
                p.c(1169,458.5,1198.2,504.7,1221.8,560)
                p.l(959,580);p.l(708,544);p.z()
            }
            c.beginTransparencyLayer(auxiliaryInfo:nil)
            c.within(skin){
                c.ramp(skin,[ink(0xffdc6c),ink(0xffc530),ink(0xffcf3c),ink(0xffbf2e),ink(0xffdb53)],
                    [0,0.15,0.44,0.72,1],pt(700,397),pt(1180,495))
                if !tucked {c.haze(CGRect(x:679,y:366,width:120,height:60),0xfff2b0,0.72,-19)}
                c.haze(CGRect(x:738,y:412,width:311,height:147),0xffe579,0.73,12)
                c.haze(CGRect(x:914,y:451,width:274,height:160),0xffdd5d,0.95,3)
                c.haze(CGRect(x:1102,y:359,width:135,height:202),0xfff3aa,0.82,-26)
            }
            c.overlap(from:pt(736,411),to:pt(703,411))
            c.overlap(from:pt(958,496),to:pt(953,539))
            c.endTransparencyLayer()
        }
    }
    func cover()->CGImage {
        drawScene(lidFrame){c in c.within(topPanel){c.paint(source.paper)} }
    }
    func tucked()->CGImage {
        drawScene(tuckFrame) { c in
            c.within(emptyBody) {
                let backing=path {p in
                    p.m(651,358);p.l(1250,357);p.l(1250,758);p.l(957,806)
                    p.l(915,786);p.l(696,631);p.l(664,608);p.z()
                }
                c.cel(backing,feather:35){c.paint(free)}
            }
            let overlap=path {p in
                p.m(747,395.2);p.c(677.5,425,613,503,631.8,562.4)
                p.c(641,591,656,601,680,603.5);p.l(714,603);p.l(728,498)
                p.l(778,418);p.z()
            }
            c.within(overlap){ c.paint(free) }
            let left=path {p in
                p.m(992,578);p.q(976,582,932,563)
                p.c(915,556,904,556,907,576)
                p.c(887,567,874,582,885,599)
                p.c(867,601,869,620,882,628)
                p.c(873,641,886,654,917,662)
                p.l(1012,684);p.z()
            }
            let right=path {p in
                p.m(635,492);p.l(719,505);p.q(736,516,750,516)
                p.c(758,519,762,529,755,535)
                p.c(766,541,763,555,755,560)
                p.q(760,578,747,584)
                p.c(754,600,744,607,733,606)
                p.l(660,595);p.l(628,567);p.z()
            }
            c.cel(left,feather:9) {
                c.paint(free)
                c.shadeDigits(from:pt(895,605),to:pt(995,631))
            }
            c.cel(right,feather:11) {
                c.paint(free)
                c.shadeDigits(from:pt(741,552),to:pt(647,509))
            }
        }
    }
}

struct Expression {
    var bearing=Bearing.desk
    var features=Features()
    var earRelease:CGFloat=0
    var look=CGPoint.zero
    var shut:CGFloat=0
    var y:CGFloat=0
    var x:CGFloat=0
    var nod:CGFloat=0
}
struct Fold {
    var degrees:CGFloat=108
    var closed:CGFloat {1-ease((degrees-42)/33)}
    var plane:CGAffineTransform {
        // A planar hinge. Local axes are the illustrated spine and lid height.
        let a=pt(224,666),u=pt(336,265),v=pt(-118,-328)
        let t=degrees*CGFloat.pi/180
        let zero=pt(357,-108)
        let at108=108*CGFloat.pi/180
        let vertical=(v-zero*cos(at108))*(1/sin(at108))
        let open=zero*cos(t)+vertical*sin(t)
        let scale=(u.x*v.y-u.y*v.x)
        let delta=open-v
        let kx = -u.y/scale,ky = u.x/scale, off = -(a.x*kx+a.y*ky)
        return CGAffineTransform(a:1+kx*delta.x,b:kx*delta.y,c:ky*delta.x,d:1+ky*delta.y,tx:off*delta.x,ty:off*delta.y)
    }
    var bounds:CGRect {
        var m=plane
        return topPanel.copy(using:&m)!.boundingBoxOfPath
    }
    var fit:CGFloat {
        let room=max(0,stage.minX+18-bounds.minX)
        return (stage.width-18)/(stage.width-18+room)
    }
}
