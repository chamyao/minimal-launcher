import SwiftUI

// Maeda tsumego: the small problems (no side longer than 8 lines), turned so
// the corner sits bottom left and the shape runs portrait. Opens on the problem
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

struct Line: Decodable {
    let c: Int          // 1 correct, 2 also correct, 3 refuted
    let m: [String]     // moves, Black first, alternating
}

struct Problem: Decodable {
    let id: String      // "<book>-<number>"
    let b: [String]     // black stones, SGF points
    let w: [String]     // white stones
    let f: [Int]        // frame: first/last column, first/last row
    let lines: [Line]   // every listed variation
    let lv: String
    var correctLines: [Int] { lines.indices.filter { lines[$0].c <= 2 } }
}

struct Point: Hashable {
    let c: Int, r: Int
    var sgf: String { String(UnicodeScalar(UInt8(97 + c))) + String(UnicodeScalar(UInt8(97 + r))) }
}

/// SGF point ("pd") to a board point.
func point(_ s: String) -> Point {
    let u = Array(s.unicodeScalars)
    return Point(c: Int(u[0].value) - 97, r: Int(u[1].value) - 97)
}

/// The stones on the board, with captures. 0 empty, 1 black, 2 white.
struct Position {
    private var g = [Int](repeating: 0, count: 361)

    init(_ p: Problem) {
        for s in p.b { self[point(s)] = 1 }
        for s in p.w { self[point(s)] = 2 }
    }

    subscript(_ p: Point) -> Int {
        get { g[p.r * 19 + p.c] }
        set { g[p.r * 19 + p.c] = newValue }
    }

    static func neighbours(_ p: Point) -> [Point] {
        [(1, 0), (-1, 0), (0, 1), (0, -1)].compactMap { (d: (Int, Int)) -> Point? in
            let c = p.c + d.0, r = p.r + d.1
            return (0..<19).contains(c) && (0..<19).contains(r) ? Point(c: c, r: r) : nil
        }
    }

    private func group(_ start: Point) -> (stones: [Point], liberties: Int) {
        let color = self[start]
        var seen: Set<Point> = [start], stack = [start], libs = Set<Point>()
        while let p = stack.popLast() {
            for n in Self.neighbours(p) {
                if self[n] == 0 { libs.insert(n) }
                else if self[n] == color, !seen.contains(n) { seen.insert(n); stack.append(n) }
            }
        }
        return (Array(seen), libs.count)
    }

    /// Places a stone and removes the opponent's groups left without liberties.
    mutating func play(_ p: Point, _ color: Int) {
        self[p] = color
        for n in Self.neighbours(p) where self[n] == 3 - color {
            let grp = group(n)
            if grp.liberties == 0 { for s in grp.stones { self[s] = 0 } }
        }
    }
}

