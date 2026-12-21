import CheinDesign
import CheinRoute
import CoreLocation
import MapKit
import SwiftUI

// 城市定向 (City Orienteering), native. The approved prototype opens the theme world (core/zz-games.js
// `withNav('orienteering', 'orient')`: normal = the world home, nav-* = turn-by-turn over it); the scored run
// (pages/gameplay/orienteering.js: checkpoints on the in-game map, a live timer, punch → points, −10 per skip,
// −5 per hint, a time bonus) is native on a dark flat MapKit map (owner #32: orienteering uses the in-game map).

struct L19OrientCheckpoint: Identifiable, Equatable {
    let id: String
    let name: String
    let points: Int
    let x: Double
    let y: Double
    var coordinate: CLLocationCoordinate2D { L19Geo.board(x, y) }

    static let all: [L19OrientCheckpoint] = [
        L19OrientCheckpoint(id: "A", name: "永嘉路路牌", points: 10, x: 82, y: 22),
        L19OrientCheckpoint(id: "B", name: "慎成里弄口", points: 20, x: 58, y: 34),
        L19OrientCheckpoint(id: "C", name: "嘉澜庭拱廊", points: 20, x: 46, y: 55),
        L19OrientCheckpoint(id: "D", name: "襄阳南路转角", points: 30, x: 52, y: 68),
        L19OrientCheckpoint(id: "E", name: "步高里牌楼", points: 40, x: 80, y: 66),
    ]
}

struct L19OrientRun: Equatable {
    var got: [String] = []
    var score = 0
    var last: String?
    var started: Date?
    var pausedAt: Date?
    var pausedTotal: TimeInterval = 0

    var next: L19OrientCheckpoint? { L19OrientCheckpoint.all.first { !got.contains($0.id) } }

    func elapsed(at now: Date) -> Int {
        guard let started else { return 0 }
        let end = pausedAt ?? now
        return max(0, Int(end.timeIntervalSince(started) - pausedTotal))
    }

    static func clock(_ s: Int) -> String { String(format: "%02d:%02d", s / 60, s % 60) }
}

