import SwiftUI
import CheinDesign

/// The approved share sheet (分享) for every lane: × on the left, the title in the middle, one row of tiles. 发给朋友 comes
/// first when the page has a live item; 分享到… is the system sheet (WeChat and Moments come from it); copy link needs a link.
/// Present it with `cheinShareSheet`.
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
        VStack(spacing: CheinSpace.titleToContent) {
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
        .padding(.top, CheinSpace.side * 2)
        .padding(.bottom, CheinRadius.xs)
        .frame(maxWidth: .infinity)
    }
}

extension View {
    /// The page's share sheet, as tall as its content (approved: 221 pt), and, after 发给朋友, the friend picker over the same page.
    public func cheinShareSheet<Item: Identifiable, Sheet: View>(
        item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Sheet
    ) -> some View {
        modifier(CheinShareSheetHost(item: item, sheet: content))
    }

    public func cheinShareSheet<Sheet: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Sheet) -> some View {
        cheinShareSheet(item: Binding(
            get: { isPresented.wrappedValue ? CheinShareShown() : nil },
            set: { if $0 == nil { isPresented.wrappedValue = false } }
        )) { _ in content() }
    }
}

private struct CheinShareShown: Identifiable { let id = 0 }

private struct CheinShareSheetHost<Item: Identifiable, Sheet: View>: ViewModifier {
    @Binding var item: Item?
    let sheet: (Item) -> Sheet
    @Environment(\.cheinSendToChat) private var sendToChat
    @Environment(\.cheinLang) private var lang
    @State private var handover = CheinSendToChatHandover()
    @State private var toasts: [CheinToast] = []

    func body(content: Content) -> some View {
        content
            .sheet(item: $item, onDismiss: { handover.shareSheetClosed() }) { item in
                CheinShareSheetFrame { sheet(item) }
                    .environment(\.cheinChooseFriend, { handover.choose($0) })
            }
            .cheinSheet(item: $handover.open, kind: .tall) { request in
                sendToChat?.picker(request) { toasts.append(CheinToast(title: $0.text(lang), kind: .success)) }
            }
            .overlay(alignment: .top) { CheinToastStack(toasts: $toasts) }
    }
}

/// The height of the content, like the kit's `cheinInfoSheet`; the system's own sheet material.
private struct CheinShareSheetFrame<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 190

    var body: some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .frame(maxHeight: .infinity, alignment: .top)
            .presentationDetents([.height(height)])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(CheinRadius.sheet)
    }
}
