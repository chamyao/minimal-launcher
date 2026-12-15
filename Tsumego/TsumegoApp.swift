import SwiftUI

// Maeda tsumego: the small problems (no side longer than 8 lines), turned so
// the corner sits top right and the shape runs portrait. Opens on the problem
// viewer; answering only happens in Submit.

@main
struct TsumegoApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}

// MARK: - Data

struct Problem: Decodable {
    let id: String      // "<book>-<number>"
    let b: [String]     // black stones, SGF points
    let w: [String]     // white stones
    let f: [Int]        // frame: first/last column, first/last row
    let ok: [String]    // Black's correct first moves
    let lv: String
}

/// SGF point ("pd") to (column, row).
func point(_ s: String) -> (c: Int, r: Int) {
    let u = Array(s.unicodeScalars)
    return (Int(u[0].value) - 97, Int(u[1].value) - 97)
}

final class Store: ObservableObject {
    let problems: [Problem]
    @Published var viewIndex: Int { didSet { save() } }
    @Published var submitIndex: Int { didSet { save() } }
    @Published var solved: Set<String> { didSet { save() } }

    init() {
        if let url = Bundle.main.url(forResource: "maeda", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([Problem].self, from: data) {
            problems = list
        } else {
            problems = []
        }
        let d = UserDefaults.standard
        let last = max(0, problems.count - 1)
        viewIndex = min(max(0, d.integer(forKey: "viewIndex")), last)
        submitIndex = min(max(0, d.integer(forKey: "submitIndex")), last)
        solved = Set(d.stringArray(forKey: "solved") ?? [])
    }

    private func save() {
        let d = UserDefaults.standard
        d.set(viewIndex, forKey: "viewIndex")
        d.set(submitIndex, forKey: "submitIndex")
        d.set(Array(solved), forKey: "solved")
    }
}

enum Theme {
    static let bg = Color.black
    static let ink = Color(red: 0.949, green: 0.941, blue: 0.918)       // #f2f0ea
    static let muted = Color(red: 0.557, green: 0.541, blue: 0.510)     // #8e8a82
    static let accent = Color(red: 0.910, green: 0.631, blue: 0.361)    // #e8a15c
    static let card = Color(red: 0.102, green: 0.102, blue: 0.102)      // #1a1a1a
    static let cardEdge = Color(red: 0.173, green: 0.173, blue: 0.173)  // #2c2c2c
    static let good = Color(red: 0.424, green: 0.753, blue: 0.439)      // #6cc070
    static let bad = Color(red: 0.902, green: 0.420, blue: 0.380)
}

// MARK: - Navigation

enum Route: Hashable { case view, submit }

struct RootView: View {
    // Start on the problem viewer, with Home one step back.
    @State private var path: [Route] = [.view]

    var body: some View {
        NavigationStack(path: $path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .view: ViewProblemsView()
                    case .submit: SubmitView()
                    }
                }
        }
    }
}

struct HomeView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Maeda\nTsumego")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Theme.ink)
                .padding(.top, 70)
            Spacer()
            NavigationLink(value: Route.view) {
                card("View problems", fill: Theme.card, text: Theme.ink, edge: Theme.cardEdge)
            }
            NavigationLink(value: Route.submit) {
                card("Submit", fill: Theme.ink, text: .black, edge: Theme.ink)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 50)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Home")
        .toolbar(.hidden, for: .navigationBar)
    }

    private func card(_ title: String, fill: Color, text: Color, edge: Color) -> some View {
        Text(title)
            .font(.system(size: 21, weight: .semibold))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 26)
            .background(fill, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(edge, lineWidth: 1.5))
    }
}

// MARK: - View problems (look only)

struct ViewProblemsView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let n = store.problems.count
        VStack(spacing: 18) {
            TabView(selection: $store.viewIndex) {
                ForEach(0..<n, id: \.self) { i in
                    BoardView(problem: store.problems[i])
                        .padding(.horizontal, 22)
                        .padding(.top, 12)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 28) {
                Button { step(-1) } label: { Image(systemName: "chevron.left") }
                    .disabled(store.viewIndex == 0)
                Text("\(store.viewIndex + 1) of \(n)")
                    .monospacedDigit()
                    .foregroundStyle(Theme.muted)
                Button { step(1) } label: { Image(systemName: "chevron.right") }
                    .disabled(store.viewIndex >= n - 1)
            }
            .font(.system(size: 18, weight: .medium))
            .tint(Theme.muted)
            .padding(.bottom, 30)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("View problems")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ d: Int) {
        let next = store.viewIndex + d
        guard next >= 0, next < store.problems.count else { return }
        withAnimation { store.viewIndex = next }
    }
}

// MARK: - Submit (the only place to answer)

struct SubmitView: View {
    @EnvironmentObject var store: Store
    @State private var pending: (c: Int, r: Int)?
    @State private var result: Bool?          // nil until submitted
    @State private var showAnswer = false
    @State private var picking = false

