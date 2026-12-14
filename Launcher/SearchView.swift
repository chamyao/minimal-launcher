import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var model: LauncherModel
    @Environment(\.scenePhase) private var phase
    @FocusState private var focused: Bool
    @State private var editing = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                TextField("", text: $model.query,
                          prompt: Text("search").foregroundColor(.gray))
                    .font(.system(size: 30, weight: .light))
                    .foregroundColor(.white)
                    .tint(.white)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($focused)
                    .onSubmit {
                        if let first = model.matches.first { model.open(first) }
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 24)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        ForEach(model.matches) { app in
                            Button(app.name) { model.open(app) }
                                .font(.system(size: 26, weight: .light))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(28)
                }
                .scrollDismissesKeyboard(.never)

                HStack {
                    Spacer()
                    Button("edit") { focused = false; editing = true }
                        .font(.footnote)
                        .foregroundColor(.gray)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 8)
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: model.query) { model.queryChanged() }
        .onChange(of: phase) {
            // Fresh, focused search box every time the launcher comes back.
            if phase == .active && !editing
                && UserDefaults.standard.string(forKey: "ScreenshotQuery") == nil {
                model.query = ""
                focusSoon()
            }
        }
        .onAppear {
            // Launch arguments used only by the CI screenshot job.
            let d = UserDefaults.standard
            if let q = d.string(forKey: "ScreenshotQuery") { model.query = q }
            if d.bool(forKey: "ScreenshotEdit") { editing = true; return }
            focusSoon()
        }
        .sheet(isPresented: $editing, onDismiss: focusSoon) {
            EditView().environmentObject(model)
        }
    }

    private func focusSoon() {
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            if !editing { focused = true }
        }
    }
}
