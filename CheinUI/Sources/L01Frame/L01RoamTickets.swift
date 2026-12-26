import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// ui-1 roam-tab · A1 (design/ui1-1222 `ui1-roam/index.html`, `.tks` / `.tk` / `.dots`): the mini-program's
// perforated ticket row on 开始漫游. Black stubs, the two games carry their cover on the stub. One ticket per stop,
// the page dot under it stretches. 城市定向 and 城市大富翁 are TestFlight-only (`CheinCityGames.previewBuild`): an
// App Store build shows the mini-program's three tickets, numbered NO.01–NO.03.
// roam-continue (BRIEF-6): while 城市定向 or 城市大富翁 is paused in memory (`CheinPausedGame`), its small label reads
// 继续 / Continue (before its own line, which stays); a tap on the other game asks first (`CheinPausedGameSwitch`).

/// One ticket on the row.
struct RoamTicket: Identifiable, Equatable {
    enum Kind: String, CaseIterable {
        case roam, orienteering, monopoly, findTeam, myTeams
    }

    let kind: Kind
    /// `NO.01` …, counted over the tickets that are shown.
    let number: Int
    let title: CheinCopy
    let sub: CheinCopy?
    /// The small label while this ticket's game is paused (`继续` / `继续 · <sub>`); nil when it would start anew.
    let continuing: CheinCopy?
    /// The page id the ticket opens (`roam-start` as today; the two games straight into the game).
    let page: String
    /// UI-test identifiers; the three mini-program tickets keep the ones they had.
    let identifier: String

    var id: String { kind.rawValue }
    var numberText: String { String(format: "NO.%02d", number) }

    /// The small label shown now: 继续 while paused, else the ticket's own line.
    var shownSub: CheinCopy? { continuing ?? sub }

    init(kind: Kind, number: Int, title: CheinCopy, sub: CheinCopy?, page: String, identifier: String, continuing: CheinCopy? = nil) {
        self.kind = kind
        self.number = number
        self.title = title
        self.sub = sub
        self.page = page
        self.identifier = identifier
        self.continuing = continuing
    }
}

enum RoamTickets {
    /// The tickets in row order. `preview` is `CheinCopy`-free logic so the App Store / TestFlight split is testable.
    /// - Parameters:
    ///   - preview: `CheinCityGames.previewBuild` (TestFlight shows the two games).
    ///   - continuing: `tickets('continue')` — 开始漫游 reads 继续漫游 and resumes the walking map.
    ///   - teams: 附近 N 支队伍在组队 under 寻找组队 (MP `introTeamsLive`); 0 leaves the line out.
    ///   - routeCount: number of walking routes when known; nil leaves the 城市定向 line out.
    ///   - paused: `CheinPausedGame.shared.pageID`; the game ticket it belongs to says 继续 (`resume(page:kind:sub:paused:)`).
    static func list(preview: Bool, continuing: Bool = false, teams: Int = 0, routeCount: Int? = nil, paused: String? = nil) -> [RoamTicket] {
        var kinds: [RoamTicket.Kind] = [.roam]
        if preview { kinds += [.orienteering, .monopoly] }
        kinds += [.findTeam, .myTeams]
        return kinds.enumerated().map { index, kind in
            let base = makeTicket(kind, number: index + 1, preview: preview, continuing: continuing, teams: teams, routeCount: routeCount)
            return RoamTicket(
                kind: base.kind, number: base.number, title: base.title, sub: base.sub,
                page: base.page, identifier: base.identifier,
                continuing: resume(page: base.page, kind: kind, sub: base.sub, paused: paused))
        }
    }

