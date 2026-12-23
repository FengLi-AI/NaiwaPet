import CoreGraphics
import Foundation
let collarBox=CGRect(x:570,y:363,width:640,height:352)
let nearRegion=CGRect(x:474,y:427,width:768,height:544)
let farRegion=CGRect(x:378,y:363,width:416,height:480)
let occluding=emptyBody.union(floorEdge,using:.winding)
let assembled=CGRect(x:26,y:43,width:1312,height:960)
struct Theatre {
    let base,throat,lid,metal,lamp,sleep,nearRoot,farRoot:CGImage
    let laughter:LaughArt
    let heads:[CGImage]
    var head:CGImage {heads[Bearing.desk.rawValue]}
    let gestures:GestureBank
    let earPiece,cheek:CGImage
    let eyes:Eyes
    let paws:Paws
    init(_ input:SourceArt) {
        heads=Bearing.allCases.map{$0.portrait(input.turns)}
        earPiece=input.earPiece(heads[Bearing.desk.rawValue]);cheek=input.cheekUnderCup()
        paws=Paws(input);eyes=Eyes();gestures=GestureBank(input)
        throat=input.neckBridge();lamp=input.logoHalo();base=input.basePlate();lid=input.cover();metal=input.closedCover()
        sleep=input.tucked()
        laughter=LaughArt(input.laughter,beats:input.laughBeats,arc:input.laughArc,base:base)
        nearRoot=drawScene(collarBox){c in
            let area=path { p in
                p.m(967,498);p.l(1102,409);p.l(1190,496)
                p.l(1209,589);p.l(1146,667);p.l(1022,604);p.l(940,580);p.z()
            }
            c.cel(area,feather:44) {c.paint(input.source.portrait)}
        }
        farRoot=drawScene(collarBox) {c in
            let area=path { p in
                p.m(713,396);p.l(738,386.2);p.l(776,386);p.l(803,445);p.l(757,482);p.l(721,451);p.z()
            }
            c.cel(area,feather:5){ c.paint(input.source.portrait) }
            c.setBlendMode(.destinationOut)
            let erase=CGGradient(colorsSpace:space,colors:[ink(0xffffff,0),ink(0xffffff,1)] as CFArray,locations:[0,1])!
            c.drawLinearGradient(erase,start:pt(746,435),end:pt(750,479),options:[.drawsAfterEndLocation])
        }
    }
    func cast(_ c:CGContext,_ r:Reach,glow:Bool) {
        let d=clamp(r.height/30)
        let size=(r.side == .near ? 1.0:0.88)*(1-0.23*r.tucked)
        let pivot=r.world(r.palm)
        let handSpot=pivot+pt(0,r.height*0.7)
        let edge=r.span
        c.scoped {
            c.addPath(occluding);c.clip()
            c.scoped {
                let unit=abs(c.ctm.a)
                c.translateBy(x:-1600,y:0)
                c.setShadow(offset:CGSize(width:1600*unit,height:-(17+6*d)*unit),blur:(32+9*d)*unit,color:ink(0x512300,0.57-0.14*d))
                c.fillShape(edge.contour,ink(0x612604))
            }
            if r.side == .near && r.tucked<1 {
                c.haze(CGRect(x:handSpot.x-35,y:handSpot.y-50,width:348,height:92),0x4e2706,(0.50-0.15*d)*(1-r.tucked),-12)
            }
            c.haze(CGRect(x:handSpot.x-132*size,y:handSpot.y-32,width:225*size,height:105*size),0x321708,0.52-0.24*d,-27)
            c.haze(CGRect(x:handSpot.x-84*size,y:handSpot.y-18,width:152*size,height:70*size),0x321708,0.48-0.29*d,-28)
            if let key=r.active, r.glow>0 {
                let k=key.landing.point
                c.fillShape(key.cap,ink(0x1b1211,r.strike*0.72))
                c.translateBy(x:0,y:r.strike*1.5)
                if glow {
                    c.haze(CGRect(x:k.x-41,y:k.y-27,width:82,height:54),0xffb119,r.glow*0.53,29)
                    c.setLineWidth(2.0)
                    c.addPath(key.cap);c.setStrokeColor(ink(0xffdd7a,0.97*r.glow));c.strokePath()
                    c.fillShape(key.cap,ink(0xffba56,r.glow*0.37))
                }
            }
            if glow && r.onPad>0.72 && r.strike>0.015 && r.tucked<=0.01 {
                let center=r.world(nearTips[0])+pt(-1,4)
                c.haze(CGRect(x:center.x-49,y:center.y-26,width:98,height:52),0xffc55c,0.6*r.strike,17)
                c.scoped {
                    c.translateBy(x:center.x,y:center.y);c.rotate(by:0.24)
                    let width=35+20*r.strike
                    c.setStrokeColor(ink(0xffe4a9,0.85*r.strike));c.setLineWidth(1.8)
                    c.strokeEllipse(in:CGRect(x:-width/2,y:-width*0.27,width:width,height:width*0.54))
                }
            }
            let fingers=r.side == .near ? nearTips:farTips
            for (i,p) in fingers.enumerated() {
                let f=r.world(p)+pt((r.side == .near ? 2:-17)*r.tucked,9*r.tucked)
                let open=max(0,r.height+r.bend[i])
                let contact=exp(-open/11)
                c.haze(CGRect(x:f.x-18,y:f.y-10+0.45*open,width:45+0.3*open,height:24),0x1d0e04,(0.20+contact*0.4)*(1-0.34*r.tucked),-24)
                c.haze(CGRect(x:f.x-14,y:f.y-6,width:32,height:15),0x180c05,0.62*contact*(1-0.87*r.tucked)*(1-0.44*r.onPad),-15)
            }
        }
    }
    func arm(_ c:CGContext,_ r:Reach,glow:Bool=true) {
        if r.raised == .crossed {
            if r.side == .far {crossingRight(c,r)}
            else {crossingLeft(c,r)}
            return
        }
        if r.raised == .bothEars && r.side == .far && r.liftAmount>0.13 {bentRightArm(c,r);return}
        if r.side == .near && r.liftAmount>0.13 && (r.raised == .headphone || r.raised == .bothEars || r.raised == .chin) {
            bentLeftArm(c,r);return
        }
        cast(c,r,glow:glow)
        if r.side == .far { c.paint(farRoot,collarBox) }
        r.span.shade(c,r.side)
        paws.draw(c,r)
        if r.side == .near { c.paint(nearRoot,collarBox) }
        else {
            c.within(r.span.contour.union(emptyBody,using:.winding)){
                c.haze(CGRect(x:693,y:374,width:99,height:109),0xffc229,0.76,-25)
                c.haze(CGRect(x:724,y:397,width:66,height:104),0xffc72c,0.54,13)
            }
        }
    }
    func lidPanel(_ c:CGContext,_ fold:Fold, light:CGFloat=0) {
        fold.drawBorder(c)
        c.scoped {
            c.concatenate(fold.plane)
            c.setAlpha(fold.gloss);c.paint(surface(fold.metal),lidFrame)
            if light>0 {c.setAlpha(fold.gloss*fold.lightLevel(light));c.paint(lamp,lampRect)}
        }
    }
    func paint(_ c:CGContext,far:Reach=Reach(side:.far),near:Reach=Reach(side:.near),face:Expression=Expression(),fold:Fold=Fold(),glow:Bool=true,light:CGFloat=0) {
        let s=ActionState(far:far,near:near,face:face,fold:fold,light:light)
        perform(c,s,glow:glow)
    }
    // A small guide illustration generated on demand from the same artwork
    // as the desktop window. Avoid keeping a full old portrait in memory.
    var guidePortrait:CGImage {
        drawScene(stage,scale:0.32){perform($0,ActionState())}
    }
}
