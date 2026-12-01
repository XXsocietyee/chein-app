import SwiftUI

/// IWP-8a. Unmounted: nothing presents this view, and the default service is `UnavailableBundleReviewClient`.
/// Strings come from the `BundleCommerce` catalog (`bundle.review.*`, en + zh-Hans).
@MainActor struct BundleReviewComposeView: View {
    @ObservedObject var model: BundleReviewComposeModel
    @State private var rating = 5
    @State private var content = ""
    @State private var submitTick = 0
    @ScaledMetric(relativeTo: .body) private var editorMin: CGFloat = 120

    private let table = "BundleCommerce"
    private func text(_ key: LocalizedStringKey) -> Text { Text(key, tableName: table) }

    private var inputValid: Bool { BundleReviewComposeModel.isValidInput(rating: rating, content: content) }

    var body: some View {
        // Native r2: an inset-grouped Form under the system inline title.
        Form {
            switch model.state {
            case .idle, .loading:
                Section {
                    CYSkeleton(variant: .formSection)
                        .accessibilityLabel(text("bundle.review.loading"))
                        .accessibilityIdentifier("bundleReview.loading")
                }
                .listRowBackground(Color.clear)
            case .unavailable:
                Section {
                    ContentUnavailableView {
                        Label { text("bundle.review.unavailable") } icon: { Image(systemName: "star.bubble") }
                    }
                    .accessibilityIdentifier("bundleReview.unavailable")
                }
                .listRowBackground(Color.clear)
            case .failed:
                Section {
                    ContentUnavailableView {
                        Label { text("bundle.review.failed") } icon: { Image(systemName: "exclamationmark.triangle") }
                    } actions: { CYStateActions {
                        Button { Task { await model.load() } } label: { Text("action.retry") }
                            .buttonStyle(.cy(.primary, .m, fullWidth: false))
                    } }
                    .accessibilityIdentifier("bundleReview.failed")
                }
                .listRowBackground(Color.clear)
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
        .themeDomain(.player)
        .navigationTitle(text("bundle.review.title"))
        .navigationBarTitleDisplayMode(.inline)
        .cyAnimation(value: model.state)
        .cyHaptic(.success, trigger: model.state, where: Self.submitted)
        .task { await model.load() }
    }

    @ViewBuilder private var composeSection: some View {
        Section {
            Picker(selection: $rating) {
                ForEach(Array(BundleReviewCommand.ratingRange), id: \.self) { value in
                    Text(verbatim: String(value)).monospacedDigit().tag(value)
                }
            } label: { text("bundle.review.rating") }
            .pickerStyle(.menu)
            TextEditor(text: $content)
                .frame(minHeight: editorMin)
                .accessibilityLabel(text("bundle.review.text"))
        } footer: {
            Text(verbatim: "\(content.count)/\(BundleReviewCommand.maxContentLength)")
                .monospacedDigit()
                .accessibilityLabel(text("bundle.review.count \(content.count) \(BundleReviewCommand.maxContentLength)"))
        }
        if case .rejected(let code) = model.state {
            Section {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Cloud03Note(text: text("bundle.review.rejected"), symbol: "exclamationmark.triangle", tone: .danger)
                    if let code, !code.isEmpty {
                        Text(verbatim: code)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityIdentifier("bundleReview.rejected")
            }
        }
        Section {
            Button {
                submitTick += 1
                Task { await model.submit(rating: rating, content: content) }
            } label: {
                HStack(spacing: CYSpacing.sm) {
                    Label { text("bundle.review.submit") } icon: { Image(systemName: "paperplane.fill") }
                    if model.state == .submitting {
                        Spacer(minLength: 0)
                        ProgressView()
                    }
                }
            }
            .disabled(!inputValid || model.state != .ready)
            .accessibilityLabel(text("bundle.review.submit"))
            .cyHaptic(.impactMedium, trigger: submitTick)
        }
    }

    @ViewBuilder private var outcomeUnknown: some View {
        Section {
            text("bundle.review.outcomeUnknown")
                .fixedSize(horizontal: false, vertical: true)
            Button { Task { await model.recover() } } label: { text("bundle.review.checkStatus") }
            if model.canRetryOriginal {
                Button { Task { await model.retryOriginal() } } label: { text("bundle.review.submitAgain") }
            }
        }
    }

    @ViewBuilder private func blocked(_ reason: String?) -> some View {
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                text("bundle.review.blocked")
                    .fixedSize(horizontal: false, vertical: true)
                if let reason, !reason.isEmpty {
                    Text(verbatim: reason)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("bundleReview.blocked")
        }
    }

    @ViewBuilder private func reviewSummary(_ review: BundleReview) -> some View {
        Section {
            LabeledContent {
                Text(verbatim: String(review.rating)).monospacedDigit()
            } label: {
                text("bundle.review.rating")
            }
            Text(verbatim: review.content)
                .fixedSize(horizontal: false, vertical: true)
            Label {
                Text(verbatim: review.statusKind.label)
            } icon: {
                Image(systemName: reviewSymbol(review.statusKind))
                    .foregroundStyle(Cloud03Note.tint(reviewTone(review.statusKind)))
            }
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
