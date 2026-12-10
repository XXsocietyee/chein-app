import PhotosUI
import SwiftUI

/// `PC-B-1-6` / `PC-C-1-7`: 5-star review composer with 300-char limit & up to 9 photos.
public struct ContextualReviewStarAndPhotoComposerView: View {
    @Binding public var rating: Int
    @Binding public var content: String
    @State private var pickerItems: [PhotosPickerItem] = []
    public let uploadedURLs: [String]
    public let isSubmitting: Bool
    public var onSelectPhotos: ([PhotosPickerItem]) -> Void = { _ in }
    public var onSubmit: () -> Void
    public var onClose: () -> Void

    private let maxChars = 300

    public init(
        rating: Binding<Int>,
        content: Binding<String>,
        uploadedURLs: [String] = [],
        isSubmitting: Bool = false,
        onSelectPhotos: @escaping ([PhotosPickerItem]) -> Void = { _ in },
        onSubmit: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self._rating = rating
        self._content = content
        self.uploadedURLs = uploadedURLs
        self.isSubmitting = isSubmitting
        self.onSelectPhotos = onSelectPhotos
        self.onSubmit = onSubmit
        self.onClose = onClose
    }

    public var body: some View {
        // v3 §7 tier 2 + Liquid Dark: grabber and a bar 关闭 (no drawn ✕), rows on the black canvas, 提交 pinned at the bottom.
        NavigationStack {
            Form {
                Section("reviewComposer.rating") {
                    HStack(spacing: CYSpacing.sm) {
                        ForEach(1...5, id: \.self) { star in
                            Button {
                                rating = star
                            } label: {
                                Image(systemName: star <= rating ? "star.fill" : "star")
                                    .cyText(.sectionTitle)
                                    .foregroundStyle(star <= rating ? CYColor.brand : CYColor.textSecondary)
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text("\(star) 星"))
                        }
                    }
                }

                Section {
                    TextEditor(text: $content)
                        .frame(minHeight: 120)
                        .onChange(of: content) { _, newValue in
                            if newValue.count > maxChars { content = String(newValue.prefix(maxChars)) }
                        }
                } header: {
                    Text("reviewComposer.content")
                } footer: {
                    HStack {
                        Spacer()
                        Text("\(content.count)/\(maxChars)").accessibilityLabel(Text("a11y.value.characters \(Int(content.count)) \(Int(maxChars))"))
                            .cyText(.meta, monospacedDigit: true)
                    }
                }

                Section("reviewComposer.photos") {
                    PhotosPicker(
                        selection: $pickerItems,
                        maxSelectionCount: 9,
                        matching: .images
                    ) {
                        Label("选择图片（最多 9 张，已选 \(uploadedURLs.count)）", systemImage: "photo.on.rectangle.angled")
                            .cyText(.bodyCompact)
                    }
                    .onChange(of: pickerItems) { _, items in
                        onSelectPhotos(items)
                    }
                }

            }
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .cyBottomCTA {
                Button("common.submit", action: onSubmit)
                    .buttonStyle(.cy(.primary, isLoading: isSubmitting))
                    .disabled(isSubmitting || content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .navigationTitle(Text("reviewComposer.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("action.close", action: onClose)
                }
            }
        }
        .cySheet()
    }
}

/// `PC-B-3-2` / `PC-B-3-3`: Merchant application address/map picker, photo upload, & success card
/// (write goes through `MerchantContentWriteApproval`, MP-first default on).
public struct MerchantApplySuccessSummaryView: View {
    /// MP `registrationId` set: 修改已保存; otherwise 报名已提交.
    public let saved: Bool
    /// Edit of a rejected application (MP `isRejectedRegistration`): 已重新提交审核. Nil keeps 已保存.
    public var resubmitted: Bool = false
    /// Route · chapter · stop names the link carried (MP summary card); empty hides the card.
    public let lines: [String]
    public var onViewProgress: (() -> Void)?
    public var onBackHome: (() -> Void)?
    @Environment(\.locale) private var locale

    public init(saved: Bool, lines: [String], resubmitted: Bool = false, onViewProgress: (() -> Void)?, onBackHome: (() -> Void)?) {
        self.saved = saved
        self.resubmitted = resubmitted
        self.lines = lines
        self.onViewProgress = onViewProgress
        self.onBackHome = onBackHome
    }

    public var body: some View {
        ContentUnavailableView {
            // MP success body (index.wxml:176): 修改已保存 / 报名已提交. The catalog key
            // merchantApply.success.title is 你的申请已提交, which this page does not say.
            Label {
                Text(saved ? "merchantApply.success.saved" : "registration.result.submitted")
            } icon: {
                Image(systemName: "checkmark.circle")
            }
        } description: {
            VStack(spacing: 4) {
                // MP index.wxml:177-183: rejected edit → 已重新提交审核; other edits → 已保存;
                // a new application → 主理人确认后生效，预计 1–3 天.
                if saved, resubmitted {
                    Text(verbatim: locale.pick("已重新提交审核", "Sent for review again"))
                } else if saved {
                    Text("merchantApply.success.savedDetail")
                } else {
                    Text("merchantApply.success.pending")
                }
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line).foregroundStyle(.secondary)
                }
            }
        } actions: { CYStateActions {
            if let onViewProgress {
                Button(action: onViewProgress) {
                    Text(verbatim: locale.pick("查看承接进度", "View hosting progress"))
                }
                .buttonStyle(.cy(.primary, fullWidth: false))
                .accessibilityIdentifier("merchantApply.success.viewProgress")
            }
            if let onBackHome {
                Button(action: onBackHome) {
                    Text(verbatim: locale.pick("返回商家首页", "Back to merchant home"))
                }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("merchantApply.success.backHome")
            }
        } }
    }
}

