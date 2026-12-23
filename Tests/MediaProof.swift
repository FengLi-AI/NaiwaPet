import Foundation
import AppKit
import QuartzCore
import CoreAudio
@main struct MediaProof {
    static func main() throws {
        func check(_ b:Bool,_ why:String){if !b {print("FAIL",why);exit(6)}}
        let tbl:[(String,SourceKind)]=[("com.bytedance.douyin.desktop.helper.Renderer",.shortVideo),("com.soda.music.helper",.music),("com.apple.Music",.apple),("com.apple.QuickTimePlayerX",.movie),("com.google.Chrome.helper",.browser),("com.spotify.client",.spotify),("com.apple.WebKit.GPU",.browser),("com.foo.Unrelated",.unknown)]
        for (id,kind) in tbl {check(SourceKind.identify(id)==kind,"role "+id)}
        var state=PlaybackFilter()
        func step(_ t:Double,_ expected:MediaScene,_ output:Set<SourceKind>=[],_ front:SourceKind = .unknown,_ music:Bool?=nil){
            let sample=MediaSample(outputs:output,front:front,apple:music)
            let result=state.push(sample,now:t)
            check(result==expected,"sample \(t) expected \(expected), got \(result)")
        }
        step(0,.quiet);step(1,.quiet,[.music]);step(2,.quiet)
        step(5,.quiet,[.music],.music);step(8.1,.music,[.music],.unknown)
        step(9,.music,[.music],.browser);step(10,.music,[.music,.shortVideo],.shortVideo)
        step(13.01,.video,[.music,.shortVideo],.shortVideo)
        step(13.2,.video,[.music,.shortVideo],.unknown)
        step(16.4,.music,[.music],.unknown)
        step(17,.music);step(21.8,.music);step(22.01,.quiet)
        step(25,.music,[],.apple,true);step(26,.quiet,[.apple],.apple,false)
        step(26.2,.music,[.apple],.browser,true);step(28,.quiet,[],.unknown,false)
        step(29,.quiet,[.browser],.browser);step(32.1,.video,[.browser],.browser)
        step(33,.video);step(33.8,.video);step(34.4,.quiet);step(38.1,.quiet)
        print("PASS source identities, realtime control hints, hysteresis, background audio, browser and short-video priority.")
        guard CommandLine.arguments.contains("--audio") else{return}
        let monitor=MediaMonitor()
        let start=CACurrentMediaTime()
        func delay(_ t:Double, _ fn:@escaping()->Void) {DispatchQueue.main.asyncAfter(deadline:.now()+t,execute:fn)}
        func play() {
            let player=Process()
            player.executableURL=URL(fileURLWithPath:"/usr/bin/afplay")
            player.arguments=["-v","0",".build/Tests/silence.wav"]
            player.terminationHandler={p in print("silent audio process exited",p.terminationStatus)}
            do {try player.run()}catch {print(error);exit(3)}
            print("launched muted system file player")
        }
        var series=[MediaScene]()
        monitor.start {value in
            let t=CACurrentMediaTime()-start
            if series.last != value {
                series.append(value)
                print(String(format:"%.2f",t),value)
            }
            fflush(stdout)
        }
        delay(1){play()}
        delay(13.6){play()}
        delay(26.4) {
            monitor.stop()
            print("observed",series)
            if series != [.quiet,.music,.quiet,.music,.quiet] {print("missing or external playback");exit(9)}
            print("PASS two actual silent playback sessions, quiet interval, no input monitoring or audio capture")
            exit(0)
        }
        RunLoop.main.run()
    }
}
