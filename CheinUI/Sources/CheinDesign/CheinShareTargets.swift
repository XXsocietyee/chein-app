import SwiftUI
#if canImport(UIKit)
import Photos
import UIKit
#endif

/// The real share actions for a page: the system share sheet (WeChat, Moments, Messages come from it) carrying the
/// text, the image when there is one, and the public link; copy link only while `CheinShareLink` has a base.
/// Nothing here reports a share that did not happen.
public struct CheinShareTargets: View {
    @Environment(\.cheinLang) private var lang
    private let title: String
    private let text: String
    private let link: String?
    private let image: Image?
    private let onCopied: () -> Void

    public static let shareTo = CheinCopy(zh: "分享到…", en: "Share to…")
    public static let copyLink = CheinCopy(zh: "复制链接", en: "Copy link")
    public static let copied = CheinCopy(zh: "已复制链接", en: "Link copied")

    /// `link` is usually `CheinShareLink.link(...)`; nil hides copy link and leaves the link out of the share.
    public init(title: String, text: String, link: String?, image: Image? = nil, onCopied: @escaping () -> Void) {
        self.title = title
        self.text = text
        self.link = link
        self.image = image
        self.onCopied = onCopied
    }

    public var body: some View {
        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
            share
            if let link {
                Button {
                    Self.copy(link)
                    onCopied()
                } label: {
                    target("link", Self.copyLink)
                }
                .buttonStyle(.plain)
                // Only the host: a whole referral link would be read aloud letter by letter.
                .accessibilityValue(Text(verbatim: Self.spokenHost(link)))
            }
        }
    }

    /// What VoiceOver says for a copy-link button: the link's host name, or nothing when it has none.
    public static func spokenHost(_ link: String) -> String {
        URL(string: link)?.host ?? ""
    }

    public static func copy(_ link: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = link
        #endif
    }

    @ViewBuilder private var share: some View {
        let message = Text(verbatim: [text, link].compactMap { $0 }.joined(separator: "\n"))
        if let image {
            ShareLink(item: image, message: message, preview: SharePreview(title, image: image)) {
                target("square.and.arrow.up", Self.shareTo)
            }
            .buttonStyle(.plain)
        } else if let link, let url = URL(string: link) {
            ShareLink(item: url, subject: Text(verbatim: title), message: Text(verbatim: text)) {
                target("square.and.arrow.up", Self.shareTo)
            }
            .buttonStyle(.plain)
        } else {
            ShareLink(item: text, subject: Text(verbatim: title)) {
                target("square.and.arrow.up", Self.shareTo)
            }
            .buttonStyle(.plain)
        }
    }

    private func target(_ symbol: String, _ label: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityHidden(true)
            Text(label.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: CheinSpace.rowHeight + CheinSpace.side, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 分享 that opens the system share sheet at once. For a page whose own share sheet would hold nothing but 分享到… and
/// 复制链接 (no picture, no poster, no 发给朋友, no other choice): the system sheet has copy already. It shares what
/// `CheinShareTargets` shares without a picture: the link with the text, or the text alone when there is no link.
public struct CheinShareNow<Label: View>: View {
    private let title: String
    private let text: String
    private let link: String?
    private let label: Label

    public init(title: String, text: String, link: String?, @ViewBuilder label: () -> Label) {
        self.title = title
        self.text = text
        self.link = link
        self.label = label()
    }

    public var body: some View {
        if let link, let url = URL(string: link) {
            ShareLink(item: url, subject: Text(verbatim: title), message: Text(verbatim: text)) { label }
        } else {
            ShareLink(item: text, subject: Text(verbatim: title)) { label }
        }
    }
}

/// Saves a rendered card to Photos with add-only access, asked when the player taps save.
@MainActor
public enum CheinPhotoSave {
    public static let saved = CheinCopy(zh: "已保存到相册", en: "Saved to Photos")
    public static let denied = CheinCopy(zh: "没有保存，请在设置里允许添加到相册", en: "Not saved. Allow adding to Photos in Settings")

    /// Renders `content` at 3x and saves it; false when rendering failed or access was refused.
    public static func save<Content: View>(_ content: Content) async -> Bool {
        #if canImport(UIKit)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        guard let data = renderer.uiImage?.jpegData(compressionQuality: 0.92) else { return false }
        return await write(data)
        #else
        return false
        #endif
    }

    /// Saves a loaded picture as it is (a post photo in the viewer), without rendering it again; false when it could
    /// not be encoded or access was refused. True only after Photos answered that the picture was added.
    public static func save(image: CGImage) async -> Bool {
        #if canImport(UIKit)
        guard let data = UIImage(cgImage: image).jpegData(compressionQuality: 0.95) else { return false }
        return await write(data)
        #else
        return false
        #endif
    }

    #if canImport(UIKit)
    private static func write(_ data: Data) async -> Bool {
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
