import ClockKit
import SwiftUI
import WatchKit
import os
import ObjectiveC

enum NativeLink {
    // Keep the original two IDs so existing faces retain their assignments.
    static let ids = ["eclipse.sky", "eclipse.time", "eclipse.time.left", "eclipse.open"]
    static var names: [String] {
        [String(localized: "Sky · Middle"), String(localized: "Time · Right"),
         String(localized: "Time · Left"), String(localized: "Open Eclipse")]
    }
    static let defaults = UserDefaults.standard
    static var phase: Bool { defaults.string(forKey:"face") == "Phase" }
    static var motion: Bool { defaults.object(forKey:"nativeMotion") as? Bool ?? true }
    static var battery: Float {
        guard let at = defaults.object(forKey:"readPowerAt") as? Date,
              abs(at.timeIntervalSinceNow) < 3600 else { return -1 }
        return defaults.float(forKey:"savedPower")
    }
    // Request a snapshot only while watchOS is asking us for a timeline.
    // If the interactive app is already monitoring the battery, leave it on.
    static func readPower() -> Float {
        #if targetEnvironment(simulator) && DEBUG
        if let text = ProcessInfo.processInfo.environment["NATIVE_CHECK_BATTERY"],
           let sample = Float(text), (0...1).contains(sample) { return sample }
        #endif
        guard Thread.isMainThread else { return battery }
        let watch = WKInterfaceDevice.current()
        let wasMonitoring = watch.isBatteryMonitoringEnabled
        if !wasMonitoring { watch.isBatteryMonitoringEnabled = true }
        let level = watch.batteryLevel
        if !wasMonitoring { watch.isBatteryMonitoringEnabled = false }
        rememberBattery(level)
        return battery
    }
    static func rememberBattery(_ value: Float) {
        guard (0...1).contains(value) else { return }
        if battery != value { defaults.set(value,forKey:"savedPower") }
        if let last = defaults.object(forKey:"readPowerAt") as? Date, Date().timeIntervalSince(last)<30 { return }
        defaults.set(Date(),forKey:"readPowerAt")
    }
    static func prepare() {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        if defaults.integer(forKey:"descriptorVersion") < 4 || defaults.string(forKey:"descriptorLocale") != language {
            CLKComplicationServer.sharedInstance().reloadComplicationDescriptors()
            defaults.set(4,forKey:"descriptorVersion")
            defaults.set(language,forKey:"descriptorLocale")
        }
    }
    @discardableResult static func reload() -> Bool {
        let server = CLKComplicationServer.sharedInstance()
        guard let active = server.activeComplications, !active.isEmpty else { return false }
        for item in active { server.reloadTimeline(for:item) }
        defaults.set(Date(),forKey:"reloadedAt")
        return true
    }
    static func refreshIfNeeded() {
        guard let when = defaults.object(forKey:"reloadedAt") as? Date else { reload(); return }
        if Date().timeIntervalSince(when)>900 { reload() }
    }
    static func next(_ date: Date) -> Date {
        Calendar.autoupdatingCurrent.dateInterval(of:.minute,for:date)?.end ?? date.addingTimeInterval(60)
    }
}

