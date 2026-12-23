import Foundation
import QuartzCore

struct BatteryState {
    let percent:Int, plugged:Bool, full:Bool
    init(_ percent:Int,_ plugged:Bool,_ full:Bool=false) {
        self.percent=percent;self.plugged=plugged;self.full=full || percent==100
    }
    static func read()->Self? {
        let b=petBattery()
        guard b.percent>=0 && b.external>=0 else{return nil}
        return Self(Int(b.percent),b.external==1,b.charged==1)
    }
}
struct SoundState {
    let device:UInt32
    let level:Double?
    let muted:Bool?
    static func read()->Self? {
        let v=petVolume()
        guard v.device>0 && (v.volume>=0 || v.muted>=0) else{return nil}
        return Self(device:v.device,level:v.volume>=0 ? Double(v.volume):nil,muted:v.muted>=0 ? v.muted==1:nil)
    }
    var silent:Bool? {
        if muted==true || level==0 {return true}
        if muted==false || level != nil {return false}
        return nil
    }
}
struct SystemChanges {
    private var battery:BatteryState?
    private var sound:SoundState?
    private var lastReaction = -10.0
    private var volumeWindow=[(time:Double,value:Double)]()
    private var lowArmed=true,criticalArmed=true,fullArmed=true
    static func slowHours(_ hour:Int)->Bool {hour>=23 || hour<6}

    mutating func power(_ new:BatteryState?)->Beat? {
        guard let next=new else {battery=nil;return nil}
        defer {
            battery=next
            if next.percent>=23 {lowArmed=true}
            if next.percent>=13 {criticalArmed=true}
            if next.percent<=97 || !next.plugged {fullArmed=true}
        }
        guard let old=battery else{return nil}
        if next.plugged {
            if !old.plugged {return .charging}
            if !old.full && next.full && fullArmed {fullArmed=false;return .pluggedFull}
        } else {
            if old.percent>10 && next.percent<=10 && criticalArmed {
                lowArmed=false;criticalArmed=false;return .powerCritical
            }
            if old.percent>20 && next.percent<=20 && lowArmed {lowArmed=false;return .powerLow}
        }
        return nil
    }
    mutating func output(_ new:SoundState?,_ now:Double)->Beat? {
        defer {sound=new}
        guard let next=new else{volumeWindow.removeAll();return nil}
        if sound?.device != next.device {volumeWindow.removeAll(keepingCapacity:true)}
        volumeWindow.removeAll{$0.time<now-1.32}
        if let value=next.level,next.silent==false {
            volumeWindow.append((now,value))
            if volumeWindow.count>10 {volumeWindow.removeFirst()}
        } else {volumeWindow.removeAll(keepingCapacity:true)}
        guard let old=sound,old.device==next.device,now-lastReaction>3.0 else{return nil}
        if next.silent==true && old.silent==false {
            lastReaction=now;return .mute
        }
        if let v=next.level,let minimum=volumeWindow.map(\.value).min(),v-minimum>=0.18,
           old.silent==false,next.silent==false {
            lastReaction=now;volumeWindow.removeAll(keepingCapacity:true);return .louder
        }
        return nil
    }
}

final class SystemSignals {
    private var clock:Timer?
    private let worker=DispatchQueue(label:"pet.signal.flags",qos:.utility)
    private var revision=0
    private var reading=false
    private var nextPower = -1.0
    private var track=SystemChanges()
    private var update:((Beat?,Bool,Bool)->Void)?
    private var night=false,low=false
    var running:Bool {clock != nil}
    func start(_ changed:@escaping(Beat?,Bool,Bool)->Void) {
        stop();update=changed;nextPower = -1
        let t=Timer(timeInterval:0.45,repeats:true){ [weak self] _ in self?.check() }
        t.tolerance=0.12
        clock=t;RunLoop.main.add(t,forMode:.common);check()
    }
    func stop() {
        revision+=1;reading=false
        clock?.invalidate();clock=nil;update=nil;track=SystemChanges()
    }
    deinit {stop()}
    private func check() {
        guard !reading else{return}
        reading=true
        let token=revision,now=CACurrentMediaTime()
        let batteryDue=now>=nextPower
        if batteryDue {nextPower=now+2.4}
        worker.async{ [weak self] in
            let power=batteryDue ? BatteryState.read():nil
            let volume=SoundState.read()
            let dark=batteryDue && SystemChanges.slowHours(Calendar.current.component(.hour,from:Date()))
            let savings=batteryDue && ProcessInfo.processInfo.isLowPowerModeEnabled
            DispatchQueue.main.async { [weak self] in
                guard let self=self,self.revision==token else{return}
                self.reading=false
                if batteryDue {self.night=dark;self.low=savings}
                let powerCue=batteryDue ? self.track.power(power):nil
                let volumeCue=self.track.output(volume,now)
                if batteryDue || volumeCue != nil {
                    self.update?(powerCue ?? volumeCue,self.night,self.low)
                }
            }
        }
    }
}

extension Director {
    mutating func systemCue(_ cue:Beat?,_ t:Double,open:Bool,night:Bool,lowPower:Bool) {
        if (!self.night && night || !self.lowPower && lowPower) && nextIdle.isFinite && nextIdle>t {
            nextIdle=t+min(130,(nextIdle-t)*1.36)
        }
        self.night=night;self.lowPower=lowPower
        guard let cue=cue,open,preview==nil,!dragged,t-lastInteraction>0.42,!finishBurst else{return}
        guard current==nil || [.hum,.glance,.tapPad,.brush].contains(current!.beat) else{return}
        inBed=false;since=t;nextIdle=t+number(45,90)*(night || lowPower ? 1.45:1)
        play(cue,t)
    }
}