final class Store: ObservableObject {
    let problems: [Problem]
    @Published var viewIndex: Int { didSet { save() } }
    @Published var submitIndex: Int { didSet { save() } }
    /// Correct variations finished, as "<id>#<line index>".
    @Published var done: Set<String> { didSet { save() } }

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
        done = Set(d.stringArray(forKey: "done") ?? [])
    }

    func isDone(_ p: Problem, _ line: Int) -> Bool { done.contains("\(p.id)#\(line)") }
    func markDone(_ p: Problem, _ line: Int) { done.insert("\(p.id)#\(line)") }

    /// Solved only when every correct variation has been played through.
    func isSolved(_ p: Problem) -> Bool { p.correctLines.allSatisfy { isDone(p, $0) } }
    var solvedIDs: Set<String> { Set(problems.filter(isSolved).map(\.id)) }

    private func save() {
        let d = UserDefaults.standard
        d.set(viewIndex, forKey: "viewIndex")
        d.set(submitIndex, forKey: "submitIndex")
        d.set(Array(done), forKey: "done")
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
    @State private var picking = false

    var body: some View {
        let n = store.problems.count
        VStack(spacing: 12) {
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
            .padding(.horizontal, 22)

            // Swipe between problems, as in the viewer; each page keeps its own attempt.
            TabView(selection: $store.submitIndex) {
                ForEach(0..<n, id: \.self) { i in
                    SubmitPage(problem: store.problems[i])
                        .padding(.horizontal, 22)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .padding(.top, 12)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Submit")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $picking) {
            ProblemPicker(selection: $store.submitIndex, solved: store.solvedIDs,
                          ids: store.problems.map(\.id))
                .presentationDetents([.medium, .large])
        }
    }
}

/// One problem in Submit: Black's moves are submitted one at a time and
/// checked against every listed variation; White answers from the book.
struct SubmitPage: View {
    @EnvironmentObject var store: Store
    let problem: Problem

    enum Status { case playing, correct, solved, wrong, answer }
    @State private var pos: Position
    @State private var played: [String] = []
    @State private var pending: Point?
    @State private var last: Point?
    @State private var numbers: [Point: Int] = [:]
    @State private var status = Status.playing
    @State private var busy = false
    @State private var token = 0   // cancels White replies / answer replays from an older attempt

    init(problem: Problem) {
        self.problem = problem
        _pos = State(initialValue: Position(problem))
    }

    var body: some View {
        VStack(spacing: 22) {
            BoardView(problem: problem, position: pos, pending: pending, last: last, numbers: numbers,
                      onTap: status == .playing && !busy ? select : nil)
            controls
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
    }

    private func select(_ p: Point) {
        if pos[p] == 0 { pending = p }
    }

    @ViewBuilder private var controls: some View {
        switch status {
        case .playing:
            Button(action: submit) {
                Text("Submit answer")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: 14))
            }
            .disabled(pending == nil || busy)
            .opacity(pending == nil || busy ? 0.35 : 1)
        case .correct:
            // One variation done; the next one starts by itself.
            Text("Correct").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.good)
        case .solved:
            Text("Solved").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.good)
            outline("Next problem", action: next)
        case .wrong:
            Text("Wrong").font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.bad)
            HStack(spacing: 12) {
                outline("Try again", action: reset)
                outline("Show answer", action: showAnswer)
            }
        case .answer:
            HStack(spacing: 12) {
                outline("Try again", action: reset)
                outline("Next problem", action: next)
            }
            .opacity(busy ? 0.35 : 1)
            .disabled(busy)
        }
    }

    private func outline(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.ink, lineWidth: 2))
        }
    }

    private func linesStarting(with seq: [String]) -> [Int] {
        problem.lines.indices.filter { problem.lines[$0].m.starts(with: seq) }
    }

    private func submit() {
        guard let m = pending, status == .playing, !busy else { return }
        pending = nil
        played.append(m.sgf)
        pos.play(m, 1)
        last = m
        let matching = linesStarting(with: played)
        if matching.isEmpty { status = .wrong; return }   // not in any listed variation
        if settle() { return }

        // White answers: from the correct variations if Black is on one (trying
        // the ones not yet finished first), otherwise with the book's refutation.
        let n = played.count
        let cont = matching.filter { problem.lines[$0].m.count > n }
        let good = cont.filter { problem.lines[$0].c <= 2 }
        let pool = good.isEmpty ? cont : good
        let fresh = pool.filter { !store.isDone(problem, $0) }
        guard let pick = (fresh.isEmpty ? pool : fresh).randomElement() else { status = .wrong; return }
        let reply = problem.lines[pick].m[n]
        busy = true
        let t = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            guard t == token else { return }
            pos.play(point(reply), 2)
            last = point(reply)
            played.append(reply)
            busy = false
            _ = settle()
        }
    }

    /// Ends the attempt if the moves so far complete a variation. True if ended.
    private func settle() -> Bool {
        let exact = problem.lines.indices.filter { problem.lines[$0].m == played }
        let continuing = problem.lines.contains { $0.m.count > played.count && $0.m.starts(with: played) }
        let wins = exact.filter { problem.lines[$0].c <= 2 }
        if !wins.isEmpty {
            // This line, and any longer correct line that only extends it, are covered.
            for i in problem.correctLines where problem.lines[i].m.starts(with: played) { store.markDone(problem, i) }
            if store.isSolved(problem) {
                status = .solved
            } else {
                status = .correct
                let t = token
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                    guard t == token, status == .correct else { return }
                    reset()
                }
            }
            return true
        }
        if !continuing { status = .wrong; return true }   // a refuted line ran out
        return false
    }

    private func reset() {
        token += 1
        pos = Position(problem)
        played = []
        pending = nil
        last = nil
        numbers = [:]
        busy = false
        status = .playing
    }

    /// Plays out a correct variation from the start, numbering the moves.
    private func showAnswer() {
        let correct = problem.correctLines
        guard let line = correct.first(where: { !store.isDone(problem, $0) }) ?? correct.first else { return }
        let moves = problem.lines[line].m
        reset()
        status = .answer
        busy = true
        let t = token
        for (k, s) in moves.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55 * Double(k + 1)) {
                guard t == token else { return }
                let p = point(s)
                pos.play(p, k % 2 == 0 ? 1 : 2)
                numbers[p] = k + 1
                if k == moves.count - 1 { busy = false }
            }
        }
    }

    private func next() {
        guard store.submitIndex < store.problems.count - 1 else { reset(); return }
        withAnimation { store.submitIndex += 1 }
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
                                .foregroundStyle(i == selection ? Color.black : (solved.contains(ids[i]) ? Theme.good : Theme.ink))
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
    var position: Position? = nil
    var pending: Point? = nil
    var last: Point? = nil
    var numbers: [Point: Int] = [:]
    var onTap: ((Point) -> Void)? = nil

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
        let grid = position ?? Position(problem)
        GeometryReader { geo in
            Canvas { ctx, size in
                ctx.scaleBy(x: size.width / W, y: size.width / W)
                draw(&ctx, grid)
            }
            .contentShape(Rectangle())
            .onTapGesture { loc in
                guard let onTap else { return }
                let s = geo.size.width / W
                let c = Int(((loc.x / s - pad) / cell).rounded()) + c0
                let r = Int(((loc.y / s - pad) / cell).rounded()) + r0
                guard (c0...c1).contains(c), (r0...r1).contains(r) else { return }
                onTap(Point(c: c, r: r))
            }
        }
        .aspectRatio(W / H, contentMode: .fit)
    }

    private func draw(_ ctx: inout GraphicsContext, _ grid: Position) {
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
        for c in c0...c1 { text(&ctx, String(Self.cols[c]), CGPoint(x: px(c), y: labelY), 12.5, Self.label) }
        let labelX = c1 == E ? px(c1) + 29 : px(c0) - 29
        for r in r0...r1 { text(&ctx, "\(E + 1 - r)", CGPoint(x: labelX, y: py(r)), 12.5, Self.label) }

        for r in r0...r1 {
            for c in c0...c1 {
                let p = Point(c: c, r: r), v = grid[p]
                guard v != 0 else { continue }
                stone(&ctx, p, black: v == 1)
                if let n = numbers[p] {
                    text(&ctx, "\(n)", CGPoint(x: px(c), y: py(r)), 17, v == 1 ? .white : .black)
                } else if p == last {
                    ring(&ctx, p, color: v == 1 ? hex(0xe8e2d0) : hex(0x333333))
                }
            }
        }

        if let m = pending {
            var ghost = ctx
            ghost.opacity = 0.45
            stone(&ghost, m, black: true, outline: false)
        }
    }

    private func text(_ ctx: inout GraphicsContext, _ s: String, _ at: CGPoint, _ size: CGFloat, _ color: Color) {
        ctx.draw(Text(s).font(.system(size: size, weight: .semibold)).foregroundColor(color), at: at, anchor: .center)
    }

    private func stone(_ ctx: inout GraphicsContext, _ p: Point, black: Bool, outline: Bool = true) {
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

    private func ring(_ ctx: inout GraphicsContext, _ p: Point, color: Color) {
        let r = cell * 0.2
        ctx.stroke(Path(ellipseIn: CGRect(x: px(p.c) - r, y: py(p.r) - r, width: r * 2, height: r * 2)),
                   with: .color(color), lineWidth: 2)
    }
}

func hex(_ v: UInt32) -> Color {
    Color(red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
}
