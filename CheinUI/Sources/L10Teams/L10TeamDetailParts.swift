import CheinAssets
import CheinDesign
import SwiftUI

// Parity 1220 · 队伍详情 (`proto/pages/clubs-b/team.js` team-detail + `.tdx-*` / `.td-*` / `.tmx-*` styles). Shared by the
// preview page (`TeamDetailView`) and the live page (`TeamDetailLiveView`) so both draw the same skin.

/// `.clubs-b-pt` + `.pad.row`: 34 pt heavy title, then ● status (13 medium, ink2) and an optional policy word (ink3).
struct L10TeamTitleBlock: View {
    let title: String
    /// Nil: the status is not known, no label.
    let status: CheinCopy?
    var live = true
    var policy: CheinCopy?
    /// `.clubs-b-badge` tone override (running = lead accent); nil keeps green / grey from `live`.
    var dot: Color?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.chein(.largeTitle, weight: .heavy))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 12) {
                if let status {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(dot ?? (live ? CheinPaper.green : CheinPaper.ink3))
                            .frame(width: 7, height: 7)
                            .accessibilityHidden(true)
                        Text(status.text(lang))
                            .font(.chein(.footnote, weight: .medium))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                }
                if let policy {
                    Text(policy.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.td-topic`: 56 pt rounded cover, 16 semibold title, 14 ink3 session line, chevron; one tappable card.
/// Live: no cover (the read has none) and no line for a part the server did not send.
struct L10TeamTopicCard: View {
    let cover: String?
    let title: String
    let subtitle: String?
    var action: (() -> Void)?

    var body: some View {
        Button { action?() } label: {
            HStack(spacing: 14) {
                if let cover {
                    CheinPicture(cover)
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let subtitle {
                        Text(subtitle)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinPaper.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if action != nil {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .disabled(action == nil)
        .accessibilityElement(children: .combine)
        .padding(.horizontal, CheinSpace.side)
    }
}

/// One seat in `.tdx-row`: 52 pt face, 14 semibold name, 12 pt role (队长 gold, 队员 ink3); open seats are dashed.
struct L10TeamSeat: Identifiable {
    let id: String
    let name: String
    var role: CheinCopy?
    var captain = false
    var avatar: String?
    /// Live: the member's own picture from the server; the letter stands in while it loads and without one.
    var remote: URL?
    var open: Bool { avatar == nil && remote == nil && role == nil }
}

/// `.c7-stat`: 26 pt bold value, 13 pt ink3 label, optional 4 pt green meter.
struct L10TeamStat: Identifiable {
    let id: String
    let value: String
    let label: CheinCopy
    var meter: Double?
}

/// `.tdx-seats`: seats row, stat row, caption (⏱ 邀请 3 天后失效) inside one 20 pt card.
struct L10TeamSeatsCard: View {
    let seats: [L10TeamSeat]
    let stats: [L10TeamStat]
    var caption: CheinCopy?
    var onOpenSeat: (() -> Void)?
    var onSeat: ((L10TeamSeat) -> Void)?
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 14) {
                ForEach(seats) { seat in seatView(seat) }
            }
            Rectangle().fill(CheinPaper.line).frame(height: 0.5)
                .padding(.top, 20)
                .accessibilityHidden(true)
            // Accessibility sizes: the three figures stack; the normal size keeps them side by side.
            statsLayout {
                ForEach(stats) { stat in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(stat.value)
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(stat.label.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink3)
                            .fixedSize(horizontal: false, vertical: true)
                        if let meter = stat.meter {
                            Capsule()
                                .fill(CheinPaper.ink.opacity(0.1))
                                .frame(height: 4)
                                .overlay(alignment: .leading) {
                                    Capsule()
                                        .fill(CheinColor.success)
                                        .scaleEffect(x: max(0, min(1, meter)), anchor: .leading)
                                }
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 16)
            if let caption {
                Label {
                    Text(caption.text(lang))
                } icon: {
                    Image(systemName: "clock")
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink3)
                .labelStyle(L10TightLabel())
                .padding(.top, 26)
            }
        }
        .padding(16)
        .padding(.top, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
    }

    private var statsLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    }

    @ViewBuilder private func seatView(_ seat: L10TeamSeat) -> some View {
        if seat.open {
            Button { onOpenSeat?() } label: {
                VStack(spacing: 6) {
                    Circle()
                        .strokeBorder(CheinPaper.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .frame(width: 52, height: 52)
                    Text(CheinCopy(zh: "空位", en: "Open").text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(L10Press())
            .disabled(onOpenSeat == nil)
            .accessibilityLabel(Text(CheinCopy(zh: "空位，邀请队友补位", en: "Open seat, invite a teammate").text(lang)))
        } else {
            Button { onSeat?(seat) } label: {
                VStack(spacing: 6) {
                    L10TeamFace(name: seat.name, diameter: 52, picture: seat.avatar, remote: seat.remote)
                    Text(seat.name)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    if let role = seat.role {
                        Text(role.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(seat.captain ? CheinPaper.gold : CheinPaper.ink3)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(L10Press())
            .disabled(onSeat == nil)
            .accessibilityElement(children: .combine)
        }
    }
}

/// A member's face: the server's picture (live), a bundled one (samples), else the letter disc.
struct L10TeamFace: View {
    let name: String
    let diameter: CGFloat
    var picture: String?
    var remote: URL?

    var body: some View {
        if let remote {
            CheinRemotePicture(url: remote) { (_: CheinPictureState) in
                L10Avatar(name: name, diameter: diameter)
            }
            .frame(width: diameter, height: diameter)
            .clipShape(Circle())
            .accessibilityHidden(true)
        } else {
            L10Avatar(name: name, diameter: diameter, picture: picture)
        }
    }
}

struct L10TightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

/// `.clubs-b-sec`: 22 pt bold section title, 30 pt above the card, 12 below.
struct L10TeamSectionTitle: View {
    let title: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(title.text(lang))
            .font(.chein(.title2, weight: .bold))
            .foregroundStyle(CheinPaper.ink)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 30)
            .padding(.bottom, 12)
    }
}

/// `.clubs-b-mini`: 32 pt capsule, 13 semibold; `.danger` coral on ink 7 %, `.pri` cream.
struct L10TeamPill: View {
    /// `quiet`: the second choice (拒绝), grey; `danger` is only for steps that take something away.
    enum Kind { case danger, primary, quiet }
    let title: CheinCopy
    var kind: Kind = .primary
    var enabled = true
    var busy = false
    var accessibility: CheinCopy?
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    private var ink: Color {
        switch kind {
        case .primary: CheinPaper.onPrimary
        case .danger: CheinPaper.danger
        case .quiet: CheinPaper.ink
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                if busy {
                    ProgressView().tint(ink)
                } else {
                    Text(title.text(lang))
                }
            }
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, 14)
            .frame(minWidth: 54, minHeight: 32)
            .background(kind == .primary ? CheinPaper.primary : CheinPaper.ink.opacity(0.07), in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(L10Press())
        .disabled(!enabled || busy)
        .accessibilityLabel(Text((accessibility ?? title).text(lang)))
    }
}

/// `.tmx-tag`: 13 medium ink3 on ink 7 %, radius 5.
struct L10TeamTag: View {
    let title: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(title.text(lang))
            .font(.chein(.footnote, weight: .medium))
            .foregroundStyle(CheinPaper.ink3)
            .padding(.horizontal, 6)
            .background(CheinPaper.ink.opacity(0.07), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

/// `.clubs-b-member`: 38 pt face, 16 medium name, lines / tags under it, trailing actions.
struct L10TeamPersonRow<Under: View, Trailing: View>: View {
    let name: String
    var avatar: String?
    var remote: URL? = nil
    @ViewBuilder var under: () -> Under
    @ViewBuilder var trailing: () -> Trailing
    var onOpen: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Button { onOpen?() } label: {
                HStack(alignment: .center, spacing: 14) {
                    L10TeamFace(name: name, diameter: 38, picture: avatar, remote: remote)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(name)
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinPaper.ink)
                        under()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L10Press())
            .disabled(onOpen == nil)
            .accessibilityElement(children: .combine)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 67)
    }
}

/// `.row.pad` bottom pair (退出并移交队长 / 解散队伍) and the `.td-note` line (退队不退款，退票请到订单 · 去订单).
struct L10TeamLeaveBar: View {
    let leaveTitle: CheinCopy
    var leaving = false
    var disbandTitle: CheinCopy?
    /// False: the note alone (a member of a team that plays or ended has no leave, team.js still shows the note).
    var showsButtons = true
    let onLeave: () -> Void
    var onDisband: (() -> Void)?
    var onOrders: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinLang) private var lang

    var body: some View {
        // At accessibility sizes the two buttons stack, and their words wrap instead of being cut.
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        return VStack(spacing: 14) {
            if showsButtons {
            layout {
                Button(action: onLeave) {
                    ZStack {
                        if leaving { ProgressView().tint(CheinPaper.ink) } else { Text(leaveTitle.text(lang)) }
                    }
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinPaper.ink.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(CheinPaper.line, lineWidth: 0.5))
                }
                .buttonStyle(L10Press())
                .disabled(leaving)
                if let disbandTitle, let onDisband {
                    Button(role: .destructive, action: onDisband) {
                        Text(disbandTitle.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.danger)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinPaper.danger.opacity(0.16), in: Capsule())
                    }
                    .buttonStyle(L10Press())
                }
            }
            }
            HStack(spacing: 4) {
                Text(CheinCopy(zh: "退队不退款，退票请到订单", en: "Leaving doesn't refund; refunds are in Orders").text(lang))
                    .foregroundStyle(CheinPaper.ink3)
                if let onOrders {
                    Text("·").foregroundStyle(CheinPaper.ink3)
                    Button(CheinCopy(zh: "去订单", en: "Orders").text(lang), action: onOrders)
                        .foregroundStyle(CheinPaper.alert)
                        .buttonStyle(.plain)
                        .frame(minHeight: CheinHit.minimum)
                }
            }
            .font(.chein(.footnote))
            .multilineTextAlignment(.center)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 32)
    }
}

/// `.clubs-b-card`: one 20 pt paper card between the 20 pt margins.
struct L10TeamCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
    }
}

struct L10TeamDivider: View {
    var body: some View {
        Rectangle().fill(CheinPaper.line).frame(height: 0.5).padding(.leading, 68).accessibilityHidden(true)
    }
}
