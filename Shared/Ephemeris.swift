import Foundation

enum Face: String, CaseIterable, Identifiable {
    case star = "Star", phase = "Phase"
    var id: String { rawValue }
    var url: URL { URL(string: "eclipsenative46://\(rawValue.lowercased())")! }
    init?(link: URL) {
        guard link.scheme == "eclipsenative46", let other = Self.allCases.first(where: {
            $0.rawValue.lowercased() == link.host?.lowercased()
        }) else { return nil }
        self = other
    }
}

enum GalaxyTrail: String, CaseIterable, Identifiable {
    case dust = "Stardust", arc = "Arc"
    var id: String { rawValue }
}

enum PageDirection: String {
    case previous, next
    init?(link: URL) {
        guard link.scheme == "eclipsenative46", let host = link.host?.lowercased() else { return nil }
        self.init(rawValue: host)
    }
}

enum CalendarLayout: String, CaseIterable, Identifiable {
    case rail = "Side", stack = "Above"
    var id: String { rawValue }
    var alternate: CalendarLayout { self == .rail ? .stack : .rail }
}

/// Lock to the first clear direction so a diagonal swipe never changes two settings.
enum DialAxis {
    case horizontal, vertical
    static func resolve(_ size: CGSize) -> Self? {
        let x = abs(size.width), y = abs(size.height)
        guard max(x,y) >= 12 else { return nil }
        if x > y * 1.22 { return .horizontal }
        if y > x * 1.22 { return .vertical }
        return nil
    }
    static func changesLayout(_ size: CGSize) -> Bool {
        abs(size.width) >= 38 && abs(size.width) > abs(size.height)*1.35
    }
}

/// Battery power is independent of HealthKit. The OS reports -1 when unknown.
struct Power: Equatable {
    let level: Double
    init?(_ measured: Double) {
        guard measured.isFinite, (0...1).contains(measured) else { return nil }
        level = measured
    }
    var position: Double { 0.115 + 0.77 * level }
    // Use the same rounded percentage for the lunar bands and the readout.
    // WatchKit supplies a Float, so 0.20 can arrive as 0.20000000298.
    var phase: Int { percent <= 20 ? 1 : (percent < 60 ? 2 : 3) }
    var readout: String { "≈\(percent)%" }
    var percent: Int { Int((level*100).rounded()) }
}

/// Motion is evaluated at display time. Retargeting never jumps to a Crown event.
/// One uninterrupted gesture can reach only the adjacent landing.
struct ZoomTravel {
    private(set) var start: Double = 0
    private(set) var target: Double = 0
    private(set) var since: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var landing: Double = 0
    private(set) var turning = false
    // The middle view has two possible exits. Keep the last endpoint across
    // gestures, manual navigation, sleep and app restarts.
    private(set) var returning: Bool

    init(returning: Bool = false) { self.returning = returning }

    mutating func step(_ action: PageDirection, at stamp: TimeInterval, instant: Bool = false) {
        let backward = action == .previous || returning
        select(landing + (backward ? -0.5 : 0.5), at: stamp, instant: instant)
    }

    func position(at stamp: TimeInterval) -> Double {
        guard duration > 0 else { return target }
        let t = clamp((stamp-since)/duration)
        // Constant initial response even with frequent Crown input, gentle braking.
        return mix(start,target,t*(1+t*(1-t)))
    }

    mutating func seek(_ value: Double, at stamp: TimeInterval, instant: Bool = false) {
        let goal = clamp(value)
        guard goal != target || instant else { return }
        start = instant ? goal : position(at:stamp)
        target = goal
        since = stamp
        duration = instant ? 0 : 0.13 + abs(target-start)*2.14
    }

    mutating func move(_ value: Double, at stamp: TimeInterval, reduced: Bool) {
        turning = true
        let limit = min(landing+0.5,max(landing-0.5,value))
        if !reduced { seek(limit,at:stamp) }
        else { target = clamp(limit); start = target; duration = 0 }
    }

    mutating func settle(at stamp: TimeInterval, reduced: Bool) {
        guard turning else { return }
        let distance = target-landing
        let step = abs(distance) < 0.16 ? 0.0 : (distance > 0 ? 0.5 : -0.5)
        select(landing+step,at:stamp,instant:reduced)
    }

    mutating func select(_ value: Double, at stamp: TimeInterval, instant: Bool = false) {
        turning = false
        landing = (clamp(value)*2).rounded()/2
        if landing == 0 { returning = false }
        if landing == 1 { returning = true }
        seek(landing,at:stamp,instant:instant)
    }
}