struct L19OrienteeringPage: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var run = L19OrientRun()
    @State private var sheet: L19ModeSheetItem?
    @State private var askSkip = false
    @State private var askEnd = false
    @State private var askLocation = false
    @State private var busy: String?

    private var state: String { model.state }
    private var nav: L19NavPhase? { L19NavPhase.of(pageID: "orienteering", state: state) }

    var body: some View {
        Group {
            if state == "normal" {
                L19ThemePicker(world: true)
            } else if let nav {
                ZStack {
                    L19ThemePicker(world: true)
                    L19TurnSheet(
                        phase: nav, preset: preset, onEnd: endNav, onBegin: beginNav, onResume: { model.show("nav") },
                        onPause: { model.show(nav == .paused ? "nav" : "nav-paused") },
                        onHint: { model.report(CheinCopy(zh: "提示：沿永嘉路往西，红砖墙后面", en: "Hint: west along Yongjia Rd, behind the red-brick wall")) },
                        mapLayer: AnyView(L19ModeRouteMap(from: L19Geo.board(70, 40), to: (run.next ?? L19OrientCheckpoint.all[0]).coordinate, phase: nav))
                    )
                }
            } else {
                stage
                    .modifier(L19RunClose(running: true, message: L19Copy.localRunLost))
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            Text(CheinCopy(zh: "城市定向 · 徐汇梧桐区", en: "Orienteering · Xuhui").text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        ToolbarItem(placement: .primaryAction) {
                            Button { sheet = L19ModeSheetItem(id: "rules") } label: { Image(systemName: "info.circle") }
                                .tint(CheinColor.textPrimary)
                                .accessibilityLabel(Text(CheinCopy(zh: "规则", en: "Rules").text(lang)))
                        }
                    }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .sheet(item: $sheet) { item in
            L19OrientSheet(kind: item.id, run: run)
                .environmentObject(model)
        }
        .onAppear(perform: seed)
        .onChange(of: state) { _, _ in seed() }
        .alert(CheinCopy(zh: "跳过这个检查点？", en: "Skip this checkpoint?").text(lang), isPresented: $askSkip) {
            Button(CheinCopy(zh: "跳过", en: "Skip").text(lang), role: .destructive) { skip() }
            Button(L19Copy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "跳过会扣 10 分，且不能再回来打卡。", en: "Skipping costs 10 points and you can't come back to it.").text(lang))
        }
        .alert(CheinCopy(zh: "结束本局？", en: "End this round?").text(lang), isPresented: $askEnd) {
            Button(CheinCopy(zh: "结束", en: "End").text(lang), role: .destructive) { model.show("done") }
            Button(L19Copy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "还有 \(5 - run.got.count) 个检查点未完成", en: "\(5 - run.got.count) checkpoints left").text(lang))
        }
        .alert(CheinCopy(zh: "允许城瘾使用你的位置？", en: "Allow Chein to use your location?").text(lang), isPresented: $askLocation) {
            Button(CheinCopy(zh: "允许", en: "Allow").text(lang)) { model.show("running") }
            Button(L19Copy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "只在定向进行中使用，用于检查点打卡", en: "Only during orienteering, to punch checkpoints").text(lang))
        }
    }

    private var preset: L19NavPreset {
        var p = L19ModePresets.orient
        if let next = run.next { p.dest = next.name; p.chapter = "检查点 \(next.id)" }
        if nav == .arrive { p.turnMeters = 0; p.remainMeters = 0; p.minutes = 0; p.glyph = "●" }
        return p
    }

    /// orienteering.js bind: entering running starts the clock 12:34 in; a direct checkpoint shows A punched.
    private func seed() {
        if ["running", "checkpoint", "paused"].contains(state), run.started == nil {
            run.started = Date().addingTimeInterval(-754)
        }
        if state == "checkpoint", run.got.isEmpty {
            run.got = ["A"]
            run.score = 10
            run.last = "A"
        }
        if state == "paused", run.pausedAt == nil { run.pausedAt = Date() }
    }

    @ViewBuilder private var stage: some View {
        switch state {
        case "loading":
            VStack(spacing: CheinSpace.cardGap) {
                L19BlockSkeleton(height: 220)
                L19BlockSkeleton(height: 60)
                L19BlockSkeleton(height: 180)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxHeight: .infinity, alignment: .top)
        case "not-started":
            L19Empty(title: "城市定向计分尚未启用", detail: "活动开始后，这里会出现检查点地图", actionTitle: L19Copy.back.text(lang), icon: "flag") { model.back(quietly: true) }
                .frame(maxHeight: .infinity)
        case "no-location":
            L19Empty(title: "定位没开，打不了卡", detail: "在设置里打开定位；也可以扫检查点现场的码打卡", actionTitle: CheinCopy(zh: "允许定位", en: "Allow location").text(lang), icon: "location.slash") { askLocation = true }
                .frame(maxHeight: .infinity)
        case "done":
            L19OrientDone(run: run, board: { sheet = L19ModeSheetItem(id: "board") }) {
                run = L19OrientRun()
                model.show("normal")
            }
        default:
            runView
        }
    }

    private var runView: some View {
        ZStack(alignment: .top) {
            L19ModeMap(center: L19Geo.board(64, 46), distance: 1300) {
                ForEach(L19OrientCheckpoint.all) { cp in
                    Annotation(cp.id, coordinate: L19Geo.display(cp.coordinate), anchor: .bottom) {
                        Button { punch(cp) } label: {
                            L19OrientFlag(id: cp.id, done: run.got.contains(cp.id), next: run.next?.id == cp.id)
                        }
                        .buttonStyle(L19Press())
                        .accessibilityLabel(Text("检查点 \(cp.id) · \(cp.name)\(run.got.contains(cp.id) ? " · 已打卡" : "")"))
                    }
                    .annotationTitles(.hidden)
                }
                if let n = run.next ?? L19OrientCheckpoint.all.last {
                    Annotation("", coordinate: L19Geo.display(L19Geo.board(n.x - 6, n.y + 5)), anchor: .center) {
                        ZStack {
                            Circle().fill(L19ModeColor.navBlue.opacity(0.25)).frame(width: 40, height: 40)
                            Circle().fill(Color.white).frame(width: 20, height: 20)
                            Circle().fill(L19ModeColor.navBlue).frame(width: 14, height: 14)
                        }
                        .accessibilityLabel(Text("我的位置"))
                    }
                    .annotationTitles(.hidden)
                }
            }
            .ignoresSafeArea()
            VStack(spacing: 10) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    HStack {
                        L19ModeMetric(value: L19OrientRun.clock(run.elapsed(at: context.date)), label: CheinCopy(zh: "用时", en: "Time"))
                        Spacer()
                        L19ModeMetric(value: "\(run.score)", label: CheinCopy(zh: "得分", en: "Score"), alignment: .trailing)
                    }
                }
                .padding(.horizontal, CheinSpace.side).padding(.vertical, 12)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .background(Color.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                if state == "paused" {
                    Label(CheinCopy(zh: "已暂停 · 计时停下，进度保留", en: "Paused · the clock stops, progress is kept").text(lang), systemImage: "clock")
                        .font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                        .background(L19ModeColor.graphite.opacity(0.92), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                if state == "checkpoint", let last = run.last, let cp = L19OrientCheckpoint.all.first(where: { $0.id == last }) {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").font(.chein(.largeTitle)).foregroundStyle(L19ModeColor.go)
                        Text("检查点 \(cp.id) 已打卡").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                        Text("+\(cp.points) 分 · \(run.got.count)/5").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                        CheinButton(run.got.count >= 5 ? CheinCopy(zh: "去终点结算", en: "Finish").text(lang) : CheinCopy(zh: "继续", en: "Continue").text(lang)) {
                            model.show(run.got.count >= 5 ? "done" : "running")
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                    .modifier(L19ModeSurface(radius: 28))
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            bottomCard
                .padding(.horizontal, 12)
                .padding(.bottom, 24)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .animation(CheinMotion.pop, value: state)
    }

    private var bottomCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let n = run.next {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("最近的检查点").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                        Text("\(n.id) · \(n.name)").font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                        Text("约 180 米 · \(n.points) 分").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                    }
                    Spacer()
                    Text("\(run.got.count)/5").font(.chein(.footnote, weight: .bold)).monospacedDigit().foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
                HStack(spacing: 8) {
                    CheinButton(CheinCopy(zh: "跳过", en: "Skip").text(lang), kind: .secondary) { askSkip = true }
                        .frame(width: 96)
                    CheinButton(busy == n.id ? CheinCopy(zh: "打卡中…", en: "Punching…").text(lang) : CheinCopy(zh: "打卡", en: "Punch").text(lang), enabled: busy == nil && state != "paused", haptic: .success) { punch(n) }
                }
                if state == "running" {
                    CheinButton(L19Copy.startNav.text(lang), kind: .secondary) { model.show("nav") }
                }
            } else {
                CheinButton(CheinCopy(zh: "去终点结算", en: "Finish").text(lang)) { model.show("done") }
            }
            HStack {
                link(state == "paused" ? CheinCopy(zh: "继续", en: "Resume") : CheinCopy(zh: "暂停", en: "Pause"), ink: CheinColor.textSecondary, action: togglePause)
                link(CheinCopy(zh: "提示", en: "Hint"), ink: CheinColor.textSecondary) {
                    run.score -= 5
                    model.report(CheinCopy(zh: "提示：沿永嘉路往西，红砖墙后面 · −5 分", en: "Hint: west along Yongjia Rd, behind the red-brick wall · −5"))
                }
                link(CheinCopy(zh: "榜单", en: "Board"), ink: CheinColor.textSecondary) { sheet = L19ModeSheetItem(id: "board") }
                link(CheinCopy(zh: "结束", en: "End"), ink: L19ModeColor.end) { askEnd = true }
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func link(_ title: CheinCopy, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang)).font(.chein(.subhead, weight: .semibold)).foregroundStyle(ink)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L19Press())
    }

    private func togglePause() {
        if let at = run.pausedAt {
            run.pausedTotal += Date().timeIntervalSince(at)
            run.pausedAt = nil
            model.show("running")
        } else {
            run.pausedAt = Date()
            model.show("paused")
            model.pulse(.warning)
        }
    }

    private func punch(_ cp: L19OrientCheckpoint) {
        guard !run.got.contains(cp.id) else {
            model.report(CheinCopy(zh: "检查点 \(cp.id) 已打过卡", en: "Checkpoint \(cp.id) already punched"))
            return
        }
        guard busy == nil, state != "paused" else { return }
        if run.started == nil { run.started = Date() }
        busy = cp.id
        Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            busy = nil
            run.got.append(cp.id)
            run.score += cp.points
            run.last = cp.id
            model.pulse(.success)
            model.show(run.got.count >= 5 ? "done" : "checkpoint")
        }
    }

    private func skip() {
        guard let n = run.next else { return }
        run.got.append(n.id)
        run.score -= 10
        model.report(CheinCopy(zh: "已跳过 · −10 分", en: "Skipped · −10"), haptic: .warning)
    }

    private func endNav() {
        model.show("running")
        model.report(CheinCopy(zh: "导航已结束", en: "Navigation ended"))
    }

    private func beginNav() {
        model.pulse(.success)
        model.show("running")
    }
}

