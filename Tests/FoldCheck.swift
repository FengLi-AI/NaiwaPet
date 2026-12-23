import Foundation
import CoreGraphics

@main struct FoldCheck {
    static func main() throws {
        let args=CommandLine.arguments
        let root=args.firstIndex(of:"--assets").map{args[$0+1]} ?? "Assets"
        let rig=Theatre(try SourceArt(URL(fileURLWithPath:root,isDirectory:true)))
        if args.contains("--clip") {clip(rig);return}
        // The shadow under the right elbow should lighten into the cream
        // belly. The original extra forearm formed a second dark ridge here.
        let probe=CGRect(x:775,y:605,width:29,height:22)
        func check(_ state:ActionState,_ context:String) {
            let im=drawScene(probe) { rig.perform($0,state) }
            let bgra=im.dataProvider!.data! as Data
            var rows=[Int]()
            for y in 0..<im.height {
                var blue=0
                for x in 0..<im.width {
                    let i=y*im.bytesPerRow+x*4
                    if bgra[i+3]<252 {print("FAIL gap behind elbow",context);exit(3)}
                    blue+=Int(bgra[i])
                }
                rows.append(blue/im.width)
            }
            if rows[7]<126 || rows[12]<142 || rows.max()! - rows.min()! > 97 ||
                zip(rows,rows.dropFirst()).contains(where:{$0.0-$0.1>4}) {
                print("FAIL second band below the right elbow",context,rows);exit(4)
            }
        }
        var f=ActionState()
        f.acting.pose = .crossed;f.acting.progress=1
        check(f,"neutral")
        var pictures=0
        for action:PreviewAction in [.watch,.approve,.giggle,.doubt,.surprise,.laugh,.sleep] {
            var p=Pilot();p.set(.trial,at:0);p.director.randomSeed=729;p.show(action,0)
            for i in 0...Int((p.director.preview!.end+0.7)*48) {
                let state=p.step(Double(i)/48)
                let m=state.acting
                if m.pose == .crossed || m.chestMix != nil {
                    guard m.peak==0 || m.peak==1 else{print("FAIL overlapping elbows",action,i);exit(5)}
                }
                if m.pose == .crossed && m.peak==1 && i%6==0 {
                    check(state,action.title);pictures+=1
                }
            }
        }
        print("PASS one elbow-to-belly boundary in",pictures,"rendered reactions")
        for i in 0...1000 {
            let x=CGFloat(i)/1000
            var m=Arrangement()
            m.pose = .crossed;m.progress=x
            precondition(m.peak==0 || m.peak==1)
            m.chestMix=ease(x);m.pose=x<0.5 ? .crossed:.belly;m.progress=1-0.28*sin(.pi*x)
            precondition(m.peak==0 || m.peak==1)
        }
        print("PASS 1001 samples each for keyboard to fold and fold to belly, no crossfade")
        // Keep the knuckle opaque while it passes over the head and check that
        // every frame has either the in-flight or the contact drawing.
        var tested=0,weakest=255
        for stance in [Stance.headphone,.bothEars,.chin] {
            for tick in 0...100 {
                var m=Arrangement();m.pose=stance;m.progress=CGFloat(tick)/100
                precondition(m.peak==0 || m.peak==1)
                precondition(!m.showsNearHand || m.peak==0)
                if !m.showsNearHand {continue}
                let r=Reach(side:.near).posed(m)
                let joint=r.world(pt(723,787))
                guard handFrontRect.contains(joint) else{print("FAIL cropped knuckle",stance,tick,joint);exit(5)}
                let box=CGRect(x:joint.x-12,y:joint.y-12,width:24,height:24)
                for scale:CGFloat in [0.375,0.875] {
                    let im=drawScene(box,scale:scale){rig.upperPalm($0,r,m)}
                    let bytes=im.dataProvider!.data! as Data
                    let alpha=Int(bytes[(im.height/2)*im.bytesPerRow+(im.width/2)*4+3])
                    guard alpha>=247 else{print("FAIL translucent hand",stance,tick,scale,alpha);exit(5)}
                    weakest=min(weakest,alpha)
                    tested+=1
                }
            }
        }
        print("PASS opaque knuckles over headphones, both ears and chin,",tested,"checks, min alpha",weakest,"of 255")
    }
    static func clip(_ rig:Theatre) {
        var p=Pilot()
        p.set(.live,at:0)
        p.director.randomSeed=542
        // Blink once after the laugh. The next random blink falls outside
        // the reel, so repeat exports show the same sequence of frames.
        p.nextLook=99;p.nextBlink=6.88
        for i in 0..<408 {
            let t=Double(i)/48
            if i==15 {p.director.setScene(.video,t)}
            if i==70 {p.director.play(.agree,t)}
            if i==166 {p.director.play(.laugh,t)}
            if i==362 {p.tap(.qw,t)}
            if i==380 {p.tap(.op,t)}
            let state=p.step(t)
            autoreleasepool {
                let pic=drawScene(stage,scale:0.625,background:0xeeeef7) { c in
                    c.haze(CGRect(x:30,y:-215,width:1420,height:1280),0xffffff,0.82,-15)
                    rig.perform(c,state)
                }
                precondition(pic.width==800 && pic.height==600 && pic.bytesPerRow==3200)
                FileHandle.standardOutput.write(pic.dataProvider!.data! as Data)
            }
        }
    }
}
