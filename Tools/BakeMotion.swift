import Foundation
import CoreGraphics
import QuartzCore
@main struct BakeMotion {
    static func main() throws {
        let appRoot=URL(fileURLWithPath:"Assets",isDirectory:true)
        let rig=Theatre(try SourceArt(appRoot))
        let file=URL(fileURLWithPath:".build/Gestures.cels")
        let start=CACurrentMediaTime()
        var blob=Atlas.signature
        func source(_ r:Reach,_ glow:Bool)->CGImage {
            drawScene(r.side == .near ? nearRegion:farRegion,scale:KeyFrames.resolution){c in rig.arm(c,r,glow:glow)}
        }
        func append(_ frame:CGImage?)throws {
            var block=Data()
            if let frame=frame {
                let d=frame.dataProvider!.data! as NSData
                block=try d.compressed(using:.lzfse) as Data
            }
            var n=UInt32(block.count).littleEndian
            withUnsafeBytes(of:&n){blob.append(contentsOf:$0)}
            blob.append(block)
        }
        for id in 1...KeyFrames.total {
            try autoreleasepool {
                let r=KeyFrames.pose(id)
                precondition(r.stamp==id)
                try append(source(r,true))
                try append(r.glow>0 ? source(r,false):nil)
            }
        }
        try blob.write(to:file,options:.atomic)
        let atlas=Atlas(file)!
        var elapsed=0.0,count=0
        for id in 1...KeyFrames.total {
            autoreleasepool {
                for lit in [true,false] {
                    let began=CACurrentMediaTime()
                    let got=atlas.image(id,glow:lit)!
                    elapsed+=CACurrentMediaTime()-began
                    count+=1
                    if id%29==0 || id<=13 || id==KeyFrames.total {
                        let orig=source(KeyFrames.pose(id),lit)
                        precondition(got.width==orig.width && got.height==orig.height)
                        precondition(got.dataProvider!.data! as Data==orig.dataProvider!.data! as Data)
                    }
                }
            }
        }
        print("Baked",KeyFrames.total,"poses.",blob.count,"bytes. Verified light / plain variants in",CACurrentMediaTime()-start,"s. Decode average",elapsed*1000/Double(count),"ms.")
    }
}
