import SwiftUI

/// §九 U08-02 post-game problem feedback, opened from the battle report.
/// r17-L22: the same five "遇到问题" choices as the mini program (`PlayReportChoice`); the text is optional and
/// defaults to the choice label, so both clients store the same content. Choice → category + optional stop + text
/// go to `POST /api/play/feedback/submit` tied to this run.
/// No answers, private clues or photos are attached. Only a server receipt says "received";
/// an unknown answer locks the text and offers the same-request check, never a fresh send.
@MainActor struct JourneyFeedbackSheet: View {
    let nodes: [JourneyNodeRow]
    let state: JourneyFeedbackState
    let onSubmit: (PlayReportChoice, String?, String) -> Void
    let onRecheck: () -> Void
    let onReset: () -> Void
    let onClose: () -> Void

    @State private var choice: PlayReportChoice?
    @State private var nodeID: String?
    @State private var showsNodePicker = false
    @State private var text = ""
    @Environment(\.offlineWriteSession) private var offlineWriteSession
    @Environment(\.locale) private var locale

    private var locked: Bool {
        switch state {
        case .sending, .unconfirmed: true
        default: false
        }
    }
    private var isReceived: Bool {
        if case .received = state { return true }
        return false
    }
    private var selectedNodeTitle: String {
        guard let nodeID, let found = nodes.first(where: { $0.id == nodeID }) else {
            return appLocalized("mp.feedback.node.none", locale: locale)
        }
        return found.name ?? appLocalized("mp.report.node", locale: locale)
    }
    private var nodeOptions: [CYRevolutPickerOption<String?>] {
        var list: [CYRevolutPickerOption<String?>] = [
            CYRevolutPickerOption(id: nil, title: appLocalized("mp.feedback.node.none", locale: locale))
        ]
        for node in nodes {
            list.append(CYRevolutPickerOption(id: node.id, title: node.name ?? appLocalized("mp.report.node", locale: locale)))
        }
        return list
    }
    private var inlineTextError: String? {
        guard case .editing(let problem?) = state else { return nil }
        switch problem {
        case .empty: return appLocalized("mp.feedback.problem.empty", locale: locale)
        case .tooLong: return appLocalized("mp.feedback.problem.tooLong", locale: locale)
        case .noRun, .badNode: return nil
        }
    }

    var body: some View {
        // cloud-1205 sheet-card: a floating card (presented with `cyCardSheet` by the battle report). The form and
        // the receipt are two pages of one card: on a server receipt the form slides out left, the receipt slides
        // in from the right, and the card's height follows the slide frame by frame while the pinned buttons stay
        // on the bottom edge. Only the server moves it to the receipt and only "Send another" moves it back, so
        // the pages do not swipe.
        CYFloatingCard("mp.feedback.title") {
            CYCardPager([false, true], selection: .constant(isReceived), swipes: false) { done in
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    if done { received } else { form }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CYDS.Space.x2)
            }
        } footer: {
            VStack(spacing: CYDS.Space.x3) {
                primaryButton
                if isReceived { anotherButton }
            }
            .cyMotion(.smooth, value: isReceived)
        }
        .scrollDismissesKeyboard(.interactively)
        .cySheet(isPresented: $showsNodePicker) {
            CYRevolutPickerSheet(
                searchPrompt: appLocalized("mp.feedback.node", locale: locale),
                options: nodeOptions,
                selectedID: nodeID
            ) { picked in
                nodeID = picked.id
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .themeDomain(.player)
    }

    @ViewBuilder private var form: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("mp.feedback.category")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
            VStack(spacing: 0) {
                ForEach(PlayReportChoice.allCases, id: \.self) { item in
                    Button { choice = item } label: {
                        HStack {
                            Text(LocalizedStringKey(item.localizationKey)).cyText(.body)
                                .foregroundStyle(choice == item ? CYColor.textPrimary : CYColor.textSecondary)
                            Spacer(minLength: CYSpacing.sm)
                            if choice == item { Image(systemName: "checkmark").foregroundStyle(CYColor.textPrimary).accessibilityHidden(true) }
                        }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(choice == item ? [.isSelected] : [])
                    .accessibilityIdentifier("journeyFeedback.choice." + item.rawValue)
                    if item != PlayReportChoice.allCases.last { Divider() }
                }
            }
            .disabled(locked)
            .accessibilityIdentifier("journeyFeedback.category")
        }

        if !nodes.isEmpty {
            CYRevolutPickerRow(
                label: appLocalized("mp.feedback.node", locale: locale),
                value: selectedNodeTitle
            ) {
                showsNodePicker = true
            }
            .disabled(locked)
            .accessibilityIdentifier("journeyFeedback.node")
        }

        CYRevolutTextArea(
            label: appLocalized("mp.feedback.text", locale: locale),
            text: $text,
            placeholder: appLocalized("mp.feedback.placeholder", locale: locale),
            errorMessage: inlineTextError,
            maxLength: PostGameFeedbackDraft.maxContent,
            minHeight: 132
        )
        .disabled(locked)
        .onChange(of: text) { _, value in
            let scalars = value.unicodeScalars
            if scalars.count > PostGameFeedbackDraft.maxContent {
                text = String(String.UnicodeScalarView(scalars.prefix(PostGameFeedbackDraft.maxContent)))
            }
        }
        .accessibilityLabel(Text("mp.feedback.text"))
        .accessibilityIdentifier("journeyFeedback.text")

        status

        CYScreenOfflineWriteBanner(
            routes: ["/api/play/feedback/submit"],
            session: offlineWriteSession.session
        )
    }

