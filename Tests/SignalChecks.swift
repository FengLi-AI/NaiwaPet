import Foundation
import QuartzCore
@main struct SignalChecks {
    static func main() {
        func check(_ ok:Bool,_ why:String) {
            if !ok {print("FAIL",why);exit(5)}
        }
        var tracker=SystemChanges()
        func power(_ percent:Int,_ ac:Bool=false,_ expect:Beat?=nil) {
            let result=tracker.power(BatteryState(percent,ac))
            check(result==expect,"battery \(percent) \(ac) \(String(describing:result))")
        }
        power(60);power(21);power(20,false,.powerLow)
        power(20);power(21);power(20);power(12);power(9,false,.powerCritical);power(10)
        power(9,true,.charging);power(20,true);power(99,true);power(100,true,.pluggedFull);power(100,true);power(99,true);power(100,true)
        power(100);power(7,false,.powerCritical);power(7,true,.charging)
        check(tracker.power(nil)==nil,"missing battery");power(9);power(9,true,.charging)
        print("PASS battery thresholds, hysteresis, one-shot connection and full charge, missing devices")
        func volume(_ t:Double,_ level:Double?,_ muted:Bool?,_ expect:Beat?=nil,_ dev:UInt32=1) {
            let result=tracker.output(SoundState(device:dev,level:level,muted:muted),t)
            check(result==expect,"volume at \(t) \(String(describing:result))")
        }
        volume(1,0.3,false);volume(1.4,0.38,false);volume(2.0,0.52,false,.louder)
        volume(2.4,0.74,false);volume(2.9,0.97,false);volume(6,0.56,false)
        volume(7,0.56,true,.mute);volume(7.1,0.56,true);volume(10.1,0.56,false);volume(11,0.86,false,nil,2)
        volume(13,nil,nil,nil,3);volume(15,nil,true,nil,3);volume(18,nil,false,nil,3)
        volume(18.2,nil,true,.mute,3)
        check(tracker.output(nil,20)==nil,"missing device")
        volume(22,0.63,false);volume(23,0,false,.mute)
        for hour in 0..<24 {check(SystemChanges.slowHours(hour)==([0,1,2,3,4,5,23].contains(hour)),"clock \(hour)")}
        print("PASS mute and 18% upward step, coalescing, output changes, unsupported volume, slow hours")
        var p=Pilot();p.set(.live,at:0)
        let normal=p.director.nextIdle
        p.director.systemCue(nil,1,open:true,night:true,lowPower:true)
        check(p.director.nextIdle>normal,"night rhythm")
        p.director.systemCue(.mute,2,open:false,night:true,lowPower:true)
        check(p.director.current==nil,"folded cue")
        p.director.systemCue(.louder,3,open:true,night:true,lowPower:true)
        for f in 0...47 {_=p.step(3+Double(f)/48)}
        check(p.director.position == .bothEars,"louder")
        p.tap(.op,4)
        p.director.systemCue(.charging,4,open:true,night:true,lowPower:true)
        var stroke:CGFloat=0
        for f in 0...8 {let s=p.step(4+Double(f)/48);stroke=max(stroke,s.far.strike)}
        check(p.director.current==nil && stroke>0.80,"key priority")
        print("PASS body reactions, no cue on closed lid, immediate key in low power")
        guard CommandLine.arguments.contains("--device") else{return}
        let battery=BatteryState.read()
        let speaker=SoundState.read()
        print("Read-only capability check. Internal power:",battery != nil,"AC:",battery?.plugged == true,"volume:",speaker?.level != nil,"mute:",speaker?.muted != nil)
        let signals=SystemSignals()
        var reports=0
        signals.start{_,_,_ in reports+=1}
        DispatchQueue.main.asyncAfter(deadline:.now()+3.65) {
            check(reports>=2 && signals.running,"timed system updates")
            signals.stop()
            check(!signals.running,"stop")
            print("PASS background service, started and released",reports,"flag updates");exit(0)
        }
        RunLoop.main.run()
    }
}
