import AppKit
import Sparkle

/// The framework owns scheduling, signature verification, replacement and relaunch.
/// The companion never starts a second scheduler or runs a downloaded installer.
@MainActor final class PetUpdates {
    let driver = UpdateDriver()
    let updater: SPUUpdater
    private(set) var started = false

    init() {
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: driver, delegate: driver)
        updater.userAgentString = "NaiwaPet/\(UpdateDriver.current)"
        driver.automaticEnabled = { [weak updater] in updater?.automaticallyChecksForUpdates == true }
        do {
            try updater.start()
            started = true
        } catch {
            // A broken updater must not prevent the companion from starting.
            NSLog("NaiwaPet updater could not start (%ld)", (error as NSError).code)
        }
    }

    var daily: Bool {
        get { started && updater.automaticallyChecksForUpdates }
        set {
            guard started else { return }
            updater.automaticallyChecksForUpdates = newValue
            if !newValue && driver.phase == .found && !driver.manual {
                driver.panel.cancelOperation(nil)
            }
        }
    }

    var canCheck: Bool {
        !started || driver.phase != .idle || updater.canCheckForUpdates
    }

    func check() {
        if driver.phase != .idle {
            driver.showUpdateInFocus()
        } else if !started {
            driver.unavailable()
        } else if updater.canCheckForUpdates {
            updater.checkForUpdates()
        }
    }
}

@MainActor final class UpdateDriver: NSObject, SPUUserDriver, SPUUpdaterDelegate {
    enum Phase {
        case idle, checking, found, downloading, extracting, installing, current, failed
    }

    static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
    static let releases = "https://github.com/FengLi-AI/NaiwaPet/releases"
    private static let build = Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0
    private typealias Action = UpdatePanel.Action
    private(set) var phase: Phase = .idle
    private(set) var manual = false
    private var consent = false
    private var requested = ""
    private var delayedRetry: DispatchWorkItem?
    private var total: UInt64 = 0
    private var received: UInt64 = 0
    private var caption: String { "奶蛙桌宠  ·  当前版本 \(Self.current)" }
    lazy var panel = UpdatePanel()
    var canPresent: (_ manual: Bool) -> Bool = { _ in true }
    var automaticEnabled: () -> Bool = { true }
    var preferredScreen: () -> NSScreen? = { NSScreen.main }

    func refreshVisibility(activate: Bool = false) {
        guard phase != .idle else { return }
        guard canPresent(manual) else { panel.orderOut(nil); return }
        panel.present(activate: activate && manual, on: preferredScreen())
    }

    private func show(_ phase: Phase, _ title: String, _ detail: String, summary: String? = nil,
                      busy: Bool = false, primary: Action? = nil, cancel: Action? = nil, skip: Action? = nil) {
        delayedRetry?.cancel()
        delayedRetry = nil
        self.phase = phase
        panel.configure(title, summary: summary ?? caption, detail: detail, busy: busy,
                        primary: primary, cancel: cancel, skip: skip)
        refreshVisibility(activate: phase == .checking || (manual && !panel.isVisible))
    }

    func showUpdateInFocus() {
        manual = true
        refreshVisibility(activate: true)
    }

    func dismissUpdateInstallation() {
        guard phase != .idle else { return }
        delayedRetry?.cancel()
        delayedRetry = nil
        phase = .idle
        panel.dismiss()
        manual = false
        consent = false
        requested = ""
    }

    // Always use the signed configuration shipped with the host. Do not honor
    // old SUFeedURL preferences or load external HTML, tracking or release notes.
    func feedURLString(for updater: SPUUpdater) -> String? {
        Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String
    }

