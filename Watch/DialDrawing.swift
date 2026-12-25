import SwiftUI

struct DialDrawing {
    let lens: Lens
    let time: ClockReading
    let face: Face
    let layout: CalendarLayout
    let power: Power?
    let bpm: Int?
    let phase: Double
    let wave: Double?
    let dustWake: Bool
    let motion: Bool
    let dim: Bool

    func draw(_ base: GraphicsContext, size: CGSize) {
        var c = base
        c.scaleBy(x:size.width/416, y:size.height/496)
        let g = lens
        if g.u > 0 { c.dimmed(g.u*(0.3+0.7*g.v)).draw(Image("Field"),in:CGRect(x:0,y:0,width:416,height:496)) }
        if g.u < 0.68 && !dim { strings(c.dimmed(1-ease(0.01,0.68,g.u))) }
        let center = c.moved(g.cx,g.cy)
        var plane = center
        plane.rotate(by:.radians(g.tilt))
        plane.scaleBy(x:g.magnification,y:g.ratio*g.magnification)
        if g.v > 0 {
            let bloom = ease(0.02,1,g.v)
            var cloud = plane.dimmed(pow(bloom,1.35))
            let scale = 0.71+0.29*bloom
            cloud.scaleBy(x:scale,y:scale)
            cloud.rotate(by:.radians(cloudAngle))
            cloud.artwork("Spiral",radius:245)
            if motion { starClouds(cloud) }
            if g.v < 1 && motion { driftingStars(plane) }
        }
        let r = mix(198,52,g.u)*(1-ease(0.03,0.8,g.v))
        if r > 1 {
            let disc = center.dimmed(1-ease(0.21,0.83,g.v))
            if face == .phase, let power {
                disc.artwork("Phase\(power.phase)",radius:r*368/284,angle: -0.08-0.52*g.u)
            } else {
                disc.artwork("Limb",radius:r*264/178,angle: -g.u*0.58+g.v*0.45-g.torque*0.085)
            }
        }
        if g.v > 0.42 { center.dimmed(ease(0.42,0.9,g.v)).star(.zero,radius:7) }
        rings(c,plane:plane)
        if let wave, motion && g.u > 0.01 {
            let radius = (g.radii[1]+28)*(0.37+0.68*(1-pow(1-wave,1.16)))
            let alpha = 0.66*g.u*ease(0,0.2,wave)*(1-ease(0.32,0.99,wave))
            plane.arc(radius,alpha*0.05,4.3)
            plane.arc(radius,alpha*0.31,1.20-0.28*wave)
            plane.arc(radius,alpha*0.12,1.2,-2.9+wave*0.52,-1.65+wave*0.52)
        }
        if face == .star, let power { index(c, power) }
        typography(c)
        if bpm != nil && !dim { heart(c) }
    }

    private func strings(_ c: GraphicsContext) {
        let drive = motion && bpm != nil ? 0.82+0.48*ease(52,128,Double(bpm ?? 0)) : 0
        for flip in [-1.0,1.0] {
            var pen = c.moved(lens.u*13,244+lens.u*20)
            pen.scaleBy(x:1,y:flip)
            for j in 0...10 {
                let t = Double(j)/10
                let x = 36+196*pow(t,1.47), end = 192+236*pow(t,1.34)
                let clearance = flip == 1 && layout == .stack ? 94.0 : (flip < 0 && bpm != nil ? 81.0 : 57.0)
                let y = -clearance-(layout == .rail && flip == 1 ? 45 : 70)*t*t
                let f = cycle(phase-0.038*Double(j)-(flip < 0 ? 0.085 : 0))
                let light = drive*pow(max(0,sin(.pi*f)),3.8)
                let bow = sin(tau*f)*light*7.8
                let grad = Gradient(stops: [
                    .init(color:silver(0.08),location:0), .init(color:silver(0.54-0.36*t),location:0.2),
                    .init(color:silver(0.52-0.37*t+light*(0.28-0.12*t)),location:0.47+0.08*sin(tau*f)),
                    .init(color:silver(0.46-0.32*t+light*0.10),location:0.79),.init(color:silver(0.055),location:1)])
                var path = Path()
                path.move(to:CGPoint(x:x,y:-256))
                path.addCurve(to:CGPoint(x:end,y:y),control1:CGPoint(x:x+115+31*t+bow,y:-219-bow*0.59),
                              control2:CGPoint(x:end-32-36*t+bow*0.61,y:y-84-bow*0.42))
                pen.stroke(path,with:.linearGradient(grad,startPoint:CGPoint(x:x,y:-250),endPoint:CGPoint(x:end,y:y)),lineWidth:(j == 0 ? 1.42 : 1.13)+light*0.25)
            }
        }
    }