// Experimental, local builds only. Check both the selector and size before
// using the original-size behavior. No unsupported key is written blindly.
enum NativeTiles {
    // Some versions expose only the backing BOOL. KVC supports it when
    // accessInstanceVariablesDirectly is enabled. Fail closed on ABI changes.
    static let compatible: Bool = {
        let cls = CLKFullColorImageProvider.self
        guard cls.accessInstanceVariablesDirectly,
              let field = class_getInstanceVariable(cls,"_applyScalingAndCircularMasking"),
              let encoding = ivar_getTypeEncoding(field) else { return false }
        return ["B","c"].contains(String(cString:encoding))
    }()
    static func provider(_ image: UIImage, label: String, expanded: Bool = true) -> CLKFullColorImageProvider {
        let provider = CLKFullColorImageProvider(fullColorImage:image)
        provider.accessibilityLabel = label == "Eclipse sky" ? String(localized: "Eclipse sky") : label
        if expanded && compatible {
            provider.setValue(false,forKey:"applyScalingAndCircularMasking")
            if image.images != nil || label == "Eclipse sky", provider.responds(to:NSSelectorFromString("setPrefersFilterOverTransition:")) {
                provider.setValue(true,forKey:"prefersFilterOverTransition")
            }
        }
        return provider
    }
    static var nativeSize: Bool {
        let screen = WKInterfaceDevice.current()
        return abs(screen.screenBounds.width*screen.screenScale - 416) < 1 &&
               abs(screen.screenBounds.height*screen.screenScale - 496) < 1 && compatible
    }
    static let frameCount = 20
    static func background(animated: Bool, phase: Bool, battery: Float, expanded: Bool) -> CLKComplicationTemplate {
        let still = NativeArt.background(phase:phase,battery:battery)
        let image: UIImage
        if expanded && animated {
            let frames = (0..<frameCount).map { i in
                autoreleasepool { NativeArt.background(phase:phase,frame:i,count:frameCount,battery:battery) }
            }
            image = UIImage.animatedImage(with:frames,duration:4.8) ?? still
        } else { image = still }
        return CLKComplicationTemplateGraphicRectangularFullImage(imageProvider:provider(image,label:"Eclipse sky",expanded:expanded))
    }
    static var launcherImage: UIImage {
        UIImage(named:"Launcher")?.withRenderingMode(.alwaysOriginal) ??
            UIImage(systemName:"sparkles")?.withTintColor(.white,renderingMode:.alwaysOriginal) ?? UIImage()
    }
    static func launcher() -> CLKComplicationTemplate {
        let icon = provider(launcherImage,label:NativeLink.names[3],expanded:false)
        return CLKComplicationTemplateGraphicCircularImage(imageProvider:icon)
    }
    static func time(_ date: Date, phase: Bool, battery: Float, expanded: Bool, left: Bool = false) -> CLKComplicationTemplate {
        let label = date.formatted(date:.abbreviated,time:.shortened)
        let image = expanded ? NativeArt.clock(at:date,battery:battery,phase:phase,left:left) :
            (UIImage(systemName:left ? "arrow.down.left.circle" : "arrow.down.right.circle")?.withTintColor(.white,renderingMode:.alwaysOriginal) ?? UIImage())
        return CLKComplicationTemplateGraphicCircularImage(imageProvider:provider(image,label:label,expanded:expanded))
    }
}

