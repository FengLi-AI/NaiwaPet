import Foundation
import CoreGraphics

let neckFrame=CGRect(x:684,y:345,width:420,height:182)
let headFrame=CGRect(x:666,y:43,width:544,height:512)
let lidFrame=CGRect(x:90,y:331,width:480,height:608)
let faceFrame=CGRect(x:698,y:267,width:288,height:216)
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
let neck = path { p in
    p.m(669,55);p.l(1208,55);p.l(1208,393)
    p.l(1168,442)
    p.c(1147,465,1135,493,1092,494)
    p.q(1055,496,1012,459)
    p.c(949,494,804,506,761,400.5)
    p.q(747,396,736,385.5)
    p.l(671,364);p.z()
}
private let headShadow = path { p in
    p.m(668,50);p.l(1208,50);p.l(1208,384);p.l(1169,444)
    p.l(1147,512);p.c(1090,543,1038,502,1000,482)
    p.c(942,527,812,538,749,424)
    p.l(736,385.3);p.l(669,371);p.z()
}
let tuckFrame=CGRect(x:370,y:363,width:944,height:608)
struct SourceArt {
    let source:Drawing
    let blink:CGImage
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
        blink=try asset("Blink");clear=try asset("Clear");free=try asset("Free")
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
    // A continuous neck occupies the narrow gap exposed when the cheek lifts.
    // All held poses share it so there is no stationary second jaw.
    func neckBridge()->CGImage {
        drawScene(neckFrame){ c in
            let bridge=path { p in
                p.m(715,418)
                p.c(721,400,755,381,811,351)
                p.l(1069,378);p.l(1083,464)
                p.c(1032,515,890,535,813,491)
                p.c(777,477,769,457,746,434)
                p.q(725,415,715,418);p.z()
            }
            c.cel(bridge,feather:7) {
                c.ramp(bridge,[ink(0xffec96),ink(0xffde63),ink(0xffc236),ink(0xffc133),ink(0xf6af20)],[0,0.17,0.39,0.77,1],pt(704,402),pt(1027,472))
                c.haze(CGRect(x:711,y:339,width:321,height:173),0xe18512,0.69,21)
                c.haze(CGRect(x:718,y:381,width:118,height:121),0xffd23d,0.64)
                c.haze(CGRect(x:783,y:415,width:245,height:123),0xffc520,0.73)
                c.haze(CGRect(x:731,y:430,width:126,height:111),0xffdc5b,0.56)
            }
            c.overlap(from:pt(0,460),to:pt(0,503))
        }
    }
    func head() -> CGImage {
        drawScene(headFrame){c in
            c.within(neck){ c.paint(source.portrait) }
            // The headset and the warm under-chin shadow travel together.
            let chin=path { p in
                p.m(759,399);p.l(858,390);p.l(1119,410);p.l(1167,442)
                p.q(1130,518,1090,522);p.l(803,522);p.z()
            }
            c.within(chin) {c.cel(headShadow,feather:22){c.paint(source.portrait)}}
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
        }
    }
}

struct Expression {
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
