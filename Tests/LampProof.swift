import CoreGraphics
import Foundation
func samples(_ img:CGImage)->[UInt8] {Array(img.dataProvider!.data! as Data)}
@main struct LampProof {
    static func main() throws {
        let rig=Theatre(try SourceArt(URL(fileURLWithPath:"Assets",isDirectory:true)))
        let grid=drawScene(CGRect(x:0,y:0,width:1120,height:840),background:0x242337) { c in
            for (row,a) in [0,75,108,135].enumerated() {
                let f=Fold(degrees:CGFloat(a))
                let center=lampCenter.applying(f.plane)
                var above=[UInt8]()
                for (col,v) in [CGFloat(0.05),0.91].enumerated(){
                    let frame=drawScene(stage,background:row%2==0 ? 0x282734:0xfefdfb){ gc in
                        gc.translateBy(x:(1-f.fit)*stage.maxX,y:(1-f.fit)*(stage.minY+stage.height*0.6))
                        gc.scaleBy(x:f.fit,y:f.fit)
                        rig.paint(gc,face:Expression(shut:f.closed),fold:f,light:v)
                    }
                    c.paint(frame,CGRect(x:col*280,y:row*210,width:280,height:210))
                    let close=drawScene(CGRect(x:center.x-140,y:center.y-105,width:280,height:210),background:0x363543){gc in rig.paint(gc,face:Expression(shut:f.closed),fold:f,light:v)}
                    c.paint(close,CGRect(x:(col+2)*280,y:row*210,width:280,height:210))
                    if col==0{above=samples(close)}else {
                        let delta=zip(above,samples(close)).map {abs(Int($0.0)-Int($0.1))}
                        print(a,delta.max()!,delta.filter{$0>2}.count)
                        if a==0 {precondition(delta.max()==0)}
                        if a==108 {precondition(delta.max()!>12)}
                    }
                }
            }
        }
        exportPNG(grid,".build/Tests/light-grid.png")
    }
}