/// R7-PC-B3-3: MP merchantapply `shop` from `POST /api/merchant/info` (index.js:240-255).
struct MerchantApplyShop: Equatable {
    let name: String
    let address: String
    let businessTime: String
    let cover: URL?
    let latitude: Double?
    let longitude: Double?

    init(_ d: PlayWireValue) {
        func text(_ key: String) -> String { (d[key].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        func number(_ key: String) -> Double? { d[key].double ?? d[key].text.flatMap { Double($0.trimmingCharacters(in: .whitespaces)) } }
        name = text("name"); address = text("address"); businessTime = text("businessTime")
        // Cover: 门头图 first, else the logo; first of a comma list; https only.
        let firstCover = (text("coverImage").isEmpty ? text("logo") : text("coverImage"))
            .split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        cover = URL(string: firstCover).flatMap { $0.scheme?.lowercased() == "https" ? $0 : nil }
        latitude = number("locationLat"); longitude = number("locationLng")
    }
    var isEmpty: Bool { name.isEmpty && address.isEmpty && businessTime.isEmpty }
    /// Apple Maps link at the store coordinate; nil without a real point.
    var mapURL: URL? {
        guard let latitude, let longitude, latitude.isFinite, longitude.isFinite, !(latitude == 0 && longitude == 0) else { return nil }
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"), URLQueryItem(name: "q", value: name.isEmpty ? address : name)]
        return parts?.url
    }
}

private struct MerchantApplyShopServiceKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> PlayerContentRound2Service?)? = nil
}
extension EnvironmentValues {
    /// R7-PC-B3-3: signed-in `/api/merchant/info` read for the merchantapply store card.
    var merchantApplyShopService: (@MainActor () -> PlayerContentRound2Service?)? {
        get { self[MerchantApplyShopServiceKey.self] }
        set { self[MerchantApplyShopServiceKey.self] = newValue }
    }
}

extension AppSession {
    func makeMerchantApplyShopService() -> PlayerContentRound2Service? {
        guard (account?.id ?? 0) > 0, let token, let api = regionalConfiguration?.apiConfiguration else { return nil }
        return PlayerContentRound2Service(baseURL: api.baseURL, token: { token }, transport: runtimeHTTPTransport)
    }
}

/// `PC-C-1-1` / `PC-C-1-5` / `PC-C-4-4`: Cancelled activity state, owner cancel footer, and official footer bar.
public struct ActivityCancelledStateView: View {
    public let canViewOwnOrders: Bool
    public var onViewOrders: () -> Void
    public var onBack: () -> Void

