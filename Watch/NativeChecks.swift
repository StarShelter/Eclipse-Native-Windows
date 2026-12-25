#if DEBUG && targetEnvironment(simulator)
import SwiftUI
import ClockKit
import ImageIO

enum NativeChecks {
    static func runIfRequested() {
        guard ProcessInfo.processInfo.environment["NATIVE_VERIFY"]=="1" else { return }
        DispatchQueue.main.asyncAfter(deadline: .now()+1.1) { NativeLink.reload() }
        let target = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("Evidence")
        try? FileManager.default.createDirectory(at:target,withIntermediateDirectories:true)
        func save(_ image:UIImage, _ name:String) {
            guard let cg=image.cgImage,let d=CGImageDestinationCreateWithURL(target.appendingPathComponent(name+".png") as CFURL,"public.png" as CFString,1,nil) else { return }
            CGImageDestinationAddImage(d,cg,nil); CGImageDestinationFinalize(d)
        }
        let when = Calendar.current.date(from:DateComponents(year:2026,month:12,day:25,hour:10,minute:8))!
        save(NativeArt.preview(at:when,battery:0.72,phase:false),"star")
        save(NativeArt.preview(at:when,battery:0.51,phase:true),"phase")
        save(NativeArt.preview(at:when,battery:0.72,phase:false,frame:7,count:20),"motion")
        save(NativeArt.clock(at:when,battery:0.72,phase:false),"clock")
        save(NativeArt.clock(at:when,battery:0.72,phase:false,left:true),"clock-left")
        save(NativeTiles.launcherImage,"launcher")
        save(NativeArt.background(phase:false),"sky")
        let ready = NativeTiles.nativeSize
        let provider = NativeTiles.provider(NativeArt.background(phase:false),label:"Sky")
        let scaled = ready ? String(describing:provider.value(forKey:"applyScalingAndCircularMasking") ?? "unknown") : "unsupported"
        let instant = Calendar.current.date(from:DateComponents(year:2026,month:12,day:31,hour:23,minute:59,second:52))!
        let boundary = NativeLink.next(instant)
        precondition(Calendar.current.component(.minute,from:boundary)==0 && Calendar.current.component(.day,from:boundary)==1)
        let motion = NativeTiles.background(animated:true,phase:false,battery:0.72,expanded:true)
        let f=(motion as? CLKComplicationTemplateGraphicRectangularFullImage)?.imageProvider.image.images?.count ?? 0
        let details="expanded=\(ready) scaling=\(scaled) frames=\(f) midnight=OK"
        try? details.write(to:target.appendingPathComponent("status.txt"),atomically:true,encoding:.utf8)
    }
}
#endif
