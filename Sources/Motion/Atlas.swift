import Foundation
import CoreGraphics

// The app ships with a bounded, read-only table of illustrated cels. Only
// the pose about to be displayed needs to be decompressed, never the whole strip.
final class Atlas {
    static let signature=Data("NL-A03c\n".utf8)
    struct Entry {
        let lit:Range<Int>
        let plain:Range<Int>
    }
    let table:[Entry]
    let storage:Data
    init?(_ url:URL) {
        guard let data=try? Data(contentsOf:url,options:.mappedIfSafe),data.starts(with:Self.signature) else {return nil}
        var offset=Self.signature.count,entries=[Entry]()
        func part()->Range<Int>? {
            guard offset+4<=data.count else{return nil}
            let length=Int(data.withUnsafeBytes{$0.loadUnaligned(fromByteOffset:offset,as:UInt32.self).littleEndian})
            offset+=4
            guard length<=2097152 && length<=data.count-offset else{return nil}
            defer {offset+=length}
            return offset..<(offset+length)
        }
        for _ in 1...KeyFrames.total {
            guard let lit=part(),!lit.isEmpty,let plain=part() else{return nil}
            entries.append(Entry(lit:lit,plain:plain.isEmpty ? lit:plain))
        }
        guard offset==data.count else{return nil}
        table=entries;storage=data
    }
    func image(_ id:Int,glow:Bool)->CGImage? {
        guard id>=1 && id<=table.count else{return nil}
        let entry=table[id-1]
        let range=glow ? entry.lit:entry.plain
        let compressed=storage.subdata(in:range) as NSData
        guard let raster=try? compressed.decompressed(using:.lzfse) else {return nil}
        let rect=KeyFrames.pose(id).side == .far ? farRegion:nearRegion
        let w=Int(rect.width*KeyFrames.resolution),h=Int(rect.height*KeyFrames.resolution)
        let pitch=raster.length/h
        guard raster.length==pitch*h && pitch>=w*4 && pitch<=w*4+256,
              let src=CGDataProvider(data:raster as CFData) else{return nil}
        return CGImage(width:w,height:h,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:pitch,space:space,
            bitmapInfo:CGBitmapInfo(rawValue:pixelLayout),provider:src,
            decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }
}
