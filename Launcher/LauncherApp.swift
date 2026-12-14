import SwiftUI
import UIKit

@main
struct LauncherApp: App {
    @StateObject private var model = LauncherModel()

    var body: some Scene {
        WindowGroup {
            SearchView()
                .environmentObject(model)
                .onOpenURL { model.handle($0) }
        }
    }
}

@MainActor
final class LauncherModel: ObservableObject {
    @Published var apps: [LaunchApp] = AppList.load()
    @Published var query = ""
    /// Bumped on every launch so the UI can return to the home screen.
    @Published var launchCount = 0

    /// Olauncher-style matching: case-insensitive substring, so "tt" finds Settings.
    var matches: [LaunchApp] {
        let sorted = apps.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    /// Auto-launch once exactly one app matches.
    func queryChanged() {
        guard !query.isEmpty else { return }
        let m = matches
        if m.count == 1 { open(m[0]) }
    }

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

    /// Handles widget taps: minimallauncher://open?id=<uuid>
    func handle(_ url: URL) {
        guard url.scheme == "minimallauncher", url.host == "open",
              let id = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "id" })?.value,
              let app = apps.first(where: { $0.id.uuidString == id })
        else { return }
        open(app)
    }

    func save() { AppList.save(apps) }
}
