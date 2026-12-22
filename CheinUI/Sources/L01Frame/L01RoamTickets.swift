import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// ui-1 roam-tab · A1 (design/ui1-1222 `ui1-roam/index.html`, `.tks` / `.tk` / `.dots`): the mini-program's
// perforated ticket row on 开始漫游. Black stubs, the two games carry their cover on the stub. One ticket per stop,
// the page dot under it stretches. 城市定向 and 城市大富翁 are TestFlight-only (`CheinCityGames.previewBuild`): an
// App Store build shows the mini-program's three tickets, numbered NO.01–NO.03.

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
    /// The page id the ticket opens (`roam-start` as today; the two games straight into the game).
    let page: String
    /// UI-test identifiers; the three mini-program tickets keep the ones they had.
    let identifier: String

    var id: String { kind.rawValue }
    var numberText: String { String(format: "NO.%02d", number) }
}

enum RoamTickets {
    /// The tickets in row order. `preview` is `CheinCopy`-free logic so the App Store / TestFlight split is testable.
    /// - Parameters:
    ///   - preview: `CheinCityGames.previewBuild` (TestFlight shows the two games).
    ///   - continuing: `tickets('continue')` — 开始漫游 reads 继续漫游 and resumes the walking map.
    ///   - teamsLive: `tickets('teams-live')` — 附近 N 支队伍在组队 under 寻找组队 (prototype state only).
    ///   - routeCount: number of walking routes when known; nil leaves the 城市定向 line out.
    static func list(preview: Bool, continuing: Bool = false, teamsLive: Bool = false, routeCount: Int? = nil) -> [RoamTicket] {
        var kinds: [RoamTicket.Kind] = [.roam]
        if preview { kinds += [.orienteering, .monopoly] }
        kinds += [.findTeam, .myTeams]
        return kinds.enumerated().map { index, kind in
            switch kind {
            case .roam:
                return RoamTicket(
                    kind: kind, number: index + 1,
                    title: continuing ? CheinCopy(zh: "继续漫游", en: "Continue roaming") : CheinCopy(zh: "开始漫游", en: "Start roaming"),
                    // 城市迷雾 is a TestFlight-only game; the App Store row is the mini-program's, with no second line.
                    sub: preview ? CheinCopy(zh: "城市迷雾", en: "City Mist") : nil,
                    page: "roam-start", identifier: "roam.startPin")
            case .orienteering:
                return RoamTicket(
                    kind: kind, number: index + 1,
                    title: CheinCopy(zh: "城市定向", en: "City Orienteering"),
                    sub: routeCount.map { CheinCopy(zh: "\($0) 条步行路线", en: $0 == 1 ? "1 walking route" : "\($0) walking routes") },
                    page: "orienteering", identifier: "roam.orienteering")
            case .monopoly:
                return RoamTicket(
                    kind: kind, number: index + 1,
                    title: CheinCopy(zh: "城市大富翁", en: "City Monopoly"),
                    sub: CheinCopy(zh: "走到店门口就能买", en: "Walk to the door to buy"),
                    page: "monopoly", identifier: "roam.monopoly")
            case .findTeam:
                return RoamTicket(
                    kind: kind, number: index + 1,
                    title: CheinCopy(zh: "寻找组队", en: "Find a team"),
                    sub: teamsLive ? CheinCopy(zh: "附近 2 支队伍在组队", en: "2 teams forming nearby") : nil,
                    page: "roam-nearby", identifier: "roam.map")
            case .myTeams:
                return RoamTicket(
                    kind: kind, number: index + 1,
                    title: CheinCopy(zh: "我的队伍", en: "My teams"), sub: nil,
                    page: "my-teams", identifier: "roam.teams")
            }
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
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current: String?
    @State private var atEnd = false
    @State private var taps = 0

    private var tickets: [RoamTicket] {
        #if DEBUG
        // Sample routes for previews / CheinHost only; a live build has no route count from the server, so the line is left out.
        let routes: Int? = L01Live.provider == nil ? 5 : nil
        #else
        let routes: Int? = nil
        #endif
        return RoamTickets.list(
            preview: CheinCityGames.previewBuild || Self.debugPreview,
            continuing: state == "continue",
            teamsLive: state == "teams-live",
            routeCount: routes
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
        state == "app-store" ? RoamTickets.list(preview: false, continuing: false) : tickets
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
                LazyHStack(alignment: .top, spacing: RoamTabTokens.ticketGap) {
                    ForEach(list) { ticket in
                        Button { open(ticket) } label: { RoamTicketCard(ticket: ticket) }
                            .buttonStyle(L01PressStyle())
                            .accessibilityIdentifier(ticket.identifier)
                            .accessibilityLabel(Text(label(ticket)))
                            .accessibilityHint(Text(CheinCopy(zh: "第 \(ticket.number) 张，共 \(list.count) 张", en: "Ticket \(ticket.number) of \(list.count)").text(lang)))
                            .id(ticket.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $current)
            .modifier(RoamTicketEndWatch(atEnd: $atEnd))
            .padding(.top, 12)
            HStack(spacing: RoamTabTokens.dot) {
                ForEach(list) { ticket in
                    Capsule()
                        .fill(ticket.id == selected ? RoamTabTokens.ink : RoamTabTokens.dotOff)
                        .frame(width: ticket.id == selected ? RoamTabTokens.dotOn : RoamTabTokens.dot, height: RoamTabTokens.dot)
                }
            }
            // `.dots i{transition:width .3s cubic-bezier(.2,.9,.25,1.05)}`; Reduce Motion jumps.
            .animation(reduceMotion ? nil : CheinMotion.push, value: selected)
            .padding(.top, 10)
            .accessibilityHidden(true)
        }
        .onAppear { applyFocus() }
        .onChange(of: state) { _, _ in applyFocus() }
        .cheinHaptic(.light, trigger: taps)
    }

    private func applyFocus() {
        guard let focus = RoamTickets.focus(for: state) else { return }
        current = focus.rawValue
    }

    private func label(_ ticket: RoamTicket) -> String {
        var text = ticket.title.text(lang)
        if let sub = ticket.sub { text += "，" + sub.text(lang) }
        return text
    }

    private func open(_ ticket: RoamTicket) {
        taps += 1
        if ticket.kind == .roam && state == "continue" {
            // `tickets('continue')`: 继续漫游 resumes the walking map.
            session.setState("roam", "map")
        } else {
            session.open(ticket.page, fromCard: ticket.kind == .orienteering || ticket.kind == .monopoly)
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

/// `.tk`: white ticket, 92 pt stub, dashed tear, two notches where the stub meets the body.
struct RoamTicketCard: View {
    let ticket: RoamTicket
    @Environment(\.cheinLang) private var lang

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
        case .myTeams: return "person.2"
        default: return "point.topleft.down.to.point.bottomright.curvepath"
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            stub
            details
        }
        .frame(width: RoamTabTokens.ticketWidth)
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
            } else {
                Image(systemName: symbol)
                    .font(.chein(.title2, weight: .regular))
                    .foregroundStyle(RoamTabTokens.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
            Text(verbatim: ticket.numberText)
                .font(.caption2.weight(.bold))
                .tracking(0.4)
                .foregroundStyle(RoamTabTokens.ink)
                .shadow(color: RoamTabTokens.ground.opacity(0.7), radius: 1.5, y: 1)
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
            if let sub = ticket.sub {
                L01Text(sub)
                    .font(.chein(.caption))
                    .foregroundStyle(RoamTabTokens.ticketMute)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private let titles = [CheinCopy(zh: "开始漫游", en: "Start roaming"), CheinCopy(zh: "漫游护照", en: "Roam Passport")]

    var body: some View {
        HStack(spacing: 0) {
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
            Spacer(minLength: 0)
        }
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
