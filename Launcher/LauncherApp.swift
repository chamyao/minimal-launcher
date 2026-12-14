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

    /// Olauncher-style matching: names with a word starting with the query,
    /// falling back to names containing it.
    var matches: [LaunchApp] {
        let sorted = apps.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return sorted }
        let wordStart = sorted.filter {
            $0.name.lowercased().split(separator: " ").contains { $0.hasPrefix(q) }
        }
        return wordStart.isEmpty
            ? sorted.filter { $0.name.lowercased().contains(q) }
            : wordStart
    }

    /// Auto-launch once exactly one app matches.
    func queryChanged() {
        guard !query.isEmpty else { return }
        let m = matches
        if m.count == 1 { open(m[0]) }
    }

    func open(_ app: LaunchApp) {
        query = ""
        guard let url = URL(string: app.url) else { return }
        UIApplication.shared.open(url)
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
