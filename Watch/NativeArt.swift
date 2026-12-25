import Foundation
import CoreGraphics
import CoreText
import UIKit

/// Full-bleed artwork for the 46 mm Modular experiment. All internal distances
/// are in physical screen pixels, with +y pointing down. Images use 2x scale.
enum NativeArt {
    // The host centers each image on the chosen slot. A 688 px canvas reaches
    // x=416 from the left slot and x=0 from the right slot.
    static let backgroundCenterY: CGFloat = 280
    static let clockCenter = CGPoint(x:344, y:433.4)
    static let leftClockCenter = CGPoint(x:72, y:433.4)
    static let backgroundPixels = CGSize(width:416, height:600)
    static let clockPixels = CGSize(width:688, height:696)
    static let screenPixels = CGSize(width:416, height:496)

    static func background(phase: Bool, frame: Int = 0, count: Int = 1,
                           battery: Float = -1) -> UIImage {
        image(size:backgroundPixels, center:CGPoint(x:208, y:backgroundCenterY), opaque:false) {
            drawBackground($0, phase:phase, frame:frame, count:count, battery:battery)
        }
    }

    static func clock(at date: Date, battery: Float = -1, phase: Bool = false, left: Bool = false) -> UIImage {
        image(size:clockPixels, center:left ? leftClockCenter : clockCenter, opaque:false) {
            // Couple the cover to the clock, not to the sky. Removing Time
            // immediately exposes the host clock even if Sky stays installed.
            $0.setFillColor(gray:0,alpha:1)
            $0.fill(CGRect(x:139,y:55,width:277,height:135))
            drawClock($0, date:date, battery:battery, phase:phase)
        }
    }

    static func preview(at date: Date, battery: Float = -1, phase: Bool,
                        frame: Int = 0, count: Int = 1) -> UIImage {
        image(size:screenPixels, center:CGPoint(x:208, y:248), opaque:true) {
            drawBackground($0, phase:phase, frame:frame, count:count, battery:battery)
            drawClock($0, date:date, battery:battery, phase:phase)
        }
    }

    private static func image(size:CGSize, center:CGPoint, opaque:Bool, draw:(CGContext)->Void) -> UIImage {
        let w = Int(size.width), h = Int(size.height)
        guard let c = CGContext(data:nil, width:w, height:h, bitsPerComponent:8,
                                bytesPerRow:4*w, space:CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return UIImage() }
        if opaque {
            c.setFillColor(gray:0,alpha:1)
            c.fill(CGRect(origin:.zero,size:size))
        } else {
            c.clear(CGRect(origin:.zero,size:size))
        }
        c.translateBy(x:size.width/2-center.x, y:size.height/2+center.y)
        c.scaleBy(x:1,y:-1)
        c.setShouldAntialias(true)
        draw(c)
        guard let raster = c.makeImage() else { return UIImage() }
        return UIImage(cgImage:raster, scale:2, orientation:.up)
    }

    private static let core = CGPoint(x:-96, y:244)
    private static let full: CGFloat = .pi*2
    private static func polar(_ radius:CGFloat, _ angle:CGFloat) -> CGPoint {
        CGPoint(x:core.x+radius*cos(angle), y:core.y+radius*sin(angle))
    }

    private static func gradient(_ stops:[(CGFloat, CGFloat, CGFloat)]) -> CGGradient? {
        let colors = stops.map { CGColor(gray:$0.1,alpha:$0.2) } as CFArray
        return CGGradient(colorsSpace:CGColorSpaceCreateDeviceGray(),colors:colors,locations:stops.map { $0.0 })
    }
    private static func radial(_ c: CGContext, _ p:CGPoint, _ radius:CGFloat,
                               _ stops:[(CGFloat, CGFloat, CGFloat)]) {
        guard let g = gradient(stops) else { return }
        c.drawRadialGradient(g,startCenter:p,startRadius:0,endCenter:p,endRadius:radius,
                             options:[.drawsAfterEndLocation])
    }