    /// The paused-game label, pure so that it is testable without a view. Only the two game tickets can continue;
    /// `CheinGamePause.continues` decides (so `orient-world` continues 城市定向; 城市迷雾 continues neither ticket).
    /// The ticket's own line stays after it, as 关于 keeps 本地试玩 (owner 12-22).
    static func resume(page: String, kind: RoamTicket.Kind, sub: CheinCopy?, paused: String?) -> CheinCopy? {
        guard kind == .orienteering || kind == .monopoly, CheinGamePause.continues(page, paused: paused) else { return nil }
        let label = CheinGamePause.continueLabel
        guard let sub else { return label }
        return CheinCopy(zh: "\(label.zh) · \(sub.zh)", en: "\(label.en) · \(sub.en)")
    }

    private static func makeTicket(_ kind: RoamTicket.Kind, number: Int, preview: Bool, continuing: Bool, teams: Int, routeCount: Int?) -> RoamTicket {
        switch kind {
        case .roam:
            return RoamTicket(
                kind: kind, number: number,
                title: continuing ? CheinCopy(zh: "继续漫游", en: "Continue roaming") : CheinCopy(zh: "开始漫游", en: "Start roaming"),
                // 城市迷雾 is a TestFlight-only game; the App Store row is the mini-program's, with no second line.
                sub: preview ? CheinCopy(zh: "城市迷雾", en: "City Fog") : nil,
                page: "roam-start", identifier: "roam.startPin")
        case .orienteering:
            return RoamTicket(
                kind: kind, number: number,
                title: CheinCopy(zh: "城市定向", en: "City Orienteering"),
                sub: routeCount.map { CheinCopy(zh: "\($0) 条步行路线", en: $0 == 1 ? "1 walking route" : "\($0) walking routes") },
                page: "orienteering", identifier: "roam.orienteering")
        case .monopoly:
            return RoamTicket(
                kind: kind, number: number,
                title: CheinCopy(zh: "城市大富翁", en: "City Monopoly"),
                sub: CheinCopy(zh: "走到店门口就能买", en: "Walk to the door to buy"),
                page: "monopoly", identifier: "roam.monopoly")
        case .findTeam:
            return RoamTicket(
                kind: kind, number: number,
                title: CheinCopy(zh: "寻找组队", en: "Find a team"),
                sub: teams > 0 ? CheinCopy(zh: "附近 \(teams) 支队伍在组队", en: teams == 1 ? "1 team forming nearby" : "\(teams) teams forming nearby") : nil,
                page: "roam-nearby", identifier: "roam.map")
        case .myTeams:
            return RoamTicket(
                kind: kind, number: number,
                title: CheinCopy(zh: "我的队伍", en: "My teams"), sub: nil,
                page: "my-teams", identifier: "roam.teams")
        }
    }

    /// `card-map` / `card-teams` prototype states start the row on that ticket.
    static func focus(for state: String) -> RoamTicket.Kind? {
        switch state {
        case "card-map": return .findTeam
        case "card-teams": return .myTeams
        default: return nil
        }
    }
}

/// `.tks` + `.dots`: the horizontally paging ticket row.
struct RoamTicketRow: View {
    /// The roam root's shown state (`continue`, `teams-live`, `card-map`, `card-teams`, …).
    let state: String
    /// Live: the walk on this phone is not finished, so the first ticket says 继续漫游 (`roam-start` resumes it).
    var walkUnfinished = false
    /// Live: teams that recruit around the known area.
    var teams = 0
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var current: String?
    @State private var atEnd = false
    @State private var taps = 0
    /// roam-continue: the paused city game (its ticket says 继续) and the game tapped while another one is paused.
    @ObservedObject private var pausedGame = CheinPausedGame.shared
    @State private var openingGame: String?

    private var tickets: [RoamTicket] {
        #if DEBUG
        // Sample routes for previews / CheinHost only; a live build has no route count from the server, so the line is left out.
        let routes: Int? = L01Live.provider == nil ? 5 : nil
        #else
        let routes: Int? = nil
        #endif
        return RoamTickets.list(
            preview: CheinCityGames.previewBuild || Self.debugPreview,
            continuing: state == "continue" || walkUnfinished,
            teams: state == "teams-live" ? 2 : teams,
            routeCount: routes,
            paused: pausedGame.pageID
        )
    }