    private func index(_ c: GraphicsContext, _ power: Power) {
        let g = lens, t = power.position
        let mag = 1-0.22*g.u*(1-g.v)
        let pen = c.dimmed(1-0.88*pow(sin(.pi*g.v),2))
        var track = Path()
        track.move(to:g.index(0))
        for i in 1...56 { track.addLine(to:g.index(Double(i)/56)) }
        pen.stroke(track,with:.linearGradient(Gradient(colors:[silver(0.02),silver(0.41),silver(0.49),silver(0.41),silver(0.02)]),startPoint:g.index(0),endPoint:g.index(1)),lineWidth:1.12)
        let tip = g.index(t)
        pen.stroke(track,with:.radialGradient(Gradient(colors:[silver(0.94),.clear]),center:tip,startRadius:0,endRadius:36*mag),lineWidth:1.85*mag)
        for a in [0.115,0.5,0.885] {
            pen.line(g.index(a,offset: -4.8*mag),g.index(a,offset:4.8*mag),0.76*(1-ease(0.10,0.80,g.v)),1.8*mag)
        }
        let next = g.index(t+0.005)
        pen.star(tip,radius:10.4*mag,angle:atan2(next.y-tip.y,next.x-tip.x))
    }

    // Both calendars share the same moving baseline. Keep day, weekday and
    // hour/minute columns fixed even at a double-digit rollover.
    private func typography(_ c: GraphicsContext) {
        let p = lens.p, f = ease(0.005,0.41,p)
        let side = layout == .rail
        let nearY = side ? (bpm == nil ? 244.0 : 238.0) : 244.0
        let y = mix(nearY,side ? 65 : 77,f)-6*sin(.pi*f)
        let x = mix(side ? 260.5 : 288.0,side ? 174.0 : 208.0,f)+20*sin(.pi*f)
        if p > 0 && p < 0.5 {
            c.dimmed(ease(0,0.13,p)*(1-ease(0.34,0.5,p))).shade(CGPoint(x:x+13,y:y),166,0.76)
        }
        // Only the close-up has contrasting sizes. Both zoomed-out views
        // share a single type size and digit width, including the side date.
        let pairWidth = side ? 89.0 : 85.0
        let wh = mix(side ? 98 : 118,pairWidth,f)
        let wm = mix(side ? 76 : 92,pairWidth,f)
        let gap = mix(side ? 5 : 9,17,f)
        let sep = x+(wh-wm)/2
        c.lettering(pair(time.hour),x-(wm+gap)/2,y,mix(side ? 101 : 105,82,f),0.99,width:wh,thin:true)
        c.lettering(pair(time.minute),x+(wh+gap)/2,y,mix(side ? 78 : 83,82,f),0.82+0.17*f,width:wm,thin:true)
        if f > 0.1 {
            for offset in [-11.0,11.0] { c.dot(CGPoint(x:sep,y:y+offset),2.3,0.84*f) }
        }
        if side {
            let dx = x+(wh+wm+gap)/2+31
            c.line(CGPoint(x:dx-26,y:y-26),CGPoint(x:dx-26,y:y+27),0.36,1.4)
            c.lettering(time.weekday,dx+2,y-19,22.5,0.82,width:42.5)
            c.lettering(pair(time.day),dx+2,y+10,41.5,0.96,width:44)
        } else {
            let top = y-mix(68,51,f)
            c.lettering(time.weekday,x-55,top,25,0.81,width:53)
            c.lettering(pair(time.day),x,top,mix(39,34,f),0.99,width:42)
            c.lettering(time.month,x+55,top,25,0.81,width:53)
        }
    }

    private func heart(_ c: GraphicsContext) {
        let g = lens
        let a = g.origin + .pi, r = 159+56*g.v, target = g.project(r,a)
        let f = ease(0.02,0.96,g.u), w = ease(0.49,0.95,g.u)
        let x = mix(layout == .rail ? 281 : 287,target.x,f)+74*sin(.pi*f), y = mix(layout == .rail ? 302 : 314,target.y,f)-3*sin(.pi*f)
        let gap = ((bpm ?? 0) >= 100 ? 60.0 : 51.0)/(r*hypot(sin(a),g.ratio*cos(a)))
        func point(_ t: Double) -> CGPoint {
            let q = g.project(r,a+t)
            return CGPoint(x:x+q.x-target.x,y:y+q.y-target.y)
        }
        for sign in [-1.0,1.0] {
            let n = w < 0.01 ? 5 : 40
            var from = point(sign*gap)
            for i in 1...n {
                let t = Double(i)/Double(n), p = point(sign*(gap+t*(0.11+2.69*w)*(1 - (dustWake ? 0.88 : 0.52)*g.v)))
                c.line(from,p,(0.55*exp(-t*8)+0.18+0.07*w-0.125*g.v)*(1-ease(0.42,1,t)),1.05)
                from = p
            }
        }
        let beat = motion && bpm != nil ? ease(0,0.26,phase)*(1-ease(0.26,0.89,phase)) : 0
        if w > 0.01 && beat > 0 {
            let dot = point(-gap-0.025-0.68*phase*(1-(dustWake ? 0.55 : 0.0)*g.v))
            c.glow(dot,11,beat*w)
            c.dot(dot,1.9,beat*w)
        }
        var p = c.moved(x,y)
        p.scaleBy(x:1,y:1)
        p.shade(.zero,57,0.45)
        let wide = (bpm ?? 0) >= 100, side = 26+beat*1.25
        let icon = p.resolve(Image(systemName:"heart").symbolRenderingMode(.monochrome))
        p.dimmed(0.74+beat*0.15).draw(icon,in:CGRect(x:(wide ? -35 : -24)-side/2,y:1-side*0.45,width:side,height:side*0.9))
        p.lettering(bpm.map(String.init) ?? "– –",16,0,38,0.97,width:wide ? 63 : 43,thin:true)
    }
}
