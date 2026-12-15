import SwiftUI

/// Olauncher on iOS: a quiet home screen (clock, date, home apps) and an
/// app drawer revealed by swiping up.
struct RootView: View {
    @EnvironmentObject private var model: LauncherModel
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var systemScheme
    @FocusState private var focused: Bool

    @State private var drawerOpen = false
    @State private var picking: PickTarget?
    @State private var drag: CGSize = .zero
    @State private var showSettings = false
    @State private var renaming: LaunchApp?
    @State private var renameText = ""
    @State private var listAtTop = true
    @State private var pullStartedAtTop: Bool?

    private var s: LauncherSettings { model.settings }

    // MARK: Theme

    private var isDark: Bool {
        switch s.theme {
        case .dark: return true
        case .light: return false
        case .system: return systemScheme == .dark
        }
    }
    private var fg: Color { isDark ? .white : .black }
    private var bg: Color { isDark ? .black : .white }
    private var appFont: Font {
        .system(size: s.textSize, weight: s.bold ? .medium : .light)
    }
    private var hAlign: HorizontalAlignment {
        switch s.alignment {
        case .left: return .leading
        case .center: return .center
        case .right: return .trailing
        }
    }
    private var frameAlign: Alignment {
        switch s.alignment {
        case .left: return .leading
        case .center: return .center
        case .right: return .trailing
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                bg.ignoresSafeArea()

                home
                    .opacity(drawerOpen ? 0 : 1)

                drawer
                    .background(bg.ignoresSafeArea())
                    .offset(y: drawerOpen ? max(0, drag.height) : geo.size.height + 100 + min(0, drag.height))
            }
            .gesture(rootDrag)
        }
        .statusBarHidden(!s.statusBar)
        .preferredColorScheme(s.theme == .system ? nil : (isDark ? .dark : .light))
        .onChange(of: model.query) { queryChanged() }
        .onChange(of: phase) {
            if phase == .active { model.syncInstalledAppsSoon() }
            if phase == .active && !showSettings && renaming == nil && !screenshotMode {
                closeDrawer(animated: false)
            }
        }
        .onChange(of: model.launchCount) { closeDrawer(animated: false) }
        .onAppear {
            model.syncInstalledAppsSoon(force: true)
            applyScreenshotArgs()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(model)
        }
        .alert("Rename", isPresented: Binding(
            get: { renaming != nil },
            set: { if !$0 { renaming = nil } }
        )) {
            TextField("Name", text: $renameText)
            Button("Rename") {
                if let app = renaming { model.rename(app.id, to: renameText) }
                renaming = nil
            }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
    }

    // MARK: Home

    private var home: some View {
        VStack(alignment: hAlign, spacing: 0) {
            if s.dateTime != .off { clock.padding(.top, 40) }

            Spacer()
            if s.bottomAligned { Spacer() }

            VStack(alignment: hAlign, spacing: s.textSize * 0.8) {
                ForEach(Array(model.homeApps.enumerated()), id: \.offset) { i, app in
                    Text(app.homeLabel)
                        .font(appFont)
                        .foregroundColor(fg)
                        .contentShape(Rectangle())
                        .onTapGesture { model.open(app) }
                        .onLongPressGesture { startPicking(.homeSlot(i)) }
                }
            }

            Spacer()
            if !s.bottomAligned { Spacer() }

            if !s.seenTip {
                Text("Swipe up for all apps\nLong press anywhere for settings")
                    .font(.footnote)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 12)
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: frameAlign)
        .contentShape(Rectangle())
        .onLongPressGesture { showSettings = true }
    }

    private var clock: some View {
        TimelineView(.everyMinute) { ctx in
            VStack(alignment: hAlign, spacing: 4) {
                if s.dateTime == .on {
                    Text(ctx.date, format: .dateTime.hour().minute())
                        .font(.system(size: 64, weight: .thin))
                        .onTapGesture { model.open(s.clockAppID, orNamed: "Clock") }
                        .onLongPressGesture { startPicking(.clock) }
                }
                Text(ctx.date, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.system(size: 18, weight: .light))
                    .opacity(0.6)
                    .onTapGesture { model.open(s.dateAppID, orNamed: "Calendar") }
                    .onLongPressGesture { startPicking(.date) }
            }
            .foregroundColor(fg)
        }
    }

    // MARK: Drawer

    private var drawer: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let picking {
                Text(pickTitle(picking))
                    .font(.footnote)
                    .foregroundColor(.gray)
                    .padding(.horizontal, 28)
                    .padding(.top, 16)
            }

