import SwiftUI
import WidgetKit

struct ListEntry: TimelineEntry {
    let date: Date
    let apps: [LaunchApp]
}

/// Home screen apps first (same order as the launcher), then the rest.
private func widgetApps() -> [LaunchApp] {
    let apps = AppList.load()
    let home = AppList.homeApps(apps, AppList.loadSettings())
    let ids = Set(home.map(\.id))
    return home + apps.filter { !$0.hidden && !ids.contains($0.id) }
}

struct ListProvider: TimelineProvider {
    func placeholder(in context: Context) -> ListEntry {
        ListEntry(date: .now, apps: AppList.starter)
    }

    func getSnapshot(in context: Context, completion: @escaping (ListEntry) -> Void) {
        completion(ListEntry(date: .now, apps: widgetApps()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ListEntry>) -> Void) {
        // The app calls reloadAllTimelines() whenever the list changes.
        let entry = ListEntry(date: .now, apps: widgetApps())
        completion(Timeline(entries: [entry], policy: .never))
    }
}

/// Text-only list of app names on black, Olauncher style.
struct LauncherWidgetView: View {
    let entry: ListEntry
    @Environment(\.widgetFamily) private var family

    private var limit: Int { family == .systemLarge ? 8 : 4 }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 14 : 6) {
            ForEach(entry.apps.prefix(limit)) { app in
                Link(destination: AppList.widgetURL(for: app)) {
                    Text(app.homeLabel)
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(.black, for: .widget)
    }
}

struct LauncherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LauncherWidget", provider: ListProvider()) { entry in
            LauncherWidgetView(entry: entry)
        }
        .configurationDisplayName("App list")
        .description("Your apps as plain text.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

/// An empty black widget. iOS deletes empty home screen pages, so put one of
/// these on each spare page (with a black wallpaper it's invisible) to push
/// the App Library further away.
struct BlankWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BlankWidget", provider: ListProvider()) { _ in
            Color.clear.containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("Blank")
        .description("Keeps an empty page alive. Invisible on a black wallpaper.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct LauncherWidgetBundle: WidgetBundle {
    var body: some Widget {
        LauncherWidget()
        BlankWidget()
        #if CAMERA_BUILD
        LauncherCaptureControl()
        #endif
    }
}
