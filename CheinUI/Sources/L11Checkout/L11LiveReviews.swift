import CheinDesign
import CheinRoute
import Foundation
import PhotosUI
import SwiftUI

// u3-allin14 · 12-26: 评价 on a live `activity-detail` (HTML zzz-r2-1219f.js :117-120 and the `review` sheet :142-146;
// MP scene-play-activity-detail index.wxml:105-145). The score, count and up to five rows come with `api/activity/info`;
// 写评价 posts through the app's review writer (`api/comment/add`, owner type 2) and photos through its upload, the
// same two the live topic-detail uses (`App/CheinDataL17TopicsLive.swift`).

/// One review row of the activity read. Missing parts draw nothing.
public struct L11LiveReview: Sendable, Equatable, Identifiable {
    public let id: String
    public let author: String?
    public let when: String?
    /// 1...5, nil when the server sent none.
    public let rating: Int?
    public let text: String?

    public init(id: String, author: String?, when: String?, rating: Int?, text: String?) {
        self.id = id; self.author = author; self.when = when
        self.rating = rating.flatMap { (1...5).contains($0) ? $0 : nil }; self.text = text
    }
}

/// The answer to 发布. Only `posted` is the server's yes.
public enum L11ReviewWriteResult: Sendable, Equatable {
    case posted
    case signIn
    /// The server said no, with its sentence when it sent one.
    case refused(String?)
    /// The request may have arrived: the page reads again; a second 发布 resends the same request, never a second review.
    case unconfirmed
    case already
    case unavailable
}

public enum L11ReviewPhotoResult: Sendable, Equatable {
    case uploaded(url: String)
    case signIn
    case failed
}

public extension L11CheckoutData {
    func reviewWriteOpen(activityID: String) -> Bool { false }
    var reviewPhotosOpen: Bool { false }
    func postReview(activityID: String, rating: Int, text: String, photos: [String]) async -> L11ReviewWriteResult { .unavailable }
    func uploadReviewPhoto(_ data: Data) async -> L11ReviewPhotoResult { .failed }
}

enum L11ReviewRules {
    /// The server's text limit (`ContextualReviewDraft.maximumContents`) and the mini-program's nine pictures.
    static let maximumText = 300
    static let maximumPhotos = 9

    static func ready(stars: Int, text: String, uploading: Bool) -> Bool {
        (1...5).contains(stars) && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && text.utf16.count <= maximumText && !uploading
    }

    /// Our own line for every answer but `posted`; a refusal keeps the server's sentence on the Chinese page.
    static func line(_ result: L11ReviewWriteResult, _ lang: CheinLang) -> String? {
        switch result {
        case .posted: return nil
        case .signIn: return L11TextPair.text(lang, zh: "请先登录", en: "Sign in first")
        case .refused(let server):
            return L11ServerSentence.shown(server, lang, zh: "评价没有发布，评分和文字已保留", en: "Review not posted. Your rating and text are kept")
        case .unconfirmed:
            return L11TextPair.text(lang, zh: "未确认是否发布。可再次发布，不会重复", en: "Not confirmed. You can post again; it won't appear twice")
        case .already: return L11TextPair.text(lang, zh: "你已评价过这场活动", en: "You've already reviewed this event")
        case .unavailable: return L11TextPair.text(lang, zh: "暂时无法发布评价", en: "Reviews can't be posted right now")
        }
    }
}