@objc(EclipseNativeSource)
final class NativeSource: NSObject, CLKComplicationDataSource {
    private let log = Logger(subsystem:Bundle.main.bundleIdentifier ?? "EclipseNative",category:"Modular")
    private var switchAt = Date().addingTimeInterval(3)
    private var canAnimate: Bool {
        NativeLink.motion && NativeTiles.nativeSize && !ProcessInfo.processInfo.isLowPowerModeEnabled &&
            !WKAccessibilityIsReduceMotionEnabled()
    }
    func getComplicationDescriptors(handler: @escaping ([CLKComplicationDescriptor])->Void) {
        log.notice("Providing Sky, Time right and left, Open Eclipse")
        handler(NativeLink.ids.indices.map { index in
            CLKComplicationDescriptor(identifier:NativeLink.ids[index],displayName:NativeLink.names[index],
                                      supportedFamilies:index == 0 ? [.graphicRectangular] : [.graphicCircular])
        })
    }
    private func current(_ item: CLKComplication, date: Date, sample: Bool) -> CLKComplicationTemplate? {
        if item.identifier == NativeLink.ids[3] { return item.family == .graphicCircular ? NativeTiles.launcher() : nil }
        let phase = NativeLink.phase, charge = sample ? NativeLink.battery : NativeLink.readPower()
        switch item.family {
        case .graphicRectangular: return NativeTiles.background(animated:false,phase:phase,battery:charge,expanded:NativeTiles.nativeSize && !sample)
        case .graphicCircular: return NativeTiles.time(date,phase:phase,battery:charge,expanded:NativeTiles.nativeSize && !sample,left:item.identifier == NativeLink.ids[2])
        default: return nil
        }
    }
    func getCurrentTimelineEntry(for item: CLKComplication, withHandler handler: @escaping (CLKComplicationTimelineEntry?)->Void) {
        let now = Date()
        let isSky = item.family == .graphicRectangular
        if isSky { switchAt = now.addingTimeInterval(3) }
        let mode = item.identifier != NativeLink.ids[3] && NativeTiles.nativeSize
        log.notice("Serving \(item.identifier,privacy:.public) expanded=\(mode)")
        handler(current(item,date:now,sample:false).map { CLKComplicationTimelineEntry(date:now,complicationTemplate:$0) })
    }
    func getLocalizableSampleTemplate(for item: CLKComplication, withHandler handler:@escaping (CLKComplicationTemplate?)->Void) {
        handler(current(item,date:Date(),sample:true))
    }
    func getPrivacyBehavior(for complication: CLKComplication, withHandler handler:@escaping (CLKComplicationPrivacyBehavior)->Void) {
        handler(.showOnLockScreen)
    }
    func getAlwaysOnTemplate(for complication: CLKComplication, withHandler handler:@escaping (CLKComplicationTemplate?)->Void) { handler(nil) }
    func getTimelineEndDate(for complication: CLKComplication, withHandler handler:@escaping (Date?)->Void) {
        handler(complication.identifier == NativeLink.ids[3] ? nil : Date().addingTimeInterval(86400))
    }
    func getTimelineAnimationBehavior(for complication: CLKComplication, withHandler handler:@escaping (CLKComplicationTimelineAnimationBehavior)->Void) { handler(.never) }
    func getTimelineEntries(for item: CLKComplication, after date: Date, limit: Int, withHandler handler: @escaping ([CLKComplicationTimelineEntry]?)->Void) {
        guard limit>0, item.identifier != NativeLink.ids[3] else { handler(nil); return }
        let phase = NativeLink.phase, charge = NativeLink.readPower()
        if item.family == .graphicRectangular {
            guard canAnimate && date < switchAt else { handler(nil); return }
            let frame = NativeTiles.background(animated:true,phase:phase,battery:charge,expanded:true)
            log.notice("Delivering the animation")
            handler([CLKComplicationTimelineEntry(date:switchAt,complicationTemplate:frame)])
            return
        }
        guard item.family == .graphicCircular && NativeTiles.nativeSize else { handler(nil); return }
        let left = item.identifier == NativeLink.ids[2]
        var next = NativeLink.next(date)
        var future = [CLKComplicationTimelineEntry]()
        let horizon = Date().addingTimeInterval(86400)
        while next <= horizon && future.count < min(limit,9) {
            let t = autoreleasepool { NativeTiles.time(next,phase:phase,battery:charge,expanded:true,left:left) }
            future.append(CLKComplicationTimelineEntry(date:next,complicationTemplate:t))
            next = NativeLink.next(next)
        }
        log.notice("Serving \(future.count) future minutes")
        handler(future)
    }
}

struct NativeSettings: View {
    @AppStorage("nativeMotion") private var movement = true
    @State private var feedback = "Refresh face"
    @State private var selected: Set<String> = []
    var body: some View {
        List {
            Section {
                Toggle("Motion",isOn:$movement).disabled(!NativeTiles.nativeSize)
                Button(LocalizedStringKey(feedback)) {
                    feedback = NativeLink.reload() ? "Refresh requested" : "No active slots"
                    readSlots()
                }
            }
            Section("Modular · Multicolor") {
                if !NativeTiles.nativeSize { Text("Standard slots only on this screen or OS.").font(.footnote) }
                row("Middle",0)
                Text("Choose one Time slot.").font(.footnote)
                row("Bottom Left",2)
                row("Bottom Right",1)
                Text("Turn off Date and all other slots. Tap Sky or Time to open Eclipse Native.").font(.footnote)
            }
            Section("Icon only") {
                row("Any circular slot",3)
                Text("Use Open Eclipse alone to keep Heart Rate and other complications. Tap the star to open Eclipse Native.").font(.footnote)
            }
        }.navigationTitle("Modular face").onAppear { readSlots() }
    }
    private func readSlots() {
        selected = Set((CLKComplicationServer.sharedInstance().activeComplications ?? []).map(\.identifier))
    }
    private func row(_ label:String,_ index:Int) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(LocalizedStringKey(label)).font(.caption).foregroundStyle(.secondary)
            HStack { Text(NativeLink.names[index]).font(.footnote); if selected.contains(NativeLink.ids[index]) { Image(systemName:"checkmark") } }
        }
    }
}
