import SwiftUI

/// The three annuli share a two-tooth-per-second drive. Build the shapes
/// once, then rotate each as a unit, leaving the fixed chapter marks legible.
private struct Gear {
    let radius: Double
    let count: Int
    let direction: Double
    let teeth: Path
    let polished: Path

    static let train = [
        Gear(radius: 70, count: 60, direction: 1),
        Gear(radius: 94, count: 90, direction: -1),
        Gear(radius: 129, count: 120, direction: 1)
    ]

    init(radius: Double, count: Int, direction: Double) {
        self.radius = radius
        self.count = count
        self.direction = direction
        var body = Path(), edges = Path()
        let pitch = tau / Double(count)
        for tooth in 0..<count {
            let a = Double(tooth)*pitch
            let polishedTooth = tooth.isMultiple(of: 5)
            let tip = radius + (polishedTooth ? 5.8 : 4.2)
            let root = radius + 0.75
            body.move(to: polar(root, a - 0.245*pitch))
            body.addLine(to: polar(tip, a - 0.16*pitch))
            body.addLine(to: polar(tip, a + 0.16*pitch))
            body.addLine(to: polar(root, a + 0.245*pitch))
            body.closeSubpath()
            if polishedTooth {
                edges.move(to: polar(root, a))
                edges.addLine(to: polar(tip, a))
            }
        }
        teeth = body
        polished = edges
    }

    func draw(_ track: GraphicsContext, at r: Double, seconds: Double, torque: Double) {
        let spin = tau * cycle(seconds * 2 / Double(count))
        var rotor = track.moved(0, 0, -Double.pi/2 + direction*(spin + torque))
        rotor.scaleBy(x: r/radius, y: r/radius)
        rotor.fill(teeth, with: .color(silver(0.38)))
        rotor.stroke(polished, with: .color(silver(0.82)), lineWidth: 1.45)
    }
}

extension DialDrawing {
    func rings(_ c: GraphicsContext, plane: GraphicsContext) {
        let g = lens
        let near = 1-ease(0.045,0.30,g.u)
        let calendar = ease(0.31,0.94,g.v), hand = 1-calendar
        let scales = ease(0.19,0.87,g.u)*hand
        let mid = ease(0.44,0.92,g.u)*(1-ease(0.12,0.80,g.v))
        let zero = -Double.pi/2+(1-g.u)*0.9
        let turns = time.turns
        for z in 0...2 where hand > 0 {
            let r = g.radii[z]
            let direction = z == 1 ? -1.0 : 1.0
            var a = -Double.pi/2*g.u+turns[z]*tau+direction*g.torque
            if z == 0 {
                let initial = -0.40+0.31*sin(time.seconds*tau/3600)
                let d = turns[z]*tau-initial
                a = initial + g.u*atan2(sin(d),cos(d)) - .pi/2*g.u+g.torque
            }
            let visibility = z == 0 ? 0.37 : 0.26*ease(0.05,0.51,g.u)
            plane.arc(r,hand*visibility,1.12)
            if z == 0 { plane.arc(r-9,0.22*near,0.85) }
            if scales > 0 {
                let track = plane.dimmed(scales)
                track.arc(r-4,0.24,0.85)
                track.arc(r+(z == 2 ? 16 : 9),0.23,0.95)
                track.arc(r-2.1,0.48,1.28,zero,zero+tau*turns[z])
                track.arc(r-1.3,0.83,1.58,a-0.5,a)
                Gear.train[z].draw(track, at:r, seconds:motion && !dim ? time.seconds : 0, torque:g.torque)
                var fixed = Path()
                for i in 0..<12 {
                    let angle = zero+Double(i)*tau/12
                    fixed.move(to:polar(r+(z == 2 ? 7.5 : 6.6),angle))
                    fixed.addLine(to:polar(r+(z == 2 ? 12.4 : 9.8),angle))
                    if z == 2 && mid > 0 {
                        let pt = g.project(r-14.8,angle)
                        c.lettering(pair(i*5),pt.x,pt.y,18.3,0.91*mid*hand,width:19.9)
                    }
                    if z == 0 { track.dot(polar(r-10,angle),i%3 == 0 ? 1.75 : 1,0.69*mid) }
                }
                track.stroke(fixed,with:.color(silver(0.87)),lineWidth:1.65)
            }
            let strength = (z == 0 ? 1 : ease(0.23,0.79,g.u))*hand
            if strength > 0 && !(dim && z == 2) {
                let pos = g.project(r,a), pen = c.dimmed(strength)
                if z == 2 {
                    pen.glow(pos,12,0.72)
                    pen.dot(pos,2.8,0.98)
                } else {
                    let size = z == 0 ? 8.1-2.6*g.v : 5.1
                    pen.artwork("Pearl",at:pos,radius:size*2.5,angle:atan2(g.cy-pos.y,g.cx-pos.x)+0.76)
                    if z == 0 {
                        let local = pen.moved(pos.x,pos.y)
                        local.arc(12.4,0.52*mid,0.85,-0.38 * .pi,0.81 * .pi)
                        local.arc(12.4,0.52*mid,0.85,0.99 * .pi,1.34 * .pi)
                    }
                }
            }
        }
        if near > 0 && !dim { secondsScale(plane.dimmed(near)) }
        if mid > 0 {
            for j in 0..<4 {
                let a = Double(j-1)*tau/4
                plane.line(polar(148,a),polar(j == 0 ? 154 : 151,a),0.82*mid,1.6)
            }
            plane.arc(g.radii[0]-16,0.18*mid,0.86)
        }
        if calendar > 0 { calendarScale(c.dimmed(calendar),plane:plane.dimmed(calendar)) }
    }

