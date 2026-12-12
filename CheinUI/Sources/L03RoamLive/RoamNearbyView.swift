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

    var body: some View {
        ZStack(alignment: .top) {
            L03Map(
                lit: L03Data.litLive,
                pins: ["p1", "p2", "p6"].map(L03Data.poi),
                dot: shown == "no-permission" ? nil : L03Data.nearbyDot,
                teams: (shown == "normal" || shown == "list") ? L03Data.teams : [],
                onPin: { sheet = .pin($0.id) },
                onTeam: { sheet = .team($0.id) }
            )
            .ignoresSafeArea()
            VStack(spacing: CheinSpace.cardGap) {
                chips
                if shown == "no-permission" {
                    L03Banner(text: L03Text.needNearby.text(lang), actionTitle: L03Text.turnOn.text(lang)) {
                        chrome.ask(L03Dialog(title: L03Text.allowTitle, message: nil, confirm: L03Text.allow, destructive: false) {
                            mode = "normal"
                            chrome.say(L03Text.locationOn, lang)
                        })
                    }
                }
                Spacer()
                panel
            }
            .padding(.top, L03Measure.hudDrop)
            side
        }
        .background(CheinColor.surface.ignoresSafeArea())
        .l03HideBar()
        .l03HideSystemBack()
        .sheet(item: $sheet) { item in
            sheetBody(item).l03DetentLarge(false)
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L03Measure.tight) {
                CheinChip(L03Text.all.text(lang), isOn: filter == 0) { filter = 0 }
                CheinChip(L03Text.themeTeams.text(lang), isOn: filter == 1) { filter = 1 }
                CheinChip(L03Text.placeGame.text(lang), isOn: filter == 2) { filter = 2 }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var side: some View {
        VStack {
            HStack {
                if !isRoot { CheinBackButton { chrome.pop() } }
                Spacer()
                L03GlassButton(symbol: "plus", label: L03Text.startTeam.text(lang)) { chrome.go("team-create") }
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer()
            HStack {
                Spacer()
                VStack(spacing: CheinSpace.cardGap) {
                    L03GlassButton(symbol: "location", label: L03Text.radius.text(lang)) { sheet = .range }
                    L03GlassButton(symbol: "map", label: L03Text.mapStyle.text(lang)) { sheet = .style }
                    L03GlassButton(symbol: "person.2", label: L03Text.myTeams.text(lang), badge: "2") { chrome.go("my-teams") }
                }
                .padding(.trailing, CheinSpace.side)
            }
        }
        .padding(.top, CheinSpace.side)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button {
                mode = expanded ? "normal" : "list"
            } label: {
                Text(expanded ? L03Text.pullDown.text(lang) : L03Text.swipeUp.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            panelBody
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: expanded ? .infinity : CheinSpace.rowHeight * 4, alignment: .top)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    @ViewBuilder private var panelBody: some View {
        switch shown {
        case "loading":
            L03Skeleton(rows: 3)
        case "empty":
            L03StateBox(symbol: "person.2", title: L03Text.noNodes.text(lang), detail: L03Text.noNodesSub.text(lang), actionTitle: L03Text.startTeam.text(lang)) {
                chrome.go("team-create")
            }
        case "error":
            L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.nearbyFail.text(lang), detail: L03Text.network.text(lang), actionTitle: L03Text.retry.text(lang)) {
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
                Button { chrome.go("poi-detail") } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "mappin")
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                            .foregroundStyle(CheinColor.textPrimary)
                        VStack(alignment: .leading) {
                            Text(L03Data.poi("p1").name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            Text(L03Text.placeLine.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        L03Tag(text: L03Text.placeGame.text(lang))
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
            if filter == 0 {
                Button { chrome.go("activity-detail") } label: {
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "ticket")
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.warning, in: Circle())
                            .foregroundStyle(CheinColor.primaryText)
                        VStack(alignment: .leading) {
                            Text(L03Text.nightWalk.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                            Text(L03Text.readonly.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func teamRow(_ team: L03Team) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Text("\(team.faces)")
                .font(.chein(.body, weight: .bold))
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                .background(CheinColor.accent, in: CheinRadius.continuous(CheinRadius.s))
                .foregroundStyle(CheinColor.primaryText)
            VStack(alignment: .leading) {
                Text(team.name.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).fixedSize(horizontal: false, vertical: true)
                Text(team.sub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: L03Measure.tight)
            L03Tag(text: L03Text.themeTeam.text(lang))
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .contentShape(Rectangle())
    }

    @ViewBuilder private func sheetBody(_ item: NearbySheet) -> some View {
        switch item {
        case .pin(let id):
            L03SpotSheet(poi: L03Data.poi(id))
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
                Text(team.sub.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                Text(team.blurb.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                HStack(spacing: CheinSpace.cardGap) {
                    CheinButton(L03Text.more.text(lang), kind: .secondary) {
                        chrome.showMenu(L03Menu(title: L03Text.more, items: [
                            .init(title: L03Text.reportTeam, destructive: false) { sheet = nil; chrome.go("report") },
                            .init(title: L03Text.copyPlace, destructive: false) { chrome.say(L03Text.copied, lang) }
                        ]))
                    }
                    CheinButton(L03Text.join.text(lang), enabled: !joining) {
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
                    chrome.go("team-detail")
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private func pickSheet(_ title: String, options: [CheinCopy], selected: Int, choose: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03SheetHeader(title: title) { sheet = nil }
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                Button {
                    choose(index)
                } label: {
                    HStack {
                        Text(option.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                        Spacer()
                        if selected == index {
                            Image(systemName: "checkmark").foregroundStyle(CheinColor.success)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(.plain)
            }
            CheinButton(L03Text.done.text(lang)) { sheet = nil }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}
