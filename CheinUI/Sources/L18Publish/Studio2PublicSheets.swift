import CheinDesign
import CheinRoute
import SwiftUI

/// studio2-public sheets: one at a time, system sheets that fit their content; region is a searchable list.
enum Studio2PublicSheet: Identifiable, Equatable {
    /// 申请公开资格 (the consent tick).
    case ask
    /// 撤回申请 / 放弃资格, with the consequence written out.
    case giveBack
    /// 公开资格: days left and the end date.
    case pass
    /// 哪里的人看得到.
    case region
    /// 公开这个故事？ / 改成这样？ / 换成第 N 版？
    case go
    /// The same with a reason already there (CheinHost states `confirm` and `reason-bad`).
    case goWith(String, own: Bool)
    /// 停止公开？
    case stop

    var id: String {
        switch self {
        case .ask: "ask"
        case .giveBack: "give-back"
        case .pass: "pass"
        case .region: "region"
        case .go, .goWith: "go"
        case .stop: "stop"
        }
    }
}

struct Studio2PublicSheetView: View {
    var which: Studio2PublicSheet
    @ObservedObject var store: Studio2PublicStore
    var english: Bool
    var title: String
    /// Replaces this sheet with another (one sheet at a time).
    var open: (Studio2PublicSheet?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var consent = false
    @State private var reason = ""
    @State private var own = false
    @State private var query = ""
    @State private var height: CGFloat = 360
    @FocusState private var typing: Bool

    init(which: Studio2PublicSheet, store: Studio2PublicStore, english: Bool, title: String,
         open: @escaping (Studio2PublicSheet?) -> Void) {
        self.which = which
        self.store = store
        self.english = english
        self.title = title
        self.open = open
    }

    private func t(_ zh: String, _ en: String) -> String { english ? en : zh }
    private var now: Date { store.date }

    var body: some View {
        CheinNavigationRoot {
            Group {
                if which == .region { regionList } else { fitted }
            }
            .navigationTitle(sheetTitle)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(t("关闭", "Close"))
                        .disabled(store.busy)
                }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents(which == .region ? [.medium, .large] : [.height(height)])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(store.busy)
        .environment(\.colorScheme, .light)
        .cheinPageColorScheme(.light)
        .cheinRoleBoundary(fixed: .light)
        .preferredColorScheme(.light)
        .onAppear {
            if case .goWith(let text, let mine) = which {
                reason = text
                own = mine
            }
        }
    }

    private var sheetTitle: String {
        guard let s = store.snapshot else { return "" }
        switch which {
        case .ask: return t("申请公开资格", "Apply for permission")
        case .giveBack: return s.grant.status == .pending ? t("撤回申请？", "Withdraw the request?") : t("放弃资格？", "Give back the permission?")
        case .pass: return t("公开资格", "Public permission")
        case .region: return t("哪里的人看得到", "Where people can see it")
        case .go, .goWith:
            switch kind(s) {
            case .swap: return t("换成第 \(store.version) 版？", "Switch to version \(store.version)?")
            case .edit: return t("改成这样？", "Change to this?")
            default: return t("公开这个故事？", "Make this story public?")
            }
        case .stop: return t("停止公开？", "Stop showing it?")
        }
    }

    private func kind(_ s: Studio2PublicSnapshot) -> Studio2PublicLogic.Change {
        Studio2PublicLogic.change(s, version: store.version, share: store.share, region: store.region)
    }

    // MARK: sheets that fit their content

    private var fitted: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let s = store.snapshot { sheetBody(s) }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 16)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 + 72 }
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder
    private func sheetBody(_ s: Studio2PublicSnapshot) -> some View {
        switch which {
        case .ask:
            line(t("通过后 30 天有效。现在还不会公开任何故事。", "Valid for 30 days once approved. Nothing becomes public now."))
            Toggle(t("故事免费公开，原创和内容由我负责", "The story is free, original, and its content is my responsibility"), isOn: $consent)
                .toggleStyle(Studio2PublicTickStyle())
            commit(t("提交", "Send"), enabled: consent) { store.makeAsk(consent: consent) }
        case .giveBack:
            if s.grant.status == .pending {
                line(t("撤回后要重新申请。", "You'll need to apply again."))
                commit(t("撤回申请", "Withdraw"), enabled: true) { store.makeGiveBack() }
            } else {
                line((Studio2PublicLogic.isOut(s) ? t("故事会停止公开。", "The story stops being public. ") : "")
                     + t("以后重新申请通过，也要再公开一次。", "After a new permission, you'll make it public again yourself."))
                commit(t("放弃资格", "Give back"), enabled: true) { store.makeGiveBack() }
                keep
            }
        case .pass:
            let left = Studio2PublicLogic.daysLeft(s.grant, now: now)
            facts((t("\(left) 天", "\(left) days"), t("还剩", "left")), (day(s.grant.expiresAt), t("到期", "ends")))
            line(t("到期后故事会停止公开，要重新申请。", "When it runs out, the story stops being public and you apply again."))
            Button(t("好", "OK")) { dismiss() }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .padding(.top, 8)
            Button(t("放弃资格", "Give back the permission")) { open(.giveBack) }
                .buttonStyle(.cheinText)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .disabled(store.locked)
        case .region:
            EmptyView()
        case .go, .goWith:
            let k = kind(s)
            facts((t("\(store.share)%", "\(store.share)%"), t("的队长", "of team leaders")),
                  (Studio2PublicRegions.name(store.region, english: english), t("第 \(store.version) 版", "Version \(store.version)")))
            reasonBlock(reasons(k, s))
            let ok = Studio2PublicLogic.cleanReason(reason) != nil
            commit(ok ? (k == .first ? t("公开", "Make public") : t("确定", "Confirm")) : need, enabled: ok) {
                store.makeRelease(reason: reason)
            }
        case .stop:
            line(t("没开局的人就看不到这个故事了。", "People who haven't started won't see the story any more."))
            reasonBlock(reasons(nil, s))
            let ok = Studio2PublicLogic.cleanReason(reason) != nil
            commit(ok ? t("停止公开", "Stop") : need, enabled: ok) { store.makeStop(reason: reason) }
        }
    }

    private var need: String { own ? t("写一个原因", "Write a reason") : t("选一个原因", "Choose a reason") }

    private var keep: some View {
        Button(t("留着", "Keep it")) { dismiss() }
            .buttonStyle(.cheinText)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Two facts side by side; stacked at accessibility sizes.
    private func facts(_ a: (String, String), _ b: (String, String)) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            fact(a)
            fact(b)
        }
        .padding(.top, 6)
    }

    private func fact(_ f: (String, String)) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(f.0).font(.title2.weight(.heavy)).monospacedDigit()
            Text(f.1).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Sends the write built by `make`, then closes. The page shows the result. When `make` cannot build one
    /// (the data does not allow it), the page says it did not go through instead of nothing.
    private func commit(_ text: String, enabled: Bool, make: @escaping () -> Studio2PublicWrite?) -> some View {
        Button {
            guard let write = make() else {
                store.refuse()
                dismiss()
                return
            }
            typing = false
            Task {
                await store.perform(write)
                dismiss()
            }
        } label: {
            HStack(spacing: 8) {
                if store.busy { ProgressView() }
                Text(text)
            }
        }
        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        .disabled(!enabled || store.locked)
        .padding(.top, 6)
    }

    private func day(_ ms: Int64?) -> String {
        guard let ms else { return "" }
        return Date(timeIntervalSince1970: Double(ms) / 1_000)
            .formatted(.dateTime.month(.defaultDigits).day().locale(Locale(identifier: english ? "en" : "zh-Hans")))
    }

    // MARK: reason

    /// Ready-made reasons (HTML `E.reasons`); `nil` kind = stop.
    private func reasons(_ k: Studio2PublicLogic.Change?, _ s: Studio2PublicSnapshot) -> [String] {
        switch k {
        case nil: return [t("要改故事", "Editing the story"), t("发现了问题", "Found a problem"), t("活动结束了", "The event is over")]
        case .first?, .same?: return [t("第一次公开", "First time public"), t("先给少数人看看", "A few people first")]
        case .swap?: return [t("换成第 \(store.version) 版", "Switch to version \(store.version)"), t("以前那版有问题", "The old version had a problem")]
        case .edit?:
            return store.share < s.release.rollout
                ? [t("先少放一点", "Fewer for now"), t("发现了问题", "Found a problem")]
                : [t("反馈不错，多放一些", "Good feedback, show more"), t("换个地区试试", "Try another region")]
        }
    }

    @ViewBuilder
    private func reasonBlock(_ choices: [String]) -> some View {
        Studio2PublicFlow(spacing: 8) {
            ForEach(choices, id: \.self) { r in
                chip(r, on: !own && reason == r) {
                    own = false
                    reason = r
                }
            }
            chip(t("自己写", "Write my own"), on: own) {
                own = true
                reason = ""
                typing = true
            }
        }
        .padding(.top, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(t("原因", "Reason"))
        if own {
            TextField(t("原因", "Reason"), text: $reason, prompt: Text(t("为什么改", "Why this change")))
                .font(.body)
                .focused($typing)
                .submitLabel(.done)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            Text(t("会留在公开记录里", "Kept in the public record"))
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let problem = Studio2PublicLogic.reasonProblem(reason), problem != .empty {
                Text(problem == .tooLong ? t("最多 200 字", "200 characters at most") : t("不能有链接、电话或微信号", "No links, phone numbers or WeChat IDs"))
                    .font(.footnote.weight(.semibold))
                    .accessibilityAddTraits(.isStaticText)
            }
        }
    }

    private func chip(_ text: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.subheadline.weight(on ? .semibold : .regular))
                .foregroundStyle(on ? AnyShapeStyle(.background) : AnyShapeStyle(Color.primary))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(minHeight: CheinHit.minimum)
                .background(on ? AnyShapeStyle(Color.primary) : AnyShapeStyle(Color.primary.opacity(0.06)), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isSelected] : [])
        .cheinHaptic(.selection, trigger: on)
    }

    // MARK: region

    private var regionList: some View {
        let rows = Studio2PublicRegions.find(query)
        return List {
            Section {
                ForEach(rows) { r in
                    Button {
                        store.region = r.code
                        dismiss()
                    } label: {
                        HStack {
                            Text(english ? r.en : r.zh)
                                .fontWeight(store.region == r.code ? .bold : .regular)
                            Spacer()
                            if store.region == r.code {
                                Image(systemName: "checkmark").fontWeight(.semibold).accessibilityHidden(true)
                            }
                        }
                        .foregroundStyle(Color.primary)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(store.region == r.code ? [.isSelected] : [])
                    .listRowBackground(Color.clear)
                }
            } footer: {
                Text(t("按大家自己填的城市算，不看定位。", "By the city people filled in themselves, never their location."))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if rows.isEmpty { ContentUnavailableView.search(text: query) }
        }
        #if os(iOS)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(t("找城市", "Find a city")))
        #else
        .searchable(text: $query, prompt: Text(t("找城市", "Find a city")))
        #endif
        .cheinHaptic(.selection, trigger: store.region)
    }
}

/// Chips that wrap onto the next line.
struct Studio2PublicFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(width: width, subviews: subviews)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let used = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.items {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row {
        var items: [Int] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let needed = row.items.isEmpty ? size.width : row.width + spacing + size.width
            if !row.items.isEmpty && needed > width {
                rows.append(row)
                row = Row(y: row.y + row.height + spacing)
            }
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append(index)
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}
