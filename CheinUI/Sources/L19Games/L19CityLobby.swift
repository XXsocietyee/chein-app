import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// City Orienteering's groups on the channel page (channel-lobby/city-lobby.js): the arriving invite as the page's pill,
/// 组队 as voice rows with the members under them, 在玩 as the member roster. Drawn with the page's own measures
/// (L01Channel: `.dc-cath` header, `.dc-ch` row, `.dc-vu` members). Never a place, distance or progress of anybody.
struct L19CityLobby: View {
    @ObservedObject private var play = L19CityPlay.shared
    @ObservedObject private var model = L19CityLobbyModel.shared
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinFrameOpen) private var frameOpen
    @State private var leavingFor: L19CityInvite?

    init() {}

    private var invite: L19CityInvite? { L19CityLobbyRules.pillInvite(play.invites) }
    /// Everybody the presence answer returned, team mates included.
    private var others: Int { play.people.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(L19CityLobbyRules.groups(phase: play.phase, hasInvite: invite != nil, others: others), id: \.self) { group in
                view(group)
            }
            if let notice = play.notice, notice != .codeWrong, model.sheet == nil {
                Text(L19CityLobbyCopy.notice(notice).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: play.phase)
        .sheet(item: $model.sheet) { sheet in
            L19CityLobbySheet(sheet: sheet)
                .environment(\.cheinLang, lang)
        }
        .alert(L19CityLobbyCopy.askTitle.text(lang), isPresented: asking) {
            Button(L19CityLobbyCopy.dontAllow.text(lang), role: .cancel) { answer(false) }
            Button(L19CityLobbyCopy.allow.text(lang)) { answer(true) }
        } message: {
            Text(L19CityLobbyCopy.askDetail.text(lang))
        }
        .confirmationDialog(L19CityLobbyCopy.leaveForInvite.text(lang), isPresented: leaving, titleVisibility: .visible,
                            presenting: leavingFor) { invite in
            Button(L19CityLobbyCopy.leaveAndJoin.text(lang), role: .destructive) { play.accept(invite, leavingCurrent: true) }
            Button(L19CityLobbyCopy.cancel.text(lang), role: .cancel) {}
        } message: { _ in
            if let detail = L19CityLobbyRules.leaveDetail(play.team) { Text(detail.text(lang)) }
        }
        .onChange(of: play.leaveFirst) { _, invite in
            guard let invite else { return }
            leavingFor = invite
            play.leaveFirstShown()
        }
    }

    // MARK: First visit

    private var asking: Binding<Bool> {
        Binding(get: { play.needsAsk && !model.asked && model.sheet == nil }, set: { if !$0 { model.asked = true } })
    }

    /// Both answers are sent, so the question is not asked again.
    private func answer(_ visible: Bool) {
        model.asked = true
        play.setVisible(visible)
    }

    private var leaving: Binding<Bool> {
        Binding(get: { leavingFor != nil }, set: { if !$0 { leavingFor = nil } })
    }

    // MARK: Groups

    @ViewBuilder
    private func view(_ group: L19CityLobbyRules.Group) -> some View {
        switch group {
        case .invite:
            if let invite { L19CityInvitePill(invite: invite, accept: accept) }
        case .team:
            L19CityGroup(key: "team", title: L19CityLobbyCopy.teams, add: AnyView(teamMenu)) { teamRows }
        case .playing:
            let shown = L19CityLobbyRules.playingRows(play.people)
            L19CityGroup(key: "here", title: L19CityLobbyCopy.playingGroup(L19CityLobbyRules.playing(count: play.count) ?? others + 1)) {
                ForEach(shown.rows) { person in L19CityPersonRow(person: person, accept: accept) }
                if shown.more {
                    Button { model.sheet = .everyone } label: {
                        HStack {
                            Text(L19CityLobbyCopy.all.text(lang)).font(.chein(.footnote, weight: .semibold))
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).opacity(0.6)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cheinRow)
                }
            }
        case .nobody:
            L19CityGroup(key: "here", title: L19CityLobbyCopy.playingGroup(1)) {
                L19CityNobody { model.sheet = .invite }
            }
        case .loading:
            L19CityGroup(key: "team", title: L19CityLobbyCopy.teams) {
                ForEach(0..<3, id: \.self) { _ in L19CityQuietRow() }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(L19CityLobbyCopy.loading.text(lang)))
        case .signedOut:
            state(L19CityLobbyCopy.signedOut, action: L19CityLobbyCopy.signIn) {
                if let visit = model.visit { visit.signIn() } else { frameOpen?("login") }
            }
        case .offline:
            state(L19CityLobbyCopy.offline, action: L19CityLobbyCopy.retry) { play.retry() }
        case .failed:
            state(L19CityLobbyCopy.failed, action: L19CityLobbyCopy.retry) { play.retry() }
        }
    }

    private var teamMenu: some View {
        Menu {
            if play.team == nil {
                Button(L19CityLobbyCopy.createTeam.text(lang)) { play.createTeam() }
            }
            Button(L19CityLobbyCopy.enterCode.text(lang)) { model.sheet = .code }
        } label: {
            Image(systemName: "plus")
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(L19CityLobbyCopy.createOrJoin.text(lang)))
    }

    @ViewBuilder
    private var teamRows: some View {
        if let team = play.team {
            L19CityTeamRow(team: team, seats: L19CityPlayRules.seats(team: team, people: play.people), lang: lang) { model.sheet = .team }
        } else {
            Button { play.createTeam() } label: {
                L19CityChannelRow(symbol: "plus", title: L19CityLobbyCopy.createTeam, trailing: nil, strong: false)
            }
            .buttonStyle(.cheinRow)
            .disabled(play.busy)
            .padding(.horizontal, CheinRadius.xs)
        }
    }

    private func state(_ title: CheinCopy, action: CheinCopy, run: @escaping () -> Void) -> some View {
        VStack(spacing: CheinRadius.s) {
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
            Button(action.text(lang), action: run)
                .buttonStyle(.cheinSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.side)
        .padding(.horizontal, CheinSpace.side)
    }

    /// In another team the player is asked first, with what leaving does.
    private func accept(_ invite: L19CityInvite) {
        if play.team != nil { leavingFor = invite } else { play.accept(invite) }
    }
}

// MARK: - Parts of the page

/// The page's folding group: `.dc-cath` (chevron, 12 pt bold label, 0.6 tracking) with an optional plus.
struct L19CityGroup<Content: View>: View {
    let key: String
    let title: CheinCopy
    var add: AnyView?
    @ViewBuilder let content: () -> Content
    @ObservedObject private var model = L19CityLobbyModel.shared
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let closed = model.folded.contains(key)
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 0) {
                Button {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) { model.toggle(key) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.down")
                            .font(.chein(.caption, weight: .bold))
                            .rotationEffect(.degrees(closed ? -90 : 0))
                        Text(title.text(lang))
                            .font(.chein(.caption, weight: .bold))
                            .tracking(0.6)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.leading, CheinRadius.s)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cheinRow)
                .accessibilityValue(Text((closed ? L19CityLobbyCopy.collapsed : L19CityLobbyCopy.expanded).text(lang)))
                if let add { add.padding(.trailing, CheinRadius.xs / 2) }
            }
            if !closed {
                content().transition(.opacity)
            }
        }
        .padding(.top, CheinRadius.xs)
    }
}

