import Foundation
import AppKit
import QuartzCore
import AVFoundation
import CoreAudio

// The child decodes the local, silent AAC track of the movie. The parent
// samples only that child's CoreAudio output flag. It does not consume audio
// samples, inspect other players, or modify a device's volume.
@main struct SessionCheck {
    static func main() throws {
        let args=CommandLine.arguments
        let url=URL(fileURLWithPath:".build/Tests/奶蛙桌宠静音测试.mp4")
        guard FileManager.default.fileExists(atPath:url.path) else {print("Need the test movie");exit(4)}
        let origin=CACurrentMediaTime()
        nonisolated func send(_ event:String) {
            print(String(format:"%.2f",CACurrentMediaTime()-origin),event)
            fflush(stdout)
        }
        if args.contains("--play") {
            let player=AVPlayer(url:url)
            player.volume=0
            player.actionAtItemEnd = .pause
            player.automaticallyWaitsToMinimizeStalling=false
            func run(_ delay:Double,_ f:@escaping()->Void){DispatchQueue.main.asyncAfter(deadline:.now()+delay,execute:f)}
            run(1.0){player.play();send("AVPlayer play")}
            run(8.0){send("AVPlayer pause (media time \(player.currentTime().seconds))");player.pause()}
            run(19.0){player.play();send("AVPlayer resume")}
            run(27.0){
                let played=player.currentTime().seconds
                send("AVPlayer finish (media time \(played))")
                player.pause();player.replaceCurrentItem(with:nil)
                exit(played>10 ? 0:4)
            }
            RunLoop.main.run()
            return
        }
        let child=Process()
        child.executableURL=URL(fileURLWithPath:args[0])
        child.arguments=["--play"]
        try child.run()
        let pid=child.processIdentifier
        var prior:Bool?
        var series=[MediaScene]()
        var filter=PlaybackFilter()
        var pilot=Pilot()
        pilot.set(.live,at:0)
        var folded=false
        let timer=Timer(timeInterval:0.76,repeats:true){_ in
            let t=CACurrentMediaTime()-origin
            var pids=[UInt32](repeating:0,count:512)
            let n=Int(mediaOutputs(&pids,512))
            let output=pids.prefix(n).contains(UInt32(pid))
            if output != prior {send("Child isRunningOutput = \(output)");prior=output}
            // The helper itself has no public player bundle identifier. Supply
            // only its role. Start, pause, resume, and stop are real I/O flags.
            let kind=SourceKind.movie
            let scene=filter.push(MediaSample(outputs:output ? [kind]:[],front:kind),now:t)
            if series.last != scene {
                send("Filtered = \(scene)");series.append(scene)
                pilot.director.setScene(scene,t)
            }
            let movement=pilot.step(t).acting
            if movement.pose == .crossed && movement.progress>=0.95 {folded=true}
            if t>=35 {
                let correct=series == [.quiet,.video,.quiet,.video,.quiet] && folded && !child.isRunning && child.terminationStatus==0
                send(correct ? "PASS actual AVPlayer movie playback and pause with assigned movie role":"FAIL system playback or transition timing")
                exit(correct ? 0:5)
            }
        }
        RunLoop.main.add(timer,forMode:.common)
        RunLoop.main.run()
    }
}