    /// Previews and CheinHost show the TestFlight row (state `app-store` shows the three-ticket row).
    @MainActor private static var debugPreview: Bool {
        #if DEBUG
        return L01Live.provider == nil
        #else
        return false
        #endif
    }

    private var shownTickets: [RoamTicket] {
        state == "app-store" ? RoamTickets.list(preview: false, continuing: false, paused: pausedGame.pageID) : tickets
    }

    private var selected: String {
        let list = shownTickets
        if atEnd, let last = list.last { return last.id }
        return current ?? list.first?.id ?? ""
    }

    var body: some View {
        let list = shownTickets
        VStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                if typeSize.isAccessibilitySize {
                    // Tickets grow to different heights there. A lazy row is only as tall as the tickets it has drawn,
                    // so a taller one further on would be cut.
                    HStack(alignment: .top, spacing: RoamTabTokens.ticketGap) { ticketButtons(list) }
                        .scrollTargetLayout()
                } else {
                    LazyHStack(alignment: .top, spacing: RoamTabTokens.ticketGap) { ticketButtons(list) }
                        .scrollTargetLayout()
                }
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $current)
            .modifier(RoamTicketEndWatch(atEnd: $atEnd))
            // The pane is as tall as the screen; a lazy row would take that height.
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 12)
            dots(list)
        }
        // The tabs' 44 pt target stands 13 pt under their line at the usual sizes (`margin:-13px 0`).
        .padding(.top, typeSize.isAccessibilitySize ? 0 : -RoamTabTokens.tabOverhang)
        .onAppear {
            applyFocus()
            // A paused game of another account is dropped before its ticket offers 继续.
            pausedGame.refresh()
        }
        .onChange(of: state) { _, _ in applyFocus() }
        .cheinHaptic(.light, trigger: taps)
        // A tap on the other game's ticket asks first (as 关于); today's call keeps the zoom from the card.
        .modifier(CheinPausedGameSwitch(opening: $openingGame, lang: lang) { session.open($0) })
    }

    /// `.u1-dots`: a page control 44 pt tall. A tap left / right of the lit dot goes one ticket back / on; VoiceOver
    /// adjusts it.
    private func dots(_ list: [RoamTicket]) -> some View {
        let at = list.firstIndex { $0.id == selected } ?? 0
        let litCenter = RoamTabTokens.dotsSide + CGFloat(at) * RoamTabTokens.dot * 2 + RoamTabTokens.dotOn / 2
        return HStack(spacing: RoamTabTokens.dot) {
            ForEach(list) { ticket in
                Capsule()
                    .fill(ticket.id == selected ? RoamTabTokens.ink : RoamTabTokens.dotOff)
                    .frame(width: ticket.id == selected ? RoamTabTokens.dotOn : RoamTabTokens.dot, height: RoamTabTokens.dot)
            }
        }
        // `.dots i{transition:width .3s cubic-bezier(.2,.9,.25,1.05)}`; Reduce Motion jumps.
        .animation(reduceMotion ? nil : CheinMotion.push, value: selected)
        .padding(.horizontal, RoamTabTokens.dotsSide)
        .frame(height: CheinHit.minimum)
        .contentShape(Rectangle())
        .onTapGesture { point in move(list, by: point.x < litCenter ? -1 : 1) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "票根", en: "Tickets").text(lang)))
        .accessibilityValue(Text(CheinCopy(zh: "第 \(at + 1) 张，共 \(list.count) 张", en: "Ticket \(at + 1) of \(list.count)").text(lang)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(list, by: 1)
            case .decrement: move(list, by: -1)
            @unknown default: break
            }
        }
        // `margin:-7px auto -17px`.
        .padding(.top, -7)
        .padding(.bottom, -17)
    }

    /// The index of the ticket a page-control step lands on; nil at the ends of the row.
    static func stop(from index: Int, by delta: Int, count: Int) -> Int? {
        let next = min(max(index + delta, 0), count - 1)
        return count > 0 && next != index ? next : nil
    }

    private func move(_ list: [RoamTicket], by delta: Int) {
        let at = list.firstIndex { $0.id == selected } ?? 0
        guard let next = Self.stop(from: at, by: delta, count: list.count) else { return }
        taps += 1
        let target = list[next].id
        guard current == target else {
            withAnimation(reduceMotion ? nil : CheinMotion.push) { current = target }
            return
        }
        // At the end of the row the leading ticket can be the one before the last already: name it anew to scroll to it.
        current = nil
        DispatchQueue.main.async {
            withAnimation(reduceMotion ? nil : CheinMotion.push) { current = target }
        }
    }

    private func ticketButtons(_ list: [RoamTicket]) -> some View {
        ForEach(list) { ticket in
            Button { open(ticket) } label: { RoamTicketCard(ticket: ticket) }
                .buttonStyle(L01PressStyle())
                .accessibilityIdentifier(ticket.identifier)
                .accessibilityLabel(Text(label(ticket)))
                .accessibilityHint(Text(CheinCopy(zh: "第 \(ticket.number) 张，共 \(list.count) 张", en: "Ticket \(ticket.number) of \(list.count)").text(lang)))
                .id(ticket.id)
        }
    }

    private func applyFocus() {
        guard let focus = RoamTickets.focus(for: state) else { return }
        current = focus.rawValue
    }

    private func label(_ ticket: RoamTicket) -> String {
        var text = ticket.title.text(lang)
        // While paused this is 继续 (· its own line), so VoiceOver says it in both languages.
        if let sub = ticket.shownSub { text += "，" + sub.text(lang) }
        return text
    }

    private func open(_ ticket: RoamTicket) {
        taps += 1
        if ticket.kind == .roam && state == "continue" {
            // `tickets('continue')`: 继续漫游 resumes the walking map.
            session.setState("roam", "map")
        } else if ticket.kind == .orienteering || ticket.kind == .monopoly {
            // CheinPausedGameSwitch opens it at once when nothing would end, else after 打开.
            openingGame = ticket.page
        } else {
            session.open(ticket.page)
        }
    }
}