    public init(canViewOwnOrders: Bool, onViewOrders: @escaping () -> Void, onBack: @escaping () -> Void) {
        self.canViewOwnOrders = canViewOwnOrders
        self.onViewOrders = onViewOrders
        self.onBack = onBack
    }

    public var body: some View {
        ContentUnavailableView {
            // MP scene-play-activity-detail/index.wxml:5-6: title 活动已取消, sub 退款进度见订单.
            Label("activity.cta.cancelled", systemImage: "calendar.badge.exclamationmark")
        } description: {
            Text("activity.cancelled.stateSubtitle")
        } actions: { CYStateActions {
            // R9-PC-C1-1: one CTA, as the MP cy-empty (scene-play-activity-detail/index.wxml:5-6):
            // 查看我的订单 with an own order, otherwise 返回活动列表.
            Button(canViewOwnOrders ? LocalizedStringKey("activity.cancelled.viewOrders") : LocalizedStringKey("activity.cancelled.backToList"),
                   action: canViewOwnOrders ? onViewOrders : onBack)
                .buttonStyle(.cy(.primary, fullWidth: false))
        } }
    }
}

/// `PC-D-3-2` / `PC-D-9-4`: CMS rich article blocks & IM composer `+` menu.
public struct SocialArticleRichBlocksView: View {
    public let blocks: [SocialArticleRichBlock]

    public init(blocks: [SocialArticleRichBlock]) {
        self.blocks = blocks
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            ForEach(blocks) { block in
                switch block {
                case .text(_, let content):
                    Text(verbatim: content)
                        .cyText(.body)
                        .foregroundStyle(CYColor.textPrimary)
                case .image(_, let urlStr):
                    // A missing or unusable URL is omitted. A later load failure drops only this image.
                    if let url = QuestifyCardArtwork.safeURL(urlStr),
                       ObjectCardMediaPolicy.origin(url.absoluteString) != nil {
                        SocialArticleRemoteImage(url: url)
                    }
                case .link(_, let title, let urlStr):
                    if let url = QuestifyCardArtwork.safeURL(urlStr) {
                        Link(destination: url) {
                            Text(verbatim: title)
                                .cyText(.bodyMedium)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                        }
                    }
                }
            }
        }
    }
}

/// Shows one CMS image with the feed remote-image view. Waiting and failure take no space, so the rest of the article stays.
private struct SocialArticleRemoteImage: View {
    let url: URL
    private enum Phase { case waiting, shown, skipped }
    @State private var phase: Phase = .waiting

    var body: some View {
        Group {
            if phase == .shown {
                PlayerFeedRemoteImage(
                    url: url,
                    maxPixel: 1200,
                    placeholder: { Color.clear },
                    failure: {
                        Color.clear
                            .frame(height: 0)
                            .onAppear { phase = .skipped }
                    }
                )
                .frame(maxWidth: .infinity)
                .aspectRatio(CYCachedAsyncImageRole.cover.aspectRatio, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                // R9-PC-D3-1: CMS images carry no alt text; VoiceOver names them as article images.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("social.article.image"))
                .accessibilityAddTraits(.isImage)
            }
        }
        .task(id: url) {
            phase = .waiting
            let image = await PlayerFeedImages.image(for: url, maxPixel: 1200)
            guard !Task.isCancelled else { return }
            phase = image == nil ? .skipped : .shown
        }
    }
}

public struct IMComposerPlusMenuButton: View {
    public let allowsPoll: Bool
    public var onSelect: (IMComposerPlusItem) -> Void

    public init(allowsPoll: Bool = false, onSelect: @escaping (IMComposerPlusItem) -> Void) {
        self.allowsPoll = allowsPoll
        self.onSelect = onSelect
    }

    public var body: some View {
        Menu {
            ForEach(IMComposerPlusItem.allCases) { item in
                if item != .poll || allowsPoll {
                    Button {
                        onSelect(item)
                    } label: {
                        Label(item.title, systemImage: item.systemImage)
                    }
                }
            }
        } label: {
            Image(systemName: "plus.circle")
                .accessibilityLabel(Text("更多"))
                .cyText(.sectionTitle)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
        }
    }
}
