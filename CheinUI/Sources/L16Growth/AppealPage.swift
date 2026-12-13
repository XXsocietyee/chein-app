import SwiftUI
import CheinDesign

struct AppealPage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var tab = 0
    @State private var showRep = false
    @State private var repClose = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var restricted: Bool { phase == "restricted" }

    var body: some View {
        L16Page(title: CheinCopy(zh: "我的申诉", en: "My appeals"), trail: { EmptyView() }) {
            if phase == "signed-out" {
                L16Status(symbol: "person", title: CheinCopy(zh: "登录后查看申诉", en: "Sign in to view appeals"), actionTitle: CheinCopy(zh: "登录", en: "Sign in")) { bus.push(CheinLink.to("login"), lang: lang) }
            } else {
                L16Group {
                    Button {
                        showRep = true
                    } label: {
                        HStack(spacing: CheinSpace.side) {
                            Image(systemName: "shield")
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            Text(CheinCopy(zh: "账号信誉", en: "Account reputation").text(lang))
                                .font(.chein(.title3, weight: .medium))
                                .foregroundStyle(CheinColor.textPrimary)
                            Spacer(minLength: CheinSpace.side)
                            L16Tag(
                                text: restricted ? CheinCopy(zh: "受限", en: "Restricted").text(lang) : CheinCopy(zh: "正常", en: "Normal").text(lang),
                                tone: restricted ? .secondary : .success
                            )
                            Image(systemName: "chevron.right")
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L16Press())
                    .l16Settle()
                }
                switch phase {
                case "loading":
                    L16Skeleton()
                case "error":
                    L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "申诉记录加载失败", en: "Couldn’t load appeal records"), detail: CheinCopy(zh: "网络开小差了，请稍后重试", en: "Connection hiccup. Try again in a moment."), actionTitle: CheinCopy(zh: "重试", en: "Retry")) { phase = "normal" }
                case "empty":
                    L16Status(symbol: "shield", title: CheinCopy(zh: "还没有申诉记录", en: "No appeal records yet"), detail: CheinCopy(zh: "对计分或成绩有异议时，可以在本局计分页申诉", en: "If you dispute scoring or results, you can appeal on this round's scoring page"))
                case "normal", "restricted":
                    L16FillTabs(titles: [
                        CheinCopy(zh: "全部", en: "All"),
                        CheinCopy(zh: "处理中", en: "Processing"),
                        CheinCopy(zh: "已有结论", en: "Concluded"),
                    ], index: $tab)
                    rows
                default:
                    EmptyView()
                }
            }
        }
        .l16EdgeBack(enabled: !showRep)
        .overlay {
            if showRep {
                L16MotionSheet(dismissSignal: repClose, onDismiss: { showRep = false }) {
                    L16HeadedSheet(title: CheinCopy(zh: "账号信誉", en: "Account reputation")) {
                        VStack(spacing: 0) {
                            repRow(symbol: "checkmark", title: CheinCopy(zh: "正常", en: "Normal"), detail: CheinCopy(zh: "可以组队和报名赛事", en: "Can team up and sign up for competitions"))
                            repRow(symbol: "lock", title: CheinCopy(zh: "受限", en: "Restricted"), detail: CheinCopy(zh: "暂时不能申请公开招募队伍和报名赛事", en: "Can't request public team recruitment or sign up for competitions right now"))
                        }
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        Text(CheinCopy(zh: "信誉由近期举报结论、爽约和计分争议综合决定", en: "Reputation is based on recent report outcomes, no-shows and scoring disputes").text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                        CheinButton(CheinCopy(zh: "知道了", en: "Got it").text(lang), kind: .secondary) { repClose += 1 }
                    }
                }
            }
        }
    }

    private var filtered: [L16AppealItem] {
        switch tab {
        case 1: return L16Library.appeals.filter { !$0.decided }
        case 2: return L16Library.appeals.filter { $0.decided }
        default: return L16Library.appeals
        }
    }

    @ViewBuilder
    private var rows: some View {
        if filtered.isEmpty {
            L16Status(symbol: "tray", title: tab == 2
                ? CheinCopy(zh: "还没有已有结论的申诉", en: "No appeals with a ruling yet")
                : CheinCopy(zh: "没有处理中的申诉", en: "No appeals in progress"))
        } else {
            L16Group {
                ForEach(filtered) { item in
                    L16HitButton {
                        bus.push(CheinLink.to("orient-score"), param: item.session, lang: lang)
                    } label: {
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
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
                                        tone: item.decided && item.result?.zh == "已采纳" ? .success : (item.decided ? .secondary : .warning)
                                    )
                                }
                                Text(item.result == nil ? item.sub.text(lang) : "\(item.sub.text(lang)) · \(item.result?.text(lang) ?? "")")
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
                        .contentShape(Rectangle())
                    }
                    .l16Settle()
                }
            }
            Text(CheinCopy(zh: "已经到底了", en: "You've reached the end").text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
        }
    }

    private func repRow(symbol: String, title: CheinCopy, detail: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}