/// `.dc-ch`: a 22 pt symbol, the name and a short trailing value.
struct L19CityChannelRow: View {
    let symbol: String
    let title: CheinCopy
    let trailing: String?
    let strong: Bool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .medium))
                .frame(width: 22)
                .opacity(strong ? 1 : 0.75)
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.subhead, weight: strong ? .semibold : .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            if let trailing {
                Text(verbatim: trailing)
                    .font(.chein(.caption, weight: .medium).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .foregroundStyle(strong ? CheinColor.textPrimary : CheinColor.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, CheinRadius.xs)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }
}

/// 我的队伍 n/4 with the members under it (`.dc-vu`); a tap opens the team sheet.
struct L19CityTeamRow: View {
    let team: L19CityTeam
    let seats: [L19CityPlayRules.Seat]
    let lang: CheinLang
    let open: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button(action: open) {
                L19CityChannelRow(symbol: "person.2.fill", title: L19CityLobbyCopy.myTeam,
                                  trailing: "\(team.count)/\(L19CityTeam.seats)", strong: true)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            }
            .buttonStyle(.cheinRow)
            .accessibilityValue(Text(verbatim: "\(team.count)/\(L19CityTeam.seats)"))
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(seats.enumerated()), id: \.offset) { _, seat in
                    if let member = Self.member(seat, lang: lang) {
                        HStack(spacing: CheinRadius.xs) {
                            L19CityFace(name: member.name, avatar: member.avatar, key: member.key, size: 24, isMe: member.me)
                                .accessibilityHidden(true)
                            Text(verbatim: member.name)
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.leading, 46)
            .padding(.trailing, CheinSpace.side)
            .padding(.bottom, 10)
        }
        .padding(.horizontal, CheinRadius.xs)
    }

    /// A seat of an unknown mate says 队友; open seats are not listed here. `key` is the face colour's key: the
    /// `personRef` wherever it is known, as in 在玩.
    static func member(_ seat: L19CityPlayRules.Seat, lang: CheinLang) -> (name: String, avatar: URL?, key: String, me: Bool)? {
        switch seat {
        case .me: return (L19CityLobbyCopy.me.text(lang), nil, "me", true)
        case .mate(let person): return (person.nickname, person.avatar, person.personRef, false)
        case .taken: return (L19CityLobbyCopy.mate.text(lang), nil, "taken", false)
        case .open: return nil
        }
    }
}

/// A grey row while the first read is out: no spinner page.
struct L19CityQuietRow: View {
    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(CheinColor.secondaryFill).frame(width: 38, height: 38)
            RoundedRectangle(cornerRadius: 4).fill(CheinColor.secondaryFill).frame(width: 96, height: 12)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 7)
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, 14)
    }
}

/// 暂无其他玩家 as the HTML's `ui.empty` inside the group: an icon tile, the title and one button.
struct L19CityNobody: View {
    let invite: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "person.2.fill")
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 64, height: 64)
                .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
                .background {
                    Circle().stroke(CheinColor.separator, lineWidth: 1).frame(width: 104, height: 104)
                }
                .padding(.vertical, 20)
                .accessibilityHidden(true)
            Text(L19CityLobbyCopy.nobody.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Button(L19CityLobbyCopy.inviteFriends.text(lang), action: invite)
                .buttonStyle(.cheinPrimary)
                .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
    }
}
