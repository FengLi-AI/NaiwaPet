import Foundation
import CoreGraphics

// Anatomical left is the hand nearest the viewer in this three-quarter view.
enum Side {
    case far, near
    var caption:String {self == .near ? "左手 · 近侧":"右手 · 远侧"}
}
struct Landing {
    var point:CGPoint
    var finger:Int
    var half:CGFloat
    init(_ x:CGFloat,_ y:CGFloat,_ f:Int,_ w:CGFloat=12) {
        point=pt(x,y);finger=f;half=w
    }
}
// Group by physical ANSI positions. The slant of the illustrated keyboard
// determines the actual centers of the key caps, in illustration coordinates.
enum Zone:Int, CaseIterable {
    case qw,rt,yu,op,asRow,fg,hj,lRow,zc,vb,nm,slash,space,enter,erase,arrows
    var side:Side {
        switch self {
        case .qw,.rt,.asRow,.fg,.zc,.vb,.space:return .near
        default:return .far
        }
    }
    var name:String {
        ["左上","中左上","中右上","右上","左中","中左","中右","右中","左下","中左下","中右下","右下","空格","回车","退格","方向键"][rawValue]
    }
    var label:String {
        ["Q W E","R T","Y U I","O P [ ]","A S D","F G","H J K","L ; '","Z X C","V B","N M",", . /","空格","回车","退格","方向键"][rawValue]
    }
    var landing:Landing {
        switch self {
        case .qw: return Landing(600,879,1,17.3)
        case .asRow: return Landing(630,833,1,10.4)
        case .zc: return Landing(669,830,1,10.6)
        case .rt: return Landing(575,825,0,10.6)
        case .fg: return Landing(586,798,0,10.5)
        case .vb: return Landing(625,796,0,10.8)
        case .yu: return Landing(541,764,3,10.6)
        case .hj: return Landing(558,744,3,10.6)
        case .nm: return Landing(561,711,3,10.9)
        case .op: return Landing(501,731,1,10.4)
        case .lRow: return Landing(493,694,1,10.4)
        case .slash: return Landing(517,679,1,10.4)
        case .space: return Landing(612,748,0,57.5)
        case .enter: return Landing(514,710,2,10)
        case .erase: return Landing(466,635,1,9.8)
        case .arrows: return Landing(498,667,0,10.6)
        }
    }
    static func physical(_ code:UInt16)->Zone? {
        switch code {
        case 12,13,14,18,19,20,48,50,53,122,120,99,10: return .qw
        case 15,17,21,23,118,96: return .rt
        case 16,32,34,22,26,28,97,98,100: return .yu
        case 31,35,33,30,25,29,24,27,42,101,109,103,111,89,91,92,67,69,75,78,81: return .op
        case 0,1,2: return .asRow
        case 3,5: return .fg
        case 4,38,40: return .hj
        case 37,41,39,86,87,88: return .lRow
        case 6,7,8: return .zc
        case 9,11: return .vb
        case 45,46: return .nm
        case 43,47,44,65,82,83,84,85: return .slash
        case 49,102,104: return .space
        case 36,76: return .enter
        case 51,117,71: return .erase
        case 123...126,115,116,119,121: return .arrows
        default: return nil
        }
    }
    // A rounded key drawn in the existing two screen-space deck axes.
    var cap:CGPath {
        let k=landing
        let p=self == .space ? pt(593,734):k.point
        var plane=CGAffineTransform(a:0.982,b:0.749,c:-1.0,d:0.313,tx:p.x,ty:p.y)
        return CGPath(roundedRect:CGRect(x:-k.half,y:-12.7,width:k.half*2,height:25.4),cornerWidth:3.6,cornerHeight:3.6,transform:&plane)
    }
}
func clamp(_ v:CGFloat,_ low:CGFloat=0,_ high:CGFloat=1)->CGFloat {max(low,min(high,v))}
func mix(_ a:CGFloat,_ b:CGFloat,_ t:CGFloat)->CGFloat { a+(b-a)*t }
func ease(_ raw:CGFloat)->CGFloat {let u=clamp(raw);return u*u*(3-2*u)}
func pointLerp(_ a:CGPoint,_ b:CGPoint,_ k:CGFloat)->CGPoint {pt(mix(a.x,b.x,k),mix(a.y,b.y,k))}
extension CGPoint {
    static func + (a:CGPoint,b:CGPoint)->CGPoint {pt(a.x+b.x,a.y+b.y)}
    static func - (a:CGPoint,b:CGPoint)->CGPoint {pt(a.x-b.x,a.y-b.y)}
    static func * (a:CGPoint,b:CGFloat)->CGPoint {pt(a.x*b,a.y*b)}
    func rotated(_ theta:CGFloat,around base:CGPoint) -> CGPoint {
        let d=self-base
        return base+pt(d.x*cos(theta)-d.y*sin(theta),d.x*sin(theta)+d.y*cos(theta))
    }
}
