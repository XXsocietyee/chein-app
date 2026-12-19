import SwiftUI
import CheinDesign
import CheinRoute

struct AppealPage: View {
    @Environment(\.cheinLang) private var lang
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
    private var items: [L16AppealItem] {
        if let liveItems { return liveItems }
        if L16Live.data != nil { return [] }
        // v4 sample: the 到达申诉 row sits second, like the prototype.
        guard L16V4Event.enabled else { return L16Library.appeals }
        var rows = L16Library.appeals
        rows.insert(L16V4Event.arrivalSample, at: min(1, rows.count))
        return rows
    }

    private func loadLive() async {
        guard state == "normal", let data = L16Live.data else { return }
        guard data.isSignedIn else { phase = "signed-out"; return }
        phase = "loading"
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
            phase = message == "signed-out" ? "signed-out" : "error"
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
                Color.clear.frame(height: CheinRadius.xs / 2)
                switch phase {
                case "loading":
                    L16ComplSkeleton(kind: .list)
                case "error":
                    L16ComplStateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "申诉记录加载失败", en: "Couldn’t load appeal records"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重试", en: "Retry"), busy: true) {
                        if L16Live.data != nil, state == "normal" { liveTick += 1 } else { phase = "normal" }
                    }
                case "empty":
                    L16ComplStateBox(symbol: "shield", title: CheinCopy(zh: "还没有申诉记录", en: "No appeal records yet"), detail: CheinCopy(zh: "对计分或成绩有异议时，可以在本局计分页申诉", en: "If you dispute scoring or results, you can appeal on this round's scoring page"))
                case "normal", "restricted":
                    L16ComplTabs(titles: [
                        CheinCopy(zh: "全部", en: "All"),
                        CheinCopy(zh: "处理中", en: "Processing"),
                        CheinCopy(zh: "已有结论", en: "Concluded"),
                    ], index: $tab)
                    rows
                        .id(tab)
                        .transition(.opacity)
                        .padding(.top, CheinRadius.xs / 2)
                default:
                    EmptyView()
                }
            }
        }
        .animation(CheinMotion.push, value: phase)
        .task(id: liveTick) { await loadLive() }
        .cheinHaptic(.selection, trigger: repTaps)
        .l16EdgeBack(enabled: !showRep)
        .overlay {
            if showRep {
                L16MotionSheet(dismissSignal: repClose, onDismiss: { showRep = false }) {
                    repSheet
                }
            }
        }
    }

    /// `M.rcell` 账号信誉 with the right-hand tag, opens the reputation sheet.
    private var reputation: some View {
        L16Group {
            Button {
                repTaps += 1
                showRep = true
            } label: {
                HStack(spacing: CheinRadius.s) {
                    // `.cell .ic`: 40 pt circle on a faint fill, `m-shield` (shield with an exclamation mark).
                    Image(systemName: "exclamationmark.shield")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum - CheinRadius.xs / 2, height: CheinHit.minimum - CheinRadius.xs / 2)
                        .background(CheinColor.secondaryFill, in: Circle())
                    // `.cell .tx b { font: 500 17px }`
                    Text(CheinCopy(zh: "账号信誉", en: "Account reputation").text(lang))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    L16Tag(
                        text: restricted ? CheinCopy(zh: "受限", en: "Restricted").text(lang) : CheinCopy(zh: "正常", en: "Normal").text(lang),
                        tone: restricted ? .secondary : .success
                    )
                    .animation(CheinMotion.pop, value: restricted)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.rowHeight)
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
            }
            .buttonStyle(L16ComplRowPress())
            .accessibilityHint(Text(CheinCopy(zh: "查看信誉说明", en: "Shows what reputation means").text(lang)))
        }
    }

    private var repSheet: some View {
        L16HeadedSheet(title: CheinCopy(zh: "账号信誉", en: "Account reputation")) {
            VStack(spacing: 0) {
                repRow(symbol: "checkmark", title: CheinCopy(zh: "正常", en: "Normal"), detail: CheinCopy(zh: "可以组队和报名赛事", en: "Can team up and sign up for competitions"), current: !restricted)
                L16ComplDivider()
                repRow(symbol: "lock", title: CheinCopy(zh: "受限", en: "Restricted"), detail: CheinCopy(zh: "暂时不能申请公开招募队伍和报名赛事", en: "Can't request public team recruitment or sign up for competitions right now"), current: restricted)
            }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            Text(CheinCopy(zh: "信誉由近期举报结论、爽约和计分争议综合决定", en: "Reputation is based on recent report outcomes, no-shows and scoring disputes").text(lang))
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
                ? CheinCopy(zh: "还没有已有结论的申诉", en: "No appeals with a ruling yet")
                : CheinCopy(zh: "没有处理中的申诉", en: "No appeals in progress"))
        } else {
            VStack(spacing: 0) {
                L16Arrive(index: 1) {
                    L16Group {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { offset, item in
                            if offset > 0 { L16ComplDivider() }
                            row(item)
                        }
                    }
                }
                L16ComplEnd()
            }
        }
    }

    private func row(_ item: L16AppealItem) -> some View {
        let adopted = item.result?.zh == "已采纳"
        let subtitle = item.result == nil ? item.sub.text(lang) : "\(item.sub.text(lang)) · \(item.result?.text(lang) ?? "")"
        return Button {
            if let push = item.push {
                bus.push(CheinLink.to(push), state: item.pushState, lang: lang)
            } else {
                bus.push(CheinLink.to("orient-score"), param: item.session, lang: lang)
            }
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                        Text(item.title.text(lang))
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L16Tag(
                            text: item.decided
                                ? CheinCopy(zh: "已有结论", en: "Concluded").text(lang)
                                : CheinCopy(zh: "处理中", en: "Processing").text(lang),
                            tone: item.decided ? (adopted ? .success : .secondary) : .warning
                        )
                    }
                    Text(subtitle)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16ComplRowPress())
        .l16Settle()
    }

    private func repRow(symbol: String, title: CheinCopy, detail: CheinCopy, current: Bool) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum - CheinRadius.s, height: CheinHit.minimum - CheinRadius.s)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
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
