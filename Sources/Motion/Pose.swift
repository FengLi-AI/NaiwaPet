import Foundation
import CoreGraphics

let nearTips=[pt(655,814),pt(673,832),pt(699,843)]
let farTips=[pt(471,665),pt(488,678),pt(517,689),pt(551,677)]
// Stable IDs for gestures that can be painted at build time. Only the
// in-flight portion of a handoff needs a custom curve at runtime.
enum KeyFrames {
    static let steps=14
    static let columns=12,rows=8
    static let totalKeys=Zone.allCases.count*(steps-1)
    static let lastCursor=totalKeys+(columns+1)*(rows+1)
    // Only phases that actually lift the wrist need another image. Contact
    // always reuses the normal artwork, so the bright key doesn't drift.
    static let raisedSteps=[1,2,3,4,5,6,9,10,11,12,13]
    static let total=lastCursor+Zone.allCases.count*raisedSteps.count
    static func heavy(_ id:Int)->Int {
        guard id>0 && id<=totalKeys else {return id}
        let index=id-1
        guard let phase=raisedSteps.firstIndex(of:index%(steps-1)+1) else {return id}
        return lastCursor+index/(steps-1)*raisedSteps.count+phase+1
    }
    static let resolution:CGFloat=0.5625
    static func slot(_ key:Zone,_ t:CGFloat)->Int {
        let i=Int((t*CGFloat(steps)).rounded())
        return (i<=0 || i>=steps) ? -1 : key.rawValue*(steps-1)+i
    }
    static func cursor(_ u:CGFloat,_ v:CGFloat)->Int {
        let x=Int((clamp((u+1)*0.5)*CGFloat(columns)).rounded())
        let y=Int((clamp((v+1)*0.5)*CGFloat(rows)).rounded())
        return totalKeys+1+x+y*(columns+1)
    }
    static func pose(_ index:Int)->Reach {
        let n=index-1
        if index<=totalKeys {return Reach.tap(Zone(rawValue:n/(steps-1))!,CGFloat(n%(steps-1)+1)/CGFloat(steps))}
        if index>lastCursor {
            let item=n-lastCursor
            let key=Zone(rawValue:item/raisedSteps.count)!
            let t=CGFloat(raisedSteps[item%raisedSteps.count])/CGFloat(steps)
            var hand=Reach.tap(key,t)
            hand.emphasize(1,accent:0)
            return hand
        }
        let item=n-totalKeys
        let u=CGFloat(item%(columns+1))*2/CGFloat(columns)-1
        let v=CGFloat(item/(columns+1))*2/CGFloat(rows)-1
        return Reach.touch(u,v,0,1)
    }
}
struct Reach:Equatable {
    let side:Side
    var travel=CGPoint.zero
    var height:CGFloat=0
    var angle:CGFloat=0
    var bend:[CGFloat]=[0,0,0,0]
    var active:Zone?
    var strike:CGFloat=0
    var glow:CGFloat=0
    var tucked:CGFloat=0
    var onPad:CGFloat=0
    var stamp=0
    var raised=Stance.keys
    var liftAmount:CGFloat=0
    var fromBelly=false
    var palm:CGPoint {side == .near ? pt(738,788) : pt(531,615)}
    var shift:CGPoint {travel+pt(-0.10*height,-height+strike*1.5)}
    func world(_ p:CGPoint) -> CGPoint {p.rotated(angle,around:palm)+shift}
    func apply(_ c:CGContext){c.translateBy(x:shift.x,y:shift.y);c.rotateAt(palm.x,palm.y,angle)}
    var span:Span {raisedSpan(normalSpan)}
    var normalSpan:Span {
        let v=shift
        if side == .near {
            let a=world(pt(743,749)), b=world(pt(771,815))
            let d=pt(v.x*0.31,v.y*0.28)
            let u=pointLerp(pt(109,-43).rotated(angle,around:.zero),pt(79,23),tucked)
            let l=pointLerp(pt(113,-39).rotated(angle,around:.zero),pt(107,45),tucked)
            return Span(upper:StrokeEdge(a,a+u,pointLerp(pt(973,651)+d,pt(1047,574),tucked),pointLerp(pt(1008,517),pt(1031,504),tucked)),
                        lower:StrokeEdge(b,b+l,pointLerp(pt(1117,804)+d,pt(1174,711),tucked),pt(1177,552)))
        } else {
            let a=world(pt(491,610)), b=world(pt(568,654))
            let d=pt(v.x*0.27,v.y*0.11)
            let u=pointLerp(pt(46,-63).rotated(angle,around:.zero),pt(-108,-5),tucked)
            let l=pointLerp(pt(50,-89).rotated(angle,around:.zero),pt(-33,-4),tucked)
            return Span(upper:StrokeEdge(a,a+u,pointLerp(pt(578,432)+d,pt(626,443),tucked),pt(744,384)),
                        lower:StrokeEdge(b,b+l,pointLerp(pt(714,604)+d,pt(723,470),tucked),pt(772,435)))
        }
    }
    func withdrawing(_ raw:CGFloat) -> Reach {
        let k=clamp(raw)
        if k<=0 {return self}
        let far=side == .far
        var r=self
        r.tucked=k;r.stamp=0
        let arc=sin(.pi*k)
        r.travel=pointLerp(travel,far ? pt(156,-61):pt(215,-163),k)+pt(far ? -9*arc:13*arc,far ? -13*arc:14*arc)
        r.angle=mix(angle,far ? -1.76:0.80,k)
        r.height=(1-k)*height+arc*(far ? 20:33)
        r.strike=(1-k)*strike
        r.bend=bend.map{$0*(1-k)}
        r.glow=0;r.active=nil
        return r
    }
    mutating func emphasize(_ weight:CGFloat,accent:CGFloat) {
        let lift=clamp(height/21)
        if weight<=0 || lift<0.001 {return}
        height+=lift*(64+36*accent)*weight
        angle+=(side == .near ? 0.14:-0.17)*lift*weight
        if weight>0.90 && accent<0.17 && stamp>0 {
            stamp=KeyFrames.heavy(stamp)
        } else {stamp=0}
    }
    static func tap(_ key:Zone, _ phase:CGFloat, from:Reach?=nil) -> Reach {
        let hit=key.landing,side=key.side
        let origin=from ?? Reach(side:side)
        let t=clamp(phase)
        var pose=Reach(side:side)
        if t>=1 {return pose}
        pose.active=key
        if from==nil || t>=0.45 {pose.stamp=KeyFrames.slot(key,t)}
        let approach=ease(t/0.45)
        let leave=ease((t-0.63)/0.37)
        let settle=ease((t-0.44)/0.065)*(1-ease((t-0.58)/0.12))
        let lift=sin(.pi*clamp(t/0.49))
        let release=sin(.pi*clamp((t-0.60)/0.40))
        let tips=side == .near ? nearTips:farTips
        let delta=hit.point-tips[hit.finger]
        let turn = (side == .near ? clamp(-delta.y*0.0023+delta.x*0.00042,-0.17,0.20) :
            clamp(delta.x*0.0021+delta.y*0.0011,-0.12,0.16))
        let target = hit.point-tips[hit.finger].rotated(turn,around:pose.palm)
        let amplitude=min(31,20+0.085*hypot(delta.x,delta.y))
        pose.angle=mix(origin.angle,turn,approach)*(1-leave)+lift*0.055
        pose.travel=pointLerp(origin.travel,target,approach)*(1-leave)
        pose.height=origin.height*(1-approach)+amplitude*lift+release*10
        pose.strike=settle
        pose.glow=ease((t-0.37)/0.11)*(1-ease((t-0.58)/0.35))
        for i in tips.indices {
            let active=i==hit.finger
            let weight:CGFloat=active ? 0 : (abs(i-hit.finger)>1 ? 6:4.5)
            pose.bend[i]=mix(origin.bend[i],weight,approach)*(1-leave)-(active ? 3.5:1.8)*lift+(active ? 0.3:1)*release
        }
        return pose
    }
    static func touch(_ u:CGFloat,_ v:CGFloat,_ press:CGFloat,_ amount:CGFloat)->Reach {
        var p=Reach(side:.near)
        let a=ease(amount)
        // Travel first clears the keys, then follows the two deck axes.
        let aim=pt(676-36*u+29*v,710-28*u-10*v)
        let turn:CGFloat=0.19-0.035*u+0.062*v
        p.angle=turn*a
        p.travel=(aim-nearTips[0].rotated(turn,around:p.palm))*a
        p.height=sin(a * .pi)*31
        if a==1 && press==0 {p.stamp=KeyFrames.cursor(u,v)}
        p.onPad=a
        p.strike=press*a
        p.travel.y+=press*3.0*a
        p.bend=[-5.3*press*a,3*a+2*press*a,5*a+1.5*press*a,0]
        return p
    }
}
