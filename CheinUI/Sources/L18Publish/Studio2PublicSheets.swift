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
        case .giveBack: return s.grant.status == .pending ? t("撤回申请？", "Withdraw the request?") : t("放弃资格？", "Give up permission?")
        case .pass: return t("公开资格", "Public permission")
        case .region: return t("地区", "Region")
        case .go, .goWith:
            switch kind(s) {
            case .swap: return t("换成第 \(store.version) 版？", "Switch to version \(store.version)?")
            case .edit: return t("修改范围？", "Change reach?")
            default: return t("公开故事？", "Publish story?")
            }
        case .stop: return t("停止公开？", "Stop publishing?")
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
            line(t("有效期 30 天", "Valid for 30 days"))
            Toggle(t("故事免费公开，原创和内容由我负责", "The story is free, original, and its content is my responsibility"), isOn: $consent)
                .toggleStyle(Studio2PublicTickStyle())
            commit(t("提交", "Submit"), enabled: consent) { store.makeAsk(consent: consent) }
        case .giveBack:
            if s.grant.status == .pending {
                line(t("撤回后需重新申请。", "You'll need to apply again."))
                commit(t("撤回申请", "Withdraw"), enabled: true) { store.makeGiveBack() }
            } else {
                line((Studio2PublicLogic.isOut(s) ? t("故事将停止公开。", "The story stops being public. ") : "")
                     + t("重新获得资格后需再次公开。", "After a new permission, publish again."))
                commit(t("放弃资格", "Give up"), enabled: true) { store.makeGiveBack() }
                keep
            }
        case .pass:
            let left = Studio2PublicLogic.daysLeft(s.grant, now: now)
            facts((t("\(left) 天", "\(left) days"), t("还剩", "left")), (day(s.grant.expiresAt), t("到期", "ends")))
            line(t("到期后停止公开", "Stops when it ends"))
            Button(t("好", "OK")) { dismiss() }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .padding(.top, 8)
            Button(t("放弃资格", "Give up permission")) { open(.giveBack) }
                .buttonStyle(.cheinText)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .disabled(store.locked)
        case .region:
            EmptyView()
        case .go, .goWith:
            let k = kind(s)
            facts((t("\(store.share)%", "\(store.share)%"), t("队长", "team leaders")),
                  (Studio2PublicRegions.name(store.region, english: english), t("第 \(store.version) 版", "Version \(store.version)")))
            reasonBlock(reasons(k, s))
            let ok = Studio2PublicLogic.cleanReason(reason) != nil
            commit(ok ? (k == .first ? t("公开", "Publish") : t("确定", "Confirm")) : need, enabled: ok) {
                store.makeRelease(reason: reason)
            }
        case .stop:
            line(t("未开始的队伍将看不到此故事。", "Teams that haven't started won't see it."))
            reasonBlock(reasons(nil, s))
            let ok = Studio2PublicLogic.cleanReason(reason) != nil
            commit(ok ? t("停止公开", "Stop") : need, enabled: ok) { store.makeStop(reason: reason) }
        }
    }

    private var need: String { own ? t("填写原因", "Enter a reason") : t("选择原因", "Choose a reason") }

    private var keep: some View {
        Button(t("取消", "Cancel")) { dismiss() }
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
        case nil: return [t("修改故事", "Editing story"), t("发现问题", "Issue found"), t("活动结束", "Event ended")]
        case .first?, .same?: return [t("首次公开", "First release"), t("小范围试放", "Limited trial")]
        case .swap?: return [t("换成第 \(store.version) 版", "Switch to version \(store.version)"), t("旧版本有问题", "Old version has issues")]
        case .edit?:
            return store.share < s.release.rollout
                ? [t("缩小范围", "Narrow reach"), t("发现问题", "Issue found")]
                : [t("反馈良好，扩大范围", "Good feedback, widen reach"), t("更换地区", "Change region")]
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
            chip(t("自定义", "Custom"), on: own) {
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
                Text(problem == .tooLong ? t("最多 200 字", "200 characters at most") : t("不可包含链接、电话或微信号", "No links, phone numbers or WeChat IDs"))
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
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if rows.isEmpty { ContentUnavailableView.search(text: query) }
        }
        #if os(iOS)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(t("搜索城市", "Search cities")))
        #else
        .searchable(text: $query, prompt: Text(t("搜索城市", "Search cities")))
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