/// `R.sec(评价, 写评价)`, the score line and the rows the server sent.
struct L11LiveReviewsSection: View {
    let activity: L11LiveActivity
    /// 写评价: nil leaves the button out (route closed or no writer).
    let write: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperSection(t("评价", "Reviews")) {
                if let write {
                    Button(action: write) { Text(t("写评价", "Write a review")) }
                        .buttonStyle(CheinPaperTintedButtonStyle())
                        .accessibilityIdentifier("activity.review.write")
                }
            }
            if activity.rating != nil || activity.reviewCount != nil { score }
            if !activity.reviews.isEmpty {
                CheinPaperList {
                    ForEach(Array(activity.reviews.enumerated()), id: \.element.id) { index, review in
                        row(review)
                            .overlay(alignment: .top) { if index > 0 { CheinPaperHairline() } }
                    }
                }
            } else if activity.reviewCount == 0 {
                CheinPaperList {
                    CheinPaperRow(t("还没有评价", "No reviews yet"), subtitle: t("参加后来写第一条", "Be the first after you go"),
                                  chevron: false, titleWeight: .semibold) { CheinPaperLeadIcon("star") }
                }
            }
        }
    }

    private var score: some View {
        HStack(alignment: .center, spacing: 12) {
            if let rating = activity.rating {
                Text(rating)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 4) {
                if let rating = activity.rating, let value = Double(rating) { CheinPaperStars(Int(value.rounded()), size: 12) }
                if let count = activity.reviewCount {
                    Text(t("\(count) 条评价", count == 1 ? "1 review" : "\(count) reviews"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                }
            }
        }
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.bottom, 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(scoreLabel))
    }

    private var scoreLabel: String {
        var parts: [String] = []
        if let rating = activity.rating { parts.append(t("评分 \(rating)", "Rated \(rating)")) }
        if let count = activity.reviewCount { parts.append(t("\(count) 条评价", count == 1 ? "1 review" : "\(count) reviews")) }
        return parts.joined(separator: ", ")
    }

    private func row(_ review: L11LiveReview) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { rowHead(review) }
                VStack(alignment: .leading, spacing: 4) { rowHead(review) }
            }
            if let text = review.text {
                Text(text)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(review.rating.map { (rating: Int) -> String in t("\(rating) 星", rating == 1 ? "1 star" : "\(rating) stars") } ?? ""))
    }

    @ViewBuilder
    private func rowHead(_ review: L11LiveReview) -> some View {
        Text(review.author ?? t("城瘾玩家", "Player"))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
        if let rating = review.rating {
            CheinPaperStars(rating, size: 10)
        }
        if let when = review.when {
            Text(when)
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .monospacedDigit()
        }
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

/// One picked photo: uploading until the server sends its address.
private struct L11ReviewPhoto: Identifiable, Equatable {
    let id = UUID()
    var url: String?
}

/// The `review` sheet: stars, text, photos, 发布. One send at a time; anything but a yes keeps what was typed.
struct L11LiveReviewSheet: View {
    let activityID: String
    let data: any L11CheckoutData
    /// Posted or not confirmed: the page reads the event again (score, count, rows).
    let reread: () -> Void
    let close: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var stars = 0
    @State private var text = ""
    @State private var photos: [L11ReviewPhoto] = []
    @State private var picked: [PhotosPickerItem] = []
    @State private var busy = false
    @State private var line: String?
    @State private var photoFailed = false
    @State private var asksClose = false

    private var uploading: Bool { photos.contains { $0.url == nil } }
    private var ready: Bool { L11ReviewRules.ready(stars: stars, text: text, uploading: uploading) }
    private var dirty: Bool { stars > 0 || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !photos.isEmpty }

    var body: some View {
        CheinSheetRoot {
            VStack(alignment: .leading, spacing: 14) {
                starRow
                TextField(t("写下你的真实体验", "How was it?"), text: $text, axis: .vertical)
                    .lineLimit(4...8)
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink)
                    .padding(16)
                    .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
                    .accessibilityLabel(Text(t("评价内容", "Review")))
                    .onChange(of: text) { _, value in
                        if value.utf16.count > L11ReviewRules.maximumText { text = Self.clipped(value) }
                    }
                    .disabled(busy)
                if data.reviewPhotosOpen { photoGrid }
                if photoFailed {
                    L11LiveLineRow(t("有图片没有上传成功", "A photo didn't upload"), symbol: "exclamationmark.triangle", separator: false)
                }
                if let line {
                    L11LiveLineRow(line, symbol: "exclamationmark.triangle", separator: false)
                        .accessibilityIdentifier("activity.review.line")
                }
                L11Pill(title: t("发布", "Post"), dimmed: !ready && !busy, busy: busy) { submit() }
                    .disabled(!ready || busy)
                    .accessibilityIdentifier("activity.review.post")
            }
            .padding(.horizontal, CheinPaperMetric.side)
            .padding(.bottom, CheinSpace.side)
            .cheinSheetBody()
            .cheinSheetBar(t("评价这场活动", "Review this event"), close: tryClose)
        }
        .interactiveDismissDisabled(busy || dirty)
        .cheinActions(t("放弃这条评价？", "Discard this review?"), isPresented: $asksClose,
                      actions: [CheinPopupAction(t("放弃", "Discard"), role: .destructive) { close() }],
                      cancel: t("继续编辑", "Keep editing"))
        .onChange(of: picked) { _, items in ingest(items) }
    }

    private var starRow: some View {
        HStack(spacing: 8) {
            ForEach(1...5, id: \.self) { (star: Int) in
                Button(action: { stars = star }) {
                    Image(systemName: star <= stars ? "star.fill" : "star")
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(star <= stars ? CheinPaper.gold : CheinPaper.ink3)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L11PressStyle())
                .accessibilityLabel(Text(t("\(star) 星", star == 1 ? "1 star" : "\(star) stars")))
                .accessibilityAddTraits(star == stars ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .disabled(busy)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(t("选择评分", "Rating")))
    }

    private var photoGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(Array(photos.enumerated()), id: \.element.id) { (offset: Int, photo: L11ReviewPhoto) in
                L11LiveCover(url: photo.url)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { if photo.url == nil { ProgressView().tint(CheinPaper.ink2) } }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        if photo.url != nil {
                            Button(action: { photos.removeAll { $0.id == photo.id } }) {
                                Image(systemName: "xmark")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinPaper.ink)
                                    .frame(width: 24, height: 24)
                                    .background(CheinPaper.ground.opacity(0.7), in: Circle())
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(L11PressStyle())
                            .accessibilityLabel(Text(t("删除第\(offset + 1)张图片", "Delete photo \(offset + 1)")))
                            .disabled(busy)
                        }
                    }
            }
            if photos.count < L11ReviewRules.maximumPhotos {
                PhotosPicker(selection: $picked, maxSelectionCount: max(1, L11ReviewRules.maximumPhotos - photos.count), matching: .images) {
                    VStack(spacing: 4) {
                        Image(systemName: "camera").font(.chein(.title3))
                        Text(t("照片", "Photo")).font(.chein(.caption))
                    }
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .aspectRatio(1, contentMode: .fit)
                    .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(L11PressStyle())
                .disabled(busy || uploading)
                .accessibilityLabel(Text(t("添加照片", "Add a photo")))
            }
        }
    }

    static func clipped(_ value: String) -> String {
        var out = ""
        for character in value {
            if out.utf16.count + String(character).utf16.count > L11ReviewRules.maximumText { break }
            out.append(character)
        }
        return out
    }

    private func tryClose() {
        guard !busy else { return }
        if dirty { asksClose = true } else { close() }
    }

    /// Each picked photo uploads in turn; a failed one leaves the grid and says so.
    private func ingest(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty, !uploading else { picked = []; return }
        let batch: [PhotosPickerItem] = Array(items.prefix(max(0, L11ReviewRules.maximumPhotos - photos.count)))
        picked = []
        photoFailed = false
        let slots: [L11ReviewPhoto] = batch.map { _ in L11ReviewPhoto(url: nil) }
        photos += slots
        Task { @MainActor in
            for (item, slot) in zip(batch, slots) {
                let raw: Data? = try? await item.loadTransferable(type: Data.self)
                var result: L11ReviewPhotoResult = .failed
                if let raw { result = await data.uploadReviewPhoto(raw) }
                guard let index = photos.firstIndex(where: { $0.id == slot.id }) else { continue }
                if case .uploaded(let url) = result { photos[index].url = url } else {
                    photos.remove(at: index)
                    photoFailed = true
                }
            }
        }
    }

    private func submit() {
        guard !busy, ready else { return }
        busy = true
        line = nil
        let body: String = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let urls: [String] = photos.compactMap(\.url)
        let score: Int = stars
        Task { @MainActor in
            let result: L11ReviewWriteResult = await data.postReview(activityID: activityID, rating: score, text: body, photos: urls)
            busy = false
            line = L11ReviewRules.line(result, lang)
            switch result {
            case .posted:
                reread()
                close()
            case .unconfirmed:
                reread()
            case .signIn, .refused, .already, .unavailable:
                break
            }
            if let line { AccessibilityNotification.Announcement(line).post() }
        }
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}
