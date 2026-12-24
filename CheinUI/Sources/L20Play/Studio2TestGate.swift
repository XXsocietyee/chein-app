import CheinDesign
import CheinRoute
import MapKit
import SwiftUI

/// Before a chapter with a place: the system map, the distance, 前往<place>, 回到编辑 and 模拟到达.
/// 模拟到达 walks the avatar along the dotted line to the place. Nothing on screen says the position opens the
/// chapter: in the studio engine it never does.
/// The start is the last place visited (or a simulated start for chapter 1): the real location is never read.
struct Studio2TestGate: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var engine: Studio2TestEngine
    /// 0…1 along the line.
    @State private var progress: Double = 0
    /// Bumped by 模拟到达; the walk runs in `.task(id:)` so leaving the page cancels it.
    @State private var walkRun = 0
    @State private var walkTick = 0

    @ViewBuilder var body: some View {
        if let chapter = engine.chapter, let place = chapter.place {
            VStack(alignment: .leading, spacing: 0) {
                map(place)
                    .frame(maxWidth: .infinity, minHeight: Studio2TestMeasure.mapHeight)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs / 2) {
                        Text(verbatim: "\(progress >= 1 ? 0 : engine.distance)")
                            .font(.chein(.largeTitle, weight: .bold))
                            .monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                        Text(Studio2TestCopy.metres.text(lang))
                            .font(.chein(.title3, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    // Announced only at the start and at arrival, not on every metre.
                    .accessibilityHidden(true)
                    Txt(copy: Studio2TestCopy.walkTo(place.name), style: .title3, weight: .bold)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.cardGap)
                Spacer(minLength: 0)
            }
            .safeAreaInset(edge: .bottom) {
                // HTML: 回到编辑 (secondary) beside 模拟到达; stacked when the type is too large for one row.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CheinRadius.xs) { buttons }
                    VStack(spacing: CheinRadius.xs) { buttons }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.xs)
            }
            .task(id: walkRun) { await walk(to: place) }
            .onAppear {
                // Opened mid-walk (the walking review state): carry on.
                if engine.phase == .walking, walkRun == 0 { walkRun = 1 }
            }
            .cheinHaptic(.success, trigger: walkTick)
        }
    }

    @ViewBuilder private var buttons: some View {
        PButton(Studio2TestCopy.backToEdit.zh, en: Studio2TestCopy.backToEdit.en, kind: .secondary, haptic: .light) { session.back() }
        PButton(Studio2TestCopy.simulate.zh, en: Studio2TestCopy.simulate.en, enabled: engine.phase == .gate) {
            guard engine.phase == .gate else { return }
            engine.startWalk()
            announce(Studio2TestCopy.distanceLeft(engine.distance))
            walkRun += 1
        }
    }

    private func map(_ place: Studio2Place) -> some View {
        let goal = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        let start = Self.start(from: engine.walkFrom, to: place, leg: engine.leg)
        let me = CLLocationCoordinate2D(
            latitude: start.latitude + (goal.latitude - start.latitude) * progress,
            longitude: start.longitude + (goal.longitude - start.longitude) * progress
        )
        let span = max(engine.leg * 2.4, Double(place.radius) * 8)
        let centre = CLLocationCoordinate2D(latitude: (start.latitude + goal.latitude) / 2, longitude: (start.longitude + goal.longitude) / 2)
        return Map(initialPosition: .region(MKCoordinateRegion(center: centre, latitudinalMeters: span, longitudinalMeters: span))) {
            MapPolyline(coordinates: [start, goal])
                .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 8]))
            MapCircle(center: goal, radius: CLLocationDistance(place.radius))
                .foregroundStyle(CheinColor.textPrimary.opacity(engine.insideCircle || progress >= 1 ? 0.28 : 0.1))
                .stroke(CheinColor.textPrimary, lineWidth: 1.5)
            Annotation("", coordinate: me) {
                Image(systemName: "figure.walk")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.titleToContent + 2, height: CheinSpace.titleToContent + 2)
                    .background(CheinColor.textPrimary, in: Circle())
                    .accessibilityHidden(true)
            }
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .mapControls {}
        .environment(\.colorScheme, .dark)
        .accessibilityLabel(Text(Studio2TestCopy.walkTo(place.name).text(lang)))
    }

    @MainActor private func walk(to place: Studio2Place) async {
        guard walkRun > 0, engine.phase == .walking else { return }
        // The chapter this walk belongs to; picking another chapter (or the same one again) makes it stale.
        let started = engine.entry
        if reduceMotion {
            // Reduce Motion: one step.
            progress = 1
        } else {
            let steps = Studio2TestMeasure.walkSteps
            for step in 1...steps {
                try? await Task.sleep(for: Studio2TestMeasure.walk / steps)
                guard !Task.isCancelled, engine.phase == .walking, engine.entry == started else { return }
                let t = Double(step) / Double(steps)
                let eased = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
                progress = eased
                if step < steps { engine.walk(progress: eased) }
            }
        }
        walkTick += 1
        announce(Studio2TestCopy.arrived(place.name))
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 600 : 420))
        guard !Task.isCancelled, engine.phase == .walking, engine.entry == started else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.push) { engine.walk(progress: 1) }
    }

    private func announce(_ copy: CheinCopy) {
        #if os(iOS)
        AccessibilityNotification.Announcement(copy.text(lang)).post()
        #endif
    }

    /// The last place visited, or a point `leg` metres south-west of the place for the simulated start.
    static func start(from: Studio2Place?, to place: Studio2Place, leg: Double) -> CLLocationCoordinate2D {
        if let from { return CLLocationCoordinate2D(latitude: from.latitude, longitude: from.longitude) }
        let metresPerDegree = 111_320.0
        let d = leg / 2.squareRoot()
        return CLLocationCoordinate2D(
            latitude: place.latitude - d / metresPerDegree,
            longitude: place.longitude - d / (metresPerDegree * cos(place.latitude * Double.pi / 180))
        )
    }
}