/// At the end of the row the last dot lights (the design's scroll handler); iOS 17 follows the leading ticket only.
private struct RoamTicketEndWatch: ViewModifier {
    @Binding var atEnd: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, macOS 15, *) {
            content.onScrollGeometryChange(for: Bool.self) { geo in
                geo.contentSize.width > geo.containerSize.width
                    && geo.contentOffset.x >= geo.contentSize.width - geo.containerSize.width - 4
            } action: { _, end in
                atEnd = end
            }
        } else {
            content
        }
    }
}

/// A ticket is never wider than the row's own room: 288 pt on a 320 pt screen, where the end of a line was off the screen.
private struct RoamTicketWidth: ViewModifier {
    let most: CGFloat

    func body(content: Content) -> some View {
        content.containerRelativeFrame(.horizontal) { room, _ in min(room, most) }
    }
}

/// `.tk`: white ticket, 92 pt stub, dashed tear, two notches where the stub meets the body.
struct RoamTicketCard: View {
    let ticket: RoamTicket
    @Environment(\.cheinLang) private var lang
    /// `TK.route` 34 px.
    @ScaledMetric(relativeTo: .title2) private var routeGlyph: CGFloat = 34
    @Environment(\.dynamicTypeSize) private var typeSize

    /// At the accessibility sizes the ticket is wider and its words stop at the second of them: "Orienteering" fits
    /// beside the stub then.
    private var width: CGFloat { typeSize.isAccessibilitySize ? 320 : RoamTabTokens.ticketWidth }

    private var cover: String? {
        switch ticket.kind {
        case .orienteering: return "gameplay/cover-9914601.jpg"
        case .monopoly: return "roam-journey/ui1/monopoly-art.jpg"
        default: return nil
        }
    }

