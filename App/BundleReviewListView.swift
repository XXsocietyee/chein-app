import SwiftUI

/// IWP-8a. Unmounted. Shows server-approved reviews only (the model filters again defensively).
@MainActor struct BundleReviewListView: View {
    @ObservedObject var model: BundleReviewListModel
    @Environment(\.locale) private var locale
    private let table = "BundleCommerce"
    private func text(_ key: LocalizedStringKey) -> Text { Text(key, tableName: table) }

    var body: some View {
        List {
            switch model.state {
            case .idle, .loading where model.items.isEmpty:
                CYSkeleton(variant: .row)
                    .accessibilityLabel(text("bundle.reviews.loading"))
                    .accessibilityIdentifier("bundleReviewList.loading")
                    .listRowBackground(Color.clear)
            case .unavailable:
                ContentUnavailableView {
                    Label {
                        text("bundle.reviews.unavailable")
                            .accessibilityIdentifier("bundleReviewList.unavailable")
                    } icon: {
                        Image(systemName: "star.bubble")
                    }
                }
                .listRowBackground(Color.clear)
            case .failed:
                ContentUnavailableView {
                    Label { text("bundle.reviews.error") } icon: { Image(systemName: "exclamationmark.triangle") }
                } actions: { CYStateActions {
                    Button { Task { await model.load() } } label: { Text("action.retry") }
                        .buttonStyle(.cy(.primary, .m, fullWidth: false))
                } }
                .listRowBackground(Color.clear)
            case .empty:
                ContentUnavailableView {
                    Label { text("bundle.reviews.empty") } icon: { Image(systemName: "star.bubble") }
                } description: {
                    text("bundle.reviews.emptyHint")
                }
                .listRowBackground(Color.clear)
            default:
                ForEach(model.items, id: \.id) { review in
                    VStack(alignment: .leading, spacing: 4) {
                        Label { Text(verbatim: String(review.rating)).font(.headline).monospacedDigit() } icon: { Image(systemName: "star.fill").foregroundStyle(CYColor.ratingStar) }
                        Text(verbatim: review.content)
                        if let time = review.createTime { Text(verbatim: LocaleDisplay.civil(time, locale: locale)).font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                if model.hasMore {
                    Button { Task { await model.loadMore() } } label: {
                        text("bundle.reviews.loadMore")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .task { await model.load() }
        .refreshable { await model.load() }
        .themeDomain(.player)
    }
}