    private var problem: Problem? {
        store.problems.indices.contains(store.submitIndex) ? store.problems[store.submitIndex] : nil
    }

    var body: some View {
        VStack(spacing: 22) {
            Button { picking = true } label: {
                HStack(spacing: 6) {
                    Text("change problem")
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                }
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cardEdge, lineWidth: 1.5))
            }

            if let p = problem {
                BoardView(problem: p,
                          pending: result == nil ? pending : nil,
                          placed: result == nil ? nil : pending,
                          marks: showAnswer ? p.ok.map(point) : [],
                          onTap: result == nil ? { pending = $0 } : nil)
            }

            controls
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.top, 12)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Submit")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: store.submitIndex) { reset() }
        .sheet(isPresented: $picking) {
            ProblemPicker(selection: $store.submitIndex, solved: store.solved,
                          ids: store.problems.map(\.id))
                .presentationDetents([.medium, .large])
        }
    }

    @ViewBuilder private var controls: some View {
        switch result {
        case nil:
            Button(action: submit) {
                Text("Submit answer")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(pending == nil)
            .opacity(pending == nil ? 0.35 : 1)
        case true?:
            Text("Correct")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Theme.good)
            outlineButton("Next problem", action: next)
        case false?:
            Text("Wrong")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Theme.bad)
            HStack(spacing: 12) {
                outlineButton("Try again", action: reset)
                outlineButton("Show answer") { showAnswer = true }
            }
        }
    }

    private func outlineButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.ink, lineWidth: 2))
        }
    }

    private func submit() {
        guard let p = problem, let m = pending else { return }
        let right = p.ok.contains { let o = point($0); return o.c == m.c && o.r == m.r }
        result = right
        if right { store.solved.insert(p.id) }
    }

    private func next() {
        if store.submitIndex < store.problems.count - 1 { store.submitIndex += 1 } else { reset() }
    }

    private func reset() {
        pending = nil
        result = nil
        showAnswer = false
    }
}

struct ProblemPicker: View {
    @Binding var selection: Int
    let solved: Set<String>
    let ids: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 58), spacing: 10)], spacing: 10) {
                    ForEach(ids.indices, id: \.self) { i in
                        Button {
                            selection = i
                            dismiss()
                        } label: {
                            Text("\(i + 1)")
                                .font(.system(size: 17, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(i == selection ? .black : (solved.contains(ids[i]) ? Theme.good : Theme.ink))
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(i == selection ? Theme.accent : Theme.card,
                                            in: RoundedRectangle(cornerRadius: 10))
                        }
                        .id(i)
                    }
                }
                .padding(20)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
        .background(Theme.bg.ignoresSafeArea())
    }
}

// MARK: - Board (goban-trainer's kaya board: same colours, strokes and proportions)

struct BoardView: View {
    let problem: Problem
    var pending: (c: Int, r: Int)? = nil
    var placed: (c: Int, r: Int)? = nil
    var marks: [(c: Int, r: Int)] = []
    var onTap: (((c: Int, r: Int)) -> Void)? = nil

    private let cell: CGFloat = 44, pad: CGFloat = 38, E = 18
    private var c0: Int { problem.f[0] }
    private var c1: Int { problem.f[1] }
    private var r0: Int { problem.f[2] }
    private var r1: Int { problem.f[3] }
    private var W: CGFloat { CGFloat(c1 - c0) * cell + pad * 2 }
    private var H: CGFloat { CGFloat(r1 - r0) * cell + pad * 2 }
    private func px(_ c: Int) -> CGFloat { pad + CGFloat(c - c0) * cell }
    private func py(_ r: Int) -> CGFloat { pad + CGFloat(r - r0) * cell }

