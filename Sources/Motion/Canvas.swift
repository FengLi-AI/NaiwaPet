import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let pixelLayout=CGImageAlphaInfo.premultipliedFirst.rawValue|CGBitmapInfo.byteOrder32Little.rawValue
let canvas = CGRect(x: 0, y: 0, width: 1536, height: 1024)
let stage = CGRect(x: 58, y: 43, width: 1280, height: 960)

func ink(_ code: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat((code>>16)&255)/255, CGFloat((code>>8)&255)/255, CGFloat(code&255)/255, a])!
}
func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint {CGPoint(x: x,y: y)}
func path(_ draw: (CGMutablePath)->Void) -> CGPath {
    let p=CGMutablePath()
    draw(p)
    return p
}
extension CGMutablePath {
    func m(_ x:CGFloat,_ y:CGFloat){move(to:pt(x,y))}
    func l(_ x:CGFloat,_ y:CGFloat){addLine(to:pt(x,y))}
    func q(_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat){addQuadCurve(to:pt(u,v),control:pt(x,y))}
    func c(_ x:CGFloat,_ y:CGFloat,_ s:CGFloat,_ t:CGFloat,_ u:CGFloat,_ v:CGFloat){addCurve(to:pt(u,v),control1:pt(x,y),control2:pt(s,t))}
    func z(){closeSubpath()}
}
extension CGContext {
    func scoped(_ f: ()->Void) {saveGState(); f(); restoreGState()}
    func paint(_ image:CGImage, _ rect:CGRect = canvas) {
        scoped {
            translateBy(x:rect.minX, y:rect.maxY)
            scaleBy(x:1,y:-1)
            draw(image,in:CGRect(origin:.zero,size:rect.size))
        }
    }
    func fillShape(_ p:CGPath,_ color:CGColor) {
        addPath(p);setFillColor(color);fillPath()
    }
    func within(_ p:CGPath, _ f: ()->Void) {
        scoped {addPath(p);clip(using:.evenOdd);f()}
    }
    func ramp(_ p:CGPath, _ c:[CGColor], _ loc:[CGFloat],_ start:CGPoint,_ end:CGPoint) {
        within(p) {
            let g=CGGradient(colorsSpace:space,colors:c as CFArray,locations:loc)!
            drawLinearGradient(g,start:start,end:end,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        }
    }
    func haze(_ box:CGRect, _ color:Int,_ alpha:CGFloat, _ degrees:CGFloat=0) {
        scoped {
            translateBy(x:box.midX,y:box.midY);rotate(by:degrees * .pi/180)
            scaleBy(x:box.width/2,y:box.height/2)
            let g=CGGradient(colorsSpace:space,colors:[ink(color,alpha),ink(color,alpha*0.60),ink(color,alpha*0.17),ink(color,0)] as CFArray,locations:[0,0.40,0.72,1])!
            drawRadialGradient(g,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:1,options:[])
        }
    }
    func rotateAt(_ x:CGFloat,_ y:CGFloat,_ radians:CGFloat) {
        translateBy(x:x,y:y);rotate(by:radians);translateBy(x:-x,y:-y)
    }
}
func loadPNG(_ url: URL) throws -> CGImage {
    guard let src=CGImageSourceCreateWithURL(url as CFURL,nil),
          let img=CGImageSourceCreateImageAtIndex(src,0,[kCGImageSourceShouldCacheImmediately:true] as CFDictionary) else {
        throw NSError(domain:"NaiwaPet",code:1,userInfo:[NSLocalizedDescriptionKey:"无法载入原画 \(url.lastPathComponent)"])
    }
    return img
}
func drawScene(_ rect:CGRect = stage, scale: CGFloat=1, background:Int?=nil, _ draw:(CGContext)->Void) -> CGImage {
    let w=Int((rect.width*scale).rounded()),h=Int((rect.height*scale).rounded())
    let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:space,bitmapInfo:pixelLayout)!
    ctx.translateBy(x:0,y:CGFloat(h))
    ctx.scaleBy(x:scale,y:-scale)
    ctx.translateBy(x:-rect.minX,y:-rect.minY)
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    if let n=background {ctx.setFillColor(ink(n));ctx.fill(rect)}
    draw(ctx)
    return ctx.makeImage()!
}
// A CGImage crop may still have an ImageIO provider for the whole PNG.
func spriteCrop(_ source:CGImage,_ rect:CGRect)->CGImage {
    drawScene(rect){c in
        c.interpolationQuality = .none
        c.paint(source)
    }
}
func exportPNG(_ im:CGImage,_ path:String) {
    let u=URL(fileURLWithPath:path)
    let dst=CGImageDestinationCreateWithURL(u as CFURL,UTType.png.identifier as CFString,1,nil)!
    CGImageDestinationAddImage(dst,im,nil)
    precondition(CGImageDestinationFinalize(dst),"PNG export failed")
}

extension CGContext {
    // Soften the seams where neighboring painted cels overlap. A narrow
    // feather only affects their shared border, never the whole scene.
    func cel(_ p:CGPath, feather w:CGFloat, paint:()->Void) {
        scoped {
            beginTransparencyLayer(auxiliaryInfo:nil)
            within(p,paint)
            setLineJoin(.round)
            setBlendMode(.destinationOut)
            let n=max(12,min(60,Int(w.rounded(.up))))
            for i in (1...n).reversed() {
                let u=CGFloat(i)/CGFloat(n)
                setLineWidth(w*2*u)
                setStrokeColor(ink(0x000000,1/CGFloat(i)))
                addPath(p);strokePath()
            }
            endTransparencyLayer()
        }
    }
}