    private var symbol: String {
        switch ticket.kind {
        case .findTeam: return "map"
        default: return "person.2"
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            stub
            details
        }
        .modifier(RoamTicketWidth(most: width))
        .frame(minHeight: RoamTabTokens.ticketHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background(RoamTabTokens.ink)
        .overlay(alignment: .leading) {
            // `.tk .te`: 2 pt dashed tear, 9 pt in from top and bottom.
            RoamTicketTear()
                .stroke(RoamTabTokens.tear, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                .frame(width: 2)
                .padding(.vertical, RoamTabTokens.tearInset)
                .offset(x: RoamTabTokens.stubWidth)
                .accessibilityHidden(true)
        }
        .clipShape(RoamTicketShape(), style: FillStyle(eoFill: true))
        .contentShape(RoamTicketShape())
    }

    private var stub: some View {
        ZStack(alignment: .bottomLeading) {
            RoamTabTokens.stub
            if let cover {
                CheinPicture(cover)
            } else if ticket.kind == .roam {
                let side = min(routeGlyph, 60)
                RoamRouteGlyph()
                    .stroke(RoamTabTokens.ink, style: StrokeStyle(lineWidth: side * 3 / 52, lineCap: .round, lineJoin: .round))
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: symbol)
                    .font(.chein(.title2, weight: .regular))
                    .foregroundStyle(RoamTabTokens.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
            Text(verbatim: ticket.numberText)
                .font(.chein(.caption, weight: .bold))
                .tracking(0.4)
                .foregroundStyle(RoamTabTokens.ink)
                .shadow(color: RoamTabTokens.ground.opacity(0.7), radius: 1.5, y: 1)
                // The number stands in the 92 pt stub; larger it is cut there.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .padding(.leading, 9)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
        }
        .frame(width: RoamTabTokens.stubWidth)
        .frame(maxHeight: .infinity)
        .clipped()
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 2) {
            L01Text(ticket.title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(RoamTabTokens.ticketInk)
            if ticket.kind == .orienteering || ticket.kind == .monopoly {
                gameLine
            } else if let sub = ticket.sub {
                L01Text(sub)
                    .font(.chein(.caption))
                    .foregroundStyle(RoamTabTokens.ticketMute)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A game ticket with its own line lays out both lines (own line and 继续 · own line) on top of each other and
    /// shows one, so the ticket keeps its height when the game pauses or ends, at every Dynamic Type size. Without its
    /// own line no empty line is reserved (owner, #753): 继续 shows only while paused; the 86 pt minimum holds the
    /// height at normal sizes, at the largest sizes the row may grow by that one line. Same font and grey.
    @ViewBuilder private var gameLine: some View {
        let paused = ticket.continuing != nil
        Group {
            if let sub = ticket.sub {
                let resume = ticket.continuing ?? RoamTickets.resume(page: ticket.page, kind: ticket.kind, sub: sub, paused: ticket.page)
                ZStack(alignment: .topLeading) {
                    L01Text(sub)
                        .opacity(paused ? 0 : 1)
                        .accessibilityHidden(paused)
                    if let resume {
                        L01Text(resume)
                            .opacity(paused ? 1 : 0)
                            .accessibilityHidden(!paused)
                    }
                }
            } else if let resume = ticket.continuing {
                L01Text(resume)
            }
        }
        .font(.chein(.caption))
        .foregroundStyle(RoamTabTokens.ticketMute)
    }
}

/// `TK.route` (52-unit box): a ring bottom left and one top right, joined by an S path.
struct RoamRouteGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let k = min(rect.width, rect.height) / 52
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * k, y: rect.minY + y * k) }
        var path = Path()
        path.addEllipse(in: CGRect(x: rect.minX + 8.5 * k, y: rect.minY + 34.5 * k, width: 9 * k, height: 9 * k))
        path.addEllipse(in: CGRect(x: rect.minX + 34.5 * k, y: rect.minY + 8.5 * k, width: 9 * k, height: 9 * k))
        path.move(to: pt(17.5, 39))
        path.addLine(to: pt(32, 39))
        path.addArc(center: pt(32, 33), radius: 6 * k, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        path.addLine(to: pt(20, 27))
        path.addArc(center: pt(20, 21), radius: 6 * k, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: pt(34.5, 15))
        return path
    }
}

/// Rounded ticket with the two half-circle notches cut where the tear is (even-odd fill).
struct RoamTicketShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path(roundedRect: rect, cornerRadius: RoamTabTokens.ticketRadius, style: .continuous)
        let r = RoamTabTokens.notchSize / 2
        let x = RoamTabTokens.stubWidth
        path.addEllipse(in: CGRect(x: x - r, y: rect.minY - r, width: r * 2, height: r * 2))
        path.addEllipse(in: CGRect(x: x - r, y: rect.maxY - r, width: r * 2, height: r * 2))
        return path
    }
}

private struct RoamTicketTear: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

/// `.rtab`: 开始漫游 / 漫游护照 as text tabs (selected white, the other grey), 16 pt apart. Buttons with the
/// selected trait, a selection haptic on change.
struct RoamTabSwitch: View {
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private let titles = [CheinCopy(zh: "开始漫游", en: "Start roaming"), CheinCopy(zh: "漫游护照", en: "Roam passport")]

