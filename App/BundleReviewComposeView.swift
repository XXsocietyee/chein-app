import SwiftUI

/// IWP-8a. Unmounted: nothing presents this view, and the default service is `UnavailableBundleReviewClient`.
/// Strings come from the `BundleCommerce` catalog (`bundle.review.*`, en + zh-Hans).
@MainActor struct BundleReviewComposeView: View {
    @ObservedObject var model: BundleReviewComposeModel
    @State private var rating = 5
    @State private var content = ""
    @State private var submitTick = 0
    @ScaledMetric(relativeTo: .body) private var editorMin: CGFloat = 120
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let table = "BundleCommerce"
    private func phrase(_ key: String) -> String {
        String(localized: String.LocalizationValue(stringLiteral: key), table: table)
    }
    private func text(_ key: LocalizedStringKey) -> Text { Text(key, tableName: table) }

    private var inputValid: Bool { BundleReviewComposeModel.isValidInput(rating: rating, content: content) }
    private var showsComposeControls: Bool {
        switch model.state {
        case .ready, .submitting, .rejected: return true
        default: return false
        }
    }
    private var rejectedErrorMessage: String? {
        if case .rejected = model.state { return phrase("bundle.review.rejected") }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                switch model.state {
                case .idle, .loading:
                    CYGroupedSectionCard {
                        CYSkeleton(variant: .formSection)
                            .accessibilityLabel(text("bundle.review.loading"))
                            .accessibilityIdentifier("bundleReview.loading")
                    }
                case .unavailable:
                    CYGroupedSectionCard {
                        ContentUnavailableView {
                            Label { text("bundle.review.unavailable") } icon: { Image(systemName: "star.bubble") }
                        }
                        .accessibilityIdentifier("bundleReview.unavailable")
                    }
                case .failed:
                    CYGroupedSectionCard {
                        ContentUnavailableView {
                            Label { text("bundle.review.failed") } icon: { Image(systemName: "exclamationmark.triangle") }
                        } actions: { CYStateActions {
                            Button { Task { await model.load() } } label: { Text("action.retry") }
                                .buttonStyle(.cy(.primary, fullWidth: false))
                        } }
                        .accessibilityIdentifier("bundleReview.failed")
                    }
                case .blocked(let reason):
                    blocked(reason)
                case .alreadyReviewed(let review):
                    reviewSummary(review)
                case .submitted(let review):
                    reviewSummary(review)
                        .accessibilityIdentifier("bundleReview.submitted")
                case .ready, .submitting, .rejected:
                    composeSection
                case .outcomeUnknown:
                    outcomeUnknown
                }
            }
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg)
        .cyFloatingPrimary {
            if showsComposeControls {
                submitButton
            }
        }
        .themeDomain(.player)
        .navigationTitle(text("bundle.review.title"))
        .navigationBarTitleDisplayMode(.inline)
        .cyAnimation(value: model.state)
        .cyHaptic(.success, trigger: model.state, where: Self.submitted)
        .task { await model.load() }
    }

    @ViewBuilder private var composeSection: some View {
        CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                HStack {
                    text("bundle.review.rating")
                        .cyText(.meta, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                    Spacer(minLength: 0)
                    Text(verbatim: "\(rating)/\(BundleReviewCommand.ratingRange.upperBound)")
                        .cyText(.meta, weight: .semibold)
                        .monospacedDigit()
                        .foregroundStyle(CYDS.Tone.text)
                }
                HStack(spacing: CYDS.Space.x3) {
                    ForEach(Array(BundleReviewCommand.ratingRange), id: \.self) { value in
                        let isSelected = value <= rating
                        Button { rating = value } label: {
                            Image(systemName: isSelected ? "star.fill" : "star")
                                .cyText(.sectionTitle, weight: .semibold)
                                .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text3)
                                .scaleEffect(isSelected ? 1.0 : 0.92)
                                .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: String(value)))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .frame(maxWidth: .infinity)
                .animation(reduceMotion ? nil : CYMotion.snappy, value: rating)
                .sensoryFeedback(.selection, trigger: rating)
            }
        }
        .disabled(model.state == .submitting)

        CYRevolutTextArea(
            label: phrase("bundle.review.text"),
            text: $content,
            placeholder: phrase("bundle.review.text"),
            errorMessage: rejectedErrorMessage,
            maxLength: BundleReviewCommand.maxContentLength,
            minHeight: editorMin
        )
        .accessibilityLabel(text("bundle.review.text"))
        .disabled(model.state == .submitting)
        .padding(.horizontal, CYDS.Space.pageX)

        if case .rejected(let code) = model.state {
            CYGroupedSectionCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Cloud03Note(text: text("bundle.review.rejected"), symbol: "exclamationmark.triangle", tone: .danger)
                    if let code, !code.isEmpty {
                        Text(verbatim: code)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityIdentifier("bundleReview.rejected")
            }
        }
    }

    private var submitButton: some View {
        Button {
            submitTick += 1
            Task { await model.submit(rating: rating, content: content) }
        } label: {
            CYBusyLabel(busy: model.state == .submitting) {
                Label { text("bundle.review.submit") } icon: { Image(systemName: "paperplane.fill") }
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.cy(.primary, fullWidth: true))
        .disabled(!inputValid || model.state != .ready)
        .accessibilityLabel(text("bundle.review.submit"))
        .cyHaptic(.impactMedium, trigger: submitTick)
    }

    @ViewBuilder private var outcomeUnknown: some View {
        CYGroupedSectionCard {
            text("bundle.review.outcomeUnknown")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        VStack(spacing: CYDS.Space.x3) {
            Button { Task { await model.recover() } } label: {
                text("bundle.review.checkStatus").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary, fullWidth: true))
            if model.canRetryOriginal {
                Button { Task { await model.retryOriginal() } } label: {
                    text("bundle.review.submitAgain").frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.secondary, fullWidth: true))
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }

    @ViewBuilder private func blocked(_ reason: String?) -> some View {
        CYGroupedSectionCard {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                text("bundle.review.blocked")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let reason, !reason.isEmpty {
                    Text(verbatim: reason)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("bundleReview.blocked")
        }
    }

    @ViewBuilder private func reviewSummary(_ review: BundleReview) -> some View {
        CYGroupedSectionCard {
            LabeledContent {
                Text(verbatim: String(review.rating))
                    .cyText(.body, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
            } label: {
                text("bundle.review.rating")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            Text(verbatim: review.content)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            Label {
                Text(verbatim: review.statusKind.label)
            } icon: {
                Image(systemName: reviewSymbol(review.statusKind))
                    .foregroundStyle(Cloud03Note.tint(reviewTone(review.statusKind)))
            }
            .cyText(.meta)
            .foregroundStyle(CYDS.Tone.text2)
            .accessibilityIdentifier("bundleReview.status")
        }
    }

    private func reviewTone(_ kind: BundleReviewStatusKind) -> CYStatusTone {
        switch kind {
        case .published: return .success
        case .underReview: return .warning
        case .rejected: return .danger
        case .hidden, .unknown: return .neutral
        }
    }

    private func reviewSymbol(_ kind: BundleReviewStatusKind) -> String {
        switch kind {
        case .published: return "checkmark.circle.fill"
        case .underReview: return "clock.fill"
        case .rejected: return "xmark.circle.fill"
        case .hidden: return "eye.slash"
        case .unknown: return "questionmark.circle"
        }
    }
}

#if DEBUG
#Preview("Review · player dark") {
    ReviewComposePreviewHost(domain: .player)
}
#Preview("Review · merchant light") {
    ReviewComposePreviewHost(domain: .merchant)
}

@MainActor private struct ReviewComposePreviewHost: View {
    let domain: ThemeDomain
    @StateObject private var model: BundleReviewComposeModel
    init(domain: ThemeDomain) {
        self.domain = domain
        let id = try! FreeExploreLaunchID(1)
        _model = StateObject(wrappedValue: BundleReviewComposeModel(registrationID: id, accountID: id, service: UnavailableBundleReviewClient()))
    }
    var body: some View {
        NavigationStack { BundleReviewComposeView(model: model) }
            .themeDomain(domain)
    }
}
#endif

/// Typed haptic condition (design consistency `untyped haptic`): fires when the state lands on `.submitted`.
private extension BundleReviewComposeView {
    static func submitted(_ old: BundleReviewComposeState, _ new: BundleReviewComposeState) -> Bool {
        if case .submitted = new { return true }
        return false
    }
}
