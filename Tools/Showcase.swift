import Foundation
import AppKit
import CoreGraphics
import CoreText

private func textAt(_ text:String,_ x:CGFloat,_ y:CGFloat,_ font:NSFont,_ color:Int,center:Bool=false,right:Bool=false,ctx:CGContext) {
    let line=CTLineCreateWithAttributedString(NSAttributedString(string:text,attributes:[.font:font,.foregroundColor:NSColor(cgColor:ink(color))!]))
    var ascent:CGFloat=0,descent:CGFloat=0
    let length=CTLineGetTypographicBounds(line,&ascent,&descent,nil)
    ctx.scoped{
        ctx.textMatrix = .identity
        ctx.translateBy(x:x-(center ? length*0.5:right ? length:0),y:y+(ascent-descent)/2)
        ctx.scaleBy(x:1,y:-1)
        ctx.textPosition = .zero
        CTLineDraw(line,ctx)
    }
}
private func rounded(_ box:CGRect,_ r:CGFloat) ->CGPath {
    CGPath(roundedRect:box,cornerWidth:r,cornerHeight:r,transform:nil)
}
private func cap(_ c:CGContext,_ box:CGRect,_ lit:CGFloat,_ label:String,_ font:NSFont,_ corner:CGFloat=12) {
    let depth=2.6*(1-lit)
    let actual=box.offsetBy(dx:0,dy:-depth)
    c.fillShape(rounded(box,corner),ink(0xccced6))
    c.fillShape(rounded(actual,corner),ink(0xffffff))
    c.fillShape(rounded(actual,corner),ink(0xffca39,lit))
    c.setLineWidth(0.95)
    c.setStrokeColor(ink(0x292741,0.1));c.addPath(rounded(actual,corner));c.strokePath()
    textAt(label,actual.midX,actual.midY-1,font,lit>0.4 ? 0x392402:0x323239,center:true,ctx:c)
}

