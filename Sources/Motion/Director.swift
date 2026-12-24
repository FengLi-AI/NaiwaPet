import Foundation
import CoreGraphics

enum PetPart {case head, belly, headphone, logo, other}

// All clocks use monotonic seconds. Input has precedence over autonomous
// movement. There is one active expression and never a backlog of gestures.
struct Director {
    var scene=MediaScene.quiet
    var mediaSince=0.0
    var since=0.0
    var nextIdle=Double.infinity
    var nextReaction=Double.infinity
    var nextListening=Double.infinity
    var lastReaction:Beat?
    var lastIdle:Beat?
    var recentLaugh = -120.0
    var lastScroll = -100.0
    var lastSwitch = -100.0
    var switchCount=0
    var reactCount=0
    var current:Cue?
    var preview:PreviewRun?
    var previewing:Bool {preview != nil}
    var nowPlaying:Beat? {current?.beat}
    var position=Stance.keys
    var chestProgress:CGFloat?
    var progress:CGFloat=0
    var lastInteraction = -100.0
    var lastBelly = -100.0
    var urgentReturn=false
    var lastActionFinished = -100.0
    var lastLight = -100.0
    var inBed=false
    var night=false
    var lowPower=false
    var dragged=false
    var grabbed = -100.0
    var released = -100.0
    var swing:CGFloat=0
    var springVelocity:CGFloat=0
    var swingTarget:CGFloat=0
    var shakeEnergy:CGFloat=0
    var dragTime = -100.0
    var nextAdjust=Double.infinity
    var inputTimes=[Double]()
    var typingStart = -100.0
    var lastKey = -100.0
    var lastReturn = -100.0
    var lastErase = -100.0
    var eraseCount=0
    var burst = -100.0
    var nextBurst = -100.0
    var finishBurst=false
    var pauseLimit=0.36
    // Leave time for the clench even when the last hit crossed the threshold.
    var burstReleaseTime:Double {max(lastKey+pauseLimit,burst+0.86)}
    var needsRelease=false
    var stareAfter=false
    var restingHead=Expression()
    var resetHead = -100.0
    var lastFace=Expression()
    var wasInterrupted = -100.0
    var forcedLook = -100.0
    var hoverSpot=CGPoint.zero
    var pointerSpot=CGPoint.zero
    var glanceAtPointer = -100.0
    var lastTurn = -100.0
    var oldSense:CGFloat=0
    var swerves=0
    // A pass over the local pet window. Track displacement, not event count,
    // so the gesture also works with high-rate, sub-point trackpad events.
    private var passOrigin:CGFloat=0
    private var passStart = -100.0
    private var lastHover = -100.0
    private var crossedAt:Double?
    private var lastGlance = -100.0
    private var lastPonder = -100.0
    mutating func forgetHover() {
        crossedAt=nil;lastHover = -100;lastTurn = -100
        swerves=0;oldSense=0
    }
    mutating func hover(_ point:CGPoint,_ now:Double) {
        if now-lastHover>0.32 || now-passStart>0.78 {
            passOrigin=point.x;passStart=now
        }
        lastHover=now
        if abs(point.x-passOrigin)>=0.38 && scene == .quiet && !dragged && !inBed &&
            current==nil && now-lastKey>1.25 && now-lastGlance>14 {
            crossedAt=now
        }
        let delta=point.x-hoverSpot.x
        hoverSpot=point
        if abs(delta)<0.025 {return}
        if now-lastTurn>0.48 {swerves=0}
        if oldSense*delta<0 {swerves+=1}
        oldSense=delta;lastTurn=now
        if swerves>=3 && now-lastKey>0.5 && now-forcedLook>2.8 && !dragged {
            forcedLook=now;play(.delete,now);swerves=0
        }
    }
    var randomSeed:UInt64=UInt64.random(in:1...UInt64.max)
    mutating func number(_ low:Double,_ high:Double)->Double {
        randomSeed=randomSeed &* 6364136223846793005 &+ 1442695040888963407
        return low+(high-low)*Double(randomSeed>>11)/9007199254740992.0
    }
    mutating func pick(_ items:[Beat],except previous:Beat?)->Beat {
        let pool=items.filter{$0 != previous}
        return pool.isEmpty ? items[0]:pool[Int(number(0,Double(pool.count))) % pool.count]
    }
    mutating func reset(_ t:Double) {
        since=t;mediaSince=t;nextIdle=t+number(45,90)
    }
    mutating func easeOut(_ now:Double) {
        restingHead=lastFace;resetHead=now
    }
    mutating func setScene(_ new:MediaScene,_ t:Double) {
        guard new != scene else{return}
        if scene != .quiet || current != nil || inBed {easeOut(t)}
        forgetHover()
        scene=new;mediaSince=t;since=t;glanceAtPointer = -100
        current=nil;inBed=false
        nextIdle=t+number(45,90)
        nextReaction=new == .video ? t+number(25,35):.infinity
        nextListening=new == .music ? t+number(26,54):.infinity
        lastReaction=nil;lastSwitch = -100
    }
    mutating func play(_ beat:Beat,_ t:Double,interrupt:Bool=true) {
        if dragged || (current != nil && !interrupt) {return}
        crossedAt=nil
        current=Cue(beat:beat,started:t)
        if beat == .glance {lastGlance=t}
        if beat == .think {lastPonder=t}
        if beat == .lookLamp {lastLight=t}
        if beat == .laugh {recentLaugh=t}
    }
    mutating func preview(_ action:PreviewAction,_ t:Double) {
        forgetHover()
        let run=PreviewRun(action:action,start:t)
        setScene(action.scene,t);mediaSince=t
        preview=run;current=run.cue
        lastInteraction = -100
        if action == .light {lastLight=t+0.18}
        inBed=false
    }
    mutating func touch(_ part:PetPart,_ t:Double) {
        cancelPreview(t)
        guard !dragged else{return}
        since=t;nextIdle=t+number(45,90);inBed=false
        switch part {
        case .head:play(.pat,t)
        case .belly:play(t-lastBelly<1.9 ? .guardBelly:.tickle,t);lastBelly=t
        case .headphone:play(.turnEar,t)
        case .logo:play(.lookLamp,t)
        case .other:break
        }
    }
    mutating func cancelPreview(_ t:Double) {
        if preview != nil {
            preview=nil;current=nil;setScene(.quiet,t)
        }
    }
    mutating func interrupt(_ t:Double,typing:Bool) {
        cancelPreview(t)
        if current != nil || inBed || (progress>0.2 && t-lastInteraction>0.5) {
            wasInterrupted=t;easeOut(t)
        }
        if t-since>0.2 || nextIdle<t+45 {nextIdle=t+number(45,90)}
        current=nil;since=t;lastInteraction=t;inBed=false
        if typing {urgentReturn=true;forgetHover()}
        nextAdjust = .infinity
        if scene == .video && nextReaction<t+3 {nextReaction=t+number(25,35)}
    }
    mutating func activity(_ t:Double) {
        if t-since>0.2 || nextIdle<t+45 {nextIdle=t+number(45,90)}
        since=t
        if inBed || (scene == .quiet && current != nil) {easeOut(t);current=nil;inBed=false}
    }
    mutating func typed(_ z:Zone,_ t:Double,known:Bool,hits:Int=1) {
        guard !dragged else{return}
        interrupt(t,typing:true)
        let gap=t-lastKey
        if gap>1.7 {typingStart=t;needsRelease=false;pauseLimit=0.36}
        else {pauseLimit=clamp(0.4*pauseLimit+0.6*(gap*1.30+0.055),0.36,1.70)}
        if gap>0.8 {inputTimes.removeAll(keepingCapacity:true)}
        lastKey=t
        // Only monotonic times, never characters or zones. A minimum elapsed
        // time on a capped buffer made the fastest streams impossible to match.
        inputTimes.removeAll{$0<t-3.16}
        let count=min(64,max(1,hits))
        inputTimes.removeFirst(max(0,inputTimes.count+count-64))
        inputTimes.append(contentsOf:repeatElement(t,count:count))
        let fast=inputTimes.count>=18 ||
            (inputTimes.count>=12 && inputTimes[inputTimes.count-12]>=t-2.0)
        let long=t-typingStart>=60
        if (fast || long) && t>=nextBurst {
            burst=t;nextBurst=t+9.0;finishBurst=true;needsRelease=true
            if long {typingStart=t}
        }
        if known && z == .erase {
            eraseCount=t-lastErase<0.78 ? eraseCount+1:1;lastErase=t
            if eraseCount>=3 {play(.delete,t-0.15)}
        } else {eraseCount=0}
        if known && z == .enter && t-lastReturn>2.8 {lastReturn=t}
    }
    mutating func startDrag(_ t:Double) {
        interrupt(t,typing:false)
        forgetHover()
        grabbed=t;dragged=true;shakeEnergy=0
        burst = -100;finishBurst=false;needsRelease=false;dragTime=t
    }
    mutating func drag(_ delta:CGPoint,_ t:Double) {
        if !dragged {startDrag(t)}
        let dt=max(0.008,min(0.07,t-dragTime))
        let axis=clamp(delta.x/dt/1030,-1,1)
        if axis*swingTarget < -0.09 {shakeEnergy+=abs(axis-swingTarget)}
        shakeEnergy=max(0,shakeEnergy-dt*2.3)
        swingTarget=axis;dragTime=t
    }
    mutating func endDrag(_ t:Double) {
        guard dragged else{return}
        dragged=false;swingTarget=0;released=t;since=t
        nextIdle=t+number(45,90)
        if shakeEnergy>3.6 {play(.dizzy,t);nextAdjust = .infinity}
        else {nextAdjust=t+0.50}
        if scene == .video {nextReaction=t+number(25,35)}
    }
    mutating func react(_ t:Double) {
        var pool:[Beat]=[.agree,.agree,.agree,.grin,.grin,.doubt,.surprise,.think]
        if t-recentLaugh>=90 {pool.append(.laugh)}
        let response=pick(pool,except:lastReaction)
        play(response,t)
        lastReaction=response;reactCount+=1
        nextReaction=t+number(25,35)
    }
    // A change of item is optional. It can bring one response forward by
    // up to three seconds, without restarting the clock on every swipe.
    mutating func itemChanged(_ t:Double) {
        guard scene == .video,preview==nil,!dragged,t-lastInteraction>=3 else{return}
        if t-lastScroll<0.65 {lastScroll=t;return}
        lastScroll=t
        guard t-lastSwitch>1.1 else{return}
        switchCount+=1;lastSwitch=t
        if nextReaction-t<3 && current==nil {react(t)}
        else if current==nil {play(.brush,t)}
    }
    // Stop a live typing expression before closing the lid or starting a
    // selected performance. Otherwise a held clench can override the demo.
    mutating func endTyping() {
        needsRelease=false;finishBurst=false;burst = -100
        lastKey = -100;typingStart = -100;lastReturn = -100
        eraseCount=0;lastErase = -100
        inputTimes.removeAll(keepingCapacity:true)
    }
    mutating func process(_ t:Double,allowAuto:Bool,open:Bool) {
        if !open {
            forgetHover()
            current=nil;inBed=false;preview=nil;position = .keys;progress=0
            chestProgress=nil;resetHead = -100
            endTyping()
            if scene == .video && nextReaction<t+25 {nextReaction=t+number(25,35)}
            if scene == .music && nextListening<t+26 {nextListening=t+number(26,54)}
            since=t;nextIdle=t+number(45,90)
            nextAdjust = .infinity
            return
        }
        if let demo=preview {
            if t>=demo.end {cancelPreview(t)}
            return
        }
        if let beat=current,t>=beat.ageEnd {
            lastActionFinished=t;current=nil
        }
        if finishBurst && (t>=burstReleaseTime || t-burst>=2.18) {finishBurst=false}
        if needsRelease && t>=burstReleaseTime {
            needsRelease=false
            if !dragged && current==nil && lastInteraction<=lastKey && t<burstReleaseTime+0.5 {
                play(stareAfter ? .stare:.wrist,t);stareAfter.toggle()
            }
        }
        if t>=nextAdjust {
            nextAdjust = .infinity
            play(.adjust,t,interrupt:false)
        }
        guard allowAuto,!dragged else{return}
        let free=t-lastInteraction>3
        switch scene {
        case .quiet:
            if t-since > (night ? 113:180) && current==nil {inBed=true}
            if let crossed=crossedAt {
                // Let the real pointing hand finish first. A continuous move,
                // a click or another action must never leave a queued turn.
                if t-crossed>0.56 {crossedAt=nil}
                else if t-max(lastHover,lastInteraction)>0.16 {
                    crossedAt=nil
                    if current==nil && !inBed && t-lastKey>1.25 && t-lastGlance>14 {
                        play(.glance,t)
                        nextIdle=max(nextIdle,t+14)
                    }
                }
            }
            // One thinking pause after sustained, ordinary typing. Don't
            // chain this to an angry outburst or replay on waking the timer.
            if current==nil && !inBed && since==lastKey && t-lastPonder>72 &&
                lastKey-typingStart>5.2 && t-lastKey>=4.8 && t-lastKey<5.4 && t-burst>12 {
                play(.think,t)
            }
            if t>=nextIdle && current==nil && free && !inBed {
                let item=pick([.hum,.hum,.glance,.tapPad,.adjust,.yawn,.think,.guardBelly],except:lastIdle)
                play(item,t);lastIdle=item
                nextIdle=t+number(45,90)*(night || lowPower ? 1.45:1)
            }
        case .music:
            if t>=nextListening && current==nil && free {
                let item=pick([.hum,.hum,.adjust,.tapPad],except:lastIdle)
                play(item,t);lastIdle=item
                nextListening=t+number(32,63)*(night ? 1.6:1)
            }
        case .video:
            if t>=nextReaction {
                if free && current==nil {react(t)}
                else if !free {nextReaction=t+number(25,35)}
            }
        }
    }
    mutating func posture(_ goal:Stance,_ t:Double,_ dt:Double,dragging:Bool)->Arrangement {
        // The two hands stay up as the forearms uncross. Only keyboard input
        // should bring them back to the deck during this change of posture.
        if (goal == .belly || goal == .crossed) && (position == .belly || position == .crossed) &&
            (chestProgress != nil || (progress>=0.83 && position != goal)) && !urgentReturn {
            let start=chestProgress ?? (position == .belly ? 1:0)
            let k=clamp(start+(goal == .belly ? 1:-1)*dt/0.37)
            var v=Arrangement()
            position=k<0.5 ? .crossed:.belly
            progress=1-0.28*sin(.pi*k)
            v.pose=position;v.progress=progress;v.chestMix=ease(k)
            chestProgress=k<=0 || k>=1 ? nil:k
            return v
        }
        chestProgress=nil
        if progress<=0.0001 {
            position=goal;progress=0;urgentReturn=false
        }
        let change=goal != position
        let exitTime=urgentReturn ? 0.065:dragging ? 0.12:0.30
        let entryTime=goal == .lifted ? 0.17:goal == .crossed ? 0.50:0.435
        progress=clamp(progress+(change ? -dt/exitTime:goal == .keys ? 0:dt/entryTime))
        if progress==0 {position=goal;urgentReturn=false}
        var v=Arrangement()
        v.pose=position;v.progress=ease(progress)
        return v
    }
}
