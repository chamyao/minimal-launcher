import Foundation
import WidgetKit

/// One entry in the launcher: a display name and the URL that opens it.
struct LaunchApp: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var url: String
    var hidden = false
    /// Added by auto-detect (removed again if the app is uninstalled).
    var auto = false
    /// Name shown on the home screen and widget only; the drawer keeps `name`.
    var homeName: String?

    /// What the home screen and widget show.
    var homeLabel: String { homeName ?? name }

    init(id: UUID = UUID(), name: String, url: String, hidden: Bool = false, auto: Bool = false, homeName: String? = nil) {
        self.id = id
        self.name = name
        self.url = url
        self.hidden = hidden
        self.auto = auto
        self.homeName = homeName
    }

    // Tolerate lists saved by older versions (no "hidden" key).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        url = try c.decode(String.self, forKey: .url)
        hidden = try c.decodeIfPresent(Bool.self, forKey: .hidden) ?? false
        auto = try c.decodeIfPresent(Bool.self, forKey: .auto) ?? false
        homeName = try c.decodeIfPresent(String.self, forKey: .homeName)
    }
}

enum HomeAlignment: String, Codable, CaseIterable { case left, center, right }
enum DateTimeMode: String, Codable, CaseIterable { case on, dateOnly, off }
enum ThemeMode: String, Codable, CaseIterable { case dark, light, system }

/// Everything Olauncher keeps in its settings screen.
struct LauncherSettings: Codable, Equatable {
    var homeCount = 4
    /// App chosen for each home slot; missing slots fall back to list order.
    var homeIDs: [UUID?] = []
    var alignment: HomeAlignment = .left
    var bottomAligned = false
    var dateTime: DateTimeMode = .on
    var textSize: Double = 26
    var bold = false
    var theme: ThemeMode = .dark
    var statusBar = true
    var autoKeyboard = true
    var swipeLeftOn = true
    var swipeLeftID: UUID?
    var swipeRightOn = true
    var swipeRightID: UUID?
    var clockAppID: UUID?
    var dateAppID: UUID?
    var seenTip = false
    var autoDetect = true
    /// Detected apps the user removed; never re-added automatically.
    var ignoredSchemes: [String] = []
    /// Last PhoneApps.version merged into the list.
    var phoneAppsVersion = 0
    /// Earlier home-screen renames moved into homeName (original names restored).
    var homeNamesMigrated = false
}

/// Storage shared with the widget through the App Group.
enum AppList {
    static let groupID = "group.com.chamyao.launcher"
    private static let appsKey = "apps"
    private static let settingsKey = "settings"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: groupID) ?? .standard
    }

    static let starter: [LaunchApp] = [
        LaunchApp(name: "Messages", url: "sms:"),
        LaunchApp(name: "Phone", url: "mobilephone://"),
        LaunchApp(name: "Mail", url: "message://"),
        LaunchApp(name: "Maps", url: "maps://"),
        LaunchApp(name: "Calendar", url: "calshow://"),
        LaunchApp(name: "Notes", url: "mobilenotes://"),
        LaunchApp(name: "Music", url: "music://"),
        LaunchApp(name: "Spotify", url: "spotify://"),
        LaunchApp(name: "Settings", url: "App-prefs:"),
    ]

    // MARK: Apps

    static func load() -> [LaunchApp] {
        guard let data = defaults.data(forKey: appsKey),
              var apps = try? JSONDecoder().decode([LaunchApp].self, from: data)
        else { return starter }
        // Fix links saved by older versions' guesses.
        let stale: Set<String> = ["phone://", "facetime://", "camera://"]
        for i in apps.indices where stale.contains(apps[i].url.lowercased()) {
            apps[i].url = guessURL(for: apps[i].name)
        }
        return apps
    }

    static func save(_ apps: [LaunchApp]) {
        if let data = try? JSONEncoder().encode(apps) {
            defaults.set(data, forKey: appsKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Settings

    /// Missing keys (from older versions) fall back to defaults.
    static func loadSettings() -> LauncherSettings {
        let fallback = LauncherSettings()
        guard let data = defaults.data(forKey: settingsKey),
              let stored = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let baseData = try? JSONEncoder().encode(fallback),
              var merged = (try? JSONSerialization.jsonObject(with: baseData)) as? [String: Any]
        else { return fallback }
        merged.merge(stored) { _, new in new }
        guard let mergedData = try? JSONSerialization.data(withJSONObject: merged),
              let settings = try? JSONDecoder().decode(LauncherSettings.self, from: mergedData)
        else { return fallback }
        return settings
    }

    static func saveSettings(_ settings: LauncherSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: settingsKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The apps shown on the home screen, slot by slot.
    static func homeApps(_ apps: [LaunchApp], _ s: LauncherSettings) -> [LaunchApp] {
        var used = Set<UUID>()
        var result: [LaunchApp] = []
        let visible = apps.filter { !$0.hidden }
        for i in 0..<max(0, s.homeCount) {
            if i < s.homeIDs.count, let id = s.homeIDs[i],
               let app = apps.first(where: { $0.id == id }) {
                result.append(app)
                used.insert(id)
            } else if let next = visible.first(where: { !used.contains($0.id) }) {
                result.append(next)
                used.insert(next.id)
            }
        }
        return result
    }

    // MARK: Links

    /// Apps whose link isn't simply "<name>://".
    private static let knownLinks: [String: String] = [
        "settings": "App-prefs:",
        "messages": "sms:",
        "phone": "mobilephone://",
        "mail": "message://",
        "calendar": "calshow://",
        "notes": "mobilenotes://",
        "photos": "photos-redirect://",
        "app store": "itms-apps://",
        "reminders": "x-apple-reminderkit://",
        "books": "ibooks://",
        "wallet": "shoebox://",
        "gmail": "googlegmail://",
        "google maps": "comgooglemaps://",
        "chrome": "googlechrome://",
        "google": "google://",
        "x": "twitter://",
    ]

    /// Apps with no usable link; they always open through a Shortcut.
    private static let shortcutOnly: Set<String> = ["facetime", "camera", "clock"]

    /// Best guess at an app's link: a known exception, else "<name>://"
    /// (lowercased, letters and digits only), e.g. "WhatsApp" -> "whatsapp://".
    static func guessURL(for name: String) -> String {
        let key = name.lowercased().trimmingCharacters(in: .whitespaces)
        if shortcutOnly.contains(key) { return shortcutURL(for: name) }
        if let known = knownLinks[key] { return known }
        let scheme = key.filter { $0.isLetter || $0.isNumber }
        return "\(scheme)://"
    }

    /// Runs a Shortcut named e.g. "Open Camera".
    static func shortcutURL(for name: String) -> String {
        let shortcut = "Open \(name)"
        let encoded = shortcut.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? shortcut
        return "shortcuts://run-shortcut?name=\(encoded)"
    }

    /// The URL a widget tap sends to the launcher app.
    static func widgetURL(for app: LaunchApp) -> URL {
        URL(string: "minimallauncher://open?id=\(app.id.uuidString)")!
    }
}