/// The end of a run: how many chapters can be completed, route length and minutes, then 待完善 and 已通过.
struct Studio2TestReportView: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @Binding var engine: Studio2TestEngine

    @ViewBuilder var body: some View {
        let report = engine.report
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text((report.chaptersToFix == 0 ? Studio2TestCopy.allClear : Studio2TestCopy.stillToFix(report.chaptersToFix)).text(lang))
                    .font(.chein(.largeTitle, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top) { stats(report, spread: true) }
                    VStack(alignment: .leading, spacing: CheinRadius.s) { stats(report, spread: false) }
                }
                if !report.problems.isEmpty {
                    section(Studio2TestCopy.toFix)
                    card {
                        ForEach(Array(report.problems.enumerated()), id: \.offset) { offset, problem in
                            if offset > 0 { Divider() }
                            fixRow(problem)
                        }
                    }
                }
                if !report.passages.isEmpty {
                    section(Studio2TestCopy.passed)
                    card {
                        ForEach(Array(report.passages.enumerated()), id: \.offset) { offset, passage in
                            if offset > 0 { Divider() }
                            passedRow(passage)
                        }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinRadius.xs) { buttons }
                VStack(spacing: CheinRadius.xs) { buttons }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.xs)
        }
    }

    @ViewBuilder private var buttons: some View {
        PButton(Studio2TestCopy.playAgain.zh, en: Studio2TestCopy.playAgain.en, kind: .secondary, haptic: .light) {
            withAnimation(CheinMotion.push) { engine.restart() }
        }
        // The story editor has no publish step for a draft yet (its 完成 returns to 发布主题), so a clean run also
        // goes back to the editor that opened the test; 发布 here opened the old 发布主题 form without the draft.
        PButton(Studio2TestCopy.backToEdit.zh, en: Studio2TestCopy.backToEdit.en) { session.back() }
    }

    @ViewBuilder private func stats(_ report: Studio2TestReport, spread: Bool) -> some View {
        stat("\(report.passed) / \(report.total)", Studio2TestCopy.chaptersPassed)
        if spread { Spacer(minLength: CheinSpace.cardGap) }
        stat("\(report.completed)", Studio2TestCopy.completed)
        if spread { Spacer(minLength: CheinSpace.cardGap) }
        stat("\(report.skipped)", Studio2TestCopy.skippedWord)
        if spread { Spacer(minLength: CheinSpace.cardGap) }
        stat(String(format: "%.1f", report.routeMetres / 1000), Studio2TestCopy.routeKm)
        if spread { Spacer(minLength: CheinSpace.cardGap) }
        stat("\(report.minutes)", Studio2TestCopy.minutes)
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: value)
                .font(.chein(.title1, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
            Txt(copy: label, style: .caption, role: .secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func section(_ title: CheinCopy) -> some View {
        Txt(copy: title, style: .title3, weight: .bold)
            .padding(.top, CheinSpace.cardGap / 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func number(_ n: Int, filled: Bool) -> some View {
        Text(verbatim: "\(n)")
            .font(.chein(.footnote, weight: .bold))
            .foregroundStyle(filled ? CheinColor.primaryText : CheinColor.textPrimary)
            .frame(minWidth: CheinSpace.titleToContent + 4, minHeight: CheinSpace.titleToContent + 4)
            .background {
                if filled { Circle().fill(CheinColor.textPrimary) } else { Circle().strokeBorder(CheinColor.textTertiary, lineWidth: 1.5) }
            }
            .accessibilityHidden(true)
    }

    private func fixRow(_ problem: Studio2TestProblem) -> some View {
        let chapter = engine.draft.chapters[problem.index]
        let name = Studio2TestRun.name(of: chapter, index: problem.index, lang: lang)
        let issues = problem.issues.map { Studio2TestCopy.issue($0).text(lang) }.joined(separator: lang == .en ? ", " : "，")
        return HStack(spacing: CheinRadius.s) {
            number(problem.index + 1, filled: false)
            VStack(alignment: .leading, spacing: 2) {
                Txt(name, weight: .semibold)
                Txt(issues, style: .footnote, role: .secondary)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Tap(action: {
                // Back to the editor that opened the test, at this chapter (`Studio2TestReturn`); never a second editor.
                Studio2TestReturn.set(draftID: engine.draft.id, chapterID: problem.chapterID)
                session.back()
            }, haptic: .selection) {
                Text(Studio2TestCopy.fix.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.raised, in: Capsule())
            }
            .accessibilityLabel(Text("\(Studio2TestCopy.fix.text(lang)) \(Studio2TestCopy.chapter(problem.index + 1).text(lang))"))
        }
        .padding(.vertical, CheinRadius.s)
    }

    private func passedRow(_ passage: Studio2TestPassage) -> some View {
        let chapter = engine.draft.chapters[passage.index]
        return HStack(spacing: CheinRadius.s) {
            number(passage.index + 1, filled: true)
            VStack(alignment: .leading, spacing: 2) {
                Txt(Studio2TestRun.name(of: chapter, index: passage.index, lang: lang), weight: .semibold)
                Txt(copy: Self.how(passage), style: .footnote, role: .secondary)
            }
            Spacer(minLength: 0)
            Txt(copy: Studio2TestCopy.minutesValue(passage.minutes), style: .footnote, role: .secondary, align: .trailing)
        }
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum)
        .accessibilityElement(children: .combine)
    }

    static func how(_ passage: Studio2TestPassage) -> CheinCopy {
        if !passage.hadGame { return Studio2TestCopy.noGame }
        return passage.skipped ? Studio2TestCopy.skippedWord : Studio2TestCopy.completed
    }
}

#if DEBUG
/// Review states for previews and CheinHost (never in a Release build). Original fiction.
enum Studio2TestSample {
    static func draft(clean: Bool) -> Studio2Draft {
        func text(_ s: String) -> Studio2Block { .text(Studio2Paragraph(runs: [Studio2Run(s)])) }
        return Studio2Draft(id: "sample", title: "外滩的信", chapters: [
            Studio2Chapter(id: "c1", title: "外滩源", place: Studio2Place(name: "外滩源 33 号", address: "中山东一路 33 号", latitude: 31.2428, longitude: 121.4893), blocks: [
                .placeGate, text("雨停的时候，你在外滩源 33 号门口捡到一封没有署名的信。"), .image(file: "rain.jpg", caption: ""),
                .game(Studio2GameRef(templateID: 101, title: "钟声几下", players: "1–4", minutes: 10))
            ]),
            Studio2Chapter(id: "c2", title: "钟楼下", place: Studio2Place(name: "海关大楼", address: "中山东一路 13 号", latitude: 31.2377, longitude: 121.4906), blocks: [
                .placeGate, text("信封里只有一张旧船票，背面用铅笔写着：中山东一路 13 号。"), .clue(title: "旧船票", body: "背面：中山东一路 13 号"),
                .game(Studio2GameRef(templateID: 102, title: "数钟面", players: "2–4", minutes: 15, status: .review))
            ]),
            Studio2Chapter(id: "c3", title: "靠窗的位子", place: Studio2Place(name: "和平饭店", address: "南京东路 20 号", latitude: 31.2406, longitude: 121.4904), blocks: [
                .placeGate, text("二楼靠窗的位子上，有人留了一杯还温着的茶。"), .dialogue(speaker: "服务生", line: "他说你会来的。")
            ]),
            clean
                ? Studio2Chapter(id: "c4", title: "外白渡桥", place: Studio2Place(name: "外白渡桥", latitude: 31.2449, longitude: 121.4904), blocks: [
                    .placeGate, text("桥上的风很大。信的最后一行，终于看清了：谢谢你走完这一路。")
                ])
                : Studio2Chapter(id: "c4", title: "外白渡桥", blocks: [text("")])
        ])
    }

    static func run(for state: String) -> (engine: Studio2TestEngine?, load: Studio2TestLoad) {
        switch state {
        case "loading": return (nil, .loading)
        case "error": return (nil, .failed)
        case "signed-out": return (nil, .signedOut)
        case "empty": return (Studio2TestEngine(draft: Studio2Draft(id: "empty", title: "")), .ready)
        default: break
        }
        var engine = Studio2TestEngine(draft: draft(clean: state == "report-clean"))
        switch state {
        case "walking":
            engine.startWalk()
        case "game":
            engine.arrive()
        case "playing":
            engine.arrive()
            engine.startGame()
        case "completed":
            engine.arrive()
            engine.startGame()
            engine.completeGame()
        case "skipped":
            engine.arrive()
            engine.skipGame()
        case "report", "report-clean":
            while engine.phase != .finished {
                if engine.phase == .gate { engine.arrive() }
                if engine.game != nil {
                    // Chapter 2's template is skipped, so the report shows both counts.
                    if engine.index == 1 {
                        engine.skipGame()
                    } else {
                        engine.startGame()
                        engine.completeGame()
                    }
                }
                engine.advance()
            }
        default:
            break
        }
        return (engine, .ready)
    }
}

#Preview("试玩 · 玩法") {
    Studio2TestPage()
        .environmentObject(L20Session(pageID: "studio2-test", state: "game"))
}

#Preview("试玩 · 结束") {
    Studio2TestPage()
        .environmentObject(L20Session(pageID: "studio2-test", state: "report"))
}
#endif
