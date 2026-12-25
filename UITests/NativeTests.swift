import XCTest
@MainActor final class NativeTests: XCTestCase {
    func testSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment = ["ECLIPSE_STYLE":"Star","ECLIPSE_ZOOM":"0"]
        app.launch()
        XCTAssertTrue(app.descendants(matching:.any)["dial.Star.Eclipse"].firstMatch.waitForExistence(timeout:6))
        let center=app.coordinate(withNormalizedOffset: CGVector(dx:0.5,dy:0.5))
        center.tap()
        XCTAssertTrue(app.descendants(matching:.any)["dial.Phase.Eclipse"].firstMatch.waitForExistence(timeout:4))
        center.tap()
        XCTAssertTrue(app.descendants(matching:.any)["dial.Star.Eclipse"].firstMatch.waitForExistence(timeout:4))
        center.press(forDuration:0.8)
        let setup = app.descendants(matching:.any)["native.setup"].firstMatch
        XCTAssertTrue(setup.waitForExistence(timeout:5))
        setup.tap()
        XCTAssertTrue(app.buttons["Refresh face"].firstMatch.waitForExistence(timeout:5))
    }

    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testMeditationSettings() throws {
        for (lang, locale, title, label) in [
            ("en", "en_US", "Meditation", "Extended Runtime"),
            ("zh-Hans", "zh_CN", "静心计时", "延长运行"),
            ("zh-Hant", "zh_TW", "靜心計時", "延長執行")
        ] {
            let app = XCUIApplication()
            app.launchEnvironment = ["ECLIPSE_OPTIONS":"1"]
            app.launchArguments = ["-AppleLanguages", "(\"\(lang)\")", "-AppleLocale", locale]
            app.launch()
            let link = app.descendants(matching: .any)["settings.meditation"].firstMatch
            guard link.waitForExistence(timeout: 6) else { return XCTFail("Settings not presented") }
            capture(lang + "-settings")
            XCTAssertTrue(link.label.contains(title), link.label)
            link.tap()
            let control = app.descendants(matching: .any)["session.toggle"].firstMatch
            XCTAssertTrue(control.waitForExistence(timeout: 6))
            capture(lang + "-meditation")
            XCTAssertTrue(control.label.contains(label), control.label)
            XCTAssertTrue(app.descendants(matching: .any)["session.duration"].firstMatch.exists)
            XCTAssertFalse(app.descendants(matching: .any)["session.remaining"].firstMatch.exists)
            app.terminate()
        }
    }

    // Only on a simulator. Never start a session or change settings on a paired watch.
    #if targetEnvironment(simulator)
    func testCopyrightFooter() {
        let app = XCUIApplication()
        app.launchEnvironment = ["ECLIPSE_OPTIONS":"1"]
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        let all = app.descendants(matching: .any)
        guard all["settings.meditation"].firstMatch.waitForExistence(timeout: 6)
            else { return XCTFail("No settings") }
        let credit = all["settings.copyright"].firstMatch
        for _ in 0..<10 {
            if credit.exists && credit.isHittable { break }
            app.swipeUp()
        }
        capture("live-footer")
        XCTAssertTrue(credit.exists)
        XCTAssertEqual(credit.label, "© 2026 yranium")
        XCTAssertGreaterThan(credit.frame.midY, app.buttons["Done"].firstMatch.frame.maxY)
    }

    func testSessionStartAndStop() {
        let app = XCUIApplication()
        app.launchEnvironment = ["ECLIPSE_OPTIONS":"1", "ECLIPSE_ZOOM":"0", "ECLIPSE_STYLE":"Star"]
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        defer { app.terminate() }
        let all = app.descendants(matching: .any)
        let link = all["settings.meditation"].firstMatch
        guard link.waitForExistence(timeout: 6) else { return XCTFail("No settings") }
        link.tap()
        let toggle = all["session.toggle"].firstMatch
        guard toggle.waitForExistence(timeout: 6) else { return XCTFail("No switch") }
        XCTAssertTrue(all["session.duration"].firstMatch.exists)
        toggle.tap()
        guard all["session.dial"].firstMatch.waitForExistence(timeout: 10) else {
            capture("live-unavailable")
            return XCTFail("WatchKit did not confirm the session")
        }
        capture("live-timer")
        XCTAssertFalse(all["session.duration"].firstMatch.exists)
        all["session.dial"].firstMatch.tap()
        guard all["dial.Star.Eclipse"].firstMatch.waitForExistence(timeout: 5)
            else { return XCTFail("Show dial did not dismiss the settings sheet") }
        capture("live-dial")
        app.coordinate(withNormalizedOffset: CGVector(dx:0.5,dy:0.5)).press(forDuration: 0.8)
        guard link.waitForExistence(timeout: 5) else { return XCTFail("Could not return to settings") }
        link.tap()
        guard all["session.dial"].firstMatch.waitForExistence(timeout: 5)
            else { return XCTFail("Session lost while viewing dial") }
        toggle.tap()
        XCTAssertTrue(all["session.duration"].firstMatch.waitForExistence(timeout: 6))
        XCTAssertFalse(all["session.dial"].firstMatch.exists)
        capture("live-stopped")
    }
    #endif
}
