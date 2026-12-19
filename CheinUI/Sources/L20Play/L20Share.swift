import CheinDesign
import SwiftUI
#if canImport(UIKit)
import Photos
import UIKit
#endif

/// What the play share card shows: the recap on screen. Never a phone number, a route line or a live position.
struct L20ShareSubject: Equatable {
    let mode: String
    let modeName: String
    let title: String
    let when: String
    let stats: [L20ShareStat]
    let glyph: String
    /// Server topic id from the page params; nil shares the base link only.
    let topicID: Int?
}

struct L20ShareStat: Equatable {
    let value: String
    let label: String
}

/// The two exported shapes: 3:4 for chats and feeds, 9:16 for stories. Point sizes render at 3x (1080 px wide).
enum L20ShareRatio: String, CaseIterable, Identifiable {
    case feed, story

    var id: String { rawValue }

    var size: CGSize {
        switch self {
        case .feed: CGSize(width: 360, height: 480)
        case .story: CGSize(width: 360, height: 640)
        }
    }

    var label: CheinCopy {
        switch self {
        case .feed: L20Copy.both("3:4 图片", "3:4 image")
        case .story: L20Copy.both("9:16 图片", "9:16 image")
        }
    }
}

extension L20Session {
    var shareSubject: L20ShareSubject {
        let mode = pageID == "play-recap" ? state : (pageID.hasPrefix("fe-") ? "explore" : "normal")
        let recap = playRecap(for: mode)
        return L20ShareSubject(
            mode: recap.mode,
            modeName: recap.modeName,
            title: recap.title,
            when: recap.when,
            stats: recap.stats.map { L20ShareStat(value: $0.0, label: $0.1) },
            glyph: recap.glyph,
            topicID: (params["topicId"] ?? params["topic"]).flatMap { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
        )
    }

    /// The short `/t/{id}` link while its region host and flags are on.
    var shareTarget: CheinShareTarget? {
        guard let topic = shareSubject.topicID else { return nil }
        let target = CheinShareTarget.topic(id: topic)
        return CheinShareLinkBuilder.current.url(target) == nil ? nil : target
    }

    /// The short link when available, else `QUESTIFY_SHARE_BASE_URL` + the topic page the AASA claims
    /// (docs/release/AASA.md); nil while neither is set.
    var shareLink: String? {
        if let target = shareTarget, let url = CheinShareLinkBuilder.current.url(target) { return url.absoluteString }
        guard let topic = shareSubject.topicID else { return CheinShareLink.link() }
        return CheinShareLink.link("pages/topic/index/index?id=\(topic)")
    }
}

/// The exported card. Fixed sizes on purpose: `ImageRenderer` draws it at a set pixel size.
struct L20ShareCard: View {
    let subject: L20ShareSubject
    let ratio: L20ShareRatio
    let link: String?
    let lang: CheinLang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(alignment: .top) {
                Text(verbatim: lang == .en ? "CHEIN" : "城瘾")
                    .font(.chein(.footnote, weight: .heavy))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.6))
                Spacer(minLength: 0)
                Text(verbatim: subject.glyph)
                    .font(.chein(.title2, weight: .black))
                    .fontDesign(.serif)
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(width: CheinSpace.hit + 4, height: CheinSpace.hit + 4)
                    .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.xs))
                    .rotationEffect(.degrees(-6))
            }
            Spacer(minLength: 0)
            Text(L20Copy.s(subject.modeName).text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.primaryText.opacity(0.6))
            Text(L20Copy.s(subject.title).text(lang))
                .font(.chein(.largeTitle, weight: .heavy))
                .fontDesign(.serif)
                .foregroundStyle(CheinColor.primaryText)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
            Text(L20Copy.s(subject.when).text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.primaryText.opacity(0.6))
            HStack(spacing: CheinRadius.s) {
                ForEach(Array(subject.stats.prefix(3).enumerated()), id: \.offset) { _, stat in
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        Text(L20Copy.s(stat.value).text(lang))
                            .font(.chein(.title2, weight: .heavy))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(L20Copy.s(stat.label).text(lang))
                            .font(.chein(.caption))
                            .opacity(0.6)
                            .lineLimit(1)
                    }
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.top, CheinRadius.s)
            if ratio == .story { Spacer(minLength: 0) }
            HStack(alignment: .bottom) {
                Text(verbatim: link.flatMap { URL(string: $0)?.host } ?? (lang == .en ? "Chein · city play" : "城瘾 · 城市游玩"))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText.opacity(0.5))
                Spacer(minLength: 0)
                #if canImport(UIKit)
                if let link, let qr = CheinShareQR.image(link, side: CheinSpace.hit + 12) {
                    Image(uiImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: CheinSpace.hit + 12, height: CheinSpace.hit + 12)
                        .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        .accessibilityLabel(Text(verbatim: lang == .en ? "QR code for the link" : "链接二维码"))
                }
                #endif
            }
        }
        .padding(CheinSpace.sectionTop)
        .frame(width: ratio.size.width, height: ratio.size.height, alignment: .topLeading)
        .background(CheinColor.primaryFill)
        .environment(\.colorScheme, .light)
        .dynamicTypeSize(.large)
    }
}