    private static func gradientStroke(_ c:CGContext, path:CGPath, from:CGPoint, to:CGPoint,
                                       width:CGFloat, stops:[(CGFloat,CGFloat,CGFloat)]) {
        guard let g = gradient(stops) else { return }
        c.saveGState()
        c.addPath(path)
        c.setLineWidth(width)
        c.replacePathWithStrokedPath()
        c.clip()
        c.drawLinearGradient(g,start:from,end:to,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.restoreGState()
    }
    private static func line(_ c:CGContext, _ a:CGPoint, _ b:CGPoint, _ alpha:CGFloat, _ width:CGFloat) {
        c.setStrokeColor(gray:1,alpha:alpha)
        c.setLineWidth(width)
        c.move(to:a)
        c.addLine(to:b)
        c.strokePath()
    }
    private static func orbit(_ radius: CGFloat, arc:CGFloat = 1.34) -> CGPath {
        let p = CGMutablePath()
        p.addArc(center:core,radius:radius,startAngle:-arc,endAngle:arc,clockwise:false)
        return p
    }

    private static func drawBackground(_ c:CGContext, phase:Bool, frame:Int, count:Int, battery:Float) {
        let angle = full * CGFloat(frame % max(1,count)) / CGFloat(max(1,count))
        planet(c,phase:phase,battery:battery)
        strings(c,angle)
        let start = CGPoint(x:0,y:49), end = CGPoint(x:0,y:439)
        for (r,w,light): (CGFloat,CGFloat,CGFloat) in [(204,0.92,0.30),(213,1.18,0.46)] {
            gradientStroke(c,path:orbit(r),from:start,to:end,width:w,
                           stops:[(0,1,0.02),(0.38,1,light),(0.67,1,light*0.85),(1,1,0.02)])
        }
        // A low-amplitude, closed orbit avoids a jump when the animation loops.
        let pearl = polar(213,-0.405+0.095*sin(angle))
        satellite(c,at:pearl,angle:angle)
        for step in -21...21 {
            let theta = CGFloat(step) * full / 120
            let fade = max(0.0,min(1.0,(0.98-abs(theta))/0.6))
            let major = step.isMultiple(of:2)
            line(c,polar(253,theta),polar(major ? 259 : 256,theta),
                 (major ? 0.82 : 0.48)*fade,major ? 1.42 : 1.05)
        }
        line(c,polar(260,0),polar(266,0),0.98,1.65)
    }

    private static func strings(_ c:CGContext, _ angle:CGFloat) {
        for side:CGFloat in [-1,1] {
            for n in 0...10 {
                let t = CGFloat(n)*0.1
                let x = 36+196*pow(t,1.47), xEnd = 192+236*pow(t,1.34)
                let clearance:CGFloat = 58+49*t*t
                let oscillation = angle - t*2.35 + (side == 1 ? 0.3 : 0)
                let bow = 4.6*sin(oscillation)
                let light = pow((1 + cos(oscillation))*0.5,3)
                let first = CGPoint(x:x,y:244+side*256)
                let last = CGPoint(x:xEnd,y:244+side*clearance)
                let path = CGMutablePath()
                path.move(to:first)
                path.addCurve(to:last,
                              control1:CGPoint(x:x+115+31*t+bow,y:244+side*(219+bow*0.59)),
                              control2:CGPoint(x:xEnd-32-36*t+bow*0.61,y:last.y+side*(84+bow*0.42)))
                gradientStroke(c,path:path,from:first,to:last,width:n == 0 ? 1.55 : 1.21,
                               stops:[(0,1,0.10),(0.22,1,0.56-0.37*t),
                                      (0.50+sin(oscillation)*0.095,1,0.50-0.35*t+0.19*light),
                                      (0.8,1,0.43-0.30*t+0.08*light),(1,1,0.04)])
            }
        }
    }

    private static func planet(_ c:CGContext, phase:Bool, battery:Float) {
        let batteryKnown = (0...1).contains(battery)
        if phase && batteryKnown {
            let pct = Int((100*battery).rounded())
            let width:CGFloat = pct <= 20 ? 19 : (pct < 60 ? 47 : 77)
            // The line separating the lit and dark hemispheres is projected
            // onto a sphere. Both elliptical boundaries meet at the poles.
            c.saveGState()
            c.translateBy(x:core.x,y:core.y)
            c.rotate(by:-0.08)
            c.addEllipse(in:CGRect(x:-198,y:-198,width:396,height:396))
            c.clip()
            radial(c,.zero,198,[(0,0,1),(0.85,0.018,1),(1,0.075,1)])
            let half = 198-width
            let lit = CGMutablePath()
            lit.addArc(center:.zero,radius:198,startAngle:-.pi/2,endAngle:.pi/2,clockwise:false)
            lit.addCurve(to:CGPoint(x:half,y:0),control1:CGPoint(x:half*0.55228,y:198),
                         control2:CGPoint(x:half,y:109.36))
            lit.addCurve(to:CGPoint(x:0,y:-198),control1:CGPoint(x:half,y:-109.36),
                         control2:CGPoint(x:half*0.55228,y:-198))
            lit.closeSubpath()
            c.addPath(lit)
            c.clip()
            c.scaleBy(x:half/198,y:1)
            let edge = 198/half
            radial(c,.zero,198*edge,[(0,0.09,1),(1/edge,0.12,1),
                                      (0.6+0.4/edge,0.52,1),(1,0.92,1)])
            c.restoreGState()
        }
        // Keep the terminator sharp and taper its light along the limb.
        c.saveGState()
        c.clip(to:CGRect(x:0,y:-80,width:178,height:656))
        let halo: CGFloat = phase && batteryKnown ? 0.48 : 1
        radial(c,core,240,[(0,1,0.01*halo),(0.68,1,0.019*halo),(0.76,1,0.09*halo),
                           (0.81,1,0.38*halo),(0.824,1,0.87*halo),(0.833,1,0.43*halo),
                           (0.86,1,0.12*halo),(0.94,1,0)])
        if let g = gradient([(0,0,0.99),(0.17,0,0.60),(0.45,0,0.03),(0.53,0,0),
                             (0.76,0,0.42),(1,0,0.99)]) {
            c.drawLinearGradient(g,start:CGPoint(x:0,y:32),end:CGPoint(x:0,y:456),
                                 options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        }
        c.restoreGState()
        gradientStroke(c,path:orbit(198),from:CGPoint(x:0,y:51),to:CGPoint(x:0,y:437),width:2.05,
                       stops:[(0,1,0),(0.20,1,0.14),(0.42,1,0.88),(0.53,1,1),(0.8,1,0.21),(1,1,0)])
    }

    private static func satellite(_ c:CGContext, at p:CGPoint, angle:CGFloat) {
        c.saveGState()
        c.translateBy(x:p.x,y:p.y)
        c.rotate(by:-0.1+0.15*cos(angle))
        let rect = CGRect(x:-8.6,y:-8.6,width:17.2,height:17.2)
        radial(c,.zero,19,[(0,0,0.8),(0.53,0,0.78),(1,0,0)])
        c.saveGState()
        c.addEllipse(in:rect)
        c.clip()
        radial(c,CGPoint(x:4.24,y:7.4),16.3,[(0,1,1),(0.21,0.8,1),(0.46,0.37,1),
                                            (0.72,0.12,1),(1,0.008,1)])
        c.restoreGState()
        c.setStrokeColor(gray:1,alpha:0.61)
        c.setLineWidth(0.77)
        c.strokeEllipse(in:rect)
        c.restoreGState()
    }

    private static func pair(_ number:Int) -> String { number < 10 ? "0" + String(number) : String(number) }

    private static func drawClock(_ c:CGContext, date:Date, battery:Float, phase:Bool) {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = .autoupdatingCurrent
        let fields = calendar.dateComponents([.hour,.minute,.day,.weekday],from:date)
        let minute = fields.minute ?? 0
        let weekday = ["SUN","MON","TUE","WED","THU","FRI","SAT"][(fields.weekday ?? 1)-1]

        if !phase && (0...1).contains(battery) { charge(c,level:CGFloat(battery)) }
        // ClockKit supplies minute entries. This wheel therefore tracks the real
        // minute rather than pretending to have a continuously ticking second hand.
        for n in -6...6 {
            let a = -CGFloat(n)*full/60
            let t = max(0,min(1,(CGFloat(abs(n))-3)/4))
            let fade = 1-t*t*(3-2*t)
            text(c,pair((minute+n+60)%60),at:polar(236,a),size:22.5,width:25,
                 alpha:(n == 0 ? 1 : 0.74)*fade,angle:a)
        }
        text(c,pair(fields.hour ?? 0),at:CGPoint(x:220,y:244),size:101,width:98,alpha:0.99,light:true)
        text(c,pair(minute),at:CGPoint(x:312,y:244),size:78,width:76,alpha:0.82,light:true)
        line(c,CGPoint(x:355,y:218),CGPoint(x:355,y:271),0.38,1.4)
        text(c,weekday,at:CGPoint(x:383,y:225),size:22.5,width:42.5,alpha:0.82)
        text(c,pair(fields.day ?? 1),at:CGPoint(x:383,y:254),size:41.5,width:44,alpha:0.96)
    }

    private static func text(_ c:CGContext,_ label:String, at p:CGPoint, size:CGFloat,
                             width:CGFloat, alpha:CGFloat, angle:CGFloat = 0, light:Bool = false) {
        let font = UIFont.monospacedDigitSystemFont(ofSize:size,weight:light ? .light : .regular)
        let string = NSAttributedString(string:label,attributes:[
            .font:font,.foregroundColor:UIColor(white:1,alpha:alpha)
        ])
        let line = CTLineCreateWithAttributedString(string)
        let advance = CGFloat(CTLineGetTypographicBounds(line,nil,nil,nil))
        guard advance > 0 else { return }
        c.saveGState()
        c.translateBy(x:p.x,y:p.y)
        c.rotate(by:angle)
        c.scaleBy(x:width/advance,y:-1)
        c.textMatrix = .identity
        c.textPosition = CGPoint(x:-advance/2,y:-font.capHeight/2)
        CTLineDraw(line,c)
        c.restoreGState()
    }

    private static func charge(_ c:CGContext,level:CGFloat) {
        let a = 0.57365*(1-2*level)
        let p = polar(172,a)
        gradientStroke(c,path:orbit(172,arc:0.744),from:polar(172,-0.744),to:polar(172,0.744),
                       width:1.19,stops:[(0,1,0),(0.27,1,0.44),(0.5,1,0.54),(0.73,1,0.44),(1,1,0)])
        for t:CGFloat in [-0.57365,0,0.57365] {
            line(c,polar(167.2,t),polar(176.8,t),0.74,1.65)
        }
        c.saveGState()
        c.translateBy(x:p.x,y:p.y)
        c.rotate(by:a)
        radial(c,.zero,24,[(0,1,0.98),(0.26,1,0.42),(0.63,1,0.1),(1,1,0)])
        c.setFillColor(gray:1,alpha:1)
        c.move(to:CGPoint(x:0,y:-11))
        for n in 0..<4 {
            let t = CGFloat(n) * .pi/2
            let q = CGPoint(x:cos(t)*11,y:sin(t)*11)
            c.addQuadCurve(to:q,control:CGPoint(x:(cos(t)+sin(t))*1.7,y:(sin(t)-cos(t))*1.7))
        }
        c.closePath()
        c.fillPath()
        c.restoreGState()
    }
}