    @ViewBuilder private var status: some View {
        switch state {
        case .editing(let problem?):
            if problem == .noRun || problem == .badNode {
                MPInlineError(text: problemText(problem)).accessibilityIdentifier("journeyFeedback.problem")
            }
        case .unconfirmed:
            MPInlineError(text: Text("mp.feedback.unconfirmed")).accessibilityIdentifier("journeyFeedback.unconfirmed")
        case .refused(let message):
            MPInlineError(text: message.map { Text(verbatim: $0) } ?? Text("mp.feedback.refused"))
                .accessibilityIdentifier("journeyFeedback.refused")
        default:
            EmptyView()
        }
    }

    /// The card's one white primary (v3 §5): send → sending (spinner, disabled) → check again → done, by state.
    private var primaryButton: some View {
        Button(action: primaryAction) {
            primaryLabel.frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.primary, fullWidth: true))
        .disabled(primaryDisabled)
        .accessibilityIdentifier(primaryIdentifier)
    }

    @ViewBuilder private var primaryLabel: some View {
        switch state {
        case .sending:
            HStack(spacing: CYDS.Space.x2) {
                ProgressView()
                Text("mp.feedback.sending")
            }
        case .unconfirmed:
            Text("mp.feedback.recheck")
        case .received:
            Text("action.done")
        default:
            Text("mp.feedback.submit")
        }
    }

    private var primaryAction: () -> Void {
        switch state {
        case .sending: return {}
        case .unconfirmed: return onRecheck
        case .received: return onClose
        default: return { if let choice { onSubmit(choice, nodeID, text) } }
        }
    }

    private var primaryDisabled: Bool {
        switch state {
        case .sending: return true
        case .unconfirmed, .received: return false
        // r17-L22: the text is optional (it defaults to the choice label); a choice is required.
        default: return choice == nil
        }
    }

    private var primaryIdentifier: String {
        switch state {
        case .sending: return "journeyFeedback.sending"
        case .unconfirmed: return "journeyFeedback.recheck"
        case .received: return "journeyFeedback.done"
        default: return "journeyFeedback.submit"
        }
    }

    private var received: some View {
        VStack(spacing: CYDS.Space.x5) {
            Image(systemName: "checkmark.circle.fill")
                .cyText(.dataXL)
                .foregroundStyle(CYDS.Tone.success)
                .accessibilityHidden(true)
            Text("mp.feedback.received")
                .cyText(.bodyMedium)
                .foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("journeyFeedback.received")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CYDS.Space.x2)
    }

    private var anotherButton: some View {
        Button {
            text = ""; nodeID = nil; choice = nil; onReset()
        } label: {
            Text("mp.feedback.another").frame(maxWidth: .infinity)
        }
        .buttonStyle(.cy(.secondary, fullWidth: true))
        .accessibilityIdentifier("journeyFeedback.another")
    }

    private func problemText(_ problem: PostGameFeedbackDraft.Problem) -> Text {
        switch problem {
        case .empty: Text("mp.feedback.problem.empty")
        case .tooLong: Text("mp.feedback.problem.tooLong")
        case .noRun, .badNode: Text("mp.feedback.refused")
        }
    }
}
