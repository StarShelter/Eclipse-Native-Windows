import Foundation

/// Only the length of the next meditation is stored. Launching the app is
/// never a request to start or renew a WatchKit session.
struct SessionClock: Equatable {
    static let durations = [5, 10, 20, 30, 60]
    static func duration(_ choice: Int) -> Int { durations.contains(choice) ? choice : 60 }

    let start: Date
    let end: Date
    init(start: Date, minutes: Int, systemLimit: Date?) {
        self.start = start
        let requested = start.addingTimeInterval(Double(Self.duration(minutes)) * 60)
        end = max(start, min(requested, systemLimit ?? requested))
    }
    func remaining(at now: Date) -> TimeInterval {
        max(0, end.timeIntervalSince(max(now, start)))
    }

    // A very small, slow focusing mark on the dial. It is deliberately
    // independent of the heart rate, which may be several minutes old.
    func focus(at now: Date) -> Double {
        let seconds = max(0, now.timeIntervalSince(start))
        return 0.5 - 0.5 * cos(seconds * 2 * .pi / 10)
    }
}

enum HeartObservation: Equatable {
    case off, notifications, foreground
    init(connected: Bool, awake: Bool, meditating: Bool, background: Bool) {
        if !connected || background { self = .off }
        else if awake { self = .foreground }
        else { self = meditating ? .notifications : .off }
    }
}
