import SwiftUI
import CheinDesign
import CheinRoute

// The approved `checkout` look (proto ticketing-a/zzz-r2-1219f.js `checkout`, native copy `CheckoutView.swift`) as
// public parts, so the live sign-up in the app (`RegistrationSheetView`) and CheinHost's `@live` pictures draw the
// same pieces. No Core type, no request, no state of their own beyond a press haptic: the caller owns every rule.

/// `.r2-sec` title above a group, with an optional trailing value (`1/1`).
public struct L11LiveSectionTitle: View {
    private let title: String
    private let trailing: String?

    public init(_ title: String, trailing: String? = nil) {
        self.title = title
        self.trailing = trailing
    }

    public var body: some View {
        CheinPaperSection(title) {
            if let trailing {
                Text(trailing)
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
            }
        }
    }
}

/// The event row at the top: 48 pt picture, name, `date · place`, chevron when it opens the place.
public struct L11LiveEventRow<Picture: View>: View {
    private let name: String
    private let line: String?
    private let action: (() -> Void)?
    private let picture: Picture

    public init(name: String, line: String?, action: (() -> Void)? = nil, @ViewBuilder picture: () -> Picture) {
        self.name = name
        self.line = line
        self.action = action
        self.picture = picture()
    }

    public var body: some View {
        CheinPaperList {
            CheinPaperRow(name, subtitle: line, chevron: action != nil, titleWeight: .semibold, action: action) {
                picture
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
        .padding(.top, 8)
    }
}

/// A person in the 参与人 group: lead person tile, name, masked phone, chevron when it opens the choice.
public struct L11LivePersonRow: View {
    private let name: String
    private let phone: String?
    private let separator: Bool
    private let action: (() -> Void)?

    public init(name: String, phone: String?, separator: Bool = false, action: (() -> Void)? = nil) {
        self.name = name
        self.phone = phone
        self.separator = separator
        self.action = action
    }

    public var body: some View {
        CheinPaperRow(name, subtitle: phone, chevron: action != nil, separator: separator ? 70 : nil,
                      titleWeight: .semibold, action: action) {
            CheinPaperLeadIcon("person.fill")
        }
    }
}

/// `选择参与人` / `新增参与人`: the plus tile and the title in ink; `missing` adds `还差 n 位` once the player tried.
public struct L11LiveAddRow: View {
    private let title: String
    private let detail: String?
    private let separator: Bool
    private let action: () -> Void

    public init(_ title: String, detail: String? = nil, separator: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.separator = separator
        self.action = action
    }

    public var body: some View {
        CheinPaperRow(title, subtitle: detail, separator: separator ? 70 : nil, titleWeight: .semibold, action: action) {
            CheinPaperLeadIcon("plus")
        }
    }
}

/// `R2.kv` inside a group: label left, value right (tabular), chevron when it acts. `strong` is the 合计 row.
public struct L11LiveValueRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let title: String
    private let detail: String?
    private let value: String
    private let strong: Bool
    private let struck: Bool
    private let separator: Bool
    private let action: (() -> Void)?

    public init(_ title: String, detail: String? = nil, value: String, strong: Bool = false, struck: Bool = false,
                separator: Bool = true, action: (() -> Void)? = nil) {
        self.title = title
        self.detail = detail
        self.value = value
        self.strong = strong
        self.struck = struck
        self.separator = separator
        self.action = action
    }

    public var body: some View {
        Group {
            if let action {
                Button(action: action) { row }
                    .buttonStyle(CheinPaperRowPress())
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
        .overlay(alignment: .top) {
            if separator { CheinPaperHairline() }
        }
    }

    /// AX5: the value goes under the title with the full width, so an amount never breaks inside its digits.
    private var stacked: Bool { typeSize.isAccessibilitySize }

    private var row: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if stacked { valueText }
            }
            // No layout priority here: the greedy title took the whole row and a value that may wrap stood in no width,
            // one character per line (QA-487).
            .frame(maxWidth: .infinity, alignment: .leading)
            if !stacked { valueText }
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: strong ? 68 : 56, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var valueText: some View {
        if strong {
            Text(value)
                .font(.cheinNumber(28, relativeTo: .title))
                .monospacedDigit()
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(stacked ? .leading : .trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        } else {
            Text(value)
                .font(.chein(.body, weight: .bold))
                .monospacedDigit()
                .strikethrough(struck)
                .foregroundStyle(struck ? CheinPaper.ink3 : CheinPaper.ink)
                .multilineTextAlignment(stacked ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A plain line inside a group (one short state: 正在确认价格, 候补排队中 …), with an optional trailing action word.
public struct L11LiveLineRow: View {
    private let text: String
    private let symbol: String?
    private let busy: Bool
    private let actionTitle: String?
    private let destructive: Bool
    private let separator: Bool
    private let action: (() -> Void)?

    public init(_ text: String, symbol: String? = nil, busy: Bool = false, actionTitle: String? = nil,
                destructive: Bool = false, separator: Bool = true, action: (() -> Void)? = nil) {
        self.text = text
        self.symbol = symbol
        self.busy = busy
        self.actionTitle = actionTitle
        self.destructive = destructive
        self.separator = separator
        self.action = action
    }

    public var body: some View {
        HStack(spacing: 10) {
            if busy {
                ProgressView()
                    .controlSize(.small)
                    .tint(CheinPaper.ink2)
            } else if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(destructive ? CheinPaper.danger : CheinPaper.ink)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .buttonStyle(CheinPaperRowPress())
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .overlay(alignment: .top) {
            if separator { CheinPaperHairline() }
        }
    }
}

/// A whole-width action inside a group (`刷新状态`, `退出候补`, `放弃名额`): 52 pt, ink or danger.
public struct L11LiveActionRow: View {
    private let title: String
    private let destructive: Bool
    private let enabled: Bool
    private let action: () -> Void

    public init(_ title: String, destructive: Bool = false, enabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.destructive = destructive
        self.enabled = enabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(destructive ? CheinPaper.danger : CheinPaper.ink)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.38)
        .overlay(alignment: .top) { CheinPaperHairline() }
    }
}

/// `status(...)`: one card with an icon well, title, one line and an optional trailing action word.
public struct L11LiveStatusRow: View {
    private let symbol: String
    private let title: String
    private let detail: String?
    private let value: String?
    private let action: (() -> Void)?

    public init(symbol: String, title: String, detail: String? = nil, value: String? = nil, action: (() -> Void)? = nil) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.value = value
        self.action = action
    }

    public var body: some View {
        L11StatusRow(symbol: symbol, title: title, sub: detail, value: value, action: action)
            .padding(.bottom, 12)
    }
}

/// A page-level state (loading failed, no ticket, closed, signed out): symbol, one title, at most one line, one action.
public struct L11LiveStatus: View {
    private let symbol: String
    private let title: String
    private let detail: String?
    private let actionTitle: String?
    private let busy: Bool
    private let action: (() -> Void)?

    public init(symbol: String, title: String, detail: String? = nil, actionTitle: String? = nil, busy: Bool = false,
                action: (() -> Void)? = nil) {
        self.symbol = symbol
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.busy = busy
        self.action = action
    }

    public var body: some View {
        L11Status(systemImage: symbol, title: title, detail: detail, actionTitle: actionTitle, busy: busy, action: action)
    }
}

/// `R2.skeleton(.list)` while the first reads run.
public struct L11LiveSkeleton: View {
    public init() {}
    public var body: some View { L11Skeleton(kind: .list) }
}

/// `R2.note`: the ⓘ line under the groups that opens the rules in a small sheet.
public struct L11LiveNote: View {
    private let title: String
    private let text: String

    public init(title: String, text: String) {
        self.title = title
        self.text = text
    }

    public var body: some View {
        L11PaperNote(title: title, text: text)
            .padding(.top, 8)
    }
}

/// The page ground and scroll of the approved pushed pages.
public struct L11LiveScroll<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        L11Scroll {
            VStack(alignment: .leading, spacing: 0) { content() }
        }
    }
}

/// The dock: everything the player decides on last (consent, reason, method) above one main button.
public struct L11LiveDock<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        L11Dock(solid: true) {
            VStack(alignment: .leading, spacing: 6) { content() }
        }
    }
}

/// `.r2-btn.primary`: the one main button of the dock (white capsule, 38 % when it cannot act, spinner while busy).
public struct L11LiveDockButton: View {
    private let title: String
    private let systemImage: String?
    private let enabled: Bool
    private let busy: Bool
    private let action: () -> Void

    public init(_ title: String, systemImage: String? = nil, enabled: Bool = true, busy: Bool = false,
                action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.enabled = enabled
        self.busy = busy
        self.action = action
    }

    public var body: some View {
        L11DockButton(title: title, systemImage: systemImage, enabled: enabled, busy: busy, action: action)
    }
}

/// The consent line pinned above the main button: the paper radio, never on by default (the caller's value).
public struct L11LiveConsentLine: View {
    @Environment(\.cheinLang) private var lang
    private let text: String
    private let isOn: Bool
    private let alert: Bool
    private let enabled: Bool
    private let toggle: () -> Void

    public init(_ text: String, isOn: Bool, alert: Bool = false, enabled: Bool = true, toggle: @escaping () -> Void) {
        self.text = text
        self.isOn = isOn
        self.alert = alert
        self.enabled = enabled
        self.toggle = toggle
    }

    public var body: some View {
        Button(action: toggle) {
            HStack(alignment: .center, spacing: 8) {
                CheinPaperRadio(isOn: isOn)
                    .scaleEffect(0.8)
                    .overlay {
                        Circle()
                            .strokeBorder(CheinPaper.danger, lineWidth: alert && !isOn ? 1.5 : 0)
                            .frame(width: 20, height: 20)
                    }
                Text(text)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L11PressStyle())
        .disabled(!enabled)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(Text(isOn ? CheinCopy(zh: "已同意", en: "On").text(lang) : CheinCopy(zh: "未同意", en: "Off").text(lang)))
    }
}

/// One short line in the dock above the button (the reason it cannot act yet, 商家暂停营业 …).
public struct L11LiveDockLine: View {
    private let text: String
    private let detail: String?
    private let symbol: String
    private let actionTitle: String?
    private let action: (() -> Void)?

    /// `detail`: the one line under a short title, e.g. the server's reason for a refusal (ui-3 review 12-24).
    public init(_ text: String, detail: String? = nil, symbol: String = "info.circle", actionTitle: String? = nil,
                action: (() -> Void)? = nil) {
        self.text = text
        self.detail = detail
        self.symbol = symbol
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .foregroundStyle(CheinPaper.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(minHeight: CheinHit.minimum)
            }
        }
        .font(.chein(.caption))
        .foregroundStyle(CheinPaper.ink2)
        .frame(minHeight: 28)
    }
}

/// One ticket of the live choice: name, one line (session · left / 已售罄), the price text, off when it cannot be taken.
public struct L11LiveTicketOption: Identifiable, Equatable, Sendable {
    public let id: Int
    public let name: String
    public let line: String?
    public let price: String
    public let off: Bool

    public init(id: Int, name: String, line: String?, price: String, off: Bool) {
        self.id = id
        self.name = name
        self.line = line
        self.price = price
        self.off = off
    }
}

/// 选择票种 in the kit's sheet frame (× leading, centred title, body as tall as its rows): radio rows in one card,
/// the price on the right. Tapping a row picks it; the caller closes the sheet and quotes again.
public struct L11LiveTicketSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    private let options: [L11LiveTicketOption]
    private let selectedID: Int?
    private let onPick: (Int) -> Void
    private let onClose: () -> Void

    public init(options: [L11LiveTicketOption], selectedID: Int?, onPick: @escaping (Int) -> Void,
                onClose: @escaping () -> Void) {
        self.options = options
        self.selectedID = selectedID
        self.onPick = onPick
        self.onClose = onClose
    }

    public var body: some View {
        CheinSheetRoot {
            CheinPaperList {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                    row(option, index: index)
                }
            }
            .padding(.bottom, CheinSpace.side)
            .cheinSheetBody()
            .cheinSheetBar(CheinCopy(zh: "选择票种", en: "Choose a ticket type").text(lang), close: onClose)
        }
    }

