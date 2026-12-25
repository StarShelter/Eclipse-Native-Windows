import SwiftUI
import WatchKit
import ClockKit
import AppIntents

// Retain requests while watchOS brings a cold or dimmed app to the foreground.
@MainActor
final class PageRequests: ObservableObject {
    static let shared = PageRequests()
    @Published private(set) var revision = 0
    private var queued: [PageDirection] = []
    func send(_ step: PageDirection) {
        queued.append(step)
        revision += 1
    }
    func take() -> [PageDirection] {
        defer { queued.removeAll() }
        return queued
    }
}

struct PreviousEclipsePage: AppIntent {
    static let title: LocalizedStringResource = "Native Previous Page"
    static let openAppWhenRun = true
    @available(watchOS 26.0, *)
    static var supportedModes: IntentModes { .foreground(.immediate) }
    @MainActor func perform() async throws -> some IntentResult {
        PageRequests.shared.send(.previous)
        return .result()
    }
}

struct NextEclipsePage: AppIntent {
    static let title: LocalizedStringResource = "Native Next Page"
    static let openAppWhenRun = true
    @available(watchOS 26.0, *)
    static var supportedModes: IntentModes { .foreground(.immediate) }
    @MainActor func perform() async throws -> some IntentResult {
        PageRequests.shared.send(.next)
        return .result()
    }
}

struct EclipseShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PreviousEclipsePage(),
                    phrases:["Previous page in \(.applicationName)"],
                    shortTitle:"Native Previous Page",systemImageName:"chevron.up")
        AppShortcut(intent: NextEclipsePage(),
                    phrases:["Next page in \(.applicationName)"],
                    shortTitle:"Native Next Page",systemImageName:"chevron.down")
    }
}

// Both the settings sheet and the dial observe the same WatchKit sample.
// Check again when the battery row appears, even if the sheet was open already.
@MainActor
final class WatchBattery: ObservableObject {
    @Published private(set) var value: Power?
    @Published private(set) var readAt: Date?
    private let device = WKInterfaceDevice.current()

    func stop() { device.isBatteryMonitoringEnabled = false }

    func refresh() {
        guard device.isBatteryMonitoringEnabled else { return }
        let raw = device.batteryLevel
        let measured = Power(Double(raw))
        if measured != nil { NativeLink.rememberBattery(raw) }
        if measured != value { value = measured }
        readAt = measured == nil ? nil : Date()
    }

    func monitor(awake: Bool, settings: Bool) async {
        guard !Task.isCancelled else { return }
        guard awake else { stop(); return }
        if !device.isBatteryMonitoringEnabled { device.isBatteryMonitoringEnabled = true }
        while !Task.isCancelled {
            refresh()
            let delay = value == nil ? 2 : (settings ? 5 : 15)
            do { try await Task.sleep(for:.seconds(delay)) }
            catch { return }
        }
    }
}

@main
struct EclipseApp: App {
    var body: some Scene {
        WindowGroup { Instrument() }.persistentSystemOverlays(.hidden)
    }
}

struct Instrument: View {
    @ObservedObject private var requests = PageRequests.shared
    @AppStorage("galaxyTrail") private var trail: GalaxyTrail = .dust
    @AppStorage("coreRipples") private var coreRipples = false
    @AppStorage("nativeMotion") private var nativeMotion = true
    @AppStorage("face") private var face: Face = .star
    @AppStorage("calendarLayout") private var layout: CalendarLayout = .rail
    @AppStorage("lastLanding") private var lastLanding = 0.0
    @StateObject private var pulse = Pulse()
    @StateObject private var meditation = MindfulSession()
    @AppStorage("lastEdgeWasGalaxy") private var lastEdgeWasGalaxy = false
    @StateObject private var battery = WatchBattery()
    @State private var settings = false
    @State private var travel = ZoomTravel()
    @State private var crown = 0.0
    @State private var dragAxis: DialAxis?
    @State private var suppressedUntil: TimeInterval = 0
    @GestureState private var fingerMoving = false
    @State private var started = false
    #if DEBUG && targetEnvironment(simulator)
    @State private var previewClock: Date?
    #endif
    @State private var simulatorPulse: Int?
    @State private var simulatorPower: Power?
    @State private var rhythmStart = ProcessInfo.processInfo.systemUptime
    @State private var rhythmOffset = 0.0
    @Environment(\.scenePhase) private var scene
    @Environment(\.isLuminanceReduced) private var dim
    @Environment(\.accessibilityReduceMotion) private var reduce
    @FocusState private var focused: Bool

