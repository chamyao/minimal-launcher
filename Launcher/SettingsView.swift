import SwiftUI

/// Olauncher's settings screen, opened by long-pressing the home screen.
struct SettingsView: View {
    @EnvironmentObject private var model: LauncherModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Home screen") {
                    Stepper("Apps on home screen: \(model.settings.homeCount)",
                            value: $model.settings.homeCount, in: 0...8)
                    Picker("App alignment", selection: $model.settings.alignment) {
                        Text("Left").tag(HomeAlignment.left)
                        Text("Center").tag(HomeAlignment.center)
                        Text("Right").tag(HomeAlignment.right)
                    }
                    Toggle("Apps at bottom", isOn: $model.settings.bottomAligned)
                    Picker("Date & time", selection: $model.settings.dateTime) {
                        Text("On").tag(DateTimeMode.on)
                        Text("Date only").tag(DateTimeMode.dateOnly)
                        Text("Off").tag(DateTimeMode.off)
                    }
                    Button("Reset home apps to list order") { model.settings.homeIDs = [] }
                }

                Section("Appearance") {
                    Picker("Theme", selection: $model.settings.theme) {
                        Text("Dark").tag(ThemeMode.dark)
                        Text("Light").tag(ThemeMode.light)
                        Text("System").tag(ThemeMode.system)
                    }
                    VStack(alignment: .leading) {
                        Text("Text size: \(Int(model.settings.textSize))")
                        Slider(value: $model.settings.textSize, in: 18...40, step: 1)
                    }
                    Toggle("Bold font", isOn: $model.settings.bold)
                    Toggle("Status bar", isOn: $model.settings.statusBar)
                }

                Section {
                    Toggle("Swipe left app", isOn: $model.settings.swipeLeftOn)
                    if model.settings.swipeLeftOn {
                        appPicker("Opens", selection: $model.settings.swipeLeftID, fallback: "Camera")
                    }
                    Toggle("Swipe right app", isOn: $model.settings.swipeRightOn)
                    if model.settings.swipeRightOn {
                        appPicker("Opens", selection: $model.settings.swipeRightID, fallback: "Phone")
                    }
                    Toggle("Auto show keyboard", isOn: $model.settings.autoKeyboard)
                } header: {
                    Text("Gestures")
                } footer: {
                    Text("Long press the clock or date on the home screen to choose which app they open.")
                }

                Section {
                    Toggle("Detect installed apps", isOn: $model.settings.autoDetect)
                        .onChange(of: model.settings.autoDetect) { model.syncInstalledApps() }
                    if !model.settings.ignoredSchemes.isEmpty {
                        Button("Re-allow \(model.settings.ignoredSchemes.count) removed app(s)") {
                            model.settings.ignoredSchemes = []
                            model.syncInstalledApps()
                        }
                    }
                    NavigationLink("App list and links") { EditView() }
                    NavigationLink("Hidden apps (\(model.hiddenApps.count))") { HiddenAppsView() }
                } header: {
                    Text("Apps")
                } footer: {
                    Text("iOS doesn't let apps list what's installed, so the launcher checks for \(KnownApps.detectable.count) common apps each time it opens. Add anything else by name in the app list.")
                }

                Section("Tips") {
                    Text("Swipe up for all apps. Swipe down to close the drawer.")
                    Text("Long press a home app to swap it, or type a new name to rename it.")
                    Text("Long press an app in the drawer to rename or hide it.")
                    Text("Start the search with a space to stop auto-launch. Press search to open the first app, or search the web when nothing matches. !bangs work.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Launcher")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func appPicker(_ title: String, selection: Binding<UUID?>, fallback: String) -> some View {
        Picker(title, selection: selection) {
            Text(fallback + " (default)").tag(UUID?.none)
            ForEach(model.visibleApps) { app in
                Text(app.name).tag(UUID?.some(app.id))
            }
        }
    }
}

struct HiddenAppsView: View {
    @EnvironmentObject private var model: LauncherModel

    var body: some View {
        List {
            if model.hiddenApps.isEmpty {
                Text("No hidden apps").foregroundStyle(.secondary)
            }
            ForEach(model.hiddenApps) { app in
                HStack {
                    Text(app.name)
                    Spacer()
                    Button("Show") { model.setHidden(app.id, false) }
                }
            }
        }
        .navigationTitle("Hidden apps")
    }
}