            TextField("", text: $model.query,
                      prompt: Text("search").foregroundColor(.gray))
                .font(.system(size: 30, weight: .light))
                .foregroundColor(fg)
                .tint(fg)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .onSubmit(submit)
                .padding(.horizontal, 28)
                .padding(.top, 20)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: s.textSize * 0.75) {
                    let q = model.query.trimmingCharacters(in: .whitespaces)

                    // Olauncher: while choosing a home app, typing offers RENAME.
                    if case .homeSlot(let i)? = picking, !q.isEmpty, i < model.homeApps.count {
                        Button {
                            model.setHomeName(model.homeApps[i].id, to: q)
                            closeDrawer()
                        } label: {
                            Text("RENAME to “\(q)”").font(appFont).foregroundColor(.gray)
                        }
                    }

                    ForEach(model.matches) { app in
                        Text(app.name)
                            .font(appFont)
                            .foregroundColor(fg)
                            .contentShape(Rectangle())
                            .onTapGesture { choose(app) }
                            .contextMenu {
                                Button {
                                    renameText = app.name
                                    renaming = app
                                } label: { Label("Rename", systemImage: "pencil") }
                                Button {
                                    model.setHidden(app.id, true)
                                } label: { Label("Hide", systemImage: "eye.slash") }
                                Button(role: .destructive) {
                                    model.remove(app.id)
                                } label: { Label("Remove from list", systemImage: "trash") }
                            }
                    }

                    if model.matches.isEmpty && !q.isEmpty && picking == nil {
                        Button(action: model.searchWeb) {
                            Text("Search web for “\(q)”").font(appFont).foregroundColor(.gray)
                        }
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
            // Olauncher: start scrolling to hide the keyboard.
            .scrollDismissesKeyboard(.immediately)
            // Swipe down on the list (scrolled to the top) goes back home.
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
        }
    }

    // MARK: Gestures

    private var rootDrag: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { v in
                if abs(v.translation.height) > abs(v.translation.width) {
                    drag = v.translation
                }
            }
            .onEnded { v in
                let dx = v.predictedEndTranslation.width
                let dy = v.predictedEndTranslation.height
                let vertical = abs(dy) > abs(dx)
                if !drawerOpen {
                    if vertical && dy < -120 {
                        openDrawer()
                    } else if !vertical && dx < -120 && s.swipeLeftOn {
                        model.open(s.swipeLeftID, orNamed: "Camera")
                    } else if !vertical && dx > 120 && s.swipeRightOn {
                        model.open(s.swipeRightID, orNamed: "Phone")
                    }
                } else if vertical && dy > 100 {
                    closeDrawer()
                }
                withAnimation(.spring(duration: 0.3)) { drag = .zero }
            }
    }

    // MARK: Actions

    private func queryChanged() {
        guard picking == nil, !model.autoLaunchDisabled,
              !model.query.isEmpty, !screenshotMode else { return }
        let m = model.matches
        if m.count == 1 { model.open(m[0]) }
    }

    private func submit() {
        // Choosing a home app: Return does what the top row says, RENAME,
        // even if the new name matches another app's name.
        let q = model.query.trimmingCharacters(in: .whitespaces)
        if case .homeSlot(let i)? = picking, !q.isEmpty, i < model.homeApps.count {
            model.setHomeName(model.homeApps[i].id, to: q)
            closeDrawer()
            return
        }
        if let first = model.matches.first { choose(first) }
        else if picking == nil { model.searchWeb() }
    }

    private func choose(_ app: LaunchApp) {
        if let target = picking {
            model.assign(app, to: target)
            closeDrawer()
        } else {
            model.open(app)
        }
    }

    private func startPicking(_ target: PickTarget) {
        picking = target
        openDrawer(keepPicking: true)
    }

    private func pickTitle(_ t: PickTarget) -> String {
        switch t {
        case .homeSlot: return "Select app · type a new name to rename"
        case .swipeLeft: return "Select swipe left app"
        case .swipeRight: return "Select swipe right app"
        case .clock: return "Select app to open from the clock"
        case .date: return "Select app to open from the date"
        }
    }

    private func openDrawer(keepPicking: Bool = false) {
        if !keepPicking { picking = nil }
        model.query = ""
        if !model.settings.seenTip { model.settings.seenTip = true }
        withAnimation(.spring(duration: 0.3)) { drawerOpen = true }
        if s.autoKeyboard {
            Task {
                try? await Task.sleep(for: .milliseconds(120))
                if drawerOpen && !showSettings { focused = true }
            }
        }
    }

    private func closeDrawer(animated: Bool = true) {
        focused = false
        model.query = ""
        picking = nil
        if animated { withAnimation(.spring(duration: 0.3)) { drawerOpen = false } }
        else { drawerOpen = false }
    }

    // MARK: CI screenshots (launch arguments)

    private var screenshotMode: Bool {
        let d = UserDefaults.standard
        return d.object(forKey: "ScreenshotDrawer") != nil || d.object(forKey: "ScreenshotSettings") != nil
    }

    private func applyScreenshotArgs() {
        let d = UserDefaults.standard
        if d.object(forKey: "ScreenshotSettings") != nil { showSettings = true; return }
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
