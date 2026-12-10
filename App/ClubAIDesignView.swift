import SwiftUI

@MainActor private final class ClubAIDesignModel: ObservableObject {
    let flow: ClubAIDesignFlow
    @Published var revision = 0
    init(flow: ClubAIDesignFlow) { self.flow = flow }
}

/// Club detail 入口B. The player sees the live AI 策划 sheet: idea chips, one sentence,
/// optional style and minutes, then generate / retry / the plan / 用这个方案去发布.
@MainActor struct ClubAIDesignView: View {
    private enum Notice: Equatable {
        case signInToGenerate
        case signInToEdit
        case couldNotCarry
    }

    let clubID: Int
    let session: PublishingSession?
    let onAdopt: (ProjectEditDraft) -> Void
    @StateObject private var model: ClubAIDesignModel
    @State private var idea = ""
    @State private var style = ""
    @State private var minutes = ""
    @State private var generating = false
    @State private var operationID = UUID()
    @State private var notice: Notice?
    @State private var toast: String?
    @State private var pendingDraft: ProjectEditDraft?
    @State private var confirmAdopt = false
    @FocusState private var focused: Bool
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL

    init(clubID: Int, session: PublishingSession?, flow: ClubAIDesignFlow, onAdopt: @escaping (ProjectEditDraft) -> Void) {
        self.clubID = clubID
        self.session = session
        self.onAdopt = onAdopt
        _model = StateObject(wrappedValue: ClubAIDesignModel(flow: flow))
    }