private struct Chapter {
    let start:Double
    let title:String
    let note:String
    let foot:String
}
private let sections=[
    Chapter(start:0, title:"一起打字",note:"Q 用近侧左手，P 用远侧右手",foot:"键盘分成 16 区，同一区域共用一个落点。"),
    Chapter(start:7.2,title:"跟着滑动",note:"近侧的手滑上触控板",foot:"移动鼠标或触控板，轻点时指尖会压下去。"),
    Chapter(start:10,title:"耳机里的歌",note:"点几下头，歇一拍",foot:"使用预设节奏。空下来时，它还会闭眼哼歌。"),
    Chapter(start:17.7,title:"一起追剧",note:"先抱好胳膊，再发表意见",foot:"这里是动作节选，日常约半分钟一次。全屏时桌宠会隐藏。"),
    Chapter(start:26.7,title:"越敲越急",note:"脸快绷不住了",foot:"快速打字约 3 秒，或连续打字约 1 分钟，就会触发重敲。"),
    Chapter(start:34,title:"碰一下奶蛙",note:"摸摸头，再戳戳肚子",foot:"双击打开试按窗口。右键可以逐个预览动作。"),
    Chapter(start:41.6,title:"拎起来",note:"手松开，轻轻弹一下",foot:"按住拖动就能换位置，也可以把它带到另一块屏幕。"),
    Chapter(start:45.1,title:"合上休息",note:"先收手，再闭眼",foot:"支持的 MacBook 可以跟随真实开合角，也可在菜单里手选。")
]
private let keySamples:[(Int,UInt16,String)]=[
    (2,12,"Q"),(22,0,"A"),(42,6,"Z"),(62,35,"P"),
    (82,15,"R"),(93,3,"F"),(104,9,"V"),(115,16,"Y"),
    (126,4,"H"),(137,46,"M"),(148,37,"L"),(159,44,"/"),
    (170,49,"空格"),(181,36,"回车"),(192,51,"退格"),(203,124,"→")
]
private let fps=30
private let width=1280,height=800,total=50*fps
private let viewport=CGRect(x:0,y:0,width:width,height:height)
private let black=0x252536, purple=0x737083, golden=0xfbc033
private struct Reel {
    var pilot=Pilot(),current=0,active=Zone.qw,pressed="Q",keyStart=0
    var pad=CGPoint.zero,drag=CGPoint.zero,pressPos=CGPoint.zero,at = -100.0
    var counter=0,status="",keyCount=0
    var section=0
    var age=0.0,t=0.0
    var state=ActionState()
    var origin:CGPoint {pt(436,83)+drag}
    let scale:CGFloat=0.638
    init(){
        pilot.set(.trial,at:0);pilot.director.randomSeed=5416
        pilot.nextBlink=1.74;pilot.nextLook=1.85
    }
    mutating func step(_ frame:Int) {
        t=Double(frame)/Double(fps)
        let n=sections.lastIndex(where:{$0.start<=t}) ?? 0
        age=t-sections[n].start
        let k=frame-Int((sections[n].start*Double(fps)).rounded())
        if n != section {
            counter=0;status="";at = -100;section=n
            switch n {
            case 1:pilot.set(.live,at:t);pilot.nextBlink=t+1.53
            case 2:pilot.director.setScene(.music,t);pilot.nextBlink=t+2.04
            case 3:pilot.director.setScene(.video,t);pilot.director.lastInteraction=t-4;pilot.nextBlink=t+2.11
            case 4:pilot.nextBlink=t+1.54
            case 5:pilot.director.current=nil;pilot.nextBlink=t+3.2
            case 6:pilot.nextBlink=t+3.1
            default:break
            }
        }
        switch section {
        case 0:
            if current<keySamples.count && keySamples[current].0==k {
                let item=keySamples[current]
                if let z=Zone.physical(item.1) {
                    active=z;pilot.tap(z,t,manual:true);pressed=item.2;keyStart=k
                }
                current+=1
            }
        case 1:
            pad=pt(0.86*sin(3.4*age),-0.74*sin(4.7*age+0.32))
            if age<2.43 {pilot.mouse(pad,t,clicked:k==22 || k==56)}
            status=k>20 && k<33 || k>56 && k<67 ? "轻点一下":"移动指尖"
        case 2:
            if k==81 {pilot.director.play(.hum,t)}
            status=age<2.7 || age>7.15 ? "轻轻点头":"扶耳哼歌"
        case 3:
            if k==28 {pilot.director.play(.agree,t)}
            if k==86 {pilot.director.play(.laugh,t)}
            if k==195 {pilot.director.play(.doubt,t)}
            status=age<0.93 ? "抱臂陪看":age<2.86 ? "点头认可":age<6.45 ? "捧腹大笑":"侧眼嫌弃"
        case 4:
            if k==6 {pilot.director.setScene(.quiet,t)}
            let burst:[Zone]=[.qw,.op,.rt,.hj,.fg,.yu,.asRow,.lRow,.zc,.slash,.vb,.nm,.space,.enter]
            if age<5.13 && age*12.0>=Double(keyCount) {
                let z=burst[keyCount%burst.count]
                pilot.tap(z,t);active=z;keyStart=k;keyCount+=1
            }
            status=age<2.78 ? "持续快打":age<5.24 ? "用力敲键":"甩甩手腕"
        case 5:
            let taps:[(Int,PetPart,CGPoint,String)]=[(3,.head,pt(916,205),"摸摸头"),(62,.headphone,pt(1120,359),"掀开耳罩"),(137,.belly,pt(812,584),"戳一下"),(168,.belly,pt(821,579),"护住肚子")]
            if let hit=taps.first(where:{$0.0==k}) {
                pilot.director.touch(hit.1,t);pressPos=hit.2;status=hit.3;at=t
            }
        case 6:
            if k<=55 {
                let a=Double(k)/55
                let pos=pt(-62*sin(2*Double.pi*a),-42*sin(Double.pi*a))
                pilot.director.drag((pos-drag)*1.4,t);drag=pos
                status="被拎起来"
            }
            if k==56 {pilot.director.endDrag(t);status="落地回弹"}
            if k==73 {status="整理耳机"}
        case 7:
            if k==11 {pilot.targetAngle=0}
            if k==70 {pilot.targetAngle=108}
            if k==104 {pilot.director.play(.pat,t)}
        default:break
        }
        // Fixed choices keep the illustration reproducible across export runs.
        if t>=pilot.nextLook {pilot.nextLook=t+2.56;pilot.gazeTarget=pt(0.16*cos(1.31*t),-0.18+0.28*sin(t))}
        let before=pilot.blinkIndex
        state=pilot.step(t)
        if pilot.blinkIndex != before {pilot.nextBlink=t+3.75}
    }
}

private let small=NSFont.systemFont(ofSize:18,weight:.medium)
private let semibold=NSFont.systemFont(ofSize:21,weight:.semibold)
private let digit=NSFont.monospacedDigitSystemFont(ofSize:16,weight:.medium)
private let letters=NSFont.monospacedSystemFont(ofSize:16,weight:.semibold)
private let titleFace=NSFont.systemFont(ofSize:49,weight:.bold)
private let tagFace=NSFont.systemFont(ofSize:24,weight:.semibold)

