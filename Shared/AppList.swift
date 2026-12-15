import Foundation
import WidgetKit

/// One entry in the launcher: a display name and the URL that opens it.
struct LaunchApp: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var url: String
}

/// The app list, stored in the shared App Group so the widget can read it too.
enum AppList {
    static let groupID = "group.com.chamyao.launcher"
    private static let key = "apps"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: groupID) ?? .standard
    }

    /// Apps with known URL schemes. Edit freely in the app.
    static let starter: [LaunchApp] = [
        LaunchApp(name: "Messages", url: "sms:"),
        LaunchApp(name: "Mail", url: "message://"),
        LaunchApp(name: "Maps", url: "maps://"),
        LaunchApp(name: "Calendar", url: "calshow://"),
        LaunchApp(name: "Notes", url: "mobilenotes://"),
        LaunchApp(name: "Music", url: "music://"),
        LaunchApp(name: "Spotify", url: "spotify://"),
        LaunchApp(name: "Settings", url: "App-prefs:"),
    ]

    static func load() -> [LaunchApp] {
        guard let data = defaults.data(forKey: key),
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
            defaults.set(data, forKey: key)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Apps whose link isn't simply "<name>://".
    private static let knownLinks: [String: String] = [
        "settings": "App-prefs:",
        "messages": "sms:",
        "mail": "message://",
        "calendar": "calshow://",
        "notes": "mobilenotes://",
        "photos": "photos-redirect://",
        "app store": "itms-apps://",
        "phone": "mobilephone://",
        "reminders": "x-apple-reminderkit://",
        "books": "ibooks://",
        "wallet": "shoebox://",
        "gmail": "googlegmail://",
        "google maps": "comgooglemaps://",
        "chrome": "googlechrome://",
        "google": "googleapp://",
        "x": "twitter://",
    ]

    /// Apps with no usable link; they always open through a Shortcut.
    private static let shortcutOnly: Set<String> = ["facetime", "camera"]

    /// Best guess at an app's link: a known exception, else "<name>://"
    /// (lowercased, letters and digits only), e.g. "WhatsApp" -> "whatsapp://".
    static func guessURL(for name: String) -> String {
        let key = name.lowercased().trimmingCharacters(in: .whitespaces)
        // No working link: go straight to the "Open <name>" Shortcut.
        if shortcutOnly.contains(key) { return shortcutURL(for: name) }
        if let known = knownLinks[key] { return known }
        let scheme = key.filter { $0.isLetter || $0.isNumber }
        return "\(scheme)://"
    }

    /// For apps without a URL scheme: runs a Shortcut named e.g. "Open Camera".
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