    private var awake: Bool { scene == .active && !dim }
    private var active: Bool { awake && !settings }
    private var heartObservation: HeartObservation {
        HeartObservation(connected: pulse.connected, awake: awake,
                         meditating: meditation.clock != nil, background: scene == .background)
    }
    private var elapsed: TimeInterval { ProcessInfo.processInfo.systemUptime }
    private var level: Power? { simulatorPower ?? battery.value }
    private var rate: Int? { simulatorPulse ?? pulse.value }
    #if DEBUG && targetEnvironment(simulator)
    @State private var clockStarted: TimeInterval?
    #endif
    private var isPreview: Bool { simulatorPulse != nil || simulatorPower != nil }

    var body: some View {
        interactive
            .sheet(isPresented:$settings,onDismiss:{ focused = true }) {
                Options(face:$face,layout:$layout,trail:$trail,coreRipples:$coreRipples,position:Binding(get:{travel.landing}, set:{select($0)}),battery:battery,simulatorPower:simulatorPower,pulse:pulse,meditation:meditation)
            }
            .onChange(of:face) { _,_ in NativeLink.reload() }
            .onChange(of:nativeMotion) { _,_ in NativeLink.reload() }
            .onChange(of:scene) { _,phase in
                if phase == .background { NativeLink.refreshIfNeeded() }
                if phase == .active { meditation.checkDeadline() }
            }
            .onChange(of:requests.revision) { _,_ in applyRequests() }
            .onOpenURL { url in
                if let page = PageDirection(link:url) {
                    requests.send(page)
                    return
                }
                guard let selected = Face(link:url) else { return }
                // A complication opens the chosen style in the last settled view.
                face = selected
                settings = false
            }
            .onAppear { prepare(); applyRequests(); pulse.observe(heartObservation) }
            .onDisappear { pulse.stopObserving(); battery.stop() }
            .onChange(of:awake,initial:true) { _,up in
                if up {
                    applyRequests()
                    if !settings { focused = true }
                    NativeLink.refreshIfNeeded()
                } else {
                    dragAxis = nil
                    settle()
                }
            }
            .onChange(of:heartObservation,initial:true) { _, mode in
                pulse.observe(mode)
            }
            .onChange(of:rate) { previous,_ in
                let now = elapsed
                rhythmOffset = cycle(rhythmOffset + (now-rhythmStart)/(previous.map(pulsePeriod) ?? 3.6))
                rhythmStart = now
            }
            .task(id: awake ? (settings ? 2 : 1) : 0) {
                await battery.monitor(awake:awake, settings:settings)
            }
    }

