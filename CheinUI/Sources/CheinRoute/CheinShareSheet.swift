import SwiftUI
import CheinDesign

/// The approved share sheet (分享) for every lane: × on the left, the title in the middle, one row of tiles. 发给朋友 comes
/// first when the page has a live item; 分享到… is the system sheet (WeChat and Moments come from it); copy link needs a link.
/// Present it in the kit's medium sheet.
public struct CheinShareSheet: View {
    public static let title = CheinCopy(zh: "分享", en: "Share")

    @Environment(\.cheinLang) private var lang
    private let name: String
    private let text: String
    private let link: String?
    private let friend: CheinSendToChatRequest?
    private let onCopied: () -> Void
    private let close: () -> Void

    public init(name: String, text: String, link: String?, friend: CheinSendToChatRequest? = nil,
                onCopied: @escaping () -> Void, close: @escaping () -> Void) {
        self.name = name
        self.text = text
        self.link = link
        self.friend = friend
        self.onCopied = onCopied
        self.close = close
    }

    public var body: some View {
        VStack(spacing: CheinRadius.s) {
            Text(Self.title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .overlay(alignment: .leading) { CheinGlassClose(action: close) }
                .padding(.horizontal, CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                    CheinShareFriendTarget(friend, close: close)
                    CheinShareTargets(title: name, text: text, link: link, onCopied: onCopied)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .padding(.vertical, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