let tau = 2 * Double.pi
func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b-a)*t }
func clamp(_ t: Double) -> Double { min(1,max(0,t)) }
func ease(_ a: Double,_ b: Double,_ t: Double) -> Double {
    let s = clamp((t-a)/(b-a))
    return s*s*(3-2*s)
}
func cycle(_ t: Double) -> Double { t-floor(t) }
func pulsePeriod(_ bpm: Int) -> Double {
    let b = Double(bpm)
    return b <= 68 ? mix(4.6,3.6,clamp((b-52)/16)) : mix(3.6,2,clamp((b-68)/60))
}
func pair(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }

/// Wearer's local civil time. Galaxy shows a 24-hour dial and the current Gregorian month.
struct ClockReading {
    let hour, minute, day, days: Int
    let seconds: Double
    let dateLabel, weekday, month: String
    var dayTurn: Double { seconds / 86400 }
    var monthTurn: Double { Double(day-1)/Double(days) }
    var turns: [Double] { [cycle(seconds/43200),cycle(seconds/3600),cycle(seconds/60)] }
    init(_ now: Date, zone: TimeZone = .autoupdatingCurrent) {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let parts = cal.dateComponents([.year,.month,.day,.weekday,.hour,.minute,.second,.nanosecond], from: now)
        hour = parts.hour ?? 0
        minute = parts.minute ?? 0
        day = parts.day ?? 1
        days = cal.range(of: .day, in: .month, for: now)?.count ?? 31
        seconds = Double(hour*3600 + minute*60 + (parts.second ?? 0)) + Double(parts.nanosecond ?? 0)/1e9
        weekday = ["SUN","MON","TUE","WED","THU","FRI","SAT"][(parts.weekday ?? 1)-1]
        month = ["JAN","FEB","MAR","APR","MAY","JUN","JUL","AUG","SEP","OCT","NOV","DEC"][(parts.month ?? 1)-1]
        dateLabel = weekday + "   " + pair(day) + "   " + month
    }
}

struct Lens {
    let p,u,v,cx,cy,tilt,ratio,torque,origin: Double
    let radii: [Double]
    var magnification: Double { 1 + 0.095*u - 0.045*v }
    init(_ position: Double) {
        p = clamp(position)
        u = ease(0,0.5,p)
        v = ease(0.5,1,p)
        cx = mix(-96,208,u)
        cy = mix(244,279,u)+22*sin(.pi*u)-2*v
        tilt = -0.435*v+0.07*sin(.pi*u)
        ratio = 1-0.43*v
        radii = [mix(213,70,u)+24*v,mix(224,94,u)+52*v,mix(236,129,u)+63*v]
        torque = tau*u + 0.69*sin(.pi*v)
        origin = atan2(-ratio*cos(tilt),-sin(tilt))
    }
    func project(_ r: Double, _ a: Double) -> CGPoint {
        let x = r*magnification*cos(a), y = r*magnification*sin(a)*ratio
        return CGPoint(x:cx + x*cos(tilt) - y*sin(tilt), y:cy + x*sin(tilt) + y*cos(tilt))
    }
    func index(_ t: Double, offset: Double = 0) -> CGPoint {
        let a = .pi*u/2 + mix(0.745,1.31,u)*(1-2*t)
        let r = mix(172,38,u)+offset
        let q = project(211+offset,origin+0.061+0.73*(t-0.5))
        let k = ease(0.11,0.96,v)
        return CGPoint(x:mix(cx+r*cos(a),q.x,k), y:mix(cy+r*sin(a),q.y,k))
    }
}

/// Stellar knots cross a slower spiral density pattern. Periods divide the
/// civil day exactly so no stream jumps at the midnight rollover.
struct StarStream {
    let radius, initial, revolutions, phase: Double
    init(_ index: Int) {
        let k = Double(index)
        let d = 0.04 + 0.84 * cycle(k * 0.61803398875)
        radius = 12+200*d
        initial = 4.15*log(0.29+1.72*d)+0.76+Double(index%2)*Double.pi
        revolutions = (2300/(0.65+2.06*d)).rounded()
        phase = tau*cycle(k*0.372899)
    }

    func state(_ seconds: Double) -> (r:Double, a:Double, light:Double) {
        let orbit = tau*cycle(seconds*(revolutions-1080)/86400 + phase/tau)
        // Subtle epicyclic motion and two bright arm crossings per orbit.
        let r = radius + (2.5+radius*0.018) * sin(2*orbit + phase)
        let a = initial + orbit + 0.06*sin(2*orbit)
        let offset = sin(a - initial)
        let crest = exp(-9*offset*offset)
        let flicker = 0.85 + 0.15*sin(tau*cycle(seconds/6) + 3*phase)
        return (r,a,(0.22+0.78*crest)*flicker)
    }
}
