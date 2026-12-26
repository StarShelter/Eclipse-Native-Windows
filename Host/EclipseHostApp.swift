import SwiftUI

// Minimal iPhone host for distributing the independent watchOS app through
// companion-aware sideloading tools. It does not collect or transfer health data.
@main
struct EclipseHostApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 16) {
                Image(systemName: "applewatch")
                    .font(.system(size: 56))
                    .foregroundStyle(.primary)
                Text("Eclipse Native")
                    .font(.title2.bold())
                Text("Install and open Eclipse Native on your paired Apple Watch. All clock features run on the watch.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Text("This iPhone app is only an installation companion.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
        }
    }
}
