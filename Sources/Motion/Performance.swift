import CoreGraphics
import Foundation

private func pulse(_ s:Double,at start:Double,width:Double)->Double {
    let u=(s-start)/width
    guard u>0 && u<1 else{return 0}
    return u<0.38 ? ease(u/0.38):1-ease((u-0.38)/0.62)
}
private func friction(_ g:CGFloat,_ v:CGFloat,_ dt:CGFloat,_ target:CGFloat)->CGFloat {
    (v+(target-g)*dt*175)*exp(-dt*12.4)
}
extension Director {
    mutating func direct(_ state:inout ActionState,_ t:Double,_ dt:Double,auto:Bool) {
        let open=state.fold.degrees>=72
        process(t,allowAuto:auto,open:open)
        if !open {return}
        var f=state.face
        var goal=Stance.keys
        var accent:CGFloat=0, shoulderDrop:CGFloat=0
        let typing=t-lastKey<0.45 || finishBurst
        let free=t-lastInteraction>=3
        let isPreview=preview != nil
        let running=preview?.cue ?? current
        let beat=running?.beat
        let strength=running?.weight(t) ?? 0
        let elapsed=max(0,t-(running?.started ?? t))
        let wobble=sin(t*2.2)
        var attention:CGFloat=0
        func look(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat){
            f.look=pointLerp(f.look,pt(x,y),clamp(a))
        }
        func duck(_ level:CGFloat) {
            f.y+=level*14;f.x-=level*6;f.nod-=level*0.063
        }
        if t-lastTurn<0.72 && t-lastKey>0.37 && !dragged {
            look(hoverSpot.x*1.8-0.65,0.4-1.25*hoverSpot.y,ease((0.72-t+lastTurn)/0.45))
        }
        if scene == .video && (free || isPreview) {
            goal = .crossed
            let age=max(0,t-mediaSince)
            let k=ease(age/0.48)
            look(0.34,-0.50,k)
            if running==nil && t-glanceAtPointer<0.72 {
                let glance=0.63*ease((0.72-(t-glanceAtPointer))/0.48)
                look(pointerSpot.x*0.77,0.42*pointerSpot.y-0.31,glance)
            }
            f.x+=k*2.8*wobble;f.y-=k*2.9
            f.nod+=0.015*k
            if running==nil {
                let cycle=age.truncatingRemainder(dividingBy:11.7)
                duck(0.29*pulse(cycle,at:4.1,width:1.35))
            }
            accent=0.36*wobble
        }
        if scene == .music && !dragged && !finishBurst {
            let age=max(0,t-mediaSince)
            let a=age.truncatingRemainder(dividingBy:9.65)
            func rhythm(_ moment:Double)->CGFloat {
                let beats:[Double]=[0.12,0.98,1.83,4.07,4.94,7.1,8.0]
                var value=0.0
                for (i,b) in beats.enumerated() {
                    if moment<b {break}
                    value+=pulse(moment,at:b,width:i==2 ? 0.82:0.77)*(i%3==0 ? 1:0.74)
                }
                return value
            }
            let h=rhythm(a)
            let weight=(typing ? 0.36:1.0)*(running==nil ? 1:0.32)
            let level=(h*0.96-0.165)*weight*ease(age/0.29)
            duck(level)
            // The shoulder follows the jaw a fraction of a beat later.
            let shoulder=rhythm(a-0.092)*weight
            accent=shoulder*0.84
            if !typing {shoulderDrop=3.8*shoulder}
            if !typing && free && running==nil {
                let smile=pulse(a,at:4.05,width:1.87)
                f.shut=max(f.shut,smile)
                f.features.smile=0.33*smile
                if a<2.73 || a>6.9 {attention=max(attention,0.48)}
            }
        }
        if inBed || beat == .nap {
            let k=inBed ? ease((t-since-(night ? 113:180))/1.1):strength
            if k>0.05 {goal = .crossed}
            f.shut=max(f.shut,k)
            duck(k*(2.35+0.22*sin(t*1.79)))
            f.x-=k*12
            f.features.purse=k*0.72
            f.features.gap=k*(0.20+sin(t*1.79)*0.15)
            accent=0.54*sin(t*1.79)
        }
        if let cue=running, t>=cue.started && t<cue.ageEnd {
            let w=strength,s=elapsed
            let arc=sin(.pi*cue.phase(t))
            let useHands=cue.ageEnd-t>0.20
            attention=1
            switch cue.beat {
            case .agree:
                look(0.22,-0.67,w)
                let dip=pulse(s,at:0.19,width:0.46)
                let rebound=pulse(s,at:0.58,width:0.37)
                duck(1.74*dip-0.36*rebound+0.22*pulse(s,at:0.89,width:0.37))
                f.shut=max(f.shut,pulse(s,at:0.22,width:0.40))
                f.features.smile=w*(0.19+0.44*rebound)
                accent=0.84*pulse(s,at:0.29,width:0.59)
            case .grin:
                let chuckle=pow(abs(sin(s*8)),3)
                f.shut=max(f.shut,w);f.features.squint=w
                f.features.smile=0.86*w;f.features.blush=w
                f.features.gap=0.13*chuckle*w
                duck(0.40*chuckle*w);accent=chuckle*w
            case .laugh:
                if useHands {goal = .belly}
                // Keep the hands on the chest. The full-body cel only
                // takes over once they have finished uncrossing.
                let release=ease((s-2.60)/0.23)
                look(-0.31,-0.44,w)
                f.features.startled=w*(1-release)
                f.features.smile=0.72*w*release
                f.features.blush=w*release
                duck(-0.45*w+0.79*release*w)
            case .doubt,.stare:
                let glare=cue.beat == .stare
                if glare && s>0.26 && s<1.71 {f.bearing = .front}
                look(glare ? 0.06:0.97,glare ? -0.04:0.45,w)
                f.features.heavy=w*(glare ? 0.76:1.0)
                f.features.stern = (glare ? 0.24:-0.12)*w
                f.features.smile = -0.21*w;f.features.crooked=0.38*w
                f.nod+=w*(glare ? 0.009:0.052)
                f.x+=10*w;f.y-=w*5
            case .surprise,.charging:
                let up=pulse(s,at:0,width:0.64)
                f.y-=12*up;f.nod+=w*0.045
                f.features.startled=w;look(0.50,-0.59,w)
                f.features.purse=w;f.features.gap=w*0.78
                if cue.beat == .charging {f.features.smile=w;f.features.purse=w*(1-arc)}
            case .think:
                if useHands {goal = .chin}
                let pondering=ease((s-0.28)/0.32)*(1-ease((s-2.12)/0.095))
                let aha=ease((s-2.13)/0.08)*(1-ease((s-2.64)/0.26))
                let side=sin((s-0.32)*3.8)
                look(0.29+0.55*side*pondering,0.36*pondering-0.71*aha,w)
                f.features.heavy=0.82*pondering
                f.features.stern=0.64*pondering
                f.features.startled=aha
                f.shut=max(f.shut,pulse(s,at:1.28,width:0.21))
                duck(0.77*pondering-0.46*aha)
                f.nod+=0.034*side*pondering;f.x+=6*side*pondering
                f.features.crooked=0.28*pondering
            case .hum:
                if useHands {goal = .headphone}
                let note=pow(0.5+0.5*cos(7.28*s),1.4)
                f.shut=max(f.shut,w)
                f.features.purse=0.94*w;f.features.smile=w*0.20
                f.features.gap=(0.14+0.47*note)*w;f.features.blush=w*0.55
                duck(w*0.76*(note-0.34));accent=w*note
            case .adjust,.turnEar,.mute,.wake:
                if useHands {goal = .headphone}
                let release=pulse(s,at:0.40,width:cue.beat == .wake ? 1.94:1.33)
                f.earRelease=release*(cue.beat == .turnEar ? 1:0.51)
                look(0.88,-0.67,w)
                f.shut=max(f.shut,cue.beat == .wake ? 1-ease(s*1.3):pulse(s,at:0.48,width:0.55))
                f.features.purse=0.67*w;f.features.gap=0.24*w
                if cue.beat == .wake {f.features.smile=0.5*w}
                f.x-=w*6;f.nod+=0.026*w;accent=release
            case .louder:
                if useHands {goal = .bothEars}
                f.shut=max(f.shut,w);f.features.squint=w
                f.features.smile = -w;f.features.gap=0.3*w
                duck(w*(0.58+0.11*sin(28*s)))
            case .tapPad:
                if t-lastKey>0.5 {
                    let tap=pow(abs(sin(s*6.2)),3.0)
                    var touch=Reach.touch(-0.6,0.82,tap,w)
                    touch.height+=w*(1-tap)*10;touch.stamp=0
                    state.near=touch
                }
            case .brush:
                look(0.17,-0.24-0.70*ease(s/0.34),w);duck(-0.23*w)
            case .glance:
                // Lead with the eyes, hold an unambiguous one-eyed profile,
                // then catch the viewer looking back before returning to work.
                switch s {
                case 0.18..<0.26,0.92..<1.01: f.bearing = .threeQuarter
                case 0.26..<0.92: f.bearing = .profile
                case 1.11..<1.78: f.bearing = .front
                default: break
                }
                let left=ease(s/0.13)*(1-ease((s-0.80)/0.20))
                let faceViewer=ease((s-0.96)/0.18)*(1-ease((s-1.7)/0.23))
                look(-0.90*left+0.70*pulse(s,at:0.87,width:0.34),-0.54*left-0.13*faceViewer,clamp(w*2.5))
                f.shut=0
                f.features.startled=0.64*faceViewer
                f.x-=left*8;f.x+=faceViewer*5
                f.y-=left*6+faceViewer*4
                f.nod+=0.032*pulse(s,at:0.88,width:0.37)
            case .delete:
                look(0.95,-0.95,w)
                f.nod+=0.06*w;f.x+=6*w
                f.features.heavy=0.64*w
                f.features.crooked=w;f.features.smile = -0.6*w
            case .yawn:
                f.shut=max(f.shut,w)
                duck(-0.74*w);f.features.purse=w*0.87;f.features.gap=w*arc
            case .stretch,.pluggedFull:
                if useHands {goal = .bothEars}
                duck(-w*0.72);f.shut=max(f.shut,w);f.features.squint=w
                f.features.smile=w;f.features.gap=w*0.50;accent=w
            case .pat:
                f.shut=max(f.shut,w);f.features.smile=w
                f.features.blush=w;f.x+=w*12*sin(6.8*s)
                duck(0.77*w);f.nod+=w*0.035*sin(6*s)
            case .tickle,.guardBelly:
                if cue.beat == .guardBelly && useHands {goal = .belly}
                look(0.83,0.97,w)
                let kick=pow(abs(sin(s*9.5)),2)
                duck(w*(1.21+kick*0.32))
                f.features.blush=w;f.features.gap=0.41*w;f.features.purse=w*0.7
                f.shut=max(f.shut,kick*w*0.68);accent=w*(kick-0.6)*2
            case .lookLamp:
                look(-0.97,0.40,w);duck(1.1*w);f.x-=11*w;f.features.startled=w*0.42
            case .dizzy:
                f.look=pt(cos(s*10)*w,sin(s*10)*w)
                f.features.startled=w;f.features.purse=w;f.features.gap=0.53*w
                f.nod+=0.079*w*sin(s*11);f.x+=11*w*cos(s*11)
            case .wrist:
                var r=state.near
                r.height+=36*w;r.angle+=0.18*w*sin(s*18);r.stamp=0
                r.travel=r.travel+pt(39*w,0)
                state.near=r
                f.features.heavy=w*0.78;f.features.purse=0.89*w;f.features.gap=0.43*w
                duck(0.61*w)
            case .powerLow,.powerCritical:
                f.features.heavy=0.78*w;duck(w*1.32);f.features.smile = -0.86*w
                if cue.beat == .powerCritical {
                    if useHands {goal = .crossed}
                    f.shut=max(f.shut,w);duck(w*1.08)
                }
            case .nap,.hurry,.dragged:break
            }
        }
        let fastPreview=beat == .hurry
        if (typing && !dragged) || fastPreview {
            let effort=fastPreview ? strength:(finishBurst ? ease((t-burst)/0.20)*ease((2.18-t+burst)/0.24)*ease((pauseLimit-t+lastKey)/0.16):0)
            let focus=fastPreview ? strength:clamp((CGFloat(inputTimes.count)-6)/12)*ease((0.46-t+lastKey)/0.25)
            f.features.heavy=max(f.features.heavy,0.71*effort)
            f.features.stern=effort
            f.features.smile = -0.98*effort
            let age=fastPreview ? elapsed:t-burst
            f.features.grit=effort*ease((age-0.21)/0.26)
            f.features.blush=0.68*effort
            f.nod-=effort*0.038
            f.x-=effort*9
            f.features.crooked=0.12*effort
            f.x-=focus*9;f.y+=focus*6
            if t-wasInterrupted<1.1 {look(0.8,-0.67,pulse(t-wasInterrupted,at:0.08,width:0.82)*0.58)}
            if effort>0.01 || t-lastReturn<0.24 {
                func strike(_ r:inout Reach) {
                    guard let z=r.active else{return}
                    let emph=max(effort,z == .enter && t-lastReturn<0.24 ? 0.51:0)
                    if emph<=0{return}
                    let drum=fastPreview ? elapsed:t-burst
                    let big=pulse(drum,at:0.68,width:0.32)+pulse(drum,at:1.73,width:0.35)
                    r.emphasize(emph,accent:big)
                }
                strike(&state.near);strike(&state.far)
                let impact=max(state.near.strike,state.far.strike)*effort
                f.nod-=0.035*impact;f.y+=9*impact
                shoulderDrop=5.8*impact
            }
        }
        let previewDrag=beat == .dragged && strength>0.03
        if dragged || previewDrag {
            goal = .lifted
            if previewDrag {swingTarget=sin(7*elapsed)}
            else if t-dragTime>0.08 {swingTarget=0}
            let grip=previewDrag ? strength:ease((t-grabbed)/0.21)
            f.features.startled=grip;f.features.purse=grip;f.features.gap=grip*0.69
            f.features.smile=0
            f.shut=0
            f.look=pt(swing,0.64);f.y-=6*grip;attention=1
        }
        if !dragged && !previewDrag {swingTarget=0}
        if abs(swing)>0.001 || abs(springVelocity)>0.01 || abs(swingTarget)>0.001 {
            springVelocity=friction(swing,springVelocity,dt,swingTarget)
            swing=clamp(swing+springVelocity*dt,-1,1)
        } else {swing=0;springVelocity=0}
        var motion=posture(goal,t,dt,dragging:dragged)
        if motion.pose == .lifted {
            motion.hang=motion.progress;motion.angle=0.052*swing*motion.hang
            accent=swing;f.x-=6*swing
        }
        let land=t-released
        if land>=0 && land<0.52 {
            motion.squash=sin(land*19.0)*exp(-land*6.4)*1.12
            f.y+=12*motion.squash;attention=1
        }
        motion.loweringToLaugh=beat == .laugh && motion.chestMix != nil
        motion.accent=accent
        motion.shoulder=motion.pose == .keys ? shoulderDrop:0
        // The near shell can move away from the ear only when the palm arrives.
        f.earRelease*=motion.peak
        if beat == .laugh && motion.pose == .belly && motion.peak>=1 {
            state.laugh=LaughSample.sample(elapsed)
        }
        state.acting=motion
        state.light=max(state.light,pulse(t-lastLight,at:0,width:0.59))
        if t-lastLight>=0 && t-lastLight<0.58 {state.light=pulse(t-lastLight,at:0,width:0.58)}
        f.y=clamp(f.y,-15,51);f.nod=clamp(f.nod,-0.173,0.094)
        if t-resetHead<0.20 {
            let a=ease((t-resetHead)/0.20),before=restingHead
            f.look=pointLerp(before.look,f.look,a)
            f.y=mix(before.y,f.y,a);f.x=mix(before.x,f.x,a)
            f.nod=mix(before.nod,f.nod,a);f.shut=mix(before.shut,f.shut,a)
            for key in [\Features.heavy,\.stern,\.startled,\.blush,\.gap,\.smile,\.purse,\.crooked,\.squint,\.grit] {
                f.features[keyPath:key]=mix(before.features[keyPath:key],f.features[keyPath:key],a)
            }
        }
        lastFace=f;state.face=f
        state.moving=state.moving || (progress>0 && progress<1) || attention>0 || finishBurst || dragged || t-resetHead<0.20
    }
}
