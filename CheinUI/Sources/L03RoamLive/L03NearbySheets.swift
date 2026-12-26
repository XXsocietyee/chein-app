import SwiftUI
import CheinDesign
#if canImport(UIKit)
import UIKit
#endif

/// One join state of the team sheet (prototype `TEAM_MODES`): the note, its tone and the buttons.
struct L03NearbyJoin {
    enum Tone { case plain, ok, wait, bad }

    let note: CheinCopy
    let tone: Tone
    var primary: CheinCopy?
    var secondary: CheinCopy?
    var foot: CheinCopy?

    /// `team` needs a ticket · `team-ticket` can apply · `team-joined` · `team-pending` · `team-rejected`.
    static func mode(_ mode: String) -> L03NearbyJoin {
        switch mode {
        case "team-ticket":
            return .init(note: L03NearbyStateCopy.hasTicketNote, tone: .ok, primary: L03NearbyStateCopy.applyJoin)
        case "team-joined":
            return .init(note: L03NearbyStateCopy.inTeamNote, tone: .ok, primary: L03NearbyStateCopy.enterTeam)
        case "team-pending":
            return .init(note: L03NearbyStateCopy.pendingNote, tone: .wait, secondary: L03NearbyStateCopy.withdraw, foot: L03NearbyStateCopy.autoExpire)
        case "team-rejected":
            return .init(note: L03NearbyStateCopy.rejectedNote, tone: .bad)
        case "team-unknown":
            return .init(note: L03NearbyLive.unavailable, tone: .plain)
        default:
            return .init(note: L03NearbyStateCopy.needTicketNote, tone: .plain, primary: L03NearbyStateCopy.buyThisTicket)
        }
    }
}