    private func row(_ option: L11LiveTicketOption, index: Int) -> some View {
        let selected = option.id == selectedID
        return Button {
            onPick(option.id)
        } label: {
            HStack(spacing: 14) {
                L11PaperRadio(isOn: selected)
                VStack(alignment: .leading, spacing: 3) {
                    Text(option.name)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let line = option.line, !line.isEmpty {
                        Text(line)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // AX5: the price under the name, never squeezed into a column beside it.
                    if typeSize.isAccessibilitySize { price(option) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !typeSize.isAccessibilitySize { price(option) }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
            .opacity(option.off ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("registration.ticketSheet.row.\(option.id)")
        .overlay(alignment: .top) {
            if index > 0 { CheinPaperHairline(inset: 54) }
        }
    }

    private func price(_ option: L11LiveTicketOption) -> some View {
        Text(option.price)
            .font(.chein(.body, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(CheinPaper.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `checkout-success` header: the event name as kicker, the serif moment title (报名成功 / 支付成功), one line.
public struct L11LiveSuccessHeader: View {
    private let kicker: String
    private let title: String
    private let line: String?

    public init(kicker: String, title: String, line: String?) {
        self.kicker = kicker
        self.title = title
        self.line = line
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(kicker)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinPaper.ink2)
                .padding(.bottom, 6)
            Text(title)
                // `.r2ta-done .r2-moment{font-size:40px}`; grows with the text size, never cut (no fixed height).
                .font(.cheinSerif(40, relativeTo: .largeTitle))
                .tracking(CheinPaperMetric.serifTracking)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let line, !line.isEmpty {
                Text(line)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, 4)
    }
}

/// `checkout-success` entry ticket without a code stub (the live result has no entry code here; the wallet shows it):
/// kicker (`标准票 × 1`), event name, `date · place` and up to two fields.
public struct L11LiveTicketCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    public struct Field: Identifiable, Equatable, Sendable {
        public let id: String
        public let value: String
        public init(_ label: String, _ value: String) {
            self.id = label
            self.value = value
        }
    }

    private let kicker: String?
    private let title: String
    private let line: String?
    private let fields: [Field]

    public init(kicker: String?, title: String, line: String?, fields: [Field]) {
        self.kicker = kicker
        self.title = title
        self.line = line
        self.fields = fields
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let kicker, !kicker.isEmpty {
                Text(kicker)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
            }
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let line, !line.isEmpty {
                Text(line)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !fields.isEmpty {
                // AX5: the fields stack, each label over its value with the card's full width.
                let layout: AnyLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                layout {
                    ForEach(fields) { field in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(field.id)
                                .font(.chein(.caption))
                                .foregroundStyle(CheinPaper.ink3)
                            Text(field.value)
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 14)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, 20)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Composition (ui-3: one view for the app sheet and the pictures)

/// One group of the approved checkout: the `.r2-sec` title (30 pt above, 12 below), one `.r2-list` card of rows, an
/// optional footnote. The app's live sheet draws every section through it, and so do CheinHost's `@live` pictures.
public struct L11LiveGroup<Header: View, Rows: View, Footer: View>: View {
    private let hasHeader: Bool
    private let bare: Bool
    private let header: Header
    private let rows: Rows
    private let footer: Footer

    /// `bare`: the rows bring their own surface (event row, page states, notes); no card around them.
    public init(hasHeader: Bool = true, bare: Bool = false, @ViewBuilder header: () -> Header,
                @ViewBuilder rows: () -> Rows, @ViewBuilder footer: () -> Footer) {
        self.hasHeader = hasHeader
        self.bare = bare
        self.header = header()
        self.rows = rows()
        self.footer = footer()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if hasHeader {
                header
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .textCase(nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.top, 30)
                    .padding(.bottom, 12)
                    .accessibilityAddTraits(.isHeader)
            } else {
                Color.clear.frame(height: 12)
            }
            if bare {
                rows.frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 0) { rows }
                    .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
                    .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
                    .padding(.horizontal, CheinPaperMetric.side)
            }
            footer
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinPaperMetric.side + 4)
                .padding(.top, 8)
        }
    }
}

extension L11LiveGroup where Footer == EmptyView {
    public init(hasHeader: Bool = true, bare: Bool = false, @ViewBuilder header: () -> Header, @ViewBuilder rows: () -> Rows) {
        self.init(hasHeader: hasHeader, bare: bare, header: header, rows: rows) { EmptyView() }
    }
}

extension L11LiveGroup where Header == Text, Footer == EmptyView {
    /// A group with a plain title.
    public init(_ title: String, bare: Bool = false, @ViewBuilder rows: () -> Rows) {
        self.init(hasHeader: true, bare: bare, header: { Text(title) }, rows: rows) { EmptyView() }
    }
}

/// A card row of a group as the live sheet lays it out: 12 / 16 padding, 52 pt, hairline above every row but the first.
/// Rows of this kit that pad themselves pass `padded: false`.
public struct L11LiveCardRow<Content: View>: View {
    private let first: Bool
    private let padded: Bool
    private let content: Content

    public init(first: Bool, padded: Bool = true, @ViewBuilder content: () -> Content) {
        self.first = first
        self.padded = padded
        self.content = content()
    }

    public var body: some View {
        content
            .font(.chein(.body))
            .foregroundStyle(CheinPaper.ink)
            .tint(CheinPaper.ink)
            .frame(maxWidth: .infinity, minHeight: padded ? 52 : 0, alignment: .leading)
            .padding(.horizontal, padded ? 16 : 0)
            .padding(.vertical, padded ? 12 : 0)
            .overlay(alignment: .top) {
                if !first { CheinPaperHairline() }
            }
    }
}

/// The approved checkout page: paper ground, the groups in one scroll, large title 结算 (system back is the bar's),
/// the dock pinned at the bottom (inline at accessibility sizes, as `CheckoutView`).
public struct L11LiveCheckoutPage<Groups: View, Dock: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    private let title: String
    private let showsDock: Bool
    private let groups: Groups
    private let dock: Dock

    /// `dock` is the dock's content (consent, reason, one main button); the page draws it in the kit bar `L11Dock`
    /// (K3: `cheinBottomFade`). `showsDock: false` draws no bar at all.
    public init(title: String, showsDock: Bool = true, @ViewBuilder groups: () -> Groups, @ViewBuilder dock: () -> Dock) {
        self.title = title
        self.showsDock = showsDock
        self.groups = groups()
        self.dock = dock()
    }

    public var body: some View {
        ZStack {
            CheinPaper.ground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    groups
                    if showsDock && typeSize.isAccessibilitySize {
                        L11Dock(solid: true) { VStack(alignment: .leading, spacing: 6) { dock } }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if showsDock && !typeSize.isAccessibilitySize {
                    L11Dock(solid: true) { VStack(alignment: .leading, spacing: 6) { dock } }
                }
            }
        }
        .navigationTitle(title)
        // `checkout-success` has no bar title: an empty large one would push its own title 60 pt down.
        .navigationBarTitleDisplayMode(title.isEmpty ? .inline : .large)
    }
}

/// A state in one row (approved `waitlist`): lead icon, the state as title, one line under it. Texts, so a caller can
/// pass localized keys or a live countdown.
public struct L11LiveStateRow: View {
    private let symbol: String
    private let title: Text
    private let line: Text?

    public init(symbol: String, title: Text, line: Text?) {
        self.symbol = symbol
        self.title = title
        self.line = line
    }

    public var body: some View {
        HStack(spacing: 14) {
            CheinPaperLeadIcon(symbol)
            VStack(alignment: .leading, spacing: 3) {
                title
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let line {
                    line
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