    func updater(_ updater: SPUUpdater, shouldDownloadReleaseNotesForUpdate updateItem: SUAppcastItem) -> Bool {
        false
    }

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        // SUEnableAutomaticChecks normally makes this unreachable. Fail closed
        // for an incomplete configuration, never opt in to downloads/profiling.
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: false, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        manual = true
        show(.checking, "正在检查更新…", "正在从 GitHub 获取版本信息。", busy: true,
             cancel: Action("取消", cancellation))
    }

    static func accepts(_ item: SUAppcastItem) -> Bool {
        let version = item.displayVersionString
        guard item.signingValidationStatus == .succeeded, !item.isInformationOnlyUpdate,
              !item.isDeltaUpdate, item.installationType == "application", item.contentLength > 0,
              let build = Int(item.versionString), build > Self.build,
              version.range(of: #"^[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}$"#, options: .regularExpression) != nil,
              version.compare(current, options: .numeric) == .orderedDescending else { return false }
        var base = Self.releases
        #if UPDATER_TEST
        if let fixture = Bundle.main.object(forInfoDictionaryKey: "FixtureURL") as? String { base = fixture }
        #endif
        return item.fileURL?.absoluteString == "\(base)/download/v\(version)/NaiwaPet-\(version)-macos-arm64.dmg"
    }

    func showUpdateFound(with item: SUAppcastItem, state: SPUUserUpdateState,
                         reply: @escaping (SPUUserUpdateChoice) -> Void) {
        manual = manual || state.userInitiated
        let deferChoice: SPUUserUpdateChoice = state.stage == .installing ? .skip : .dismiss
        guard manual || automaticEnabled() else { reply(deferChoice); return }
        guard Self.accepts(item) else {
            if manual { failure("更新信息未通过校验，已停止更新。") { reply(deferChoice) } }
            else { reply(deferChoice) }
            return
        }
        let version = item.displayVersionString
        let amount = ByteCountFormatter.string(fromByteCount: Int64(clamping: item.contentLength), countStyle: .file)
        let notes = (item.itemDescription ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let body = notes.isEmpty ? "更新完成后，奶蛙会自动重新打开。" : String(notes.prefix(100))
        show(.found, "发现新版本 \(version)", body, summary: "\(caption)  ·  \(amount)",
             primary: Action("更新并重启") { [weak self] in
                 guard let self else { reply(deferChoice); return }
                 self.consent = true
                 self.requested = version
                 self.manual = true
                 reply(.install)
             },
             cancel: Action(state.stage == .installing ? "取消安装" : "稍后提醒") { reply(deferChoice) },
             skip: state.stage == .installing ? nil : Action("跳过此版") { reply(.skip) })
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) {}

    func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        guard manual else { acknowledgement(); return }
        let code = (error as NSError).userInfo[SPUNoUpdateFoundReasonKey] as? NSNumber
        let reason = code.flatMap { SPUNoUpdateFoundReason(rawValue: $0.int32Value) }
        let text: String
        switch reason {
        case .systemIsTooOld: text = "新版本需要更高版本的 macOS。当前版本可以继续使用。"
        case .hardwareDoesNotSupportARM64, .systemIsTooNew: text = "暂时没有兼容这台 Mac 的新版本。"
        case .onLatestVersion, .onNewerThanLatestVersion: text = "当前已是最新版本。"
        default: text = "暂时没有适用于这台 Mac 的更新。"
        }
        show(.current, "无需更新", text, primary: Action("完成", acknowledgement))
    }

    func unavailable() {
        manual = true
        failure("检查更新暂时不可用，可以前往 GitHub 下载最新版。") { [weak self] in
            self?.dismissUpdateInstallation()
        }
    }

    private func failure(_ message: String, done: @escaping () -> Void) {
        show(.failed, "未能完成更新", message, primary: Action("手动下载") {
            NSWorkspace.shared.open(URL(string: Self.releases + "/latest")!)
            done()
        }, cancel: Action("关闭", done))
    }

    func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        guard manual || consent else { acknowledgement(); return }
        failure(Self.failureMessage(error as NSError), done: acknowledgement)
    }

    // Installer errors may be wrapped multiple times as they cross the XPC
    // boundary. Prefer a concrete cause, never display a remote error string.
    static func failureMessage(_ error: NSError) -> String {
        var cause: NSError? = error
        var message = "请稍后再试，或前往 GitHub 下载最新版。"
        for _ in 0..<8 {
            guard let e = cause else { break }
            cause = e.userInfo[NSUnderlyingErrorKey] as? NSError
            if e.domain == NSURLErrorDomain { message = "连接失败。请检查网络后重试。" }
            guard e.domain == SUSparkleErrorDomain, let code = Int32(exactly: e.code) else { continue }
            switch SUError(rawValue: code) {
            case .runningFromDiskImageError, .runningTranslocated:
                return "请先把奶蛙桌宠移到「应用程序」，再从那里打开并检查更新。"
            case .signatureError, .validationError, .appcastParseError, .downgradeError, .notValidUpdateError:
                return "更新信息或安装包未通过校验，已停止更新。请稍后重试。"
            case .unarchivingError, .installationError:
                message = "无法完成安装包校验或安装。请核对发布来源，稍后重试。"
            case .downloadError, .appcastError:
                message = "无法从 GitHub 获取更新。请检查网络后重试。"
            case .installationWriteNoPermissionError, .authenticationFailure:
                return "没有权限替换应用。请使用有安装权限的账号，或下载 PKG 安装。"
            case .relaunchError: return "未能重新打开奶蛙，请从「应用程序」手动打开。"
            default: break
            }
        }
        return message
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        guard consent else { cancellation(); return }
        total = 0
        received = 0
        show(.downloading, "正在下载 \(requested)…", "下载后会校验安装包并重新打开奶蛙。", busy: true,
             cancel: Action("取消") { [weak self] in self?.consent = false; cancellation() })
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        total = expectedContentLength
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        guard phase == .downloading, total > 0 else { return }
        received += length
        let fraction = min(1, Double(received) / Double(total))
        panel.setProgress(fraction)
        panel.summary.stringValue = "\(caption)  ·  \(Int(fraction * 100))%"
    }

    func showDownloadDidStartExtractingUpdate() {
        show(.extracting, "正在准备更新…", "正在校验并解压安装包。", busy: true)
    }

    func showExtractionReceivedProgress(_ progress: Double) {
        if phase == .extracting { panel.setProgress(progress) }
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        // .dismiss at this stage would still install on quit. Only a click on
        // this session's verified offer can authorize an installation.
        guard consent else { reply(.skip); return }
        show(.installing, "正在更新奶蛙桌宠…", "更新完成后会自动重新打开。", busy: true)
        reply(.install)
    }

    func showInstallingUpdate(withApplicationTerminated terminated: Bool,
                              retryTerminatingApplication retry: @escaping () -> Void) {
        delayedRetry?.cancel()
        guard !terminated else { return }
        show(.installing, "正在重新打开奶蛙…", "更新完成后会自动重新打开。", busy: true)
        let task = DispatchWorkItem { [weak self] in
            guard let self, self.phase == .installing else { return }
            self.show(.installing, "正在重新打开奶蛙…", "如果奶蛙未能退出，可以重试。", busy: true,
                      primary: Action("重试退出", retry))
        }
        delayedRetry = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: task)
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        acknowledgement()
    }
}
