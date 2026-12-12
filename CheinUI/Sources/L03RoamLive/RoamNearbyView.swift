import SwiftUI
import CheinDesign

enum NearbySheet: Identifiable {
    case team(String), range, style, pin(String)
    var id: String {
        switch self {
        case .team(let id): "team-\(id)"
        case .range: "range"
        case .style: "style"
        case .pin(let id): "pin-\(id)"
        }
    }
}

struct RoamNearbyPage: View {
    var state: String
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var mode: String?
    @State private var filter = 0
    @State private var range = 1
    @State private var style = 0
    @State private var sheet: NearbySheet?
    @State private var joining = false

    private var shown: String { mode ?? state }
    private var expanded: Bool { shown == "list" }
    private var showTeams: Bool { shown == "normal" || shown == "list" }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                L03Map(
                    lit: L03Data.litLive,
                    pins: ["p1", "p2", "p6"].map(L03Data.poi),
                    dot: shown == "no-permission" ? nil : L03Data.nearbyDot,
                    teams: showTeams ? L03Data.teams : [],
                    onPin: { sheet = .pin($0.id) },
                    onTeam: { sheet = .team($0.id) }
                )
                .ignoresSafeArea()
                VStack(spacing: CheinSpace.cardGap) {
                    Color.clear.frame(height: L03Measure.hudDrop)
                    chips
                    if shown == "no-permission" {
                        L03Banner(text: L03Text.needNearby.text(lang), actionTitle: L03Text.turnOn.text(lang)) {
                            chrome.ask(L03Dialog(title: L03Text.allowTitle, message: nil, confirm: L03Text.allow, destructive: false) {
                                mode = "normal"
                                chrome.say(L03Text.locationOn, lang)
                            })
                        }
                    }
                    Spacer(minLength: 0)
                    panel
                        .frame(maxHeight: geo.size.height * (expanded ? 0.62 : 0.40), alignment: .top)
                }
                navBar
                sideButtons
            }
        }
        .background(CheinColor.surface.ignoresSafeArea())
        .l03HideBar()
        .l03HideSystemBack()
        .sheet(item: $sheet) { item in
            sheetBody(item).l03DetentLarge(item.id.hasPrefix("team"))
        }
        .cheinHaptic(.selection, trigger: filter)
    }

    private var navBar: some View {
        ZStack {
            Text(L03Text.nearbyGames.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l03Fit()
                .padding(.horizontal, CheinSpace.rowHeight + CheinSpace.side)
            HStack {
                if !isRoot { CheinBackButton { chrome.pop() } }
                Spacer()
                L03GlassButton(symbol: "plus", label: L03Text.startTeam.text(lang)) {
                    chrome.go(CheinLink.to("team-create"))
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L03Measure.tight) {
                chip(L03Text.all.text(lang), index: 0)
                chip(L03Text.themeTeams.text(lang), index: 1)
                chip(L03Text.placeGame.text(lang), index: 2)
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func chip(_ title: String, index: Int) -> some View {
        Button { filter = index } label: {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(filter == index ? CheinColor.primaryText : CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l03Fit()
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(filter == index ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var sideButtons: some View {
        VStack {
            HStack {
                Spacer()
                VStack(spacing: CheinSpace.cardGap) {
                    L03GlassButton(symbol: "location", label: L03Text.radius.text(lang)) { sheet = .range }
                    L03GlassButton(symbol: "map", label: L03Text.mapStyle.text(lang)) { sheet = .style }
                    L03GlassButton(symbol: "person.2", label: L03Text.myTeams.text(lang), badge: "2") {
                        chrome.go(CheinLink.to("my-teams"))
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, L03Measure.railDrop)
            Spacer()
        }
        .padding(.top, CheinSpace.side)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button {
                mode = expanded ? "normal" : "list"
            } label: {
                VStack(spacing: L03Measure.tight) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.sectionTop, height: L03Measure.tight / 2)
                    Text(expanded ? L03Text.pullDown.text(lang) : L03Text.swipeUp.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .l03Fit()
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            ScrollView {
                panelBody
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinRadius.s)
        .padding(.bottom, CheinSpace.side)
    }

    @ViewBuilder private var panelBody: some View {
        switch shown {
        case "loading":
            L03Skeleton(rows: 3)
        case "empty":
            L03StateBox(symbol: "person.2", title: L03Text.noNodes.text(lang), detail: L03Text.noNodesSub.text(lang), actionTitle: L03Text.startTeam.text(lang)) {
                chrome.go(CheinLink.to("team-create"))
            }
        case "error":
            L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.nearbyFail.text(lang), actionTitle: L03Text.retry.text(lang)) {
                mode = "normal"
            }
        case "denied":
            L03StateBox(symbol: "lock", title: L03Text.cantView.text(lang), actionTitle: L03Text.back.text(lang)) {
                chrome.pop()
            }
        default:
            list
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if filter != 2 {
                ForEach(L03Data.teams) { team in
                    Button { sheet = .team(team.id) } label: { teamRow(team) }
                        .buttonStyle(.plain)
                }
            }
            if filter != 1 {
                Button { chrome.go(CheinLink.to("poi-detail")) } label: {
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        L03HexBadge(symbol: "mappin")
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(L03Data.poi("p1").name.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Text(L03Text.placeLine.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l03Fit()
                        }
                        Spacer(minLength: L03Measure.tight)
                        L03Tag(text: L03Text.placeGame.text(lang))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
            if filter == 0 {
                Button { chrome.go(CheinLink.to("activity-detail")) } label: {
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        L03HexBadge(symbol: "ticket", gold: true)
                        VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                            Text(L03Text.nightWalk.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Text(L03Text.readonly.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .l03Fit()
                        }
                        Spacer(minLength: L03Measure.tight)
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func teamRow(_ team: L03Team) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            CheinRadius.continuous(CheinRadius.s)
                .fill(team.id == "tm1" ? CheinColor.accent.opacity(0.45) : CheinColor.warning.opacity(0.45))
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .overlay {
                    Text("\(team.faces)")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            VStack(alignment: .leading, spacing: L03Measure.tight / 2) {
                Text(team.name.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(team.sub.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            Spacer(minLength: L03Measure.tight)
            Text(L03Text.themeTeam.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .l03Fit()
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.accent, in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func sheetBody(_ item: NearbySheet) -> some View {
        switch item {
        case .pin(let id):
            L03RoamPinSheet(poi: L03Data.poi(id)) { sheet = nil }
        case .team(let id):
            teamSheet(L03Data.teams.first { $0.id == id } ?? L03Data.teams[0])
        case .range:
            pickSheet(L03Text.radius.text(lang), options: L03Data.ranges, selected: range) { index in
                range = index
                chrome.say(L03Text.radiusPrefix.text(lang) + L03Data.ranges[index].text(lang))
            }
        case .style:
            pickSheet(L03Text.mapStyle.text(lang), options: L03Data.styles, selected: style) { index in
                style = index
                chrome.say(L03Text.stylePrefix.text(lang) + L03Data.styles[index].text(lang))
            }
        }
    }

    private func teamSheet(_ team: L03Team) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03SheetHeader(title: team.name.text(lang)) { sheet = nil }
                HStack(spacing: -CheinRadius.s) {
                    ForEach(0..<team.faces, id: \.self) { index in
                        Text(face(index))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.primaryFill, in: Circle())
                            .overlay(Circle().stroke(CheinColor.ground, lineWidth: L03Measure.tight / 4))
                    }
                }
                Text(team.sub.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                Text(team.blurb.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    CheinButton(L03Text.more.text(lang), kind: .secondary) {
                        chrome.showMenu(L03Menu(title: nil, items: [
                            .init(title: L03Text.reportTeam, destructive: false) {
                                sheet = nil
                                chrome.go(CheinLink.to("report"))
                            },
                            .init(title: L03Text.copyPlace, destructive: false) {
                                chrome.say(L03Text.copied, lang)
                            }
                        ]))
                    }
                    CheinButton(joining ? L03Text.processing.text(lang) : L03Text.join.text(lang), enabled: !joining) {
                        joining = true
                        Task {
                            try? await Task.sleep(for: .milliseconds(600))
                            joining = false
                            chrome.say(L03Text.joined, lang)
                        }
                    }
                }
                CheinButton(L03Text.viewTeam.text(lang), kind: .secondary) {
                    sheet = nil
                    chrome.go(CheinLink.to("team-detail"))
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func face(_ index: Int) -> String {
        let marks = L03Data.runners.map(\.mark)
        return marks.indices.contains(index) ? marks[index] : "\(index + 1)"
    }

    private func pickSheet(_ title: String, options: [CheinCopy], selected: Int, choose: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: title) { sheet = nil }
            VStack(spacing: 0) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    Button {
                        choose(index)
                    } label: {
                        HStack {
                            Text(option.text(lang))
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .l03Fit()
                            Spacer(minLength: L03Measure.tight)
                            Image(systemName: "checkmark")
                                .foregroundStyle(CheinColor.accent)
                                .opacity(selected == index ? 1 : 0)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            CheinButton(L03Text.done.text(lang)) { sheet = nil }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}
