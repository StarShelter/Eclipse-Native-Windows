import SwiftUI
import WatchKit

@MainActor
final class MindfulSession: NSObject, ObservableObject, WKExtendedRuntimeSessionDelegate {
    enum State: Equatable {
        case off, starting, running(SessionClock), stopping, completed, interrupted, unavailable, failed
    }
    @Published private(set) var state: State = .off
    private var session: WKExtendedRuntimeSession?
    private var finishTask: Task<Void, Never>?
    private var minutes = 60
    private var completion: State?

    var clock: SessionClock? {
        if case .running(let clock) = state { return clock }
        return nil
    }
    var switchedOn: Bool { state == .starting || clock != nil }
    var busy: Bool { state == .starting || state == .stopping }

    func start(minutes: Int) {
        guard session == nil else { return }
        guard WKApplication.shared().applicationState == .active else {
            state = .unavailable
            return
        }
        let newSession = WKExtendedRuntimeSession()
        self.minutes = SessionClock.duration(minutes)
        completion = nil
        session = newSession
        state = .starting
        newSession.delegate = self
        newSession.start()
    }

    func stop() { finish(.off) }

    func checkDeadline() {
        if let clock, clock.end <= Date() { finish(.completed) }
    }

    private func finish(_ result: State) {
        guard let session, state != .stopping else { return }
        finishTask?.cancel()
        finishTask = nil
        completion = result
        state = .stopping
        if session.state == .running { session.invalidate() }
        // If the user left before didStart, handle the pending stop in didStart.
    }

    private func started(_ sender: WKExtendedRuntimeSession) {
        guard session === sender else { return }
        guard completion == nil else { sender.invalidate(); return }
        guard state == .starting else { return }
        let clock = SessionClock(start: Date(), minutes: minutes, systemLimit: sender.expirationDate)
        state = .running(clock)
        finishTask = Task { @MainActor [weak self, weak sender] in
            do { try await Task.sleep(for: .seconds(clock.remaining(at: Date()))) }
            catch { return }
            guard let self, let sender, self.session === sender, !Task.isCancelled else { return }
            self.finish(.completed)
        }
    }

    // WatchKit's delegate queue is not assumed to be the main actor.
    nonisolated func extendedRuntimeSessionDidStart(_ sender: WKExtendedRuntimeSession) {
        Task { @MainActor [weak self] in self?.started(sender) }
    }
    nonisolated func extendedRuntimeSessionWillExpire(_ sender: WKExtendedRuntimeSession) {
        Task { @MainActor [weak self] in
            guard let self, self.session === sender else { return }
            // This is advance notice. Do not subtract the warning interval.
            self.checkDeadline()
        }
    }
    nonisolated func extendedRuntimeSession(_ sender: WKExtendedRuntimeSession,
        didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self, self.session === sender else { return }
            self.finishTask?.cancel()
            self.finishTask = nil
            self.session = nil
            if let result = self.completion { self.state = result }
            else {
                switch reason {
                case .expired: self.state = .completed
                case .resignedFrontmost: self.state = .interrupted
                case .suppressedBySystem, .sessionInProgress: self.state = .unavailable
                case .none: self.state = .off
                default: self.state = .failed
                }
            }
            self.completion = nil
            if self.state == .completed { WKInterfaceDevice.current().play(.stop) }
        }
    }
}

struct MeditationSettings: View {
    @ObservedObject var session: MindfulSession
    @ObservedObject var pulse: Pulse
    @AppStorage("meditationMinutes") private var minutes = 60
    let backToDial: () -> Void

    var body: some View {
        List {
            Section {
                Toggle("Extended Runtime", isOn: Binding(
                    get: { session.switchedOn },
                    set: { enabled in
                        if enabled { session.start(minutes: minutes) } else { session.stop() }
                    }))
                    .disabled(session.busy)
                    .accessibilityIdentifier("session.toggle")
                if let clock = session.clock {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Time remaining").font(.caption).foregroundStyle(.secondary)
                        Text(timerInterval: clock.start...clock.end, countsDown: true)
                            .monospacedDigit().font(.title3)
                    }.accessibilityIdentifier("session.remaining")
                    Button("Show dial", action: backToDial).accessibilityIdentifier("session.dial")
                } else if !session.busy {
                    Picker("Duration", selection: $minutes) {
                        ForEach(SessionClock.durations, id: \.self) { n in
                            Text(verbatim: Duration.seconds(n * 60).formatted(.units(allowed: [.minutes], width: .abbreviated))).tag(n)
                        }
                    }.accessibilityIdentifier("session.duration")
                }
                feedback.font(.footnote)
            } footer: {
                Text("Breathe with the dots. Leaving the app may end the timer.")
            }
            Section("Heart rate") {
                HeartSettings(pulse: pulse)
                Text("New readings appear when Apple Watch measures them. No workout is started.").font(.footnote)
            }
        }
        .navigationTitle("Meditation")
    }

    @ViewBuilder private var feedback: some View {
        switch session.state {
        case .off, .running: EmptyView()
        case .starting: Text("Starting…")
        case .stopping: Text("Ending…")
        case .completed: Text("Meditation complete.")
        case .interrupted: Text("Session ended when you left Eclipse.")
        case .unavailable: Text("Session unavailable. Open Eclipse and try again later.")
        case .failed: Text("Unable to start. Try again later.")
        }
    }
}

struct HeartSettings: View {
    @ObservedObject var pulse: Pulse
    var body: some View {
        #if ENABLE_HEALTH
        if pulse.connected {
            if let value = pulse.value {
                Text(verbatim: String(format: String(localized: "%d bpm"), value))
                    .monospacedDigit().privacySensitive()
            }
            Text(pulse.status).font(.footnote).privacySensitive()
            Button("Disconnect") { pulse.disconnect() }
        } else {
            Button("Connect Health") { Task { _ = await pulse.connect() } }
                .disabled(pulse.requesting)
            Text(pulse.status).font(.footnote)
        }
        #else
        Text("HealthKit is not enabled in this build.")
        #endif
    }
}