private struct L19OrientFlag: View {
    let id: String
    let done: Bool
    let next: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text(done ? "✓" : id)
                .font(.chein(.subhead, weight: .heavy))
                .foregroundStyle(done ? Color.black : Color.white)
                .frame(minWidth: 34, minHeight: 34)
                .background(done ? L19ModeColor.go : (next ? L19ModeColor.pause : L19ModeColor.graphiteInner), in: Circle())
                .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
            Rectangle().fill(Color.white).frame(width: 2, height: 10)
        }
        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
    }
}

private struct L19OrientDone: View {
    let run: L19OrientRun
    let board: () -> Void
    let again: () -> Void
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .largeTitle) private var numeral: CGFloat = 96

    private var seconds: Int { let t = run.elapsed(at: Date()); return t > 0 ? t : 2291 }
    private var bonus: Int { max(0, 60 - Int((Double(seconds) / 60).rounded(.up))) }
    private var total: Int { (run.score == 0 ? 120 : run.score) + bonus }

    var body: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                Text("终点已打卡").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary).padding(.top, 12)
                Text("\(total)").font(.system(size: numeral, weight: .heavy).width(.condensed)).italic() // native-ok: display numeral, @ScaledMetric(relativeTo: .largeTitle)
                    .monospacedDigit().foregroundStyle(CheinColor.textPrimary)
                Text("总分").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                HStack {
                    L19ModeMetric(value: L19OrientRun.clock(seconds), label: CheinCopy(zh: "用时", en: "Time"), alignment: .center).frame(maxWidth: .infinity)
                    L19ModeMetric(value: "\(run.got.isEmpty ? 5 : run.got.count)/5", label: CheinCopy(zh: "检查点", en: "Checkpoints"), alignment: .center).frame(maxWidth: .infinity)
                    L19ModeMetric(value: "+\(bonus)", label: CheinCopy(zh: "时间奖励", en: "Time bonus"), alignment: .center).frame(maxWidth: .infinity)
                    L19ModeMetric(value: "第 2", label: CheinCopy(zh: "本场名次", en: "Place"), alignment: .center).frame(maxWidth: .infinity)
                }
                .padding(.vertical, 12)
                VStack(spacing: 0) {
                    row("medal", CheinCopy(zh: "本局计分", en: "Round score"), CheinCopy(zh: "逐条计分与申诉", en: "Line by line, with appeals")) { model.go(CheinLink.to("orient-score")) }
                    row("star", CheinCopy(zh: "本场榜单", en: "Leaderboard"), nil, action: board)
                    row("square.and.arrow.up", CheinCopy(zh: "分享成绩", en: "Share result"), nil) { model.sheet = .share }
                }
                .modifier(L19ModeSurface(radius: 20))
                CheinButton(CheinCopy(zh: "再跑一次", en: "Run again").text(lang), action: again)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 30)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func row(_ system: String, _ title: CheinCopy, _ sub: CheinCopy?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: system).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    if let sub { Text(sub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary) }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight + 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
    }
}

