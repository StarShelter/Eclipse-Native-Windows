import SwiftUI
import CoreText
import UIKit

func silver(_ value: Double) -> Color { Color.white.opacity(clamp(value)) }
func polar(_ r: Double, _ a: Double) -> CGPoint { CGPoint(x:r*cos(a),y:r*sin(a)) }
func square(_ point: CGPoint, _ r: Double) -> CGRect { CGRect(x:point.x-r,y:point.y-r,width:2*r,height:2*r) }

/// One rasterization per pair, not one text layout per frame. The two cells
/// share a baseline and fixed advances, including at 09/10 and 59/00.
enum SecondNumerals {
    static let size = CGSize(width: 30, height: 26)
    static let images: [Image?] = {
        let scale: CGFloat = 3
        let font = UIFont.monospacedDigitSystemFont(ofSize: 22.5, weight: .regular) as CTFont
        let characters = Array("0123456789".utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        guard CTFontGetGlyphsForCharacters(font, characters, &glyphs, characters.count),
              let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return Array(repeating: nil, count: 60) }
        let paths = glyphs.map { CTFontCreatePathForGlyph(font, $0, nil) }
        let bounds = CGRect(origin: .zero, size: size)
        let baseline = (size.height - CTFontGetCapHeight(font)) / 2
        context.scaleBy(x: scale, y: scale)
        context.setFillColor(gray: 1, alpha: 1)
        return (0..<60).map { value -> Image? in
            context.clear(bounds)
            for (column, digit) in [value / 10, value % 10].enumerated() {
                guard let path = paths[digit] else { return nil }
                let center = size.width / 2 + (column == 0 ? -6.38 : 6.38)
                context.saveGState()
                context.translateBy(x: center - path.boundingBoxOfPath.midX, y: baseline)
                context.addPath(path)
                context.fillPath()
                context.restoreGState()
            }
            guard let image = context.makeImage() else { return nil }
            return Image(decorative: image, scale: scale).interpolation(.high)
        }
    }()
}

extension GraphicsContext {
    func moved(_ x: Double,_ y: Double,_ rotation: Double = 0) -> Self {
        var c = self
        c.translateBy(x:x,y:y)
        if rotation != 0 { c.rotate(by:.radians(rotation)) }
        return c
    }
    func dimmed(_ amount: Double) -> Self {
        var c = self
        c.opacity *= clamp(amount)
        return c
    }
    func line(_ p: CGPoint,_ q: CGPoint,_ light: Double,_ width: Double = 1) {
        var path = Path()
        path.move(to:p)
        path.addLine(to:q)
        stroke(path,with:.color(silver(light)),lineWidth:width)
    }
    func dot(_ point: CGPoint,_ radius: Double,_ light: Double) {
        fill(Path(ellipseIn:square(point,radius)),with:.color(silver(light)))
    }
    func arc(_ r: Double,_ light: Double,_ width: Double = 1,_ from: Double = 0,_ to: Double = tau) {
        guard r > 0 && to > from && light > 0 else { return }
        var path = Path()
        if to-from >= tau-1e-7 { path.addEllipse(in:square(.zero,r)) }
        else { path.addArc(center:.zero,radius:r,startAngle:.radians(from),endAngle:.radians(to),clockwise:false) }
        stroke(path,with:.color(silver(light)),lineWidth:width)
    }
    func artwork(_ name: String, at point: CGPoint = .zero, radius: Double, angle: Double = 0) {
        moved(point.x,point.y,angle).draw(Image(name),in:square(.zero,radius))
    }
    func glow(_ pt: CGPoint,_ radius: Double,_ strength: Double) {
        var c = self
        c.blendMode = .plusLighter
        let gradient = Gradient(stops: [.init(color:silver(strength),location:0),
            .init(color:silver(strength*0.41),location:0.31),
            .init(color:silver(strength*0.12),location:0.60),.init(color:.clear,location:1)])
        c.fill(Path(ellipseIn:square(pt,radius)),with:.radialGradient(gradient,center:pt,startRadius:0,endRadius:radius))
    }
    func shade(_ pt: CGPoint,_ r: Double,_ ratio: Double) {
        var c = moved(pt.x,pt.y)
        c.scaleBy(x:1,y:ratio)
        c.fill(Path(ellipseIn:square(.zero,r)),with:.radialGradient(Gradient(colors:[.black,.black,.clear]),center:.zero,startRadius:0,endRadius:r))
    }
    func star(_ pt: CGPoint, radius: Double, angle: Double = 0) {
        let c = moved(pt.x,pt.y,angle)
        c.glow(.zero,2.3*radius,0.65)
        var star = Path()
        for i in 0..<8 {
            let a = .pi*Double(i)/4
            let p = polar(i%2 == 0 ? radius : radius*0.245,a)
            if i == 0 { star.move(to:p) } else { star.addLine(to:p) }
        }
        star.closeSubpath()
        c.fill(star,with:.color(.white))
        c.dot(.zero,radius*0.34,1)
    }
    func lettering(_ s: String,_ x: Double,_ y: Double,_ size: Double,_ light: Double,
                   width: Double? = nil, tracking: Double = 0, thin: Bool = false) {
        let font = Font.system(size:size,weight:thin ? .light : .regular)
        let label = Text(verbatim:s).font(font).monospacedDigit().tracking(tracking).foregroundColor(silver(light))
        let rendered = resolve(label)
        var c = moved(x,y)
        if let width {
            let actual = rendered.measure(in:CGSize(width:1000,height:300)).width
            c.scaleBy(x:width/max(actual,1),y:1)
        }
        c.draw(rendered,at:.zero,anchor:.center)
    }
}