    private static let wood = Gradient(stops: [
        .init(color: hex(0xe3bd6a), location: 0), .init(color: hex(0xdcb35c), location: 0.55),
        .init(color: hex(0xd2a850), location: 1)])
    private static let line = hex(0x4a3f28)
    private static let label = hex(0x7a6535)
    private static let cols = Array("ABCDEFGHJKLMNOPQRST")

    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                ctx.scaleBy(x: size.width / W, y: size.width / W)
                draw(&ctx)
            }
            .contentShape(Rectangle())
            .onTapGesture { loc in
                guard let onTap else { return }
                let s = geo.size.width / W
                let c = Int(((loc.x / s - pad) / cell).rounded()) + c0
                let r = Int(((loc.y / s - pad) / cell).rounded()) + r0
                guard (c0...c1).contains(c), (r0...r1).contains(r), !occupied(c, r) else { return }
                onTap((c, r))
            }
        }
        .aspectRatio(W / H, contentMode: .fit)
    }

    private func occupied(_ c: Int, _ r: Int) -> Bool {
        (problem.b + problem.w).contains { let p = point($0); return p.c == c && p.r == r }
    }

    private func draw(_ ctx: inout GraphicsContext) {
        let woodFill = GraphicsContext.Shading.linearGradient(
            Self.wood, startPoint: .zero, endPoint: CGPoint(x: W, y: H))
        ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: W, height: H), cornerRadius: 10), with: woodFill)

        // Grid; lines run on a little where the board continues.
        let ext = pad * 0.55
        for r in r0...r1 {
            var p = Path()
            p.move(to: CGPoint(x: px(c0) - (c0 > 0 ? ext : 0), y: py(r)))
            p.addLine(to: CGPoint(x: px(c1) + (c1 < E ? ext : 0), y: py(r)))
            ctx.stroke(p, with: .color(Self.line), lineWidth: (r == 0 || r == E) ? 2.2 : 1.1)
        }
        for c in c0...c1 {
            var p = Path()
            p.move(to: CGPoint(x: px(c), y: py(r0) - (r0 > 0 ? ext : 0)))
            p.addLine(to: CGPoint(x: px(c), y: py(r1) + (r1 < E ? ext : 0)))
            ctx.stroke(p, with: .color(Self.line), lineWidth: (c == 0 || c == E) ? 2.2 : 1.1)
        }

        // Fade the cut edges so the board reads as continuing.
        var fade = ctx
        fade.opacity = 0.75
        let f = pad * 0.8
        if c0 > 0 { fade.fill(Path(CGRect(x: 0, y: 0, width: f, height: H)), with: woodFill) }
        if c1 < E { fade.fill(Path(CGRect(x: W - f, y: 0, width: f, height: H)), with: woodFill) }
        if r0 > 0 { fade.fill(Path(CGRect(x: 0, y: 0, width: W, height: f)), with: woodFill) }
        if r1 < E { fade.fill(Path(CGRect(x: 0, y: H - f, width: W, height: f)), with: woodFill) }

        for c in [3, 9, 15] {
            for r in [3, 9, 15] where (c0...c1).contains(c) && (r0...r1).contains(r) {
                ctx.fill(Path(ellipseIn: CGRect(x: px(c) - 4, y: py(r) - 4, width: 8, height: 8)), with: .color(Self.line))
            }
        }

        // Coordinates in the margin, clear of edge stones.
        let labelY = r0 == 0 ? py(r0) - 31 : py(r1) + 30
        for c in c0...c1 { text(&ctx, String(Self.cols[c]), CGPoint(x: px(c), y: labelY)) }
        let labelX = c1 == E ? px(c1) + 29 : px(c0) - 29
        for r in r0...r1 { text(&ctx, "\(E + 1 - r)", CGPoint(x: labelX, y: py(r))) }

        for s in problem.w { stone(&ctx, point(s), black: false) }
        for s in problem.b { stone(&ctx, point(s), black: true) }

        if let m = pending {
            var ghost = ctx
            ghost.opacity = 0.45
            stone(&ghost, m, black: true, outline: false)
        }
        if let m = placed {
            stone(&ctx, m, black: true)
            ring(&ctx, m, color: hex(0xe8e2d0))
        }
        for m in marks { ring(&ctx, m, color: Theme.good, width: 3, size: 0.3) }
    }

    private func text(_ ctx: inout GraphicsContext, _ s: String, _ at: CGPoint) {
        ctx.draw(Text(s).font(.system(size: 12.5, weight: .semibold)).foregroundColor(Self.label), at: at, anchor: .center)
    }

    private func stone(_ ctx: inout GraphicsContext, _ p: (c: Int, r: Int), black: Bool, outline: Bool = true) {
        let x = px(p.c), y = py(p.r), rad = cell * 0.47
        let rect = CGRect(x: x - rad, y: y - rad, width: rad * 2, height: rad * 2)
        let colors = black ? [hex(0x5a5a5a), hex(0x111111)] : [hex(0xffffff), hex(0xcfcfc7)]
        let shade = GraphicsContext.Shading.radialGradient(
            Gradient(colors: colors),
            center: CGPoint(x: rect.minX + rect.width * 0.35, y: rect.minY + rect.height * 0.30),
            startRadius: 0, endRadius: rad)
        ctx.fill(Path(ellipseIn: rect), with: shade)
        if outline { ctx.stroke(Path(ellipseIn: rect), with: .color(.black.opacity(0.35)), lineWidth: 0.8) }
    }

    private func ring(_ ctx: inout GraphicsContext, _ p: (c: Int, r: Int), color: Color, width: CGFloat = 2, size: CGFloat = 0.2) {
        let r = cell * size
        ctx.stroke(Path(ellipseIn: CGRect(x: px(p.c) - r, y: py(p.r) - r, width: r * 2, height: r * 2)),
                   with: .color(color), lineWidth: width)
    }
}

func hex(_ v: UInt32) -> Color {
    Color(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
}