    var body: some View {
        let _ = model.revision
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.lg) {
                chips
                fields
                actions
                if let detail = errorDetail {
                    errorBanner(detail)
                }
                if showsPlan, let result = model.flow.result {
                    plan(result)
                }
            }
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.vertical, CYSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .socialLiquidCanvas()
        .navigationTitle(t("AI 策划活动", "Plan an event with AI"))
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .themeDomain(.player)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("action.done") { focused = false }
            }
        }
        .cyToast(verbatimMessage: $toast)
        .cyDialogSheet(t("方案已带到发布页", "Plan added to the publish page"), isPresented: $confirmAdopt) {
            Button("myProject.cta.topic") {
                if let pendingDraft { onAdopt(pendingDraft) }
                pendingDraft = nil
            }
        } message: {
            Text(verbatim: t(
                "标题、简介和节点已回填。封面图和活动分类 AI 给不了，需要你手动补齐后才能发布。",
                "The title, summary, and stops are filled in. AI can't supply a cover image or an event category, so add those before you publish."
            ))
        }
        .onChange(of: session) { _, _ in resetForSessionChange() }
        .onDisappear {
            operationID = UUID()
            generating = false
            model.flow.cancel()
            model.revision += 1
        }
    }

    private var chips: some View {
        ClubAIDesignWrap(spacing: CYSpacing.sm) {
            ForEach(ClubAIDesignIdea.allCases) { chip in
                CYFilterChip(verbatim: chip.text, systemImage: "", isSelected: false) {
                    guard !generating else { return }
                    idea = String(chip.text.prefix(200))
                }
                .disabled(generating)
                .accessibilityIdentifier("club.aiFeedback.idea." + chip.rawValue)
            }
        }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            TextField("", text: capped($idea, limit: 200), prompt: Text(verbatim: ideaPrompt), axis: .vertical)
                .lineLimit(3...6)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .disabled(generating)
                .accessibilityLabel(Text(verbatim: ideaPrompt))
            HStack(alignment: .center, spacing: CYSpacing.sm) {
                TextField("", text: capped($style, limit: 20), prompt: Text("context.ai.style"))
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .disabled(generating)
                    .accessibilityLabel(Text("context.ai.style"))
                TextField("", text: capped($minutes, limit: 4, digits: true), prompt: Text("topic.durationMinutes"))
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                    .focused($focused)
                    .disabled(generating)
                    .frame(maxWidth: 128)
                    .accessibilityLabel(Text("topic.durationMinutes"))
            }
        }
    }

    /// 生成 / 换一版 / 重试 / 生成中…: one button that changes label, never two primaries (§5).
    private var generateTitle: Text {
        if generating { return Text(verbatim: t("生成中…", "Generating…")) }
        if showsRetry { return Text("action.retry") }
        return showsPlan ? Text(verbatim: t("换一版", "Another version")) : Text("context.ai.generate")
    }

    private var generateButton: some View {
        Button {
            guard !generating else { return }
            startGenerate()
        } label: {
            generateTitle
        }
        // v3 §5: once a plan shows, 用这个方案去发布 is the one white primary; 换一版 steps down to secondary.
        // While generating the label becomes the in-place spinner (Liquid loading state, 1689).
        .buttonStyle(.cy(showsPlan && !showsRetry ? CYButtonVariant.secondary : .primary, isLoading: generating))
        .disabled(generating)
        .accessibilityLabel(generateTitle)
    }

    @ViewBuilder private var actions: some View {
        if generating || showsRetry || errorDetail == nil {
            HStack(spacing: CYSpacing.sm) {
                if generating {
                    generateButton.accessibilityIdentifier("club.context.ai.generating")
                } else {
                    generateButton.accessibilityIdentifier("club.context.ai.generate")
                }
                if generating {
                    Button(action: cancelGenerate) {
                        Text("action.cancel")
                    }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("club.context.ai.cancel")
                }
            }
        }
    }

    private func plan(_ result: ClubAIDesignResult) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Divider()
            Text(verbatim: result.title.isEmpty ? t("未命名方案", "Untitled plan") : result.title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            if !result.subtitle.isEmpty {
                Text(verbatim: result.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !result.tags.isEmpty {
                ClubAIDesignWrap(spacing: CYSpacing.sm) {
                    ForEach(Array(result.tags.enumerated()), id: \.offset) { _, tag in
                        tagChip(tag)
                    }
                    if let minutes = result.minutes, minutes > 0 {
                        tagChip(appLocalized("clubAIDesign.minutes \(minutes)", locale: locale))
                    }
                }
            }
            if !result.storyline.isEmpty {
                Text(verbatim: result.storyline)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !result.fitReason.isEmpty {
                Text(verbatim: t("为什么适合：", "Why it fits: ") + result.fitReason)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !result.nodes.isEmpty {
                Text(verbatim: appLocalized("clubAIDesign.routeStops \(result.nodes.count)", locale: locale))
                .font(.subheadline.weight(.semibold))
                ForEach(Array(result.nodes.enumerated()), id: \.offset) { index, node in
                    nodeRow(node, index: index)
                }
            }
            if !result.risks.isEmpty {
                Text(verbatim: t("风险提示", "Risks"))
                    .font(.subheadline.weight(.semibold))
                ForEach(Array(result.risks.enumerated()), id: \.offset) { _, risk in
                    Text(verbatim: "· " + risk)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !result.merchantSuggestions.isEmpty {
                Text(verbatim: t("可对接商家建议", "Merchants you could work with"))
                    .font(.subheadline.weight(.semibold))
                ForEach(Array(result.merchantSuggestions.enumerated()), id: \.offset) { _, suggestion in
                    Text(verbatim: "· " + suggestion)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !result.promoCopy.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: t("宣传文案", "Promo copy"))
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: CYSpacing.sm)
                    Button {
                        LocalPasteboard.copy(result.promoCopy)
                    } label: {
                        Text("channel.message.copy")
                    }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("club.aiFeedback.copy")
                }
                Text(verbatim: result.promoCopy)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(CYSpacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            }
            Button(action: adopt) {
                Text(verbatim: t("用这个方案去发布", "Publish with this plan"))
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("club.context.ai.adopt")
            Text(verbatim: t("发布前需补充封面和分类", "Add a cover and a category before you publish."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private func nodeRow(_ node: ClubAIDesignResult.Node, index: Int) -> some View {
        HStack(alignment: .top, spacing: CYSpacing.sm) {
            Text(verbatim: "\(index + 1)")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(.tint)
                .frame(minWidth: 22, minHeight: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                Text(verbatim: node.name.isEmpty ? t("节点\(index + 1)", "Stop \(index + 1)") : node.name)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                if let address = trimmed(node.address) {
                    addressLine(address, name: node.name)
                }
            }
        }
    }

    @ViewBuilder private func addressLine(_ address: String, name: String) -> some View {
        if let url = HomeFeedMapsLink.url(for: address) {
            Button {
                openURL(url)
            } label: {
                Text(verbatim: address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("accountCollection.coupon.openInMaps"))
            .accessibilityValue(Text(verbatim: name.isEmpty ? address : name + " " + address))
        } else {
            Text(verbatim: address)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func tagChip(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.caption)
            .foregroundStyle(.tint)
            .padding(.horizontal, CYSpacing.sm)
            .padding(.vertical, CYSpacing.xs)
            .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.35), lineWidth: 0.5))
    }

    private func errorBanner(_ detail: String) -> some View {
        HStack(alignment: .top, spacing: CYSpacing.sm) {
            Image(systemName: "info.circle")
                .font(.body)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
                .frame(minHeight: CYSpacing.minTouchTarget)
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: t("方案没能生成", "Couldn't generate a plan"))
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, CYSpacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var ideaPrompt: String {
        t(
            "一句话描述想法，如“静安 情侣 夜间 Citywalk 90分钟”",
            "Describe the idea in one sentence, such as “Jing'an, a couple, a night Citywalk, 90 minutes”"
        )
    }

    private var showsPlan: Bool {
        guard !generating, notice == nil, model.flow.failure == nil else { return false }
        return model.flow.result != nil
    }

    private var showsRetry: Bool {
        guard !generating, errorDetail != nil else { return false }
        if let notice { return notice == .signInToGenerate }
        switch model.flow.failure {
        case .quota, .none: return false
        case .empty, .parse, .identity, .unavailable, .invalid, .unknown: return true
        }
    }

    private var errorDetail: String? {
        if generating { return nil }
        if let notice {
            switch notice {
            case .signInToGenerate: return appLocalized("i18nR3.signInFirst", locale: locale)
            case .signInToEdit: return t("请先登录再继续编辑", "Sign in to keep editing")
            case .couldNotCarry: return t("方案没能带过去，请清理手机存储后重试", "The plan couldn't be carried over. Free up space on this phone and try again.")
            }
        }
        guard let failure = model.flow.failure else { return nil }
        switch failure {
        case .empty:
            return t("AI 这次没给出方案，换个说法再试试", "AI didn't return a plan this time. Try describing it another way.")
        case .parse:
            return t("AI 响应格式异常,请重试", "The AI response was in an unexpected format. Try again.")
        case .quota:
            return t("今日AI次数已用完", "Today's AI quota is used up.")
        case .identity:
            return t("当前身份暂不支持AI创作,请切换到俱乐部或商家身份", "This identity can't create with AI. Switch to a club or merchant identity.")
        case .unknown:
            return t("生成失败，请稍后重试", "Couldn't generate a plan. Try again later.")
        case .unavailable:
            return t("生成失败，请重试", "Couldn't generate a plan. Try again.")
        case .invalid:
            return appLocalized("context.ai.error.invalid", locale: locale)
        }
    }

    private var minutesValue: Int? {
        guard let value = Int(minutes), value > 0 else { return nil }
        return value
    }

    private func t(_ zh: String, _ en: String) -> String { locale.pick(zh, en) }

    private func trimmed(_ text: String) -> String? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func capped(_ text: Binding<String>, limit: Int, digits: Bool = false) -> Binding<String> {
        Binding(
            get: { text.wrappedValue },
            set: { raw in
                var next = digits ? String(raw.filter { $0.isASCII && $0.isNumber }) : raw
                if next.count > limit { next = String(next.prefix(limit)) }
                if next != text.wrappedValue { text.wrappedValue = next }
            }
        )
    }

    private func startGenerate() {
        if generating || model.flow.busy { return }
        if model.flow.failure == .quota { return }
        if notice == .signInToEdit || notice == .couldNotCarry { return }
        guard trimmed(idea) != nil else {
            toast = t("先用一句话说说想法", "Say the idea in one sentence first.")
            return
        }
        guard session != nil else {
            notice = .signInToGenerate
            return
        }
        guard let input = try? ClubAIDesignInput(idea: idea, style: style, minutes: minutesValue) else { return }
        let retryLocked = model.flow.failure == .identity || model.flow.failure == .unknown
        notice = nil
        focused = false
        let request = UUID()
        operationID = request
        generating = true
        Task {
            guard operationID == request, generating, !Task.isCancelled else { return }
            if retryLocked { model.flow.cancel() }
            guard operationID == request, generating, !Task.isCancelled else { return }
            await model.flow.generate(input)
            guard operationID == request else { return }
            generating = false
            model.revision += 1
        }
    }

    private func cancelGenerate() {
        operationID = UUID()
        generating = false
        model.flow.cancel()
        model.revision += 1
    }

    private func adopt() {
        guard !generating, notice == nil, model.flow.failure == nil, model.flow.canAdoptResult else { return }
        focused = false
        guard session != nil else {
            notice = .signInToEdit
            return
        }
        do {
            pendingDraft = try model.flow.adopt(clubID: clubID, generation: model.flow.resultGeneration)
            confirmAdopt = true
        } catch let error as ClubAIDesignFailure {
            notice = error == .identity ? .signInToEdit : .couldNotCarry
        } catch {
            notice = .couldNotCarry
        }
    }

    private func resetForSessionChange() {
        operationID = UUID()
        generating = false
        model.flow.cancel()
        idea = ""
        style = ""
        minutes = ""
        notice = nil
        toast = nil
        pendingDraft = nil
        confirmAdopt = false
        model.revision += 1
    }
}

/// Club owner context is supplied by a freshly read club detail. Adoption is a local draft;
/// ordinary project-editor validation, authorization and publish gates remain intact.
@MainActor struct SessionClubAIDesignView: View {
    @ObservedObject var session: AppSession
    let clubID: Int
    @State private var seed: ProjectEditDraft?
    @State private var openEditor = false
    var body: some View {
        ClubAIDesignView(clubID: clubID, session: session.publishingSession,
            flow: ClubAIDesignFlow(generator: session.makePublishingAuxiliaryService(feature: .publishingAIClub).map { ClubAIDesignGenerator(service: $0) }, current: { session.publishingSession })) {
                seed = $0; openEditor = true
            }
            .id(session.publishingSession?.epoch)
            .navigationDestination(isPresented: $openEditor) {
                if let seed {
                    ProjectEditView(coordinator: session.projectEditor(product: seed.product), sessionRevision: session.sessionRevision, seed: seed,
                        publisherClient: session.publisherLifecycleContext?.client).id(session.projectEditorContextID)
                }
            }
            .onChange(of: session.publishingSession) { _, _ in seed = nil; openEditor = false }
    }
}

/// Wrapping row for the idea chips and plan tags. The live sheet uses flex-wrap.
private struct ClubAIDesignWrap: Layout {
    var spacing: CGFloat = CYSpacing.sm

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        guard width > 0 else {
            let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
            let total = sizes.map(\.width).reduce(0, +) + spacing * CGFloat(max(sizes.count - 1, 0))
            return CGSize(width: total, height: sizes.map(\.height).max() ?? 0)
        }
        let lines = rows(in: width, subviews: subviews)
        let height = lines.enumerated().reduce(CGFloat(0)) { partial, line in
            partial + (line.element.map(\.height).max() ?? 0) + (line.offset == 0 ? 0 : spacing)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard bounds.width > 0 else {
            var x = bounds.minX
            for view in subviews {
                let size = view.sizeThatFits(.unspecified)
                view.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
            }
            return
        }
        var y = bounds.minY
        for (index, line) in rows(in: bounds.width, subviews: subviews).enumerated() {
            if index > 0 { y += spacing }
            var x = bounds.minX
            let lineHeight = line.map(\.height).max() ?? 0
            for item in line {
                item.view.place(
                    at: CGPoint(x: x, y: y),
                    proposal: ProposedViewSize(width: item.width, height: item.height)
                )
                x += item.width + spacing
            }
            y += lineHeight
        }
    }

    private struct Item {
        let view: LayoutSubview
        let width: CGFloat
        let height: CGFloat
    }

    private func rows(in width: CGFloat, subviews: Subviews) -> [[Item]] {
        var lines: [[Item]] = [[]]
        var used: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: width, height: nil))
            let item = Item(view: view, width: min(size.width, width), height: size.height)
            if used > 0, used + spacing + item.width > width {
                lines.append([])
                used = 0
            }
            lines[lines.count - 1].append(item)
            used += (used > 0 ? spacing : 0) + item.width
        }
        return lines
    }
}
