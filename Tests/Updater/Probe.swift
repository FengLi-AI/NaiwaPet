// Standalone, disposable test host. Never linked into NaiwaPet.
import AppKit
import CryptoKit
import Sparkle

@main @MainActor final class Probe: NSObject, NSApplicationDelegate {
    static func main() throws {
        if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--make-key" {
            let key = Curve25519.Signing.PrivateKey()
            try key.rawRepresentation.base64EncodedData().write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
            print(key.publicKey.rawRepresentation.base64EncodedString())
            return
        }
        precondition(Bundle.main.bundleIdentifier?.hasPrefix("local.NaiwaUpdateProbe.") == true)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Probe()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    let folder = Bundle.main.bundleURL.deletingLastPathComponent()
    let prefs = UserDefaults.standard
    var service: PetUpdates!
    var scenario = ""
    var blocked = false
    var clicked = false
    var ticks = 0
    var last = UpdateDriver.Phase.idle

    func file(_ name: String) -> URL { folder.appendingPathComponent(name) }

    func finish(_ message: String = "OK") -> Never {
        prefs.synchronize()
        if message != "OK" { print(message); fflush(stdout) }
        try! Data(message.utf8).write(to: file("result"), options: .atomic)
        exit(message == "OK" ? 0 : 1)
    }

    func require(_ good: Bool, _ message: String) {
        if !good { finish("FAIL \(scenario) \(message)") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        scenario = try! String(contentsOf: file("case"), encoding: .utf8)
        if UpdateDriver.current == "0.7.1" {
            require(scenario == "install", "unexpected replacement")
            require(prefs.integer(forKey: "size") == 300, "lost preference on relaunch")
            require(prefs.integer(forKey: "oldPID") > 0 && prefs.integer(forKey: "oldPID") != getpid(), "same process")
            require(!prefs.bool(forKey: "SUEnableAutomaticChecks"), "lost check preference")
            finish()
        }
        require(UpdateDriver.current == "0.7.0", "unexpected original version")
        if scenario != "disabled-again" && scenario != "skip-again" {
            prefs.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
        }
        prefs.set(300, forKey: "size")
        prefs.set(Int(getpid()), forKey: "oldPID")
        blocked = scenario == "automatic"
        if scenario == "scheduled" { prefs.set(Date(timeIntervalSinceNow: -90_000), forKey: "SULastCheckTime") }
        if scenario == "recent" { prefs.set(Date(), forKey: "SULastCheckTime") }
        service = PetUpdates()
        require(service.started, "start failed")
        require(service.updater.updateCheckInterval == 86400, "interval")
        require(!service.updater.automaticallyDownloadsUpdates, "automatic downloads enabled")
        require(service.daily == (scenario != "disabled-again"), "daily check setting")
        service.driver.canPresent = { [weak self] _ in self?.blocked == false }
        switch scenario {
        case "disabled", "disabled-again":
            service.daily = false
            require(!service.daily, "daily switch ignored")
        case "scheduled", "recent": break  // Sparkle schedules these at startup.
        case "automatic", "skip-again", "background-error", "background-current", "disable-during-offer":
            service.updater.checkForUpdatesInBackground()
        default:
            if scenario == "install" { service.daily = false }
            service.check()
        }
        prefs.synchronize()
        poll()
    }

    func snapshot(_ name: String) {
        guard let view = service.driver.panel.contentView else { return }
        view.layoutSubtreeIfNeeded()
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            view.bounds.fill(using: .destinationOver)
        }
        NSGraphicsContext.restoreGraphicsState()
        try? rep.representation(using: .png, properties: [:])?.write(to: file(name + ".png"))
    }

    func poll() {
        ticks += 1
        let driver = service.driver
        let phase = driver.phase
        let panel = driver.panel
        if phase != last {
            print("\(scenario) \(phase) \(panel.headline.stringValue) \(panel.detail.stringValue)")
            fflush(stdout)
            last = phase
        }
        require(ticks < 1200, "timeout at \(phase)")
        switch phase {
        case .idle:
            if ["disabled", "disabled-again", "recent", "background-current", "background-error", "skip-again"].contains(scenario) {
                if ticks > 45 && !service.updater.sessionInProgress { finish() }
            } else if clicked && scenario != "install" {
                require(!panel.isVisible, "window remained on screen")
                finish()
            }
        case .found:
            require(!["bad-feed", "bad-id", "bad-url", "current", "disabled", "disabled-again", "skip-again"].contains(scenario),
                    "untrusted or unexpected update")
            if scenario == "automatic" && blocked {
                require(!panel.isVisible && !driver.manual, "automatic reminder interrupted full-screen mode")
                if ticks > 10 {
                    blocked = false
                    driver.refreshVisibility()
                    require(panel.isVisible && !panel.isKeyWindow, "did not restore a quiet automatic notice")
                    blocked = true
                    driver.refreshVisibility()
                    require(!panel.isVisible, "entering full screen left an update visible")
                    blocked = false
                    driver.refreshVisibility()
                }
                break
            }
            if !clicked {
                require(panel.isVisible && panel.primary.title == "更新并重启", "missing offer")
                require(panel.detail.stringValue.contains("Q & P"), "plain-text notes not decoded")
                if scenario == "dismiss" { snapshot("offer") }
                clicked = true
                switch scenario {
                case "skip": panel.skip.performClick(nil)
                case "automatic", "dismiss", "scheduled": panel.cancel.performClick(nil)
                case "disable-during-offer": service.daily = false
                case "cancel-download", "bad-archive", "broken-download", "install": panel.primary.performClick(nil)
                default: finish("FAIL unexpected offer in \(scenario)")
                }
            }
        case .current:
            require(scenario == "current", "false up to date response in \(scenario)")
            require(panel.detail.stringValue.contains("最新版本"), "unhelpful current state")
            snapshot("current")
            clicked = true
            panel.primary.performClick(nil)
        case .failed:
            require(["bad-archive", "broken-download", "bad-feed", "bad-id", "bad-url", "offline"].contains(scenario),
                    "unexpected error \(panel.detail.stringValue)")
            if ["bad-archive", "bad-id", "bad-feed", "bad-url"].contains(scenario) {
                require(panel.detail.stringValue.contains("校验"), "missing validation guidance")
            }
            if scenario == "bad-archive" { snapshot("rejected") }
            clicked = true
            panel.cancel.performClick(nil)
        case .downloading:
            require(clicked, "download without consent")
            if scenario == "cancel-download" && panel.progress.doubleValue > 0 {
                snapshot("progress")
                panel.cancel.performClick(nil)
            }
        case .installing:
            require(scenario == "install" && clicked, "installation without consent")
        case .checking:
            if scenario == "cancel-check" && !clicked {
                clicked = true
                panel.cancelOperation(nil)
            }
        case .extracting: break
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { self.poll() }
    }
}
