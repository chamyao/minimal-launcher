import SwiftUI

/// Add, rename, reorder and delete apps. The first apps in this list
/// are the ones the home screen widget shows.
struct EditView: View {
    @EnvironmentObject private var model: LauncherModel
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var newURL = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach($model.apps) { $app in
                        VStack(alignment: .leading, spacing: 4) {
                            TextField("Name", text: $app.name)
                            TextField("Link", text: $app.url)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    }
                    .onDelete { model.apps.remove(atOffsets: $0) }
                    .onMove { model.apps.move(fromOffsets: $0, toOffset: $1) }
                } header: {
                    Text("Apps")
                } footer: {
                    Text("The top of this list is what the home screen widget shows. Tap Edit to reorder.")
                }

                Section {
                    TextField("Name", text: $newName)
                    TextField("Link (optional), e.g. spotify://", text: $newURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Add", action: add)
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("Add app")
                } footer: {
                    Text("Leave the link blank to use \(newName.isEmpty ? "name://" : AppList.guessURL(for: newName)), which works for most apps. If an app doesn't open, make a Shortcut named “Open \(newName.isEmpty ? "Name" : newName)” with one Open App action and the launcher uses that instead.")
                }
            }
            .navigationTitle("Apps")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onDisappear { model.save() }
    }

    private func add() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        let url = newURL.trimmingCharacters(in: .whitespaces)
        model.apps.append(LaunchApp(
            name: name,
            url: url.isEmpty ? AppList.guessURL(for: name) : url
        ))
        newName = ""
        newURL = ""
    }
}
