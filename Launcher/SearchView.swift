import SwiftUI

/// Olauncher-style: a quiet home screen (clock + home apps). Swipe up to reveal
/// the app drawer with the search box focused.
struct SearchView: View {
    @EnvironmentObject private var model: LauncherModel
    @Environment(\.scenePhase) private var phase
    @FocusState private var focused: Bool
    @State private var drawerOpen = false
    @State private var drag: CGFloat = 0
    @State private var editing = false
    @State private var listAtTop = true
    @State private var pullStartedAtTop: Bool?

    /// How many apps the home screen shows (the top of the list in edit).
    private let homeCount = 8

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()

                home
                    .opacity(drawerOpen ? 0 : 1)

                drawer
                    .background(Color.black.ignoresSafeArea())
                    .offset(y: drawerOffset(height: geo.size.height))
            }
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { v in
                        if !drawerOpen { drag = min(0, v.translation.height) }
                        else { drag = max(0, v.translation.height) }
                    }
                    .onEnded { v in
                        let dy = v.predictedEndTranslation.height
                        if !drawerOpen && dy < -120 { openDrawer() }
                        else if drawerOpen && dy > 100 { closeDrawer() }
                        withAnimation(.spring(duration: 0.3)) { drag = 0 }
                    }
            )
        }
        .preferredColorScheme(.dark)
        .onChange(of: model.query) { model.queryChanged() }
        .onChange(of: phase) {
            // Back to the plain home screen whenever the launcher returns.
            if phase == .active && !editing && !screenshotMode { closeDrawer(animated: false) }
        }
        .onChange(of: model.launchCount) { closeDrawer(animated: false) }
        .onAppear(perform: applyScreenshotArgs)
        .sheet(isPresented: $editing) {
            EditView().environmentObject(model)
        }
    }

    // MARK: Home

    private var home: some View {
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(.everyMinute) { ctx in
                VStack(alignment: .leading, spacing: 4) {
                    Text(ctx.date, format: .dateTime.hour().minute())
                        .font(.system(size: 64, weight: .thin))
                    Text(ctx.date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.system(size: 18, weight: .light))
                        .foregroundColor(.gray)
                }
                .foregroundColor(.white)
            }
            .padding(.top, 40)

            Spacer()

            VStack(alignment: .leading, spacing: 22) {
                ForEach(model.apps.prefix(homeCount)) { app in
                    Button(app.name) { model.open(app) }
                        .font(.system(size: 26, weight: .light))
                        .foregroundColor(.white)
                }
            }

            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onLongPressGesture { editing = true }
    }

    // MARK: Drawer

    private var drawer: some View {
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
                .background(GeometryReader { g in
                    Color.clear.preference(key: ListTopKey.self,
                                           value: g.frame(in: .named("drawerList")).minY)
                })
            }
            .coordinateSpace(name: "drawerList")
            .onPreferenceChange(ListTopKey.self) { listAtTop = $0 >= -2 }
            .scrollDismissesKeyboard(.never)
            // Swipe down on the list (when it's scrolled to the top) goes back home.
            .simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { _ in
                        if pullStartedAtTop == nil { pullStartedAtTop = listAtTop }
                    }
                    .onEnded { v in
                        let down = v.translation.height
                        if pullStartedAtTop == true, down > 80, down > abs(v.translation.width) {
                            closeDrawer()
                        }
                        pullStartedAtTop = nil
                    }
            )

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

    // MARK: Helpers

    private func drawerOffset(height: CGFloat) -> CGFloat {
        let full = height + 100
        return drawerOpen ? drag : full + drag
    }

    private func openDrawer() {
        model.query = ""
        withAnimation(.spring(duration: 0.3)) { drawerOpen = true }
        Task {
            try? await Task.sleep(for: .milliseconds(120))
            if drawerOpen && !editing { focused = true }
        }
    }

    private func closeDrawer(animated: Bool = true) {
        focused = false
        model.query = ""
        if animated { withAnimation(.spring(duration: 0.3)) { drawerOpen = false } }
        else { drawerOpen = false }
    }

    // MARK: CI screenshots (launch arguments)

    private var screenshotMode: Bool {
        UserDefaults.standard.object(forKey: "ScreenshotDrawer") != nil
            || UserDefaults.standard.object(forKey: "ScreenshotEdit") != nil
    }

    private func applyScreenshotArgs() {
        let d = UserDefaults.standard
        if d.bool(forKey: "ScreenshotEdit") { editing = true; return }
        if d.object(forKey: "ScreenshotDrawer") != nil {
            openDrawer()
            if let q = d.string(forKey: "ScreenshotQuery") {
                Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    model.query = q
                }
            }
        }
    }
}

private struct ListTopKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
