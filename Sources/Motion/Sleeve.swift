import CoreGraphics
import Foundation

struct StrokeEdge {
    let a,b,c,d:CGPoint
    init(_ a:CGPoint,_ b:CGPoint,_ c:CGPoint,_ d:CGPoint){self.a=a;self.b=b;self.c=c;self.d=d}
    func point(_ t:CGFloat)->CGPoint {
        let u=1-t
        return a*(u*u*u) + b*(3*u*u*t) + c*(3*u*t*t) + d*(t*t*t)
    }
    func forward(_ p:CGMutablePath){p.addCurve(to:d,control1:b,control2:c)}
    func back(_ p:CGMutablePath){p.addCurve(to:a,control1:c,control2:b)}
}
struct Span {
    var upper,lower:StrokeEdge
    var contour:CGPath {path{p in
        p.move(to:upper.a);upper.forward(p);p.addLine(to:lower.d)
        lower.back(p);p.z()
    }}
}
// The two continuous gradients run across the arm from the soft rim light
// through the golden underside. They are paint values, independent of pose.
private let warmNear:[[Int]] = [
    [0xffedc6,0xfedb9b,0xfece7e,0xfec06b,0xf3ad59,0xdb9348,0xbc7b40,0xaf7035],
    [0xfff7cb,0xffe794,0xfedd6f,0xfed155,0xfec13e,0xeeab2a,0xd59227,0xbc7923],
    [0xfff9d1,0xfee98f,0xfee16c,0xfed84f,0xfec934,0xf4b423,0xdc9e21,0xd5941f],
    [0xfff9d1,0xfeea8f,0xfee26a,0xfed850,0xfecb35,0xf7b823,0xde9f24,0xd7991e],
    [0xfff8cf,0xfeea94,0xfee26d,0xfed84d,0xfeca33,0xf8b821,0xe3a31f,0xdb9b1d],
    [0xfff7ce,0xfeeb99,0xfde16d,0xfed84e,0xfecb34,0xfabb24,0xecac23,0xe5a627],
    [0xfff6ce,0xfeeb9b,0xfee371,0xfed951,0xfecc35,0xfabb26,0xeeb027,0xe6aa2b],
    [0xfff4c2,0xfeea94,0xfee26e,0xfeda52,0xfdcd38,0xfcbf2a,0xf0b32e,0xedb136],
    [0xfeeaa0,0xfee88e,0xfde16f,0xfedb55,0xfed03d,0xffc32f,0xf7bb37,0xf4b93f],
    [0xfedb70,0xffe37f,0xfee16c,0xfeda55,0xfed23f,0xfec736,0xfcc23d,0xfac142],
    [0xfece40,0xfed24b,0xfed44f,0xfed140,0xfdcb39,0xfdca3b,0xfecc44,0xfecc45]
]
private let warmFar:[[Int]] = [
    [0xffd6b0,0xfcc48e,0xfaba7c,0xf7af6b,0xeea45e,0xcc8446,0xbd793f,0xb6763e],
    [0xffe7bd,0xfed69d,0xfec980,0xfdbd6a,0xf6af59,0xe89d45,0xc68036,0xc37f37],
    [0xfff5c9,0xfee490,0xfedb70,0xfecf58,0xffc443,0xf6b12e,0xda9923,0xd49423],
    [0xfff6ce,0xfee98f,0xfee169,0xfed950,0xfecd37,0xfabc24,0xe2a222,0xd5931c],
    [0xfff8d3,0xfeea8f,0xfee46c,0xfeda4e,0xfece37,0xfbba1f,0xe3a01d,0xd38916],
    [0xfff8cf,0xfeeb96,0xfee36b,0xfed94d,0xfecb30,0xfab81b,0xde9610,0xc77c0e],
    [0xfff8d5,0xfeeb9b,0xfee26c,0xfed749,0xfec82c,0xf7b316,0xd98d06,0xc37707],
    [0xfff8d6,0xfeec9c,0xfee36e,0xfed84a,0xfec92e,0xf7b113,0xcc8003,0xb66d02],
    [0xfff6cd,0xfeea9a,0xfee16c,0xfed64b,0xfec930,0xf9b517,0xd47c02,0xba6800],
    [0xfff2c9,0xfee593,0xfedc66,0xfed44c,0xfeca36,0xfdbc1e,0xe29515,0xda8507],
    [0xffdf9d,0xfdcb6b,0xfbc03c,0xfdc031,0xfec12c,0xfec22c,0xfec634,0xfec940]
]
private let bands=112
private func colors(_ p:[[Int]])->[CGGradient] {
    let loc:[CGFloat]=[0,0.10,0.25,0.43,0.62,0.80,0.94,1.0]
    return (0..<bands).map { i in
        let s=(CGFloat(i)+0.5)*10/CGFloat(bands)
        let k=min(9,Int(s))
        let rgb=(0..<8).map { j ->CGColor in
            let a=p[k][j],b=p[k+1][j]
            let data:[CGFloat]=[16,8,0].map { bit in
                let u=CGFloat((a>>bit)&255),v=CGFloat((b>>bit)&255)
                return mix(u,v,s-CGFloat(k))/255
            }
            return CGColor(colorSpace:space,components:data+[1])!
        }
        return CGGradient(colorsSpace:space,colors:rgb as CFArray,locations:loc)!
    }
}
private let nearInk=colors(warmNear),farInk=colors(warmFar)
extension Span {
    func shade(_ c:CGContext, _ side:Side) {
        let swatch=side == .near ? nearInk:farInk
        c.within(contour) {
            c.setShouldAntialias(false)
            var a=upper.a,b=lower.a
            let group=abs(c.ctm.a)<0.43 ? 2:1
            for base in stride(from:0,to:bands,by:group) {
                let i=base+group-1
                let end=CGFloat(i+1)/CGFloat(bands)
                let a2=upper.point(end),b2=lower.point(end)
                let ll=pointLerp(a,a2,0.5),rr=pointLerp(b,b2,0.5)
                let across=(rr-ll)*0.04
                let startA=a-(a2-a)*0.4-across,startB=b-(b2-b)*0.4+across
                let stopA=a2+(a2-a)*0.4-across,stopB=b2+(b2-b)*0.4+across
                let tangent=(a2-a)+(b2-b)
                let normal=pt(-tangent.y,tangent.x)
                let delta=rr-ll
                let k=(delta.x*normal.x+delta.y*normal.y)/max(0.001,normal.x*normal.x+normal.y*normal.y)
                let axis=normal*k
                let endPoint = hypot(axis.x,axis.y)>0.48*hypot(delta.x,delta.y) ? ll+axis:rr
                c.scoped {
                    c.addLines(between:[startA,startB,stopB,stopA]);c.closePath()
                    c.clip()
                    c.drawLinearGradient(swatch[i],start:ll,end:endPoint,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
                }
                a=a2;b=b2
            }
        }
    }
}
