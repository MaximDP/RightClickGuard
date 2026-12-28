import AppKit
import ApplicationServices
import ClickGuardCore
import Darwin

private enum LaunchAtLoginError: LocalizedError {
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .commandFailed(let details):
            return details.isEmpty
                ? "macOS n’a pas pu enregistrer l’ouverture automatique."
                : details
        }
    }
}

private enum LaunchAtLoginController {
    static let label = "org.rightclickguard.app.login"

    static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
            .appendingPathComponent("\(label).plist")
    }

    static var isEnabled: Bool {
        guard
            let data = try? Data(contentsOf: plistURL),
            let plist = try? PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            ) as? [String: Any],
            let arguments = plist["ProgramArguments"] as? [String]
        else {
            return false
        }

        return arguments.last == Bundle.main.bundleURL.standardizedFileURL.path
    }

    static func enable() throws {
        let fileManager = FileManager.default
        let agentsDirectory = plistURL.deletingLastPathComponent()
        try fileManager.createDirectory(
            at: agentsDirectory,
            withIntermediateDirectories: true
        )

        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [
                "/usr/bin/open",
                "-g",
                Bundle.main.bundleURL.standardizedFileURL.path
            ],
            "RunAtLoad": true,
            "ProcessType": "Interactive",
            "LimitLoadToSessionType": "Aqua"
        ]

        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )
        try data.write(to: plistURL, options: .atomic)

        let domain = "gui/\(getuid())"
        _ = runLaunchctl(["bootout", "\(domain)/\(label)"])
        let result = runLaunchctl(["bootstrap", domain, plistURL.path])
        guard result.status == 0 else {
            try? fileManager.removeItem(at: plistURL)
            throw LaunchAtLoginError.commandFailed(result.output)
        }
    }

    static func disable() throws {
        let domain = "gui/\(getuid())"
        _ = runLaunchctl(["bootout", "\(domain)/\(label)"])

        if FileManager.default.fileExists(atPath: plistURL.path) {
            try FileManager.default.removeItem(at: plistURL)
        }
    }

    private static func runLaunchctl(_ arguments: [String]) -> (
        status: Int32,
        output: String
    ) {
        let process = Process()
        let outputPipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = outputPipe
        process.standardError = outputPipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
            let output = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return (process.terminationStatus, output)
        } catch {
            return (127, error.localizedDescription)
        }
    }
}

private enum InstallationManager {
    static var preferredAppURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true)
            .appendingPathComponent("RightClickGuard.app", isDirectory: true)
    }

    static var isInstalledLocation: Bool {
        let appPath = Bundle.main.bundleURL.standardizedFileURL.path
        let systemApplications = "/Applications/"
        let userApplications = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true)
            .standardizedFileURL.path + "/"

        return appPath.hasPrefix(systemApplications)
            || appPath.hasPrefix(userApplications)
    }

    static func install() throws -> URL {
        let fileManager = FileManager.default
        let source = Bundle.main.bundleURL.standardizedFileURL
        let destination = preferredAppURL.standardizedFileURL

        guard source != destination else { return destination }

        let applicationsDirectory = destination.deletingLastPathComponent()
        try fileManager.createDirectory(
            at: applicationsDirectory,
            withIntermediateDirectories: true
        )

        let identifier = UUID().uuidString
        let staging = applicationsDirectory.appendingPathComponent(
            ".RightClickGuard-installing-\(identifier).app",
            isDirectory: true
        )
        let backup = applicationsDirectory.appendingPathComponent(
            ".RightClickGuard-previous-\(identifier).app",
            isDirectory: true
        )

        try fileManager.copyItem(at: source, to: staging)

        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.moveItem(at: destination, to: backup)
            do {
                try fileManager.moveItem(at: staging, to: destination)
                try? fileManager.removeItem(at: backup)
            } catch {
                try? fileManager.moveItem(at: backup, to: destination)
                try? fileManager.removeItem(at: staging)
                throw error
            }
        } else {
            try fileManager.moveItem(at: staging, to: destination)
        }

        return destination
    }
}

@MainActor
final class RightClickFilter {
    var cooldown: TimeInterval {
        didSet {
            debouncer.cooldown = cooldown
        }
    }

    var onSuppressedClick: (() -> Void)?
    private(set) var isRunning = false

    private var debouncer: RightClickDebouncer
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    init(cooldown: TimeInterval) {
        self.cooldown = cooldown
        self.debouncer = RightClickDebouncer(cooldown: cooldown)
    }