    var body: some View {
        // Side by side the largest text breaks inside its words.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(titles.indices, id: \.self) { i in
                Button {
                    index = i
                } label: {
                    L01Text(titles[i])
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(index == i ? RoamTabTokens.ink : RoamTabTokens.mute)
                        .padding(.trailing, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01HomeFadeStyle())
                .accessibilityAddTraits(index == i ? [.isSelected, .isButton] : .isButton)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: index)
    }
}

/// A1 ground: the dark city map under `linear-gradient(180deg,#000 0,#000 30%,rgba(0,0,0,.25) 46%,
/// rgba(0,0,0,.25) 56%,#000 78%)`, my-location dot at 372 pt. 漫游护照 is plain black (the map fades out).
struct RoamTabBackdrop: View {
    let showMap: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack(alignment: .top) {
            RoamTabTokens.ground
            if showMap {
                CheinPicture("gameplay/map-9914601-dark.jpg")
                    .opacity(reduceTransparency ? 0.5 : 1)
                LinearGradient(
                    stops: [
                        .init(color: RoamTabTokens.ground, location: 0),
                        .init(color: RoamTabTokens.ground, location: 0.30),
                        .init(color: RoamTabTokens.ground.opacity(0.25), location: 0.46),
                        .init(color: RoamTabTokens.ground.opacity(0.25), location: 0.56),
                        .init(color: RoamTabTokens.ground, location: 0.78)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                // `.me`: white 16 dot, 3.5 black ring, 2 white ring, 16 pt soft halo.
                ZStack {
                    Circle().fill(RoamTabTokens.halo)
                        .frame(width: RoamTabTokens.meDot + 32, height: RoamTabTokens.meDot + 32)
                    Circle().fill(RoamTabTokens.ink)
                        .frame(width: RoamTabTokens.meDot + 4, height: RoamTabTokens.meDot + 4)
                    Circle().fill(RoamTabTokens.ground)
                        .frame(width: RoamTabTokens.meDot, height: RoamTabTokens.meDot)
                    Circle().fill(RoamTabTokens.ink)
                        .frame(width: RoamTabTokens.meDot - 7, height: RoamTabTokens.meDot - 7)
                }
                .padding(.top, RoamTabTokens.meTop - (RoamTabTokens.meDot + 32) / 2)
                .transition(.opacity)
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("漫游 · 票根 · TestFlight") {
    RoamTicketRow(state: "normal")
        .environmentObject(L01Session())
        .background(RoamTabTokens.ground)
        .preferredColorScheme(.dark)
}

#Preview("漫游 · 票根 · App Store") {
    RoamTicketRow(state: "app-store")
        .environmentObject(L01Session())
        .background(RoamTabTokens.ground)
        .preferredColorScheme(.dark)
}
#endif
