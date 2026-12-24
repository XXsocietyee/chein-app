import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// The approved channel page (`proto/pages/channel/discord.js`, `zz-messages.js`) in parts. `ChannelRoot` draws the sample
// servers with them, `U3ChannelLivePage` the signed-in person's own clubs and chats, so both are one page.

// MARK: - Back bar, loading, rail, panel

/// Owner 12-12: a channel page opened from another page has a way back.
struct L01ChanBackBar: View {
    let title: CheinCopy
    let label: CheinCopy
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack {
            Button(action: action) {
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left")
                        .font(.chein(.body, weight: .semibold))
                    L01Text(title)
                        .font(.chein(.body, weight: .medium))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.xs)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01PressStyle(scale: 0.94))
            .accessibilityLabel(Text(label.text(lang)))
            Spacer()
        }
        .padding(.horizontal, CheinRadius.xs)
    }
}

/// discord.js inner(): 5 rail squares, banner block, 6 bars.
struct L01ChanLoading: View {
    @Environment(\.cheinLang) private var lang
    private static let bars: [CGFloat] = [0.6, 0.8, 0.7, 0.5, 0.75, 0.65]

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: CheinRadius.xs) {
                ForEach(0..<5, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.card)
                        .fill(CheinColor.surface)
                        .frame(width: L01ChanMetric.icon, height: L01ChanMetric.icon)
                }
            }
            .padding(.vertical, CheinRadius.xs)
            .frame(width: L01ChanMetric.rail)
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                Rectangle()
                    .fill(CheinColor.surface)
                    .frame(height: L01ChanMetric.banner)
                GeometryReader { geo in
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        ForEach(Self.bars, id: \.self) { width in
                            CheinRadius.continuous(CheinRadius.xs)
                                .fill(CheinColor.surface)
                                .frame(width: geo.size.width * width, height: 18)
                        }
                    }
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.top, CheinRadius.xs)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinColor.surface.opacity(0.4))
            .clipShape(L01ChanPanelShape())
        }
        .modifier(L01ChanShimmer())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }
}

struct L01ChanRail<Content: View>: View {
    /// Room for the tab bar under the last button; the page over a game has none.
    var bottom: CGFloat = CheinSpace.rowHeight * 2
    @ViewBuilder let content: () -> Content
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: CheinRadius.xs, content: content)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, bottom)
        }
        .frame(width: L01ChanMetric.rail)
        // ui-3 (batch 25): the rail is plain; the club's blurred cover glowed dark red through it at the left edge.
        // The cover stays behind the panel only.
        .background(CheinColor.ground.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(CheinCopy(zh: "服务器", en: "Server").text(lang)))
    }
}

/// 消息 at the top of the rail, and the line under it.
struct L01ChanRailMessages: View {
    let selected: Bool
    let unread: Int
    let tap: () -> Void

    var body: some View {
        L01ChanRailButton(
            content: .symbol("message.fill"),
            tint: CheinColor.secondaryFill,
            selected: selected,
            unread: unread > 0,
            badge: unread,
            muted: false,
            label: unread > 0
                ? CheinCopy(zh: "消息，\(unread) 条未读", en: "Messages, \(unread) unread")
                : CheinCopy(zh: "消息", en: "Messages"),
            dm: true,
            tap: tap
        )
        Capsule()
            .fill(CheinColor.secondaryFill)
            .frame(width: 32, height: 2)
            .padding(.vertical, 2)
    }
}

struct L01ChanPanelFrame: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(alignment: .top) {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial)
                    CheinColor.surface.opacity(0.56)
                }
                .clipShape(L01ChanPanelShape())
                .overlay(L01ChanPanelShape().stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            }
            .clipShape(L01ChanPanelShape())
            // ref handoff/parity-ref-1220/all/channel.jpg: the panel and its list run on under the dock (the dock is a
            // bottom safe-area inset; every panel list already ends with dock-height padding), no hard edge above it.
            .ignoresSafeArea(.container, edges: .bottom)
    }
}

// MARK: - Server panel

