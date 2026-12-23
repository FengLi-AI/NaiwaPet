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
                if smile>0.78 {f.features.drawing = .pose(.fond)}
                if a<2.73 || a>6.9 {attention=max(attention,0.48)}
            }
        }
        if inBed || beat == .nap {
            let k=inBed ? ease((t-since-(night ? 113:180))/1.1):strength
            if k>0.05 {goal = .crossed}
            f.shut=max(f.shut,k)
            duck(k*(2.35+0.22*sin(t*1.79)))
            f.x-=k*12
            if k>0.6 {f.features.drawing = .lips(sin(t*1.79)>0.37 ? .hum:.fond)}
            accent=0.54*sin(t*1.79)
        }
        if let cue=running, t>=cue.started && t<cue.ageEnd {
            let w=strength,s=elapsed
            func hold(_ a:Double,_ b:Double,_ c:Double,_ d:Double)->CGFloat {
                ease((s-a)/(b-a))*ease((d-s)/(d-c))
            }
            let useHands=cue.ageEnd-t>0.20
            attention=1
            switch cue.beat {
            case .agree:
                look(0.22,-0.67,w)
                let dip=pulse(s,at:0.19,width:0.46)
                let rebound=pulse(s,at:0.58,width:0.37)
                duck(1.74*dip-0.36*rebound+0.22*pulse(s,at:0.89,width:0.37))
                f.shut=max(f.shut,pulse(s,at:0.22,width:0.40))
                if s>0.4 && s<1.27 {f.features.drawing = .lips(.secret)}
                accent=0.84*pulse(s,at:0.29,width:0.59)
            case .grin:
                // A glance, a held breath, two increasingly leaky attempts
                // to swallow the laugh. Only the second one shows teeth.
                let first=pulse(s,at:0.33,width:0.45)
                let second=pulse(s,at:0.86,width:0.57)
                let after=pulse(s,at:1.36,width:0.39)
                look(0.86,-0.38,hold(0.01,0.13,0.25,0.45))
                switch s {
                case 0.14..<0.31,1.73..<1.92:f.features.drawing = .lips(.secret)
                case 0.31..<0.49,0.66..<0.89,1.52..<1.73:f.features.drawing = .pose(.fill)
                case 0.49..<0.66,0.89..<1.15,1.34..<1.52:f.features.drawing = .pose(.puff)
                case 1.15..<1.34:f.features.drawing = .pose(.snicker)
                default:break
                }
                duck(0.52*first+0.77*second+0.32*after-0.15*w)
                accent=pulse(s,at:0.41,width:0.43)+pulse(s,at:0.94,width:0.57)+0.42*after
            case .laugh:
                if useHands {goal = .belly}
                // The full-body cel starts after the arms uncross.
                let release=ease((s-2.60)/0.23)
                look(-0.31,-0.44,w)
                f.features.startled=w*(1-release)
                if s>0.18 && s<0.48 {f.features.drawing = .lips(.secret)}
                if s>2.52 && s<2.95 {f.features.drawing = .lips(.fond)}
                duck(-0.45*w+0.79*release*w)
            case .doubt:
                let glance=hold(0.015,0.13,1.35,1.59)
                let settle=hold(0.17,0.47,1.17,1.54)
                look(1,-0.38,glance)
                f.shut*=1-glance
                switch s {
                case 0.11..<0.26,1.39..<1.49:f.features.drawing = .pose(.peek)
                case 0.26..<0.47,1.23..<1.39:f.features.drawing = .pose(.sink)
                case 0.47..<1.23:f.features.drawing = .pose(.dismiss)
                default:break
                }
                f.nod+=0.043*settle;f.x+=9*settle;f.y-=4*settle
            case .stare:
                let turn=hold(0.15,0.47,1.67,2.01)
                let pause=hold(0.58,0.82,1.46,1.64)
                let corner=pulse(s,at:0.86,width:0.83)
                switch s {
                case 0.23..<0.32,1.76..<1.86: f.bearing = .toward
                case 0.32..<0.42,1.66..<1.76: f.bearing = .half
                case 0.42..<1.66: f.bearing = .front
                default:break
                }
                look(0.79*(1-turn),-0.69+0.67*turn,clamp(2.2*w))
                f.shut*=1-turn
                f.features.heavy=0.69*pause
                f.features.lidBias=0.073*pause
                f.nod+=0.017*corner;f.x+=turn*5;f.y-=turn*6
                duck(0.31*pulse(s,at:1.61,width:0.37))
                shoulderDrop=2.4*pulse(s,at:1.70,width:0.34)
            case .surprise,.charging:
                // Brief downward anticipation. The eyes snap open just
                // before the head recoils, then stay fixed for a beat.
                let up=pulse(s,at:0.105,width:0.53)
                let pinch=hold(0,0.07,0.11,0.17)
                f.y+=5*pinch-13*up;f.nod+=w*0.045
                f.shut=0
                look(-0.15,0.17,w)
                switch s {
                case 0.043..<0.17:f.features.drawing = .pose(.pinch)
                case 0.17..<0.37:f.features.drawing = .pose(.snap)
                case 0.37..<0.84:f.features.drawing = .pose(.freeze)
                case 0.84..<1.064:f.features.drawing = .pose(.settle)
                case 1.064..<1.82 where cue.beat == .charging:f.features.drawing = .lips(.secret)
                default:break
                }
            case .think:
                if useHands {goal = .chin}
                let pondering=hold(0.28,0.60,2.12,2.215)
                let aha=hold(2.13,2.21,2.64,2.90)
                let side=0.80-1.35*ease((s-1.26)/0.21)
                let settle=hold(0.46,0.88,2.04,2.26)
                look(0.22+0.74*side*pondering,-0.42*pondering-0.71*aha,w)
                f.features.heavy=0.62*pondering
                f.features.lidBias=0.049*settle
                f.features.startled=aha
                f.shut=max(f.shut,pulse(s,at:1.28,width:0.21))
                duck(0.77*settle-0.46*aha)
                f.nod+=0.036*settle;f.x+=7*settle
                if s>0.60 && s<2.15 {f.features.drawing = .lips(.aside)}
                if aha>0.3 {f.features.drawing = .lips(.hum)}
            case .hum:
                if useHands {goal = .headphone}
                // A longer vowel has an open middle. Short or quiet notes
                // use the smaller opening. The nod trails the sung vowel.
                func notes(_ t:Double)->CGFloat {
                    pulse(t,at:0.18,width:0.78)+0.67*pulse(t,at:0.90,width:0.54)
                        + pulse(t,at:1.52,width:1.06)+0.66*pulse(t,at:2.79,width:0.56)
                        + 0.92*pulse(t,at:3.31,width:1.04)
                }
                let note=notes(s),singing=hold(0.18,0.45,4.11,4.41)
                f.shut=max(f.shut,singing)
                if singing>0.76 {
                    f.features.drawing = .pose(note>0.74 ? .song:(note>0.17 ? .hum:.fond))
                } else if singing>0.1 {f.features.drawing = .lips(.fond)}
                duck(w*0.8*(notes(s-0.10)-0.31))
                f.nod+=w*0.019*sin(3.2*s);accent=w*notes(s-0.18)
            case .adjust,.turnEar,.mute,.wake:
                if useHands {goal = .headphone}
                let release=pulse(s,at:0.40,width:cue.beat == .wake ? 1.94:1.33)
                f.earRelease=release*(cue.beat == .turnEar ? 1:0.51)
                look(0.88,-0.67,w)
                if cue.beat == .wake {
                    f.shut=max(f.shut,1-ease(s*1.3))
                    f.features.heavy=0.52*hold(0.46,0.77,1.31,1.82)
                    if s<1.46 {f.features.drawing = .lips(.hum)}
                } else {
                    f.shut=max(f.shut,pulse(s,at:0.48,width:0.36))
                    if s>=0.42 && s<1.62 {f.features.drawing = .lips(cue.beat == .mute ? .alert:.blank)}
                }
                f.x-=w*6;f.nod+=0.026*w;accent=release
            case .louder:
                if useHands {goal = .bothEars}
                let flinch=pulse(s,at:0.02,width:0.25)
                let pressure=hold(0.10,0.28,1.04,1.47)
                f.shut=0
                switch s {
                case 0.035..<0.17:f.features.drawing = .pose(.alert)
                case 0.17..<0.42,0.69..<1.26:f.features.drawing = .pose(.muffle)
                case 0.42..<0.69:f.features.drawing = .pose(.wince)
                case 1.26..<1.54:
                    f.features.heavy=0.61*pressure;f.features.drawing = .lips(.alert)
                default:break
                }
                duck(pressure*(0.68+0.12*sin(28*s))-0.41*flinch)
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
                // Follow the pointer with the eyes, check the side, then catch
                // the viewer. Keep even the shortest drawn pose visible at 16 Hz.
                switch s {
                case 0.16..<0.26,0.79..<0.88: f.bearing = .threeQuarter
                case 0.26..<0.79: f.bearing = .profile
                case 0.97..<1.06,1.77..<1.86: f.bearing = .toward
                case 1.06..<1.15,1.68..<1.77: f.bearing = .half
                case 1.15..<1.68: f.bearing = .front
                default:break
                }
                let left=hold(0,0.13,0.66,0.84)
                let toSide=hold(0.08,0.32,0.71,0.94)
                let toViewer=hold(0.89,1.20,1.61,1.92)
                look(-0.92*left+0.87*pulse(s,at:0.69,width:0.43),-0.58*left-0.11*toViewer,clamp(w*2.5))
                f.shut=0.69*pulse(s,at:0.85,width:0.16)
                f.x+=5*toViewer-6*toSide;f.y-=5*toSide+6*toViewer
                f.nod+=0.019*toSide+0.023*pulse(s,at:0.81,width:0.34)
                shoulderDrop=2.6*pulse(s,at:0.23,width:0.42)+3.1*pulse(s,at:0.98,width:0.52)
            case .delete:
                look(0.99,-0.46,w)
                f.nod+=0.06*w;f.x+=6*w
                f.features.heavy=0.66*w;f.features.lidBias = -0.081*w
                if s>0.15 && s<1.05 {f.features.drawing = .lips(.alert)}
            case .yawn:
                f.shut=max(f.shut,w)
                duck(-0.74*w)
                switch s {
                case 0.20..<0.47,2.47..<2.72:f.features.drawing = .pose(.hum)
                case 0.47..<0.76,2.18..<2.47:f.features.drawing = .pose(.song)
                case 0.76..<2.18:f.features.drawing = .pose(.yawn)
                default:break
                }
            case .stretch,.pluggedFull:
                if useHands {goal = .bothEars}
                duck(-w*0.72);f.shut=max(f.shut,w)
                if w>0.74 {f.features.drawing = .pose(cue.beat == .stretch && s>0.96 && s<1.81 ? .song:.fond)}
                accent=w
            case .pat:
                look(0.58,-0.94,hold(0,0.14,0.39,0.64))
                let soften=hold(0.21,0.41,0.89,1.20)
                f.shut=soften
                if soften>0.86 {f.features.drawing = .pose(.fond)}
                else if s>0.25 && s<1.43 {f.features.drawing = .lips(.secret)}
                f.x+=w*12*sin(6.8*s)
                duck(0.77*w);f.nod+=w*0.035*sin(6*s)
            case .tickle,.guardBelly:
                if cue.beat == .guardBelly && useHands {goal = .belly}
                look(0.83,0.97,w)
                let kick=pow(abs(sin(s*9.5)),2)
                duck(w*(1.21+kick*0.32))
                switch s {
                case 0.08..<0.29:f.features.drawing = .pose(.alert)
                case 0.29..<0.53,0.85..<1.08:f.features.drawing = .pose(.fill)
                case 0.53..<0.85:f.features.drawing = .pose(.snicker)
                case 1.08..<1.78 where cue.beat == .guardBelly:f.features.drawing = .pose(.puff)
                default:break
                }
                accent=w*(kick-0.6)*2
            case .lookLamp:
                look(-0.97,0.40,w);duck(1.1*w);f.x-=11*w;f.features.startled=w*0.42
            case .dizzy:
                f.look=pt(cos(s*10)*w,sin(s*10)*w)
                f.features.startled=w
                if w>0.3 {f.features.drawing = .lips(.alert)}
                f.nod+=0.079*w*sin(s*11);f.x+=11*w*cos(s*11)
            case .wrist:
                var r=state.near
                r.height+=36*w;r.angle+=0.18*w*sin(s*18);r.stamp=0
                r.travel=r.travel+pt(39*w,0)
                state.near=r
                let drop=hold(0.16,0.49,1.08,1.45)
                f.features.heavy=0.65*drop
                look(-0.22,0.57,drop)
                switch s {
                case 0.25..<0.47,1.04..<1.31:f.features.drawing = .lips(.blank)
                case 0.47..<1.04:f.features.drawing = .pose(.sigh)
                default:break
                }
                duck(0.63*drop)
            case .powerLow,.powerCritical:
                f.features.heavy=0.69*w;duck(w*1.32)
                if w>0.4 {f.features.drawing = .lips(.alert)}
                if cue.beat == .powerCritical {
                    if useHands {goal = .crossed}
                    f.shut=max(f.shut,w);duck(w*1.08)
                    if w>0.74 {f.features=Features(drawing:.pose(.muffle))}
                }
            case .nap,.hurry,.dragged:break
            }
        }
        if running==nil && !dragged && !inBed && lastInteraction==lastKey {
            // A small release after Return. The wrist still lands on the key.
            let done=pulse(t-lastReturn,at:0.09,width:0.66)
            if done>0 && !finishBurst {
                if done>0.34 {f.features.drawing = .lips(.secret)}
                duck(-0.26*done)
                attention=max(attention,done)
            }
        }
        let fastPreview=beat == .hurry
        if (typing && !dragged) || fastPreview {
            let effort=fastPreview ? strength:(finishBurst ? ease((t-burst)/0.20)*ease((2.18-t+burst)/0.24)*ease((pauseLimit-t+lastKey)/0.16):0)
            let focus=fastPreview ? strength:clamp((CGFloat(inputTimes.count)-6)/12)*ease((0.46-t+lastKey)/0.25)
            let age=fastPreview ? elapsed:t-burst
            let strain=effort*ease((age-0.07)/0.17)
            // Relax the jaw before the last shoulder drop. The return to
            // glare must span a frame even on the 16 Hz display path.
            let release=ease((2.03-age)/0.20)
            let jaw=strain*ease((age-0.32)/0.25)*release
            let clampDown=1-0.47*pulse(age,at:1.05,width:0.34)
            if strain>0 {
                f.features.heavy=max(f.features.heavy,0.67*strain)
                f.features.stern=strain
                if f.features.stern>0.57 {
                    f.features.drawing = .pose(jaw*clampDown>0.68 ? .clench:.glare)
                }
                f.nod-=strain*0.038
                f.x-=strain*9
            }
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
            // Find the lifting hand before looking down at the drop.
            let age=previewDrag ? elapsed:t-grabbed
            let down=ease((age-0.32)/0.22)
            f.features=Features(startled:0.4*grip,drawing:grip>0.24 ? .lips(.alert):.original)
            if age>=0.10 && age<0.38 {f.features=Features(drawing:.pose(.upward))}
            f.shut=0
            look(0.35+0.63*swing,-1+1.68*down,grip)
            f.y-=grip*(8-4*down);attention=1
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
            for key in [\Features.heavy,\.stern,\.startled,\.lidBias] {
                f.features[keyPath:key]=mix(before.features[keyPath:key],f.features[keyPath:key],a)
            }
        }
        lastFace=f;state.face=f
        state.moving=state.moving || (progress>0 && progress<1) || attention>0 || finishBurst || dragged || t-resetHead<0.20
    }
}
