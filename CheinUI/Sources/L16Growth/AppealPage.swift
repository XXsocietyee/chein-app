import SwiftUI
import CheinDesign

struct AppealPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var showRep = false
    @State private var repClose = 0
    @State private var repTaps = 0
    /// Live appeals (L16GrowthData); nil keeps the prototype sample.
    @State private var liveItems: [L16AppealItem]?
    @State private var liveRestricted: Bool?
    @State private var liveTick = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var restricted: Bool { liveRestricted ?? (phase == "restricted") }
    /// Live: false until the server has said 正常 or 受限 (and when that read failed): the page then names neither.
    private var knowsReputation: Bool { L16Live.data == nil || liveRestricted != nil }
    private var items: [L16AppealItem] { liveItems ?? (L16Live.data != nil ? [] : L16Library.appeals) }

    /// `refreshing`: pull to refresh, which keeps the shown content while reading and after a failed read.
    private func loadLive(refreshing: Bool = false) async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { liveRestricted = nil; phase = "signed-out"; return }
        if !refreshing { phase = "loading" }
        let result = await data.appeals()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            liveItems = value.items.map(L16LiveMap.appeal)
            liveRestricted = value.restricted
            phase = value.items.isEmpty ? "empty" : (value.restricted == true ? "restricted" : "normal")
        case .empty:
            liveItems = []
            phase = "empty"
        case .failed(let message):
            if refreshing, L16Network.keepsPage(message) {
                bus.say(L16Network.refreshFailed, lang: lang)
                return
            }
            if !L16Network.keepsPage(message) { liveRestricted = nil }
            phase = message == "signed-out" || message == "not-open" ? message : "error"
        case .loading:
            break
        }
    }

    var body: some View {
        L16Page(title: CheinCopy(zh: "我的申诉", en: "My appeals"), trail: { EmptyView() }) {
            if phase == "signed-out" {
                L16ComplStateBox(symbol: "person", title: CheinCopy(zh: "登录后查看申诉", en: "Sign in to view appeals"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) {
                    bus.push(CheinLink.to("login"), lang: lang)
                }
            } else {
                L16Arrive(index: 0) { reputation }
                switch phase {
                case "loading":
                    L16ComplSkeleton(kind: .list)
                case "not-open":
                    CheinUnavailable()
                case "error":
                    L16ComplStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "申诉记录加载失败", en: "Couldn’t load appeal records"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                        if L16Live.data != nil, state == "normal" { liveTick += 1 } else { phase = "normal" }
                    }
                case "empty":
                    L16ComplStateBox(symbol: "exclamationmark.shield", title: CheinCopy(zh: "还没有申诉记录", en: "No appeal records yet"))
                case "normal", "restricted":
                    L16ComplTabs(titles: [
                        CheinCopy(zh: "全部", en: "All"),
                        CheinCopy(zh: "处理中", en: "In progress"),
                        CheinCopy(zh: "已有结论", en: "Decided"),
                    ], index: $tab)
                    // trust.js: 24 pt under the reputation card, then the rows 14 + 2 pt under the segments (batch 25 picture).
                    .padding(.top, CheinRadius.xs)
                    rows
                        .id(tab)
                        .transition(.opacity)
                default:
                    EmptyView()
                }
            }
        }
        // The list comes from the server: pull to read it again (what is shown stays while reading).
        .refreshable { await loadLive(refreshing: true) }
        .animation(CheinMotion.push, value: phase)
        .task(id: liveTick) { await loadLive() }
        .cheinHaptic(.selection, trigger: repTaps)
        .l16SwipeBack(enabled: !showRep)
        .overlay {
            if showRep {
                L16MotionSheet(dismissSignal: repClose, onDismiss: { showRep = false }) {
                    repSheet
                }
            }
        }
    }

    /// `M.rcell` 账号信誉: jade shield tile, status as a dot, chevron; opens the reputation sheet.
    private var reputation: some View {
        L16ListCard {
            Button {
                repTaps += 1
                showRep = true
            } label: {
                HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                    L16TintTile(symbol: "exclamationmark.shield", tint: restricted ? CheinPaper.seal : CheinPaper.tintJade)
                    // At the accessibility sizes the status stands under the title.
                    (typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
                        : AnyLayout(HStackLayout(spacing: CheinSpace.side))) {
                        Text(CheinCopy(zh: "账号信誉", en: "Account reputation").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if knowsReputation {
                            L16DotStatus(
                                word: restricted ? CheinCopy(zh: "受限", en: "Restricted").text(lang) : CheinCopy(zh: "正常", en: "Normal").text(lang),
                                tone: restricted ? CheinColor.destructive : CheinColor.success
                            )
                            .animation(CheinMotion.pop, value: restricted)
                        }
                    }
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, L16Metric.rowInset)
                .padding(.vertical, CheinRadius.s)
                .frame(minHeight: L16Metric.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(L16ComplRowPress())
            .accessibilityHint(Text(CheinCopy(zh: "查看信誉说明", en: "Shows what reputation means").text(lang)))
        }
    }

    private var repSheet: some View {
        L16HeadedSheet(title: CheinCopy(zh: "账号信誉", en: "Account reputation")) {
            VStack(spacing: 0) {
                repRow(symbol: "checkmark", title: CheinCopy(zh: "正常", en: "Normal"), detail: CheinCopy(zh: "可以组队和报名赛事", en: "Can team up and sign up for competitions"), current: knowsReputation && !restricted)
                L16ComplDivider()
                repRow(symbol: "lock", title: CheinCopy(zh: "受限", en: "Restricted"), detail: CheinCopy(zh: "暂时不能申请公开招募队伍和报名赛事", en: "Can't request public team recruitment or sign up for competitions right now"), current: knowsReputation && restricted)
            }
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.card))
            Text(CheinCopy(zh: "由举报结论、爽约和计分争议决定", en: "Based on reports, no-shows and score disputes").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary, haptic: .light) { repClose += 1 }
                .padding(.top, CheinRadius.s)
        }
    }

    private var filtered: [L16AppealItem] {
        switch tab {
        case 1: return items.filter { !$0.decided }
        case 2: return items.filter { $0.decided }
        default: return items
        }
    }

    @ViewBuilder
    private var rows: some View {
        if filtered.isEmpty {
            L16ComplStateBox(symbol: "tray", title: tab == 2
                ? CheinCopy(zh: "还没有已有结论的申诉", en: "No appeals with a decision yet")
                : CheinCopy(zh: "没有处理中的申诉", en: "No appeals in progress"))
        } else {
            L16Arrive(index: 1) {
                L16ListCard {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { offset, item in
                        if offset > 0 { L16Hairline() }
                        row(item)
                    }
                }
            }
        }
    }

    /// `.r5-item`: title, then the status dot inline with the topic and date (`● 处理中 · 外滩夜行 · 12月6日`).
    private func row(_ item: L16AppealItem) -> some View {
        let adopted = item.result?.zh == "已采纳"
        let word = item.decided
            ? (item.result?.text(lang) ?? CheinCopy(zh: "已有结论", en: "Decided").text(lang))
            : CheinCopy(zh: "处理中", en: "In progress").text(lang)
        let tone = item.decided ? (adopted ? CheinColor.success : CheinColor.textTertiary) : CheinColor.warning
        let label = HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                Text(item.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                L16DotStatus(word: word, tone: tone, rest: [item.sub.text(lang)])
            }
            if opensScore {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: L16Metric.rowHeight)
        .padding(.horizontal, L16Metric.rowInset)
        .contentShape(Rectangle())
        return Group {
            if opensScore {
                Button {
                    bus.push(CheinLink.to("orient-score"), param: item.session, lang: lang)
                } label: {
                    label
                }
                .buttonStyle(L16ComplRowPress())
            } else {
                // Live: an appeal names a play session, and no page opens one session (orient-score falls back to
                // the general participation list; participation-detail takes a registration id). The row only states.
                label
                    .accessibilityElement(children: .combine)
            }
        }
        .l16Settle()
    }

    /// Only the sample appeals open the sample score page.
    private var opensScore: Bool { L16Live.data == nil }

    private func repRow(symbol: String, title: CheinCopy, detail: CheinCopy, current: Bool) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.m) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // the circle keeps its size
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum - CheinRadius.xs / 2, height: CheinHit.minimum - CheinRadius.xs / 2)
                .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}