struct L01ChanServerBanner<Picture: View>: View {
    let name: CheinCopy
    let line: CheinCopy
    /// The green dot before the line; only with a real number of people online.
    let online: Bool
    let muted: Bool
    let tint: Color
    /// nil: the name is not a button.
    let tap: (() -> Void)?
    /// Gets the button's frame; nil: no menu button.
    let menu: ((CGRect) -> Void)?
    /// The live page's ⋯: a system `Menu` with these items, in place of `menu` (audit 8).
    var items: [L01ChanLiftItem]? = nil
    @ViewBuilder let picture: () -> Picture
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility sizes the banner grows with its name and member line (audit 13); only the picture layers
        // are clipped. At other sizes it keeps its fixed 128 pt.
        HStack(alignment: .bottom, spacing: CheinRadius.xs) {
            if let tap {
                Button(action: tap) { title }
                    .buttonStyle(L01PressStyle(scale: 0.97))
                    .accessibilityLabel(Text(CheinCopy(zh: "服务器信息", en: "Server info").text(lang)))
                    .accessibilityValue(Text(name.text(lang)))
            } else {
                title.accessibilityElement(children: .combine)
            }
            if let items, !items.isEmpty {
                L01ChanGlassMenu(symbol: "ellipsis", label: CheinCopy(zh: "服务器菜单", en: "Server menu"), items: items)
            } else if let menu {
                L01ChanAnchor { frame in
                    L01ChanGlassButton(symbol: "ellipsis", label: CheinCopy(zh: "服务器菜单", en: "Server menu")) { menu(frame()) }
                }
            }
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: L01ChanMetric.banner, alignment: .bottomLeading)
        .frame(height: typeSize.isAccessibilitySize ? nil : L01ChanMetric.banner, alignment: .bottomLeading)
        .background(alignment: .bottomLeading) {
            ZStack(alignment: .bottomLeading) {
                // `.dc-banner{background:center 30%/cover}` over the raised fill, then its ::before 5% → 72% scrim.
                tint.opacity(0.35)
                picture()
                    .accessibilityHidden(true)
                LinearGradient(colors: [CheinColor.ground.opacity(0.05), CheinColor.ground.opacity(0.72)], startPoint: .top, endPoint: .bottom)
            }
        }
        .clipped()
        .animation(reduce ? nil : CheinMotion.pop, value: muted)
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                L01Text(name)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.leading)
                if muted {
                    Image(systemName: "bell.slash.fill")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .transition(.scale.combined(with: .opacity))
                }
                if tap != nil {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            if !line.text(lang).isEmpty {
                HStack(spacing: 6) {
                    if online {
                        Circle().fill(CheinColor.success).frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    }
                    L01Text(line)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct L01ChanCategoryHead: View {
    let title: CheinCopy
    let closed: Bool
    let toggle: () -> Void
    /// ＋ creates a channel in the category; nil: no such button.
    let add: (() -> Void)?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 0) {
            Button(action: toggle) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.down")
                        .font(.chein(.caption, weight: .bold))
                        .rotationEffect(.degrees(closed ? -90 : 0))
                    L01Text(title)
                        .font(.chein(.caption, weight: .bold))
                        .tracking(0.6)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.leading, CheinRadius.s)
                // `.dc-cath`: 4 pt padding around a 12 px label (the tap area stays full width).
                .frame(maxWidth: .infinity, minHeight: CheinRadius.l, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01PressStyle(scale: 0.98))
            .accessibilityValue(Text(closed
                ? CheinCopy(zh: "已收起", en: "Collapsed").text(lang)
                : CheinCopy(zh: "已展开", en: "Expanded").text(lang)))
            if let add {
                L01IconButton(
                    system: "plus",
                    label: CheinCopy(zh: "在\(title.zh)中创建频道", en: "Create channel in \(title.en)"),
                    action: add
                )
                .foregroundStyle(CheinColor.textSecondary)
                .scaleEffect(0.8)
                .padding(.vertical, -CheinRadius.xs)
                .padding(.trailing, CheinRadius.xs / 2)
            }
        }
    }
}