@MainActor
enum L20ShareExport {
    #if canImport(UIKit)
    static func image(_ subject: L20ShareSubject, ratio: L20ShareRatio, link: String?, lang: CheinLang) -> UIImage? {
        let renderer = ImageRenderer(content: L20ShareCard(subject: subject, ratio: ratio, link: link, lang: lang))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }

    /// Add-only Photos access, asked when the player taps save.
    static func save(_ image: UIImage) async -> Bool {
        guard let data = image.jpegData(compressionQuality: 0.92) else { return false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return true
        } catch {
            return false
        }
    }
    #endif
}

/// The real share actions: system share of the exported card (WeChat, Messages, Moments come from the system sheet),
/// save to Photos, and copy link only while `QUESTIFY_SHARE_BASE_URL` is set.
struct L20ShareActions: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var ratio: L20ShareRatio = .feed
    #if canImport(UIKit)
    @State private var images: [L20ShareRatio: UIImage] = [:]
    #endif

    var body: some View {
        let subject = session.shareSubject
        let link = session.shareLink
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L20ShareCard(subject: subject, ratio: ratio, link: link, lang: lang)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .scaleEffect(ratio == .feed ? 0.62 : 0.5)
                .frame(width: ratio.size.width * (ratio == .feed ? 0.62 : 0.5), height: ratio.size.height * (ratio == .feed ? 0.62 : 0.5))
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(L20Copy.both("分享卡片", "Share card").text(lang)))
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(L20ShareRatio.allCases) { option in
                    CheinChip(option.label.text(lang), isOn: ratio == option) { ratio = option }
                }
            }
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                #if canImport(UIKit)
                if let image = images[ratio] {
                    let shown = Image(uiImage: image)
                    let title = L20Copy.s(subject.title).text(lang)
                    if let target = session.shareTarget, let url = link.flatMap(URL.init(string:)) {
                        Tap(action: {
                            CheinShareSheet.present(link: CheinShareLinkItem(url: url, title: title, image: image), image: image) { type, completed in
                                if completed { CheinShareFunnel.report(.shareCreated(target, channel: type?.rawValue ?? "unknown")) }
                            }
                        }, haptic: .light) {
                            choice("square.and.arrow.up", L20Copy.both("分享到…", "Share to…"))
                        }
                    } else {
                        ShareLink(item: shown, message: link.map { Text(verbatim: $0) }, preview: SharePreview(title, image: shown)) {
                            choice("square.and.arrow.up", L20Copy.both("分享到…", "Share to…"))
                        }
                        .buttonStyle(.plain)
                    }
                    Tap(action: { Task { await save(image) } }, haptic: .light) {
                        choice("square.and.arrow.down", L20Copy.both("保存图片", "Save image"))
                    }
                }
                #endif
                if let link {
                    Tap(action: { copy(link) }, haptic: .light) {
                        choice("link", L20Copy.both("复制链接", "Copy link"))
                    }
                }
            }
        }
        #if canImport(UIKit)
        .task(id: "\(subject.title)|\(link ?? "")|\(lang)") {
            var next: [L20ShareRatio: UIImage] = [:]
            for option in L20ShareRatio.allCases {
                next[option] = L20ShareExport.image(subject, ratio: option, link: link, lang: lang)
            }
            images = next
        }
        #endif
    }

    private func choice(_ icon: String, _ label: CheinCopy) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: icon)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .frame(minWidth: CheinHit.minimum)
        }
        .accessibilityElement(children: .combine)
    }

    #if canImport(UIKit)
    private func save(_ image: UIImage) async {
        if await L20ShareExport.save(image) {
            session.report(L20Copy.both("已保存到相册", "Saved to Photos"), haptic: .success)
        } else {
            session.report(L20Copy.both("没有保存，请在设置里允许添加到相册", "Not saved. Allow adding to Photos in Settings"), haptic: .warning)
        }
    }
    #endif

    private func copy(_ link: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = link
        #endif
        if let target = session.shareTarget { CheinShareFunnel.report(.shareCreated(target, channel: "copy_link")) }
        session.report(L20Copy.both("已复制链接", "Link copied"), haptic: .success)
    }
}

/// Saves the 3:4 card for buttons outside the share sheet (poster sheet, recap card).
@MainActor
enum L20ShareSave {
    static func card(_ session: L20Session, lang: CheinLang) {
        #if canImport(UIKit)
        guard let image = L20ShareExport.image(session.shareSubject, ratio: .feed, link: session.shareLink, lang: lang) else {
            session.report(L20Copy.both("图片没有生成，请再试一次", "The image wasn't made. Try again"), haptic: .warning)
            return
        }
        Task {
            if await L20ShareExport.save(image) {
                session.report(L20Copy.both("已保存到相册", "Saved to Photos"), haptic: .success)
            } else {
                session.report(L20Copy.both("没有保存，请在设置里允许添加到相册", "Not saved. Allow adding to Photos in Settings"), haptic: .warning)
            }
        }
        #endif
    }
}