private struct L19OrientSheet: View {
    let kind: String
    let run: L19OrientRun
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    if kind == "rules" {
                        ForEach(Array([
                            ("检查点", "5 个，顺序不限，到点 40 米内打卡"), ("计分", "检查点分值 + 时间奖励（60 分钟内每快 1 分钟 +1）"),
                            ("跳过", "跳过一个检查点 −10 分"), ("提示", "每用一次提示 −5 分"), ("结算", "终点打卡后自动结算，可在本局计分里申诉"),
                        ].enumerated()), id: \.offset) { _, r in line(r.0, r.1) }
                    } else {
                        ForEach(Array([("1 · 河岸队", "120 分 · 38:12"), ("2 · 我", "\(run.score) 分 · \(L19OrientRun.clock(run.elapsed(at: Date())))"), ("3 · 第一队", "90 分 · 41:05")].enumerated()), id: \.offset) { _, r in
                            line(r.0, r.1)
                        }
                    }
                }
                .modifier(L19ModeSurface(radius: 20))
                .padding(.horizontal, CheinSpace.side)
            }
            .navigationTitle(kind == "rules" ? CheinCopy(zh: "规则", en: "Rules").text(lang) : CheinCopy(zh: "本场榜单", en: "Leaderboard").text(lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L19Copy.close.text(lang)) { dismiss() }.tint(CheinColor.textPrimary)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(L19ModeColor.graphite)
        .preferredColorScheme(.dark)
    }

    private func line(_ key: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinSpace.side)
            Text(value).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary).multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight + 4)
    }
}
