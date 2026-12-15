import SwiftUI
import UIKit

@main
struct LauncherApp: App {
    @StateObject private var model = LauncherModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .onOpenURL { model.handle($0) }
        }
    }
}

/// What a tap in the drawer does when we're choosing an app for something.
enum PickTarget: Equatable {
    case homeSlot(Int)
    case swipeLeft, swipeRight, clock, date
}

@MainActor
final class LauncherModel: ObservableObject {
    @Published var apps: [LaunchApp] = AppList.load() {
        didSet { AppList.save(apps) }
    }
    @Published var settings: LauncherSettings = AppList.loadSettings() {
        didSet { if settings != oldValue { AppList.saveSettings(settings) } }
    }
    @Published var query = ""
    /// Bumped on every launch so the UI can return to the home screen.
    @Published var launchCount = 0

    init() {
        importPhoneAppsIfNeeded()
    }

    /// Adds the apps from PhoneApps once per list version, skipping any
    /// already present by name or link. Existing entries are untouched.
    private func importPhoneAppsIfNeeded() {
        guard settings.phoneAppsVersion < PhoneApps.version else { return }
        var updated = apps
        var names = Set(updated.map { $0.name.lowercased() })
        // Shortcut links all share the "shortcuts" scheme, so don't dedupe on it.
        var schemes = Set(updated.compactMap { Self.scheme(of: $0.url) })
        schemes.remove("shortcuts")
        for (name, url) in PhoneApps.list {
            let key = name.lowercased()
            if names.contains(key) { continue }
            if let s = Self.scheme(of: url), s != "shortcuts", schemes.contains(s) { continue }
            updated.append(LaunchApp(name: name, url: url))
            names.insert(key)
            if let s = Self.scheme(of: url), s != "shortcuts" { schemes.insert(s) }
        }
        var newSettings = settings
        newSettings.phoneAppsVersion = PhoneApps.version
        // Observers don't run during init, so save explicitly.
        apps = updated
        settings = newSettings
        AppList.save(updated)
        AppList.saveSettings(newSettings)
    }

    var visibleApps: [LaunchApp] { apps.filter { !$0.hidden } }
    var hiddenApps: [LaunchApp] { apps.filter { $0.hidden } }
    var homeApps: [LaunchApp] { AppList.homeApps(apps, settings) }

    /// A leading space turns off auto-launch (Olauncher behaviour).
    var autoLaunchDisabled: Bool { query.hasPrefix(" ") }

    /// Case-insensitive substring match over visible apps, alphabetical.
    var matches: [LaunchApp] {
        let sorted = visibleApps.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    func app(_ id: UUID?) -> LaunchApp? {
        guard let id else { return nil }
        return apps.first { $0.id == id }
    }

    /// First app whose name matches, for default gesture/clock targets.
    func app(named name: String) -> LaunchApp? {
        apps.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    // MARK: Launching

    func open(_ app: LaunchApp) {
        query = ""
        launchCount += 1
        // Try the app's link; if nothing opens it, fall back to a
        // Shortcut named "Open <name>".
        let fallback = URL(string: AppList.shortcutURL(for: app.name))
        guard let url = URL(string: app.url) else {
            if let fallback { UIApplication.shared.open(fallback) }
            return
        }
        UIApplication.shared.open(url) { ok in
            if !ok, let fallback { UIApplication.shared.open(fallback) }
        }
    }

    /// Opens a chosen app, or one found by name (e.g. "Clock") if none chosen.
    func open(_ id: UUID?, orNamed name: String) {
        if let app = app(id) ?? app(named: name) { open(app); return }
        open(LaunchApp(name: name, url: AppList.guessURL(for: name)))
    }

    /// Web search for the query; "!bang" queries go through DuckDuckGo.
    func searchWeb() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty,
              let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
        else { return }
        let base = q.hasPrefix("!") ? "https://duckduckgo.com/?q=" : "https://www.google.com/search?q="
        query = ""
        launchCount += 1
        if let url = URL(string: base + encoded) { UIApplication.shared.open(url) }
    }

    /// Handles widget taps: minimallauncher://open?id=<uuid>
    func handle(_ url: URL) {
        guard url.scheme == "minimallauncher", url.host == "open",
              let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "id" })?.value,
              let app = apps.first(where: { $0.id.uuidString == id })
        else { return }
        open(app)
    }

    // MARK: Editing

    func rename(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let i = apps.firstIndex(where: { $0.id == id }) else { return }
        apps[i].name = trimmed
    }

    func setHidden(_ id: UUID, _ hidden: Bool) {
        guard let i = apps.firstIndex(where: { $0.id == id }) else { return }
        apps[i].hidden = hidden
    }

    func remove(_ id: UUID) {
        if let app = app(id), let scheme = Self.scheme(of: app.url),
           KnownApps.detectable.contains(where: { $0.scheme == scheme }),
           !settings.ignoredSchemes.contains(scheme) {
            settings.ignoredSchemes.append(scheme)
        }
        apps.removeAll { $0.id == id }
    }

    // MARK: Auto-detect

    private static func scheme(of url: String) -> String? {
        URL(string: url)?.scheme?.lowercased()
    }

    /// Adds newly installed known apps and drops auto-added ones that were
    /// uninstalled. Runs whenever the launcher comes to the foreground.
    private var lastSync = Date.distantPast

    /// Deferred until after the screen draws, and at most every 30 seconds.
    func syncInstalledAppsSoon(force: Bool = false) {
        guard force || Date().timeIntervalSince(lastSync) > 30 else { return }
        lastSync = Date()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            syncInstalledApps()
        }
    }

    func syncInstalledApps() {
        guard settings.autoDetect else { return }
        var updated = apps
        let ignored = Set(settings.ignoredSchemes)
        for (name, scheme) in KnownApps.detectable {
            guard let url = URL(string: "\(scheme)://") else { continue }
            let installed = UIApplication.shared.canOpenURL(url)
            let existing = updated.firstIndex { Self.scheme(of: $0.url) == scheme }
            if installed, existing == nil, !ignored.contains(scheme) {
                updated.append(LaunchApp(name: name, url: "\(scheme)://", auto: true))
            } else if !installed, let i = existing, updated[i].auto {
                updated.remove(at: i)
            }
        }
        if updated != apps { apps = updated }
    }

    func assign(_ app: LaunchApp, to target: PickTarget) {
        switch target {
        case .homeSlot(let i):
            // Freeze the current home layout, then replace the one slot.
            var ids: [UUID?] = homeApps.map { Optional($0.id) }
            while ids.count <= i { ids.append(nil) }
            ids[i] = app.id
            settings.homeIDs = ids
        case .swipeLeft: settings.swipeLeftID = app.id
        case .swipeRight: settings.swipeRightID = app.id
        case .clock: settings.clockAppID = app.id
        case .date: settings.dateAppID = app.id
        }
    }
}