    private func secondsScale(_ p: GraphicsContext) {
        let r = lens.radii[2]
        let whole = Int(time.seconds)
        let fraction = motion ? time.seconds - Double(whole) : 0
        let size = SecondNumerals.size
        let rect = CGRect(x:r-size.width/2, y: -size.height/2, width:size.width, height:size.height)
        // Include one fully faded row beyond either edge. Crossing a second
        // changes only the array index, never the path of a visible numeral.
        for offset in -12...12 {
            let tick = (whole + offset + 60) % 60
            let a = (fraction-Double(offset))*tau/60-0.067*lens.u
            let fade = 1-ease(0.6,1.16,abs(a))
            guard fade > 0.001 else { continue }
            let highlight = exp(-0.5*pow(a/0.068,2))
            let pen = p.dimmed(fade)
            let radial = pen.moved(0,0,a).dimmed(0.74+0.26*highlight)
            if let image = SecondNumerals.images[tick] {
                radial.draw(image,in:rect)
            } else {
                radial.lettering(pair(tick),r,0,22.5,1,width:25)
            }
            pen.line(polar(r+17,a),polar(r+23,a),0.81,1.35)
            pen.line(polar(r+17,a+tau/120),polar(r+20,a+tau/120),0.42,0.96)
        }
        p.line(polar(r+24,0),polar(r+30,0),0.98,1.5)
    }

    private func calendarScale(_ c: GraphicsContext, plane p: GraphicsContext) {
        let g = lens, start = g.origin
        // The satellite still follows the calendar. Only a short wake
        // trails its position, leaving the entirety of the inner disc unmarked.
        let monthAngle = start+tau*time.monthTurn
        for i in 0..<12 {
            let t = Double(i)/12
            p.arc(92, 0.40*(1-t)*(1-t), 1.15, monthAngle - (t+1.0/12)*0.92, monthAngle - t*0.92)
        }
        let hourAngle = start+tau*time.dayTurn
        let wake = p.moved(0,0,hourAngle)
        if dustWake {
            // A loose stream with no regular spacing. Dust fades into the near arm.
            let breathe = motion ? tau*cycle(time.seconds/12) : 0
            for (i,grain) in CometDust.groups.enumerated() {
                let drift = sin(breathe + Double(i)*1.71)
                let layer = wake.moved(0,0,0.025*drift)
                layer.fill(grain,with:.color(silver(0.51+0.20*drift)))
            }
            wake.glow(CGPoint(x:186.4,y:0),24,0.43)
        } else {
            // One uninterrupted arc, fading to nothing before it can close.
            let tip = CGPoint(x:186.4,y:0)
            for i in 0..<40 {
                let t = Double(i)/40
                let r = 186.4
                let a = -2.85*(t+0.025)
                wake.arc(r,0.75*pow(1-t,2.0),1.96-0.88*t,a,-2.85*t+0.001)
                if i < 16 { wake.arc(r,0.082*pow(1-t*2.5,2),5.5,a,-2.85*t+0.002) }
            }
            wake.glow(tip,16,0.5)
        }
        let month = g.project(92,monthAngle)
        let timeStar = g.project(186.4,hourAngle)
        let light = atan2(g.cy-month.y,g.cx-month.x)
        if face == .phase, let power {
            let moon = c.moved(month.x,month.y,light)
            moon.shade(.zero,19,1)
            moon.artwork("Phase\(power.phase)",radius:15.2*368/284)
            moon.arc(15.3,0.45,0.79)
            moon.arc(15.2,0.52,1,-1.2,1.2)
            let thickness = [1.6,5.3,10.1][power.phase-1]
            moon.arc(15.2-thickness/2,0.29,thickness,-0.79,0.79)
        } else { c.artwork("Pearl",at:month,radius:15.6,angle:light+0.75) }
        c.glow(timeStar,11,0.85)
        c.dot(timeStar,3.5,1)
    }