    func start() -> Bool {
        guard !isRunning else { return true }

        let eventMask = (1 << CGEventType.rightMouseDown.rawValue)
            | (1 << CGEventType.rightMouseUp.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else {
                return Unmanaged.passUnretained(event)
            }

            let filter = Unmanaged<RightClickFilter>
                .fromOpaque(userInfo)
                .takeUnretainedValue()

            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let eventTap = filter.eventTap {
                    CGEvent.tapEnable(tap: eventTap, enable: true)
                }
                return Unmanaged.passUnretained(event)
            }

            let phase: RightClickPhase
            switch type {
            case .rightMouseDown:
                phase = .buttonDown
            case .rightMouseUp:
                phase = .buttonUp
            default:
                return Unmanaged.passUnretained(event)
            }

            let decision = filter.debouncer.decide(
                phase: phase,
                at: ProcessInfo.processInfo.systemUptime
            )

            if decision == .suppress {
                if phase == .buttonDown {
                    filter.onSuppressedClick?()
                }
                return nil
            }

            return Unmanaged.passUnretained(event)
        }

        let pointer = Unmanaged.passUnretained(self).toOpaque()
        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: callback,
            userInfo: pointer
        ) else {
            return false
        }

        guard let source = CFMachPortCreateRunLoopSource(
            kCFAllocatorDefault,
            eventTap,
            0
        ) else {
            CFMachPortInvalidate(eventTap)
            return false
        }

        self.eventTap = eventTap
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
        debouncer.reset()
        isRunning = true
        return true
    }

    func stop() {
        guard isRunning else { return }

        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
        }

        runLoopSource = nil
        eventTap = nil
        debouncer.reset()
        isRunning = false
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let defaultCooldown = 1.0
    private let cooldownKey = "cooldown"
    private let enableAfterInstallationKey = "enableLaunchAtLoginAfterInstallation"

    private var filter: RightClickFilter!
    private var statusItem: NSStatusItem!
    private var stateItem: NSMenuItem!
    private var counterItem: NSMenuItem!
    private var toggleItem: NSMenuItem!
    private var launchAtLoginItem: NSMenuItem!
    private var retryTimer: Timer?
    private var suppressedClicks = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let savedCooldown = UserDefaults.standard.double(forKey: cooldownKey)
        let cooldown = savedCooldown > 0 ? savedCooldown : defaultCooldown
        filter = RightClickFilter(cooldown: cooldown)
        filter.onSuppressedClick = { [weak self] in
            self?.recordSuppressedClick()
        }

        configureMenuBar()
        if InstallationManager.isInstalledLocation {
            finishLaunch()
        } else {
            Task { @MainActor [weak self] in
                self?.offerPermanentInstallation()
            }
        }
    }

    private func finishLaunch() {
        requestAccessibilityPermission()
        attemptToStart()

        if UserDefaults.standard.bool(forKey: enableAfterInstallationKey) {
            UserDefaults.standard.set(false, forKey: enableAfterInstallationKey)
            do {
                try LaunchAtLoginController.enable()
            } catch {
                showLaunchAtLoginError(details: error.localizedDescription)
            }
            refreshLaunchAtLoginItem()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        retryTimer?.invalidate()
        filter.stop()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshLaunchAtLoginItem()
    }

    private func configureMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(
            systemSymbolName: "computermouse",
            accessibilityDescription: "RightClickGuard"
        )

        let menu = NSMenu()
        menu.delegate = self

        stateItem = NSMenuItem(title: "Démarrage…", action: nil, keyEquivalent: "")
        stateItem.isEnabled = false
        menu.addItem(stateItem)

        counterItem = NSMenuItem(title: "0 clic parasite bloqué", action: nil, keyEquivalent: "")
        counterItem.isEnabled = false
        menu.addItem(counterItem)

        menu.addItem(.separator())

        toggleItem = NSMenuItem(
            title: "Suspendre la protection",
            action: #selector(toggleProtection),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let delayMenu = NSMenu()
        for seconds in [0.25, 0.5, 1.0, 1.5, 2.0] {
            let item = NSMenuItem(
                title: formatDelay(seconds),
                action: #selector(selectDelay(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = seconds
            item.state = abs(filter.cooldown - seconds) < 0.001 ? .on : .off
            delayMenu.addItem(item)
        }

        let delayItem = NSMenuItem(title: "Délai", action: nil, keyEquivalent: "")
        delayItem.submenu = delayMenu
        menu.addItem(delayItem)

        launchAtLoginItem = NSMenuItem(
            title: "Ouvrir à la connexion",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchAtLoginItem.target = self
        menu.addItem(launchAtLoginItem)
        refreshLaunchAtLoginItem()

        let permissionItem = NSMenuItem(
            title: "Ouvrir les réglages d’accessibilité…",
            action: #selector(openAccessibilitySettings),
            keyEquivalent: ""
        )
        permissionItem.target = self
        menu.addItem(permissionItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quitter RightClickGuard",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func requestAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    private func attemptToStart() {
        guard AXIsProcessTrusted() else {
            updateState(active: false, waitingForPermission: true)
            beginPermissionRetryTimer()
            return
        }

        retryTimer?.invalidate()
        retryTimer = nil

        if filter.start() {
            updateState(active: true, waitingForPermission: false)
        } else {
            updateState(active: false, waitingForPermission: false)
        }
    }

    private func beginPermissionRetryTimer() {
        guard retryTimer == nil else { return }
        retryTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) {
            [weak self] _ in
            Task { @MainActor in
                self?.attemptToStart()
            }
        }
    }

    private func updateState(active: Bool, waitingForPermission: Bool) {
        if active {
            stateItem.title = "Protection active (\(formatDelay(filter.cooldown)))"
            statusItem.button?.contentTintColor = .systemGreen
            toggleItem.title = "Suspendre la protection"
            toggleItem.isEnabled = true
        } else if waitingForPermission {
            stateItem.title = "Autorisation d’accessibilité requise"
            statusItem.button?.contentTintColor = .systemOrange
            toggleItem.title = "Activer la protection"
            toggleItem.isEnabled = true
        } else {
            stateItem.title = "Protection inactive"
            statusItem.button?.contentTintColor = .secondaryLabelColor
            toggleItem.title = "Activer la protection"
            toggleItem.isEnabled = true
        }
    }

    private func recordSuppressedClick() {
        suppressedClicks += 1
        let suffix = suppressedClicks == 1 ? "" : "s"
        counterItem.title = "\(suppressedClicks) clic\(suffix) parasite\(suffix) bloqué\(suffix)"
    }

    @objc private func toggleProtection() {
        if filter.isRunning {
            filter.stop()
            updateState(active: false, waitingForPermission: false)
        } else {
            requestAccessibilityPermission()
            attemptToStart()
        }
    }

    @objc private func selectDelay(_ sender: NSMenuItem) {
        guard let seconds = sender.representedObject as? Double else { return }
        filter.cooldown = seconds
        UserDefaults.standard.set(seconds, forKey: cooldownKey)

        if let delayMenu = sender.menu {
            for item in delayMenu.items {
                item.state = item === sender ? .on : .off
            }
        }

        updateState(active: filter.isRunning, waitingForPermission: !AXIsProcessTrusted())
    }

    @objc private func openAccessibilitySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func toggleLaunchAtLogin() {
        guard InstallationManager.isInstalledLocation else {
            offerPermanentInstallation()
            return
        }

        do {
            if LaunchAtLoginController.isEnabled {
                try LaunchAtLoginController.disable()
            } else {
                try LaunchAtLoginController.enable()
            }
        } catch {
            showLaunchAtLoginError(details: error.localizedDescription)
        }

        refreshLaunchAtLoginItem()
    }

    private func refreshLaunchAtLoginItem() {
        guard launchAtLoginItem != nil else { return }

        guard InstallationManager.isInstalledLocation else {
            launchAtLoginItem.title = "Installer pour ouvrir à la connexion…"
            launchAtLoginItem.state = .off
            launchAtLoginItem.isEnabled = true
            return
        }

        launchAtLoginItem.title = "Ouvrir à la connexion"
        launchAtLoginItem.state = LaunchAtLoginController.isEnabled ? .on : .off
        launchAtLoginItem.isEnabled = true
    }

    private func offerPermanentInstallation() {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Installer RightClickGuard une seule fois ?"
        alert.informativeText = "RightClickGuard sera copié dans votre dossier Applications personnel et pourra ensuite s’ouvrir automatiquement à chaque connexion. Aucune réinstallation ne sera nécessaire."
        alert.addButton(withTitle: "Installer et ouvrir à la connexion")
        alert.addButton(withTitle: "Plus tard")
        NSApp.activate(ignoringOtherApps: true)

        if alert.runModal() == .alertFirstButtonReturn {
            installAndRelaunch()
        } else if !filter.isRunning {
            finishLaunch()
        }
    }

    private func installAndRelaunch() {
        do {
            UserDefaults.standard.set(true, forKey: enableAfterInstallationKey)
            let destination = try InstallationManager.install()

            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            configuration.createsNewApplicationInstance = true
            NSWorkspace.shared.openApplication(
                at: destination,
                configuration: configuration
            ) { [weak self] _, error in
                Task { @MainActor in
                    if let error {
                        UserDefaults.standard.set(
                            false,
                            forKey: self?.enableAfterInstallationKey
                                ?? "enableLaunchAtLoginAfterInstallation"
                        )
                        self?.showInstallationError(details: error.localizedDescription)
                        self?.finishLaunch()
                    } else {
                        NSApp.terminate(nil)
                    }
                }
            }
        } catch {
            UserDefaults.standard.set(false, forKey: enableAfterInstallationKey)
            showInstallationError(details: error.localizedDescription)
            finishLaunch()
        }
    }

    private func showLaunchAtLoginError(details: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Impossible d’activer l’ouverture à la connexion"
        alert.informativeText = details
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    private func showInstallationError(details: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Impossible d’installer RightClickGuard"
        alert.informativeText = details
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func formatDelay(_ seconds: Double) -> String {
        if seconds.rounded() == seconds {
            return String(format: "%.0f s", seconds)
        }
        return String(format: "%.2g s", seconds)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
