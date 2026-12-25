import Foundation

func close(_ a: Double, _ b: Double) -> Bool { abs(a-b) < 0.000001 }
let utc = TimeZone(secondsFromGMT:0)!
let parser = ISO8601DateFormatter()
let clock = ClockReading(parser.date(from:"2026-12-24T18:05:50Z")!,zone:utc)
precondition(clock.dateLabel == "THU   24   DEC" && clock.days == 31)
precondition(close(clock.turns[0], 21950/43200.0))
precondition(close(clock.turns[1], 350/3600.0))
precondition(close(clock.turns[2], 50/60.0))
precondition(close(clock.dayTurn,65150/86400.0) && close(clock.monthTurn,23/31.0))
let leap = ClockReading(parser.date(from:"2028-02-29T00:00:00Z")!,zone:utc)
precondition(leap.days == 29 && leap.day == 29 && leap.turns == [0,0,0])
precondition(ClockReading(parser.date(from:"2026-02-28T23:59:59Z")!,zone:utc).days == 28)
precondition(Power(-1)==nil && Power(.nan)==nil && Power(1.001)==nil)
precondition(Power(0)!.phase == 1 && Power(0.2)!.phase == 1 && Power(0.21)!.phase == 2)
precondition(Power(0.59)!.phase == 2 && Power(0.60)!.phase == 3 && Power(1)!.phase == 3)
precondition(Power(0.72)!.percent == 72)
precondition(CalendarLayout.rail.alternate == .stack && CalendarLayout.stack.alternate == .rail)
precondition(DialAxis.resolve(CGSize(width:-80,height:8)) == .horizontal)
precondition(DialAxis.resolve(CGSize(width:12,height:-86)) == .vertical)
precondition(DialAxis.resolve(CGSize(width:21,height:21)) == nil)
precondition(!DialAxis.changesLayout(CGSize(width:32,height:1)))
precondition(DialAxis.changesLayout(CGSize(width:-60,height:20)))
precondition(!DialAxis.changesLayout(CGSize(width:80,height:70)))
for i in 0...100 {
    let reported = Power(Double(Float(i) / 100))!
    precondition(reported.percent == i)
    precondition(reported.phase == (i <= 20 ? 1 : (i < 60 ? 2 : 3)))
}
precondition(Power(Double(Float(0.58)))!.readout == "≈58%")
precondition(Power(Double(Float(0.60)))!.readout == "≈60%")
var route = ZoomTravel()
for (i, expected) in [0.5,1.0,0.5,0.0,0.5,1.0,0.5,0.0].enumerated() {
    route.step(.next,at:Double(i)*2)
    precondition(route.landing == expected && route.position(at:Double(i)*2+1.5) == expected)
}
route.step(.previous,at:17)
precondition(route.landing == 0)
route.select(1,at:18,instant:true)
route.move(0.51,at:19,reduced:false)
route.settle(at:20,reduced:false)
precondition(route.returning && route.landing == 0.5)
var resumed = ZoomTravel(returning:route.returning)
resumed.select(route.landing,at:21,instant:true)
resumed.step(.next,at:22,instant:true)
precondition(resumed.landing == 0 && !resumed.returning)
resumed.step(.next,at:23)
resumed.step(.previous,at:24)
precondition(resumed.landing == 0)
for page in [PageDirection.previous, .next] {
    precondition(PageDirection(link:URL(string:"eclipsenative46://"+page.rawValue)!) == page)
}
precondition(PageDirection(link:Face.star.url) == nil)
precondition(GalaxyTrail.dust != .arc)
for k in 0..<46 {
    let stream = StarStream(k)
    let start = stream.state(0), end = stream.state(86400)
    precondition(close(start.r,end.r) && close(cos(start.a),cos(end.a)) && close(start.light,end.light))
}
var z = ZoomTravel()
z.move(1,at:0,reduced:false)
precondition(z.target == 0.5 && z.position(at:0.2) < 0.15)
z.settle(at:0.15,reduced:false)
precondition(z.landing == 0.5 && z.position(at:0.8)<0.5 && z.position(at:1.3)==0.5)
z.move(1,at:1.4,reduced:false)
z.settle(at:1.44,reduced:false)
precondition(z.landing == 1 && z.position(at:2.7) == 1)
z.move(0,at:3,reduced:false)
let mid=z.position(at:3.25)
z.move(0.98,at:3.25,reduced:false)
precondition(close(mid,z.position(at:3.25)))
z.settle(at:3.3,reduced:false)
precondition(z.landing==1 && z.position(at:4)==1)
z.move(0,at:4,reduced:true)
z.settle(at:4,reduced:true)
precondition(z.landing==0.5 && z.position(at:4)==0.5)
precondition(Lens(0).index(Power(1)!.position).y < Lens(0).index(Power(0.5)!.position).y)
precondition(Lens(0).index(Power(0)!.position).y > Lens(0).index(Power(0.5)!.position).y)
precondition(Lens(0.5).radii == [70,94,129])
precondition(Lens(1).radii == [94,146,192])
precondition(pulsePeriod(52) > pulsePeriod(68) && pulsePeriod(68) > pulsePeriod(128))
for f in Face.allCases { precondition(Face(link:f.url) == f) }
precondition(Face(link:URL(string:"eclipsenative46://invalid")!) == nil)
for i in 0...200 {
    let lens = Lens(Double(i)/200)
    for b in [Power(0)!,Power(0.5)!,Power(1)!] {
        let pt = lens.index(b.position)
        precondition(pt.x.isFinite && pt.y.isFinite)
        precondition((0...416).contains(pt.x) && (0...496).contains(pt.y))
    }
}
print("PASS • Clock, month, Crown geometry, Crown easing, one-step landing, 1-2-3-2-1 and restore, 101 battery readings, pulse, widget routes")

let start = Date(timeIntervalSinceReferenceDate: 500000)
for minutes in [5, 10, 20, 30, 60] {
    let timer = SessionClock(start: start, minutes: minutes, systemLimit: nil)
    let seconds = TimeInterval(minutes * 60)
    precondition(timer.remaining(at: start) == seconds)
    precondition(timer.remaining(at: start.addingTimeInterval(-1)) == seconds)
    precondition(timer.remaining(at: timer.end) == 0)
    precondition(timer.remaining(at: timer.end.addingTimeInterval(2)) == 0)
    precondition(close(timer.focus(at: start), 0))
    precondition(close(timer.focus(at: start.addingTimeInterval(5)), 1))
    precondition(close(timer.focus(at: start.addingTimeInterval(10)), 0))
}
precondition(SessionClock.duration(0) == 60 && SessionClock.duration(120) == 60)
for limit in [-1.0, 0.0, 85.2, 300.0, 7200.0] {
    let timer = SessionClock(start: start, minutes: 5, systemLimit: start.addingTimeInterval(limit))
    precondition(close(timer.remaining(at: start), min(300, max(0, limit))))
}
for bits in 0..<16 {
    let connected = bits & 1 != 0, awake = bits & 2 != 0
    let meditating = bits & 4 != 0, background = bits & 8 != 0
    let mode = HeartObservation(connected: connected, awake: awake,
                                meditating: meditating, background: background)
    precondition((mode == .foreground) == (connected && awake && !background))
    precondition((mode == .notifications) == (connected && !awake && meditating && !background))
    precondition((mode == .off) == (!connected || background || (!awake && !meditating)))
}
print("PASS • Meditation durations, system cutoff, focus motion and 16 heart observation states")