    // A deterministic particle bridge between the three ordered tracks and the two arms.
    func driftingStars(_ p: GraphicsContext) {
        let g = lens, turns = time.turns
        let spin = cloudAngle
        var dots = Path()
        for i in 0..<390 {
            let k = Double(i), z = i%3
            let mixAmount = ease(0.04+0.22*cycle(k*0.321),0.77+0.22*cycle(k*0.321),g.v)
            let d = cycle(k*0.618034)
            let r = mix(g.radii[z],12+200*d,mixAmount)
            let start = tau*(cycle(k*0.1379)+turns[z])-Double.pi/2
            let a = spin+4.15*log(0.29+1.72*d)+Double(i%2)*Double.pi+0.76+0.34*sin(k*3.8)
            let delta = atan2(sin(a-start),cos(a-start))
            let angle = start+delta*mixAmount+sin(.pi*mixAmount)*(z == 1 ? -0.91 : 0.91)
            dots.addEllipse(in:square(polar(r,angle),0.42+0.74*cycle(k*0.715)))
        }
        p.fill(dots,with:.color(silver(0.69*sin(.pi*g.v))))
    }
}

/// Cache the star fields once. Each local cloud follows its own elliptical
/// path in the inclined disc rather than being baked into the spiral.
private struct StellarKnot {
    let stream: StarStream
    let dust: Path
    let highlight: Bool
    static let all = (0..<46).map { StellarKnot($0) }

    init(_ i: Int) {
        stream = StarStream(i)
        highlight = i.isMultiple(of:4)
        var path = Path()
        for j in 0..<23 {
            let k = Double(i*23+j+1)
            let dx = sin(k*1.834)*sin(k*0.73)*4.7
            let dy = cos(k*4.37)*cos(k*0.962)*16
            path.addEllipse(in:square(CGPoint(x:dx+dy*0.21,y:dy),0.34+0.69*cycle(k*0.7621)))
        }
        dust = path
    }
}

extension DialDrawing {
    var cloudAngle: Double {
        // One turn in 80 seconds. Date and 24-hour markers are drawn separately.
        let spin = motion ? tau*cycle(time.seconds/80) : 0
        return lens.origin + spin - (4.15*log(0.29+1.72*169/200)+0.76) - 0.50*(1-lens.v)
    }

    func starClouds(_ cloud: GraphicsContext) {
        var field = cloud
        field.blendMode = .plusLighter
        for knot in StellarKnot.all {
            let s = knot.stream.state(time.seconds)
            let point = polar(s.r,s.a)
            let pen = field.moved(point.x,point.y,s.a)
            pen.fill(knot.dust,with:.color(silver(0.81*s.light)))
            if knot.highlight {
                pen.glow(.zero,8+7*s.light,0.46*s.light)
                pen.dot(.zero,1.15+0.89*s.light,0.98*s.light)
            }
        }
    }
}

/// Deterministic tail in the local tangent frame of the 24-hour light.
private enum CometDust {
    static let groups: [Path] = (0..<9).map { index in
        var path = Path()
        for j in 0..<79 {
            let k = Double(j*9+index+1)
            let t = pow(cycle(k*0.61803398875),1.44)
            let f = sin(k*4.81)*cos(k*2.143)
            let r = 186.4-30*t*t + (3+19*t)*f
            let a = -1.96*t
            let size = (0.36+0.92*pow(cycle(k*0.64233),3)) * (1-0.65*t)
            path.addEllipse(in:square(polar(r,a),size))
        }
        return path
    }
}