private func background()->CGImage {
    drawScene(viewport){c in
        c.ramp(CGPath(rect:viewport,transform:nil),[ink(0xfffefb),ink(0xf7f6fb),ink(0xefeff7)],[0,0.56,1],pt(70,30),pt(795,764))
        c.haze(CGRect(x:376,y:-328,width:973,height:1010),0xffecb4,0.36)
        c.haze(CGRect(x:698,y:404,width:1112,height:637),0xdbdcfc,0.33)
        c.haze(CGRect(x:277,y:547,width:1025,height:236),0xbcbdd4,0.33,4)
        c.setStrokeColor(ink(black));c.setLineWidth(3.1);c.setLineCap(.round)
        let band=path{p in p.m(59,58);p.c(59,34,88,34,88,58)}
        c.addPath(band);c.strokePath()
        for x:CGFloat in [55.7,81.5] {
            c.fillShape(rounded(CGRect(x:x,y:54,width:10,height:15),5),ink(black))
            c.fillShape(rounded(CGRect(x:x+2.1,y:56.7,width:5.8,height:10),2.9),ink(golden))
        }
        textAt("奶蛙桌宠",107,54,semibold,black,ctx:c)
        textAt("互动演示",225,54,small,purple,ctx:c)
        c.setFillColor(ink(black,0.16));c.fill(CGRect(x:210,y:45,width:1,height:20))
        c.setFillColor(ink(black,0.1));c.fill(CGRect(x:57,y:697,width:1166,height:1))
    }
}
private func dot(_ c:CGContext,_ p:CGPoint,_ r:CGFloat,_ hue:Int,_ opacity:CGFloat=1){
    c.setFillColor(ink(hue,opacity));c.fillEllipse(in:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
}
private func pointLabel(_ c:CGContext,_ status:String,_ y:CGFloat=444){
    dot(c,pt(65,y),6,0xf2af16)
    textAt(status,85,y,tagFace,black,ctx:c)
}
private func touchHalo(_ c:CGContext,_ p:CGPoint,_ a:CGFloat) {
    if a>=0 && a<1 {
        c.scoped {
            c.setAlpha(1-ease(a));dot(c,p,10,0xffffff);dot(c,p,6,black)
            let r=14+29*ease(a)
            c.setLineWidth(3.4);c.setStrokeColor(ink(0xffffff,0.93))
            c.strokeEllipse(in:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
        }
    }
}
private extension Reel {
    func layout(_ c:CGContext,_ bg:CGImage,_ art:Theatre) {
        c.paint(bg,viewport)
        let ch=sections[section]
        let step=Double(section+1)
        textAt(String(format:"%02d  /  %02d",Int(step),sections.count),1222,56,digit,purple,right:true,ctx:c)
        let show=ease(age/0.24)
        let fadeStart=section==0 ? 1:show
        let end=sections.indices.contains(section+1) ? sections[section+1].start:50
        let fadeEnd=section==sections.count-1 ? 1:ease((end-t)/0.18)
        c.scoped {
            c.translateBy(x:origin.x,y:origin.y)
            c.scaleBy(x:scale,y:scale);c.translateBy(x:-stage.minX,y:-stage.minY)
            art.perform(c,state)
            if section==5 {touchHalo(c,pressPos,(t-at)/0.72)}
            if section==6 {touchHalo(c,pt(928,221),age<1.83 ? 0.10:(age-1.83)/0.58)}
        }
        c.scoped {
            c.setAlpha(fadeStart*fadeEnd);c.beginTransparencyLayer(auxiliaryInfo:nil)
            let key=section==0
            let y:CGFloat=key ? 193:260
            let drift=(1-fadeStart)*10
            c.translateBy(x:0,y:drift)
            textAt(ch.title,55,y,titleFace,black,ctx:c)
            textAt(ch.note,58,y+62,.systemFont(ofSize:23,weight:.regular),0x676678,ctx:c)
            switch section {
            case 0:
                let dt=t*30-Double(keyStart)
                let lit=ease(dt/2.6)*(1-ease((dt-8)/4))
                for z in Zone.allCases {
                    let row=z.rawValue/4,col=z.rawValue%4
                    let box=CGRect(x:58+92*col,y:327+row*51,width:86,height:42)
                    cap(c,box,z==active ? lit:0,z.label,row<3 ? letters:small,10)
                }
                let side=active.side == .near ? "左手":"右手"
                let word=active.rawValue<12 ? pressed+"    "+side+"  ·  "+active.name:pressed+"    "+side
                pointLabel(c,word,578)
            case 1:
                let padBox=CGRect(x:58,y:381,width:330,height:161)
                cap(c,padBox,0,"",small,20)
                let location=pt(padBox.midX+pad.x*136,padBox.midY+pad.y*61)
                let r=clamp((t-pilot.lastClick)/0.39)
                dot(c,location,21+25*r,golden,r>=1 ? 0.23:0.50*(1-r))
                dot(c,location,8,black)
                pointLabel(c,status,593)
            case 2:
                for i in 0..<21 {
                    let p=Double(i)
                    let e=abs(sin(p*0.31-t*3.4))*0.47+abs(sin(p*0.64+t*1.78))*0.53
                    let size=9+85*e*(0.43+0.57*sin(p*Double.pi/20))
                    c.fillShape(rounded(CGRect(x:59+p*14,y:427-size/2,width:7,height:size),3.5),ink(0xf5b51c,0.5+0.5*e))
                }
                pointLabel(c,status,528)
            case 3:
                for (i,s) in ["抱臂陪看","点头认可","捧腹大笑","侧眼嫌弃"].enumerated(){
                    let y:CGFloat=405+CGFloat(i)*46
                    if s==status {pointLabel(c,s,y)}
                    else {dot(c,pt(65,y),4,0xceccd7);textAt(s,85,y,semibold,0x908c9a,ctx:c)}
                }
            case 4:
                let tick=age*12
                for i in 0..<16 {
                    let x=58+CGFloat(i)*21
                    let glow=clamp(1-abs(tick.truncatingRemainder(dividingBy:16)-Double(i))/4)*ease((5.3-age)/0.25)
                    let h=8+glow*(age<2.78 ? 42:90)
                    c.fillShape(rounded(CGRect(x:x,y:476-h,width:12,height:h),5),ink(glow>0.025 ? (age<2.78 ? golden:0xe77941):0xdedce7))
                }
                pointLabel(c,status,532)
            case 5,6:
                pointLabel(c,status,428)
            case 7:
                textAt("\(Int(state.fold.degrees.rounded()))°",56,425,.monospacedDigitSystemFont(ofSize:53,weight:.semibold),black,ctx:c)
                c.fillShape(rounded(CGRect(x:59,y:489,width:329,height:7),3.5),ink(0xdddbe4))
                let w=state.fold.degrees/135*329
                if w>0.1 {c.fillShape(rounded(CGRect(x:59,y:489,width:w,height:7),3.5),ink(golden))}
                dot(c,pt(59+w,492.5),11,black);dot(c,pt(59+w,492.5),5.5,0xffffff)
            default:break
            }
            textAt(ch.foot,58,747,small,0x555463,ctx:c)
            c.endTransparencyLayer()
        }
        for (i,item) in sections.enumerated() {
            let start=item.start,end=i<sections.count-1 ? sections[i+1].start:50
            let x=916+CGFloat(i)*39
            c.fillShape(rounded(CGRect(x:x,y:744,width:32,height:5),2.5),ink(black,0.12))
            let amount=clamp((t-start)/(end-start))
            if amount>0.02 {c.fillShape(rounded(CGRect(x:x,y:744,width:32*amount,height:5),2.5),ink(black))}
        }
    }
}

@main struct Showcase {
    static func main()throws {
        let art=Theatre(try SourceArt(URL(fileURLWithPath:"Assets",isDirectory:true)))
        let sample=CommandLine.arguments.contains("--sample")
        let bg=background()
        if CommandLine.arguments.contains("--contacts"){
            let frames=[388,392,394,395,396,398,531,535,539,541,543,545,616,620,624,626,628,632,798,801,802,803,804,805,891,898,903,907,912,915,1248,1250,1252,1255,1262,1285]
            var preview=Reel()
            let w=232,h=174
            let shot=drawScene(CGRect(x:0,y:0,width:6*w,height:6*h),background:0x30303b) { c in
                for i in 0...frames.last! {
                    preview.step(i)
                    guard let k=frames.firstIndex(of:i) else{continue}
                    c.scoped {
                        c.translateBy(x:CGFloat(w*(k%6)),y:CGFloat(h*(k/6)))
                        c.clip(to:CGRect(x:0,y:0,width:w,height:h))
                        c.scaleBy(x:CGFloat(w)/stage.width,y:CGFloat(h)/stage.height)
                        c.translateBy(x:-stage.minX,y:-stage.minY)
                        art.perform(c,preview.state)
                    }
                }
            }
            exportPNG(shot,".build/Tests/motionReview.png")
            return
        }
        var reel=Reel()
        for i in 0..<total {
            reel.step(i)
            if sample && ![9,28,49,69,175,245,344,429,592,666,747,898,917,940,985,1061,1188,1285,1398,1477].contains(i){continue}
            autoreleasepool {
                let stride=width*4
                let c=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:stride,space:space,bitmapInfo:pixelLayout)!
                c.translateBy(x:0,y:CGFloat(height));c.scaleBy(x:1,y:-1)
                c.interpolationQuality = .high
                reel.layout(c,bg,art)
                if sample {exportPNG(c.makeImage()!,".build/Tests/reel\(i).png")}
                else {FileHandle.standardOutput.write(Data(bytesNoCopy:c.data!,count:stride*height,deallocator:.none))}
            }
        }
    }
}