/// Prototype `.xcxn-sheet` team detail: title, member faces and line, the join note, the join action, 举报队伍.
/// Shown in the lane's system sheet (medium detent, drag indicator, Close at `.cancellationAction`).
struct L03NearbyTeamSheet: View {
    let title: String
    let faces: [String]
    let members: String
    let mode: String
    var busy = false
    /// False hides the secondary (withdraw) button (live: no withdraw read yet).
    var canWithdraw = true
    /// False when the team names no activity (the live nearby read has none): 去买这场的票 has nowhere to go and is left out.
    var canBuyTicket = true
    /// False hides 举报队伍 (live: the report page confirms members only and takes no team).
    var canReport = true
    var onPrimary: () -> Void
    var onWithdraw: () -> Void
    var onReport: () -> Void
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    private var join: L03NearbyJoin { L03NearbyJoin.mode(mode) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: L03Measure.tight) {
                HStack(spacing: -L03Measure.tight) {
                    ForEach(Array(faces.enumerated()), id: \.offset) { _, face in
                        L03Face(path: face, size: 28, ring: CheinColor.sheet, ringWidth: 2, fill: CheinColor.primaryFill)
                    }
                }
                Text(members)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            .padding(.top, CheinRadius.s)
            note
                .padding(.top, CheinSpace.side)
            if let primary = join.primary, canBuyTicket || mode != "team" {
                CheinButton(primary.text(lang), enabled: !busy, action: onPrimary)
                    .padding(.top, 18)
            }
            if let secondary = join.secondary, canWithdraw {
                CheinButton(busy ? L03Text.processing.text(lang) : secondary.text(lang), kind: .secondary, enabled: !busy, action: onWithdraw)
                    .padding(.top, 18)
            }
            if let foot = join.foot {
                Text(foot.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
            }
            if canReport {
                Button(action: onReport) {
                    Text(L03Text.reportTeam.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L03L03MapPressStyle())
                .padding(.top, L03Measure.tight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .l03SheetBody(title, close: onClose)
    }

    private var note: some View {
        Text(join.note.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(noteInk)
            .l03Fit()
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(noteFill, in: CheinRadius.continuous(CheinRadius.s))
    }

    private var noteInk: Color {
        switch join.tone {
        case .plain: CheinColor.textSecondary
        case .ok: CheinColor.success
        case .wait: CheinColor.warning
        case .bad: CheinColor.destructive
        }
    }

    private var noteFill: Color {
        switch join.tone {
        // `.xcxn-note.plain`: a shade darker than the sheet, not a grey plate.
        case .plain: CheinColor.ground.opacity(0.35)
        // Solid enough to hold on the glass sheet (reference roam-nearby@team-ticket: a dark-green filled banner).
        case .ok: CheinColor.success.opacity(0.22)
        case .wait: CheinColor.warning.opacity(0.22)
        case .bad: CheinColor.destructive.opacity(0.22)
        }
    }
}

/// Prototype `fail` sheet: joining needs this session's ticket first.
struct L03NearbyFailSheet: View {
    /// False when there is no activity to buy for (live): 去买票 is left out, 暂不 stays.
    var canBuy = true
    var onBuy: () -> Void
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L03AdaptiveRow(alignment: .top, spacing: 10) {
                if canBuy {
                    CheinButton(L03NearbyStateCopy.buyTicket.text(lang), action: onBuy)
                }
                CheinButton(L03NearbyStateCopy.notNow.text(lang), kind: .secondary, action: onClose)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinSpace.side)
        .l03SheetBody(L03NearbyStateCopy.failTitle.text(lang), close: onClose)
    }
}

/// Prototype `.xcxn-pc` place card as a system sheet. `stage` is the prototype state:
/// `poi` front (photo, address) · `poi-back` the flipped face · `poi-expand` large · `poi-src` sources open ·
/// `poi-game` the place's game · `poi-hint` the game with the location hint.
struct L03NearbyPlaceCard: View {
    let place: L03NearbyPlace
    let stage: String
    var game = false
    var hint = false
    /// Live: what the place read said (nil for the sample and until the read answers).
    var facts: L03NearbyPlaceFacts?
    /// Live: found on an earlier walk.
    var visited = false
    var onStage: (String) -> Void
    var onGoHere: () -> Void
    var onStart: () -> Void
    /// 导航: the page closes the card and hands the place to `L03Chrome.maps` (the kit's map-app rows).
    var onNavigate: () -> Void
    /// Live: 玩家评价 and a check-in that is not the challenge open the place page.
    var onDetail: () -> Void = {}
    var say: (CheinCopy) -> Void
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var showsGame: Bool { game && (stage == "poi-game" || stage == "poi-hint") }
    private var expanded: Bool { stage != "poi" && stage != "poi-back" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if stage == "poi" { front } else { back }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize)
        .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
    }

    // MARK: Front (`poi`)

    @ViewBuilder private var front: some View {
        // Reference roam-nearby@poi: the 里 里弄建筑 chip is the map pin's label behind the card, not part of the card.
        Button { onStage("poi-back") } label: {
            cover
                .frame(maxWidth: .infinity)
                .frame(height: 168)
                .overlay {
                    LinearGradient(stops: [.init(color: .clear, location: 0.45), .init(color: CheinColor.ground.opacity(0.7), location: 1)], startPoint: .top, endPoint: .bottom)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(place.name.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                        .padding(CheinRadius.s)
                }
                .clipShape(CheinRadius.continuous(22))
                .contentShape(CheinRadius.continuous(22))
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityLabel(place.name.text(lang))
        .accessibilityHint(L03NearbyStateCopy.flip.text(lang))
        if !place.address.zh.isEmpty {
            Text(place.address.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
        footer
    }

    /// A live place without a cover has a plain plate, never another picture.
    @ViewBuilder private var cover: some View {
        if place.image.isEmpty { CheinColor.raised } else { L03Picture(place.image) }
    }

    private var footer: some View {
        L03AdaptiveRow {
            Button { onStage(game ? "poi-game" : "poi-expand") } label: {
                Text(L03NearbyStateCopy.swipeUp.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L03L03MapPressStyle())
            Text(place.chip.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
    }

    // MARK: Back (`poi-back`, `poi-expand`, `poi-src`, `poi-game`, `poi-hint`)

    @ViewBuilder private var back: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(place.name.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
                .accessibilityAddTraits(.isHeader)
            if !place.address.zh.isEmpty {
                Text(place.address.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            let line: String = L03NearbyPlaceFacts.line(facts, visited: visited, lang: lang)
            if !line.isEmpty {
                Text(line)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
        }
        if !place.desc.zh.isEmpty {
            Text(place.desc.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
        }
        if showsGame {
            gameBox
            Button {
                copy(place.name.text(lang))
                say(L03NearbyStateCopy.nameCopied)
            } label: {
                row(L03NearbyStateCopy.xhs.text(lang), L03NearbyStateCopy.xhsAction.text(lang), strong: false)
            }
            .buttonStyle(L03L03MapPressStyle())
        }
        VStack(spacing: 0) {
            if !place.tags.zh.isEmpty { row(L03NearbyStateCopy.type.text(lang), place.tags.text(lang), strong: true) }
            if !place.address.zh.isEmpty { row(L03NearbyStateCopy.address.text(lang), place.address.text(lang), strong: true) }
        }
        if showsGame {
            if facts != nil {
                // Live: the reviews, writing one and deleting one are on the place page.
                Button(action: onDetail) {
                    HStack(spacing: CheinRadius.s) {
                        Text(L03NearbyStateCopy.reviews.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l03Fit()
                        Spacer(minLength: CheinRadius.s)
                        Image(systemName: "chevron.right")
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L03L03MapPressStyle())
            } else {
                Text(L03NearbyStateCopy.reviews.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                    .padding(.top, CheinRadius.xs)
                Text(L03NearbyStateCopy.noReviews.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            if hint || stage == "poi-hint" {
                (Text(Image(systemName: "exclamationmark.triangle.fill")) + Text(" ") + Text(L03NearbyStateCopy.hint.text(lang)))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
            }
        } else if !place.sources.isEmpty {
            Button { onStage(stage == "poi-src" ? "poi-expand" : "poi-src") } label: {
                Text((stage == "poi-src" ? L03NearbyStateCopy.sourcesHide : L03NearbyStateCopy.sourcesShow).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L03L03MapPressStyle())
            .accessibilityAddTraits(stage == "poi-src" ? .isSelected : [])
            if stage == "poi-src" {
                ForEach(place.sources, id: \.self) { url in
                    Button {
                        copy(url)
                        say(L03Text.copied)
                    } label: {
                        Text(url)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L03L03MapPressStyle())
                }
            }
        }
        if expanded {
            CheinButton((showsGame ? (facts?.button ?? L03NearbyStateCopy.startChallenge) : L03NearbyStateCopy.goHere).text(lang),
                        enabled: !showsGame || facts?.start != .done) {
                if !showsGame { onGoHere() }
                else if let facts, facts.start != .challenge { onDetail() }
                else { onStart() }
            }
            .padding(.top, L03Measure.tight)
            if showsGame {
                CheinButton(L03Text.navigate.text(lang), kind: .secondary, action: onNavigate)
            }
        } else {
            footer
        }
    }

    private var gameBox: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L03Text.placeGame.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            Text(facts?.title ?? L03NearbyStateCopy.challenge.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            // Live: only what this place asks for, as on the place page.
            ForEach(facts?.parts ?? L03NearbyStateCopy.steps, id: \.zh) { step in
                Text(step.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
        }
        .padding(CheinRadius.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
    }

    /// `.xcxn-row2`: label left, value right, hairline on top.
    private func row(_ label: String, _ value: String, strong: Bool) -> some View {
        let large: Bool = typeSize.isAccessibilitySize
        return L03AdaptiveRow(alignment: .firstTextBaseline, spacing: 2 * CheinRadius.s) {
            Text(label)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
                .layoutPriority(1)
            Text(value)
                .font(.chein(.subhead, weight: strong ? .semibold : .regular))
                .foregroundStyle(strong ? CheinColor.textPrimary : CheinColor.textSecondary)
                .multilineTextAlignment(large ? .leading : .trailing)
                .l03Fit()
                .frame(maxWidth: .infinity, alignment: large ? .leading : .trailing)
        }
        .padding(.vertical, 10)
        .frame(minHeight: CheinHit.minimum)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 0.5)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    private func copy(_ text: String) {
        #if os(iOS)
        UIPasteboard.general.string = text
        #endif
    }
}
