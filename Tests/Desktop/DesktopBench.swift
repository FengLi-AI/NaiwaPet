import AppKit
import Foundation
import QuartzCore

// Local synthetic inputs only, without the user's defaults or a global event
// tap. The app, layers, hardware sampling and run loop are the actual build.
private struct WindowMeasure {
    var label="",time=0.0,cpu=0.0,events=0,poses=0,hands=0
    static func memory()->Double {Double(petMemoryBytes())/1048576}
    init(_ name:String,_ view:CompanionView) {
        label=name;time=CACurrentMediaTime();cpu=Double(clock())/Double(CLOCKS_PER_SEC)
        events=view.changes;poses=view.cacheHits;hands=view.handDraws
    }
    func emit(_ view:CompanionView){
        let d=CACurrentMediaTime()-time
        let work=(Double(clock())/Double(CLOCKS_PER_SEC)-cpu)
        print(label,String(format:"wall %.2f  cpu %.2f%%  fps %.2f  atlas %d  drawn %d  footprint %.2f MiB",
            d,work*100/d,Double(view.changes-events)/d,view.cacheHits-poses,view.handDraws-hands,Self.memory()))
        fflush(stdout)
    }
}

extension Desktop {
    func practice() {
        precondition(test && !zones.listening)
        let monitors=MediaMonitor()
        let signals=SystemSignals()
        panel.level = .normal;panel.orderBack(nil)
        if let item=tray {NSStatusBar.system.removeStatusItem(item);tray=nil}
        switchTo(.beat)
        pilot.mode = .live // Use real timing and zones, with only local injections.
        let start=CACurrentMediaTime()
        var record=WindowMeasure("idle",pet)
        var cycle=0
        var m=0
        var samples=[Double]()
        var totalScheduled=0
        var firstLatency=[Double]()
        var awaiting:(Double,Int)?
        let rounds=CommandLine.arguments.contains("--short") ? 1:5
        // A separate status observer exercises background I/O without changing
        // the deterministic media scenes below or displaying personal data.
        fullScreen.begin { [weak self] cover in
            if cover {self?.panel.orderOut(nil)}else{self?.panel.orderBack(nil)}
        }
        monitors.start{_ in}
        signals.start{_,_,_ in}
        let names=["idle","music","video","typing","pointer","expressions"]
        var last=0
        func setScene(_ index:Int,_ now:Double) {
            let n=index%names.count
            if index>0 {record.emit(self.pet)}
            if index%names.count==0 {
                samples.append(WindowMeasure.memory())
                if index>=rounds*names.count {
                    signals.stop();monitors.stop();self.fullScreen.stop()
                    print("footprint by cycle",samples)
                    let latencies=firstLatency.sorted()
                    if !latencies.isEmpty {
                        print("local key to first layer update. median/p95/max ms",latencies[latencies.count/2],latencies[latencies.count*95/100],latencies.last!)
                    }
                    print("Scheduled",totalScheduled,"keys. Atlas",self.pet.cacheHits,"draws",self.pet.handDraws)
                    let good=(samples.count<=3 || samples.last!-samples[2]<16) && !self.zones.listening && self.pet.hasAtlas
                    print(good ? "PASS bounded footprint + event isolation":"FAIL check memory or global event tap")
                    fflush(stdout)
                    if !good {exit(5)}
                    self.quit();return
                }
            }
            record=WindowMeasure(names[n],self.pet)
            self.pilot.set(.live,at:now)
            self.pilot.director.setScene(n==1 ? .music:n==2 ? .video:.quiet,now)
            self.wantFrame()
            m=0;cycle=index
        }
        // The following completion handler is invoked by the first render
        // after each locally simulated press, before WindowServer compositing.
        measuredFrame={ [weak self] now,frame in
            if let (t,k)=awaiting,k<frame {
                if self != nil {firstLatency.append((now-t)*1000)}
                awaiting=nil
            }
        }
        setScene(0,start)
        let seconds=6.0
        let token=Timer(timeInterval:1/24.0,repeats:true){ [self] timer in
            let now=CACurrentMediaTime(),elapsed=now-start
            let period=Int(elapsed/seconds)
            if period != last {
                if period>=rounds*names.count {timer.invalidate()}
                last=period;setScene(period,now)
                if !timer.isValid {return}
            }
            let age=elapsed-Double(period)*seconds
            switch cycle%names.count {
            case 2:
                if m==0 && age>1 {pilot.director.play(.doubt,now);m+=1}
                if m==1 && age>3.1 {pilot.director.play(.laugh,now);m+=1}
            case 3:
                if age>=Double(m)/12 {
                    awaiting=(now,pet.changes)
                    pilot.tap(Zone.allCases[5*m%16],now)
                    m+=1;totalScheduled+=1;wantFrame()
                }
            case 4:
                pilot.mouse(pt(0.97*cos(age*2.8),0.91*sin(age*3.41)),now,clicked:m%47==7)
                m+=1
            case 5:
                let list:[PreviewAction]=[.sing,.earmuffs,.drum,.drag]
                if m<list.count && age>=1.48*Double(m) {
                    pilot.show(list[m],now);m+=1
                }
            default:break
            }
        }
        RunLoop.main.add(token,forMode:.common)
    }
}
