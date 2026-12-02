import SwiftUI

/// §九 U08-02 post-game problem feedback, opened from the battle report.
/// Category + optional stop + text go to `POST /api/play/feedback/submit` tied to this run.
/// No answers, private clues or photos are attached. Only a server receipt says "received";
/// an unknown answer locks the text and offers the same-request check, never a fresh send.
@MainActor struct JourneyFeedbackSheet: View {
    let nodes: [JourneyNodeRow]
    let state: JourneyFeedbackState
    let onSubmit: (PostGameFeedbackCategory, String?, String) -> Void
    let onRecheck: () -> Void
    let onReset: () -> Void
    let onClose: () -> Void

    @State private var category: PostGameFeedbackCategory = .place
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
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                    if isReceived { received } else { form }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.vertical, CYDS.Space.x4)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CYDS.Tone.bg)
            .cyFloatingPrimary {
                if !isReceived {
                    footer
                }
            }
            .navigationTitle(Text("mp.feedback.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.close", action: onClose).accessibilityIdentifier("journeyFeedback.close")
                }
            }
            .cySheet(isPresented: $showsNodePicker) {
                CYRevolutPickerSheet(
                    searchPrompt: appLocalized("mp.feedback.node", locale: locale),
                    options: nodeOptions,
                    selectedID: nodeID
                ) { picked in
                    nodeID = picked.id
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .themeDomain(.player)
        .cySheet(detents: [.large])
    }

    @ViewBuilder private var form: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("mp.feedback.category")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
            CYSegmented([
                CYSegment(PostGameFeedbackCategory.place, "mp.feedback.category.place"),
                CYSegment(PostGameFeedbackCategory.question, "mp.feedback.category.question"),
                CYSegment(PostGameFeedbackCategory.other, "mp.feedback.category.other")
            ], selection: $category)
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

    @ViewBuilder private var footer: some View {
        switch state {
        case .sending:
            Button {} label: {
                HStack(spacing: CYDS.Space.x2) {
                    ProgressView()
                    Text("mp.feedback.sending")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true))
            .disabled(true)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("journeyFeedback.sending")
        case .unconfirmed:
            Button(action: onRecheck) {
                Text("mp.feedback.recheck").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true))
            .accessibilityIdentifier("journeyFeedback.recheck")
        default:
            Button { onSubmit(category, nodeID, text) } label: {
                Text("mp.feedback.submit").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary, fullWidth: true))
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("journeyFeedback.submit")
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
            VStack(spacing: CYDS.Space.x3) {
                Button(action: onClose) {
                    Text("action.done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary, fullWidth: true))
                .accessibilityIdentifier("journeyFeedback.done")
                Button {
                    text = ""; nodeID = nil; onReset()
                } label: {
                    Text("mp.feedback.another").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary, fullWidth: true))
                .accessibilityIdentifier("journeyFeedback.another")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CYDS.Space.x6)
    }

    private func problemText(_ problem: PostGameFeedbackDraft.Problem) -> Text {
        switch problem {
        case .empty: Text("mp.feedback.problem.empty")
        case .tooLong: Text("mp.feedback.problem.tooLong")
        case .noRun, .badNode: Text("mp.feedback.refused")
        }
    }
}
