import Foundation
import CoreGraphics

func dist(_ p:CGPoint,_ q:CGPoint) ->CGFloat {hypot(p.x-q.x,p.y-q.y)}
func verify(_ condition:Bool,_ message:String){if !condition {print("FAIL",message);exit(5)}}
@main struct Checks {
    static func main() {
        let testCases:[[UInt16]]=[
            [12,13,14,18,19,20,48,50,122,120,99],[15,17,21,23,118,96],[16,32,34,22,26,28,97,98,100],[31,35,33,30,25,29,24,27,42,101,109,103,111,89,91,92,67,69,75,78,81],
            [0,1,2],[3,5],[4,38,40],[37,41,39,86,87,88],
            [6,7,8],[9,11],[45,46],[43,47,44,65,82,83,84,85],
            [49,102,104],[36,76],[51,117,71],[123,124,125,126,115,116,119,121]
        ]
        let all=Zone.allCases
        let far=all.filter{$0.side == .far},near=all.filter{$0.side == .near}
        let nearExpected:[Zone]=[.qw,.rt,.asRow,.fg,.zc,.vb,.space]
        let farExpected:[Zone]=[.yu,.op,.hj,.lRow,.nm,.slash,.enter,.erase,.arrows]
        verify(all.count==16 && near==nearExpected && far==farExpected,"anatomical handedness")
        // Project onto physical deck axes rather than reusing the animation table.
        for (a,b) in [(Zone.qw,Zone.asRow),(.asRow,.zc),(.rt,.fg),(.fg,.vb),(.yu,.hj),(.hj,.nm),(.op,.lRow),(.lRow,.slash)] {
            let d=b.landing.point-a.landing.point
            verify(0.765*d.x-d.y>9,"keyboard row direction: \(a), \(b)")
        }
        for row in 0..<3 {
            for col in 0..<3 {
                let d=all[row*4+col].landing.point-all[row*4+col+1].landing.point
                verify(d.y+d.x*0.31>23,"keyboard across: \(row), \(col)")
            }
        }
        for (i,codes) in testCases.enumerated() {
            for c in codes {verify(Zone.physical(c)==all[i],"key code \(c)")}
        }
        for c:UInt16 in [54,55,56,57,58,59,60,61,62,63,255] {verify(Zone.physical(c)==nil,"modifiers")}
        print("PASS",testCases.flatMap{$0}.count,"physical codes + modifier exclusion")
        for z in all {
            let f=farExpected.contains(z)
            var p=Pilot();p.set(.live,at:0)
            p.tap(z,1)
            let t=(f ? p.farStrike.duration:p.nearStrike.duration)
            let peak=p.step(1+0.53*t)
            let r=f ? peak.far : peak.near
            let selected=(f ? farTips:nearTips)[z.landing.finger]
            verify(r.active==z && r.strike>0.98 && r.glow>0.97,"impact \(z)")
            verify(dist(r.world(selected),z.landing.point)<=1.6,"location \(z)")
            let clear=p.step(1+t+0.05)
            verify(clear.far==Reach(side:.far) && clear.near==Reach(side:.near),"release \(z)")
        }
        print("PASS 16 independent strikes, contacts and returns")
        var closest:CGFloat=1000,largest:CGFloat=0,worst="",bad=""
        for l in far {
            for r in near {
                for skew in [-0.11,-0.055,0,0.055,0.11] {
                    var p=Pilot();p.set(.live,at:0)
                    let lt=max(0,-skew),rt=max(0,skew)
                    var hasL=false,hasR=false
                    for step in 0..<110 {
                        let t=Double(step)*0.004
                        if t>=lt && !hasL {p.tap(l,t);hasL=true}
                        if t>=rt && !hasR {p.tap(r,t);hasR=true}
                        let frame=p.step(t)
                        for u in farTips {for v in nearTips {
                            let gap=dist(frame.far.world(u),frame.near.world(v))
                            if gap<closest {closest=gap;worst="\(l),\(r),\(t),\(skew)"}
                        }}
                        for arm in [frame.far,frame.near] where arm.strike>0.985 {
                            guard let z=arm.active else{continue}
                            let pt=(arm.side == .near ? nearTips:farTips)[z.landing.finger]
                            let d=dist(arm.world(pt),z.landing.point)
                            if d>largest {largest=d;bad="\(z) on \(l),\(r),\(t),\(skew)"}
                        }
                    }
                }
            }
        }
        print("Simultaneous / overlapping hand pairs, \(far.count*near.count*5*110) frames. Smallest fingertip gap",closest,worst,"max error",largest,bad)
        verify(closest>=34.9 && largest<=2,"hand clearance or shifted impact")
        var speed=Pilot();speed.set(.live,at:0)
        for i in 0..<300 {
            let t=Double(i)/72
            if i%2==0 {speed.tap(all[(i*5/2)%16],t)}
            let frame=speed.step(t)
            verify(frame.near.travel.x.isFinite && frame.far.travel.y.isFinite,"series")
        }
        for i in 300...330 {_=speed.step(Double(i)/72)}
        verify(speed.farStrike.key==nil && speed.nearStrike.key==nil && speed.farStrike.next==nil && speed.nearStrike.next==nil,"backlog")
        print("PASS fast repeated strokes settle without a queue")
        var pointer=Pilot();pointer.set(.live,at:0)
        for i in 0..<30 {
            let t=Double(i)/60
            pointer.mouse(pt(-1,1),t)
            _=pointer.step(t)
        }
        let shift=pointer.step(0.5)
        verify(shift.near.travel.y < -50 && shift.face.look.x < -0.45,"pad + look")
        pointer.mouse(pt(1,-1),0.54,clicked:true)
        let click=pointer.step(0.606)
        verify(click.near.strike>0.92,"click")
        for i in 38...120 {_=pointer.step(Double(i)/60)}
        verify(pointer.padLevel==0,"return from trackpad")
        var firstClick=Pilot()
        firstClick.set(.live,at:0)
        firstClick.mouse(pt(0,0),0.1,clicked:true)
        var firstPress=0.0
        for i in 6...39 {
            let f=firstClick.step(Double(i)/60)
            if f.near.strike>0.8 {
                firstPress=max(firstPress,f.near.strike)
                verify(f.near.onPad>0.96,"finger travelled before click")
            }
        }
        verify(firstPress>0.9,"first mouse click delivered")
        var idle=Pilot();idle.set(.trial,at:0)
        var blink=false,look=false
        for i in 0...210 {
            let a=idle.step(Double(i)/60)
            if a.face.shut>0.95 {blink=true}
            if abs(a.face.look.x)>0.1 {look=true}
        }
        verify(blink && look,"life")
        print("PASS pointer, click, return, independent gaze and blink")
        for degree in 0...135 {
            let f=Fold(degrees:CGFloat(degree))
            let left=(f.bounds.minX-stage.minX)*f.fit+(1-f.fit)*stage.width
            verify(left>5 && f.bounds.maxX<stage.maxX,"angle \(degree)")
        }
        var body=Pilot();body.set(.trial,at:0);body.targetAngle=0
        var gesturing=0
        for i in 0...65 {
            let a=body.step(Double(i)/48)
            if a.fold.closed>0 && a.fold.closed<1 {gesturing+=1}
        }
        let asleep=body.step(1.4)
        verify(asleep.fold.degrees==0 && asleep.face.shut==1 && asleep.fold.resting==1 && gesturing>10,"retract / sleep")
        body.targetAngle=108
        for i in 68...130 { _=body.step(Double(i)/48) }
        let awake=body.step(2.8)
        verify(awake.fold.degrees==108 && awake.fold.resting==0,"open / return")
        var atBoundary=Pilot()
        atBoundary.angle=75;atBoundary.targetAngle=75
        atBoundary.set(.demo,at:0)
        _=atBoundary.step(0.4)
        verify(atBoundary.recent == .qw,"inclusive 75 degree preset")
        print("PASS 136 hinge angles within frame, 75 degree edge, tuck and resume")
    }
}