struct L01ChanRoomLabel: View {
    let name: CheinCopy
    let symbol: String
    var locked = false
    let muted: Bool
    let unread: Bool
    let count: Int
    let countLabel: CheinCopy
    /// The room is being opened (its chat is asked from the server): a spinner in place of the count.
    var busy = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .medium))
                .frame(width: 22)
                .opacity(unread ? 1 : 0.75)
            L01Text(name)
                .font(.chein(.subhead, weight: unread ? .semibold : .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            if locked {
                Image(systemName: "lock.fill")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            if muted {
                Image(systemName: "bell.slash")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            if busy {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在打开", en: "Opening").text(lang)))
                    .transition(.opacity)
            } else if count > 0 {
                L01ChanCount(value: count, muted: false)
                    .accessibilityLabel(Text(countLabel.text(lang)))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .foregroundStyle(unread || count > 0 ? CheinColor.textPrimary : CheinColor.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: CheinSpace.side * 2 + 3)
        .overlay(alignment: .leading) {
            Capsule()
                .fill(CheinColor.textPrimary)
                .frame(width: 4, height: unread ? 8 : 0)
                .offset(x: -CheinRadius.xs)
                .animation(reduce ? nil : CheinMotion.pop, value: unread)
        }
    }
}

// MARK: - Messages panel

struct L01ChanMessagesHead: View {
    let write: () -> Void
    /// Gets the button's frame (the sample page's lift menu).
    var more: ((CGRect) -> Void)? = nil
    /// The live page's ⋯: a system `Menu` with these items (audit 8). Empty: no ⋯ at all. nil: the sample page's lift.
    var items: [L01ChanLiftItem]? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let header = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs))
        header {
            L01Text(CheinCopy(zh: "消息", en: "Messages"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: CheinRadius.xs) }
            HStack(spacing: CheinRadius.xs) {
                L01ChanGlassButton(symbol: "pencil", label: CheinCopy(zh: "新消息", en: "New messages"), action: write)
                if let items {
                    // Live: no items (signed out) draws no ⋯, never a button that does nothing.
                    if !items.isEmpty {
                        L01ChanGlassMenu(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), items: items)
                    }
                } else {
                    L01ChanAnchor { frame in
                        L01ChanGlassButton(symbol: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { more?(frame()) }
                    }
                }
            }
            .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.s)
        .padding(.top, CheinRadius.s)
        .padding(.bottom, 2)
    }
}

/// `.msgx-row`.
struct L01ChanMessageRow: View {
    let item: L01ChanItem
    let count: Int
    let muted: Bool
    let status: L01ChanStatus?
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        let heading = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        let detail = typeSize.isAccessibilitySize ? stacked : AnyLayout(HStackLayout(alignment: .center, spacing: CheinRadius.xs))
        return HStack(alignment: typeSize.isAccessibilitySize ? .top : .center, spacing: 11) {
            ZStack(alignment: .bottomTrailing) {
                if let symbol = item.symbol {
                    Image(systemName: symbol)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(item.tint, in: Circle())
                } else if let picture = item.picture {
                    CheinPicture(picture)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .clipShape(Circle())
                } else if let avatar = item.avatar {
                    CheinRemotePicture(url: avatar) { _ in
                        L01ChanAvatar(glyph: item.glyph, tint: item.tint, size: CheinHit.minimum)
                    }
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .clipShape(Circle())
                } else {
                    L01ChanAvatar(glyph: item.glyph, tint: item.tint, size: CheinHit.minimum)
                }
                if let badge = item.badge {
                    Image(systemName: badge)
                        .font(.chein(.caption, weight: .bold))
                        .imageScale(.small)
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 20, height: 20)
                        .background(item.badgeTint, in: Circle())
                        .overlay(Circle().stroke(CheinColor.surface, lineWidth: 2.5))
                        .offset(x: 3, y: 3)
                }
            }
            .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                heading {
                    Text(item.title.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: true)
                    if let tag = item.tag {
                        L01ChanTag(title: tag, symbol: item.kind == .sent || item.kind == .outvite ? "paperplane.fill" : nil, tone: .neutral)
                    }
                    if muted {
                        Image(systemName: "bell.slash.fill")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityLabel(Text(CheinCopy(zh: "已开启免打扰", en: "Do Not Disturb on").text(lang)))
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                    Text(item.time.text(lang))
                        .font(.chein(.caption).monospacedDigit())
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                }
                // An empty body is a row with no second line: the title centres, the row keeps its 64 pt; an unread
                // count still sits on the second line, where `.msgx-row .bt` puts it.
                if !item.body.text(lang).isEmpty || hasTrailing {
                    detail {
                        Text(item.body.text(lang))
                            .font(.chein(.footnote))
                            .lineSpacing(1.5)
                            .foregroundStyle(count > 0 ? CheinColor.textSecondary : CheinColor.textTertiary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        trailing
                    }
                }
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var hasTrailing: Bool {
        switch item.kind {
        case .conv, .note: count > 0
        default: status != nil
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch item.kind {
        case .conv:
            if count > 0 {
                L01ChanCount(value: count, muted: muted)
                    .transition(.scale.combined(with: .opacity))
            }
        case .note:
            if count > 0 {
                Circle()
                    .fill(CheinColor.accent)
                    .frame(width: 10, height: 10)
                    .accessibilityLabel(Text(CheinCopy(zh: "未读", en: "Unread").text(lang)))
                    .transition(.scale.combined(with: .opacity))
            }
        default:
            if let status {
                L01ChanStatusChip(status: status)
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }
}
