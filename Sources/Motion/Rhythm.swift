import Foundation
import CoreGraphics

enum Mode:Int,CaseIterable {
    case live,beat,demo,slow,rest,trial
    var title:String {
        switch self {
        case .live: return "跟随键区与鼠标"
        case .beat: return "只跟节奏与鼠标"
        case .demo: return "日常演示"
        case .slow: return "慢动作"
        case .rest: return "暂停动作"
        case .trial:return "试按键区"
        }
    }
    var observes:Bool {self == .live || self == .beat}
}
struct Strike {
    let side:Side
    var key:Zone?
    var started:Double = -10
    var duration=0.21
    var initial:Reach?
    var next:Zone?
    var pendingAt:Double = -10
    init(_ s:Side){side=s}
    mutating func start(_ z:Zone,now:Double,period:Double,from:Reach?) {
        key=z;started=now;duration=period;initial=from
        next=nil
    }
    mutating func hit(_ z:Zone,_ now:Double,period:Double,from:Reach?=nil) {
        let t=(now-started)/duration
        if let old=key,t<0.57 {
            // Coalesce a burst to one upcoming arm movement. Never queue text.
            next=z;pendingAt=now
            if old==z && t<0.06 {next=nil}
        } else {
            let old:Reach? = key.flatMap{ t<1 ? Reach.tap($0,t,from:initial) : nil }
            start(z,now:now,period:period,from:old ?? from)
        }
    }
    mutating func sample(_ now:Double,fast:Bool) ->Reach? {
        guard let z=key else{return nil}
        let t=(now-started)/duration
        let current=Reach.tap(z,CGFloat(t),from:initial)
        if let waiting=next,t>=0.57 {
            // A trial strike takes 430 ms, so the hand can remain busy for
            // 245 ms. Keep the one pending region through its first free frame.
            if now-pendingAt<max(0.22,0.57*duration+0.08) {
                start(waiting,now:now,period:fast ? 0.138:0.237,from:current)
            }
            else {next=nil}
        } else if t>=1 {key=nil;initial=nil;return nil}
        return current
    }
}
// A short path in display points separates light cursor drift from a deliberate move.
struct VideoPointer {
    private var started = -100.0
    private var last = -100.0
    private var distance:CGFloat = 0
    mutating func accepts(_ travel:CGFloat,at t:Double)->Bool {
        if t-last>0.16 || t-started>0.32 {started=t;distance=0}
        last=t
        distance+=max(0,travel)
        if distance>=12 || (t-started>=0.12 && distance>=5) {
            distance=0;started=t
            return true
        }
        return false
    }
}
struct Pilot {
    var director=Director()
    var mode=Mode.demo
    var farStrike=Strike(.far)
    var nearStrike=Strike(.near)
    var pointer=CGPoint.zero
    var intent=VideoPointer()
    var previewTyping=false
    var readyForInput:Bool {angle>=72 && targetAngle>=72}
    private var concentration:CGFloat=0
    private var focusedMouth=false
    var gazeTarget=CGPoint.zero
    var gaze=CGPoint.zero
    var padAim=CGPoint.zero
    var pad=CGPoint.zero
    var padLevel:CGFloat=0
    var recent:Zone?
    var lastHit = -100.0
    var lastMove = -100.0
    var lastClick = -100.0
    var waitingClick=false
    var targetAngle:CGFloat=108
    var angle:CGFloat=108
    var nextBlink=2.0
    var nextLook=3.0
    var blinkIndex=0
    var index=0
    var clock=0.0
    var previous=0.0
    var rhythmIndex=0
    var showcaseSpace=false
    private let script:[(Zone,Double)] = [
        (.qw,0.21),(.op,0.16),(.asRow,0.15),(.lRow,0.14),(.zc,0.23),(.space,0.56),
        (.rt,0.18),(.hj,0.14),(.fg,0.18),(.slash,0.19),(.enter,0.44),
        (.yu,0.14),(.asRow,0.16),(.op,0.15),(.zc,0.16),(.nm,0.22),(.erase,0.78),
        (.vb,0.24),(.arrows,0.19),(.fg,0.13),(.enter,2.95)
    ]
    mutating func set(_ m:Mode,at now:Double) {
        let target=targetAngle,actual=angle
        self=Pilot()
        angle=actual;targetAngle=target
        director.reset(now)
        mode=m;clock=now+0.38;previous=now;nextBlink=now+1.60;nextLook=now+1.2
    }
    mutating func tap(_ z:Zone, _ now:Double, manual:Bool=false,scripted:Bool=false,hits:Int=1) {
        if (mode.observes && !readyForInput) || mode == .rest || director.dragged {return}
        intent=VideoPointer()
        director.glanceAtPointer = -100
        if !scripted && (mode.observes || manual) {director.typed(z,now,known:mode == .live || mode == .trial,hits:hits)}
        if manual {clock=now+1.6;showcaseSpace=false}
        let period:Double
        if scripted {period=0.158} else {switch mode {
        case .trial: period=now-lastHit<0.17 ? 0.22:0.43
        case .demo: period=0.29
        case .slow: period=0.85
        case .rest: period=0.35
        default: period=now-lastHit<0.18 ? 0.153:0.245
        }}
        if z.side == .far {farStrike.hit(z,now,period:period)}
        else {
            let last=padLevel>0.01 ? Reach.touch(pad.x,pad.y,0,padLevel):nil
            nearStrike.hit(z,now,period:period,from:last)
            padLevel=0
        }
        lastHit=now;recent=z;lastMove = -100;lastClick = -100;waitingClick=false
    }
    mutating func plainTap(_ now:Double,hits:Int=1) {
        let s:[Zone]=[.asRow,.hj,.rt,.lRow,.qw,.nm,.fg,.yu,.zc,.op]
        let z=s[rhythmIndex%s.count];rhythmIndex+=1;tap(z,now,manual:true,hits:hits)
    }
    // Finish one short flourish if typing stops just as the reaction starts.
    // These are pose changes only. Never enqueue input or extend the reaction.
    private var lastAccent = -100.0
    private var accentOnFarSide=false
    private mutating func finishDrum(_ t:Double) {
        guard (mode.observes || mode == .trial),readyForInput,director.finishBurst,
              director.current==nil,!director.dragged,!director.previewing,
              director.lastInteraction==director.lastKey,t-director.lastKey>0.21,
              t-director.burst<0.65,t-lastAccent>=0.102 else{return}
        if lastAccent<director.burst {accentOnFarSide=recent?.side == .near}
        else {accentOnFarSide.toggle()}
        if accentOnFarSide {farStrike.hit(.rt,t,period:0.153)}
        else {nearStrike.hit(.hj,t,period:0.153)}
        lastAccent=t
    }
    mutating func clearPointer() {
        intent=VideoPointer()
        lastMove = -100;lastClick = -100;waitingClick=false
        director.glanceAtPointer = -100
        director.forgetHover()
    }
    mutating func mouse(_ location:CGPoint,_ now:Double,clicked:Bool=false,travel:CGFloat?=nil) {
        guard mode != .rest && !director.dragged && readyForInput else{return}
        let distance=travel ?? hypot(location.x-pointer.x,location.y-pointer.y)*600
        pointer=location
        if mode.observes && director.scene == .video && !clicked && now-lastMove>0.45 {
            if !intent.accepts(distance,at:now) {
                director.pointerSpot=location
                director.glanceAtPointer=now
                return
            }
        } else {intent=VideoPointer()}
        director.glanceAtPointer = -100
        if mode.observes {director.interrupt(now,typing:false)}
        padAim=location
        lastMove=now
        if clicked {
            director.forgetHover()
            if padLevel>0.74 {lastClick=now}
            else {waitingClick=true}
        }
    }
    mutating func runDemo(_ t:Double) {
        let slow=mode == .slow
        let pace=slow ? 3.4:1
        if t>=clock {
            let (z,delay)=script[index]
            tap(z,t)
            clock=t+delay*pace
            index=(index+1)%script.count
            showcaseSpace=index==0
        } else if showcaseSpace {
            let u=(t-lastHit)/pace
            if u>0.36 && u<2.35 {
                mouse(pt(0.86*sin((u-0.65)*3.9),0.87*cos((u-0.3)*4.8)),t)
                if (u>1.14 && u<1.19) || (u>1.78 && u<1.81) { lastClick=t }
            }
        }
    }
    mutating func eyes(_ t:Double,_ dt:Double,_ force:CGFloat) -> Expression {
        if t>=nextLook {
            let choices=[pt(-0.24,-0.22),pt(0.45,-0.36),pt(0.02,0.07),pt(0.2,-0.05),pt(0.04,-0.62)]
            gazeTarget=choices[blinkIndex%choices.count]
            nextLook=t+Double.random(in:1.25...3.6)
        }
        if t-lastHit>0.62 {recent=nil}
        var wanted=gazeTarget
        if t-lastMove<1.5 {
            wanted=pt(pointer.x*0.81,0.51*pointer.y-0.37)
        } else if let zone=recent,t-lastHit<0.62 {
            let k=zone.landing.point
            wanted=pt(clamp((k.x-575)/226,-0.66,0.63),clamp((k.y-780)/255,-0.68,0.27))
        }
        gaze=pointLerp(gaze,wanted,1-exp(-dt*16))
        let blinkTime=(t-nextBlink)/(mode == .slow ? 1.5:1)
        var shut:CGFloat=0
        if blinkTime>=0 {
            let linger=mode.observes && director.scene == .quiet && director.current==nil &&
                t-director.since>12 && blinkIndex%5==2 && !director.dragged
            if linger && blinkTime<0.59 {
                shut=ease(blinkTime/0.143)*(1-ease((blinkTime-0.32)/0.27))
            } else if blinkTime<0.22 {shut=ease(blinkTime/0.073)*(1-ease((blinkTime-0.104)/0.112))}
            else {
                blinkIndex+=1
                nextBlink=t+(blinkIndex%6==4 ? 0.168:Double.random(in:2.2...5.1))
            }
        }
        let drowse=ease((61-angle)/16)
        let breath=sin(t*1.66)+0.19*sin(t*3.32)
        let down = 2.3*breath+3.0*force+shut*1.4+6.5*drowse
        var f=Expression(look:gaze,shut:max(drowse,shut),y:down,x:2*gaze.x+0.8*breath,
                         nod:gaze.x*0.011+0.0048*breath-0.012*force-0.057*drowse)
        // Concentrate for a phrase rather than twitching an eyelid on each key.
        if angle<72 || director.current != nil || director.previewing || director.inBed || director.dragged {
            concentration=0;focusedMouth=false
        } else {
            let active=t-lastHit<0.26
            concentration=mix(concentration,active ? 1:0,1-exp(-dt*(active ? 5:3.6)))
            if concentration<0.003 {concentration=0}
            if concentration>0.997 {concentration=1}
            // One isolated key should not swap the mouth twice. Enter on
            // a phrase and hold through the short gaps between words.
            focusedMouth=concentration>(focusedMouth ? 0.34:0.84)
            f.features.heavy=0.19*ease((concentration-0.36)/0.64)
            if focusedMouth {f.features.drawing = .lips(.blank)}
            f.nod-=0.011*concentration
        }
        return f
    }
    mutating func step(_ t:Double) -> ActionState {
        let dt=max(0.0005,min(0.075,t-previous))
        previous=t
        // A paused pet keeps the same hinge and a settled pose without a timer.
        if mode == .rest {
            var frame=ActionState()
            frame.still=true
            frame.fold=Fold(degrees:angle)
            frame.face.shut=ease((61-angle)/16)
            frame.face.y=6.5*frame.face.shut
            return frame
        }
        let pace:CGFloat=(38...81).contains(angle) ? 105:248
        angle+=clamp((targetAngle-angle)*(1-exp(-dt*18)),-dt*pace,dt*pace)
        if abs(targetAngle-angle)<0.08 {angle=targetAngle}
        if (mode == .demo || mode == .slow || (mode == .trial && previewTyping)) && !director.dragged && angle>=75 && targetAngle>=75 {runDemo(t)}
        if var demo=director.preview,demo.action == .drum {
            let age=t-demo.start-0.18
            if age>=0 && age<2.14 && age>=Double(demo.next)*0.087 {
                let taps:[Zone]=[.rt,.op,.qw,.hj,.fg,.yu,.zc,.lRow,.space,.enter]
                tap(taps[demo.next%taps.count],t,scripted:true)
                demo.next+=1;director.preview=demo
            }
        }
        if angle<72 {
            nearStrike=Strike(.near);farStrike=Strike(.far)
            padLevel=0;lastMove = -100;lastHit = -100;lastClick = -100;waitingClick=false
        }
        finishDrum(t)
        let fast=mode.observes
        let l=farStrike.sample(t,fast:fast)
        let r=nearStrike.sample(t,fast:fast)
        var state=ActionState()
        state.fold=Fold(degrees:angle)
        state.light=0.05+0.86*ease((1-cos(2*Double.pi*t/5))*0.5)
        let wants=r==nil && t-lastMove<0.67 && t-lastHit>0.08 && angle>60
        let rate:CGFloat=mode == .slow ? 2.2:5.6
        padLevel=clamp(padLevel+(wants ? 1:-1)*dt*rate)
        pad=pointLerp(pad,padAim,1-exp(-dt*17))
        if waitingClick && padLevel>0.79 {lastClick=t;waitingClick=false}
        if !wants {waitingClick=false}
        let press=clamp(1-abs((t-lastClick-0.066)/0.094))
        if let x=l {state.far=x}
        if let x=r {state.near=x}
        else if padLevel>0 {state.near=Reach.touch(pad.x,pad.y,press,padLevel)}
        // Keep contact fingers anchored. Give clearance to the wrist in transit.
        let separation=state.near.world(nearTips[0])-state.far.world(farTips[3])
        let distance=hypot(separation.x,separation.y)
        if distance<35 {
            state.near.stamp=0;state.far.stamp=0
            let gap=35-distance
            let nearYield=pow(1.02-state.near.strike,2)
            let farYield=pow(1.02-state.far.strike,2)
            let total=nearYield+farYield
            let push=(distance>0.001 ? separation*(1/distance):pt(1,0))*gap
            state.near.travel=state.near.travel+push*(nearYield/total)
            state.far.travel=state.far.travel-push*(farYield/total)
        }
        let impulse=max(state.far.strike,state.near.strike)
        state.face=eyes(t,dt,impulse)
        state.moving=l != nil || r != nil || wants || padLevel>0 || (state.face.shut>0.01 && state.face.shut<0.99) || angle != targetAngle
        director.direct(&state,t,dt,auto:mode.observes)
        return state
    }
    mutating func changePreview(_ action:PreviewAction?,typing:Bool,at now:Double) {
        guard mode == .trial else{return}
        if previewTyping || director.previewing || typing || action != nil {
            index=0;clock=now+0.10;showcaseSpace=false
            nearStrike=Strike(.near);farStrike=Strike(.far)
            clearPointer();padLevel=0;recent=nil;lastHit = -100
            concentration=0;focusedMouth=false
            director.cancelPreview(now)
            director.endTyping()
            director.current=nil
        }
        previewTyping=typing
        if let action=action {show(action,now)}
    }
    mutating func show(_ demo:PreviewAction,_ t:Double) {
        nearStrike=Strike(.near);farStrike=Strike(.far)
        waitingClick=false;lastMove = -100;lastHit = -100;padLevel=0
        director.preview(demo,t);nextBlink=t+3.36
    }
}