    private var primaryDial: some View {
        // The shortcut invokes the button's primary action directly. A touch
        // on the glass has its own recognizer and never queues a page turn.
        Button {
            guard active, dragAxis == nil, !travel.turning, elapsed >= suppressedUntil else { return }
            requests.send(.next)
        } label: { dial.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .handGestureShortcut(.primaryAction, isEnabled:active && dragAxis == nil)
            .highPriorityGesture(TapGesture().onEnded {
                guard active, dragAxis == nil, !travel.turning, elapsed >= suppressedUntil else { return }
                switchStyle()
            })
            .accessibilityHint("Tap the screen to change design. Double Tap moves back and forth through the three views.")
            .ignoresSafeArea()
            .persistentSystemOverlays(.hidden)
            .toolbar(.hidden, for: .navigationBar)
            #if DEBUG
            // Local development builds only. Release uses public overlay preferences.
            ._statusBarHidden(true)
            #endif
            .contentShape(Rectangle())
            .focusable()
            .focused($focused)
    }

    private var rotatingDial: some View {
        primaryDial.digitalCrownRotation(
                detent: Binding(get:{ crown },set:{ value in
                    guard active, dragAxis == nil, value != crown else { return }
                    crown = value
                    travel.move(value,at:elapsed,reduced:reduce)
                }),
                from:0.0,through:1.0,by:0.00625,sensitivity:.low,
                isContinuous:false,isHapticFeedbackEnabled:false,
                onIdle:{ if dragAxis == nil { settle() } })
    }

    private var touchDial: some View {
        rotatingDial.simultaneousGesture(LongPressGesture(minimumDuration:0.55,maximumDistance:9).onEnded { _ in
                guard active, dragAxis == nil else { return }
                suppressedUntil = elapsed + 0.35
                settle()
                settings = true
            })
            .simultaneousGesture(DragGesture(minimumDistance:10)
                .updating($fingerMoving) { _, moving, _ in moving = true }
                .onChanged { value in
                    guard active else { return }
                    suppressedUntil = elapsed + 0.20
                    if dragAxis == nil { dragAxis = DialAxis.resolve(value.translation) }
                    if dragAxis == .vertical {
                        travel.move(travel.landing - value.translation.height/270,at:elapsed,reduced:reduce)
                    }
                }.onEnded { value in
                    defer { dragAxis = nil }
                    guard active else { return }
                    suppressedUntil = elapsed + 0.18
                    if dragAxis == .horizontal && DialAxis.changesLayout(value.translation) {
                        toggleLayout()
                    } else if dragAxis == .vertical { settle() }
                })
            .onChange(of:fingerMoving) { _,moving in
                // Cancellation (notification, dimming) may skip onEnded.
                if !moving, dragAxis != nil { dragAxis = nil; settle() }
            }
    }

    private var interactive: some View {
        touchDial.accessibilityAction(named:"Change date layout") { toggleLayout() }
            .accessibilityAction(named:"Change design") { switchStyle() }
            .accessibilityAction(named:"Options") { settle(); settings = true }
            .accessibilityAdjustableAction { direction in
                select(travel.landing + (direction == .increment ? 0.5 : -0.5))
            }
    }

    private var dial: some View {
        let period: Double = active ? (reduce ? 1 : 1.0/30) : 60
        return TimelineView(.animation(minimumInterval:period,paused:settings)) { tick in
            frame(at:tick)
        }
    }

    private func frame(at tick: TimelineViewDefaultContext) -> some View {
        let now = elapsed
        let quiet = !awake || tick.cadence > .seconds
        let pos = reduce || quiet ? travel.landing : travel.position(at:now)
        let mode = pos < 0.25 ? "Eclipse" : (pos < 0.75 ? "Orbit" : "Galaxy")
        #if DEBUG && targetEnvironment(simulator)
        let clock = ClockReading(previewClock?.addingTimeInterval(clockStarted.map { now - $0 } ?? 0) ?? tick.date)
        #else
        let clock = ClockReading(tick.date)
        #endif
        let sample = quiet ? nil : rate
        let phase = cycle(rhythmOffset + (now-rhythmStart)/(sample.map(pulsePeriod) ?? 3.6))
        let drawing = DialDrawing(lens:Lens(pos),time:clock,face:face,layout:layout,power:level,
                                  bpm:sample,phase:phase,wave:coreRipples ? cycle(now/2.25) : nil,
                                  dustWake:trail == .dust,motion:!reduce && !quiet,dim:quiet)
        let meditationClock = meditation.clock
        let still = reduce
        return Canvas(opaque:true,rendersAsynchronously:false) { c,size in
            c.fill(Path(CGRect(origin:.zero,size:size)),with:.color(.black))
            let pen = c.dimmed(quiet ? 0.52 : 1)
            drawing.draw(pen,size:size)
            if !quiet, let timer = meditationClock {
                // A quiet focus cue in the bottom margin, never on the normal dial.
                let f = still ? 0.5 : timer.focus(at: tick.date)
                let radius = size.width * (0.019 + f * 0.055)
                let y = size.height * 0.948
                let midpoint = size.width / 2
                pen.line(CGPoint(x: midpoint-radius, y: y), CGPoint(x: midpoint+radius, y: y),
                         0.38 + 0.38*f, 0.75)
                pen.dot(CGPoint(x: midpoint+radius, y: y), 1.35, 0.95)
                pen.dot(CGPoint(x: midpoint-radius, y: y), 1.35, 0.95)
            }
            #if DEBUG && targetEnvironment(simulator)
            if isPreview {
                pen.lettering("PREVIEW",size.width/2,size.height*0.965,6,0.57,tracking:1)
            }
            #endif
        }
        .accessibilityElement(children:.ignore)
        .accessibilityIdentifier("dial.\(face.rawValue).\(mode)")
        .accessibilityLabel(Text(verbatim: "\(NSLocalizedString(face.rawValue, comment: "Design")), \(NSLocalizedString(mode, comment: "Page")), \(pair(clock.hour)) \(pair(clock.minute))"))
        .accessibilityValue(Text(spokenStatus(clock,sample)))
    }

    private func spokenStatus(_ clock: ClockReading, _ sample: Int?) -> String {
        let charge = level.map { String(format: String(localized: "Battery about %d percent."), $0.percent) } ?? ""
        let heart = sample.map { String(format: String(localized: "%d bpm"), $0) } ?? ""
        let dateStyle = NSLocalizedString(layout.rawValue, comment: "Date position")
        let trailStyle = NSLocalizedString(trail.rawValue, comment: "Galaxy trail")
        let detail = String(format: String(localized: "Date %@. Trail %@."), dateStyle, trailStyle)
        return "\(clock.dateLabel). \(detail) \(charge) \(heart)"
    }

    private func prepare() {
        focused = true
        guard !started else { return }
        started = true
        NativeLink.prepare()
        #if DEBUG && targetEnvironment(simulator)
        NativeChecks.runIfRequested()
        #endif
        var landing = lastLanding
        travel = ZoomTravel(returning:lastEdgeWasGalaxy)
        #if DEBUG && targetEnvironment(simulator)
        let env = ProcessInfo.processInfo.environment
        if let edge = env["ECLIPSE_EDGE"], ["dust","arc"].contains(edge) {
            trail = edge == "dust" ? .dust : .arc
        }
        clockStarted = env["ECLIPSE_PLAY"] == "1" ? elapsed : nil
        if let name = env["ECLIPSE_LAYOUT"].flatMap(CalendarLayout.init(rawValue:)) { layout = name }
        if let stamp = env["ECLIPSE_CLOCK"] { previewClock = ISO8601DateFormatter().date(from:stamp) }
        if let v = env["ECLIPSE_ZOOM"].flatMap(Double.init) {
            landing = v
            travel = ZoomTravel()
        }
        if let v = env["ECLIPSE_STYLE"].flatMap(Face.init(rawValue:)) { face = v }
        simulatorPower = env["ECLIPSE_POWER"].flatMap(Double.init).flatMap(Power.init)
        simulatorPulse = env["ECLIPSE_HEART"].flatMap(Int.init)
        if env["ECLIPSE_OPTIONS"] == "1" { settings = true }
        #endif
        select(landing,instant:true)
        #if DEBUG && targetEnvironment(simulator)
        // Exercise the same AppIntent implementations without relying on paired hardware.
        if let action = env["ECLIPSE_INTENT"].flatMap(PageDirection.init(rawValue:)) {
            Task { @MainActor in
                switch action {
                case .previous: _ = try? await PreviousEclipsePage().perform()
                case .next: _ = try? await NextEclipsePage().perform()
                }
            }
        }
        #endif
    }

    private func select(_ value: Double,instant: Bool=false) {
        travel.select(value,at:elapsed,instant:instant || reduce)
        rememberLanding()
    }

    private func settle() {
        guard travel.turning else { return }
        travel.settle(at:elapsed,reduced:reduce)
        rememberLanding()
    }

    private func rememberLanding() {
        crown = travel.landing
        lastLanding = travel.landing
        lastEdgeWasGalaxy = travel.returning
    }

    private func applyRequests() {
        guard started, awake else { return }
        let pages = requests.take()
        guard !pages.isEmpty else { return }
        settings = false
        dragAxis = nil
        for page in pages { travel.step(page, at:elapsed, instant:reduce) }
        rememberLanding()
    }

    private func toggleLayout() {
        layout = layout.alternate
    }
    private func switchStyle() { face = face == .star ? .phase : .star }
}

struct Options: View {
    @Binding var face: Face
    @Binding var layout: CalendarLayout
    @Binding var trail: GalaxyTrail
    @Binding var coreRipples: Bool
    @Binding var position: Double
    @ObservedObject var battery: WatchBattery
    let simulatorPower: Power?
    private var power: Power? { simulatorPower ?? battery.value }
    @ObservedObject var pulse: Pulse
    @ObservedObject var meditation: MindfulSession
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        MeditationSettings(session: meditation, pulse: pulse, backToDial: { dismiss() })
                    } label: {
                        HStack {
                            Text("Meditation")
                            if meditation.switchedOn {
                                Spacer()
                                Image(systemName: "timer").foregroundStyle(.secondary).accessibilityLabel("Running")
                            }
                        }
                    }.accessibilityIdentifier("settings.meditation")
                    NavigationLink("Modular face") { NativeSettings() }
                        .accessibilityIdentifier("native.setup")
                }
                Section {
                    Picker("Galaxy Trail",selection:$trail) {
                        ForEach(GalaxyTrail.allCases) { item in Text(LocalizedStringKey(item.rawValue)).tag(item) }
                    }
                    .accessibilityIdentifier("settings.trail")
                    Picker("Design",selection:$face) {
                        ForEach(Face.allCases) { face in Text(LocalizedStringKey(face.rawValue)).tag(face) }
                    }
                    Picker("Date",selection:$layout) {
                        ForEach(CalendarLayout.allCases) { item in Text(LocalizedStringKey(item.rawValue)).tag(item) }
                    }
                    Picker("View", selection:$position) {
                        Text("Eclipse").tag(0.0)
                        Text("Orbit").tag(0.5)
                        Text("Galaxy").tag(1.0)
                    }
                }
                Section {
                    Toggle("Ripples", isOn:$coreRipples)
                        .accessibilityIdentifier("settings.ripples")
                } footer: {
                    Text("Waves from the center of Orbit and Galaxy.")
                }
                Section("Watch battery") {
                    Button { battery.refresh() } label: {
                        HStack {
                            Text(power?.readout ?? String(localized: "Unavailable")).monospacedDigit()
                            Spacer()
                            Image(systemName:"arrow.clockwise").foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("settings.battery")
                    .accessibilityLabel("Refresh watch battery")
                    .accessibilityValue(power?.readout ?? String(localized: "Unavailable"))
                    .onAppear { battery.refresh() }
                    if let stamp = battery.readAt, simulatorPower == nil {
                        Text(verbatim: String(format: String(localized: "Checked %@"), stamp.formatted(date:.omitted,time:.standard)))
                            .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Text("WatchKit may round the battery level. See Control Center for the system reading.").font(.footnote)
                }
                Section("Heart rate") {
                    HeartSettings(pulse: pulse)
                }
                Section("Controls") {
                    Text("Tap the screen to switch Star and Phase. Swipe sideways to move the date. Swipe vertically or turn the Crown to zoom.")
                    Text("Double Tap with your thumb and index finger to cycle from Eclipse to Orbit to Galaxy, then back through Orbit to Eclipse.")
                    Text("Orbit reads hours, minutes and seconds from the inside out. Galaxy tracks the month inside and the day outside.")
                }.font(.footnote)
                Section {
                    Button("Done") { dismiss() }
                } footer: {
                    Text(verbatim: "© 2026 yranium")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 4)
                        .accessibilityIdentifier("settings.copyright")
                }
            }
            .navigationTitle("Eclipse Native")
        }
    }
}
