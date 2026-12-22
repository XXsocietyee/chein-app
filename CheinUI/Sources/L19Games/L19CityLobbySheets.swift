import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The game's sheets on the channel page, system sheets with detents and the system close at the leading edge. One at a
/// time: a sheet that opens another replaces itself.
struct L19CityLobbySheet: View {
    let sheet: L19CityLobbyModel.Sheet
    @ObservedObject private var model = L19CityLobbyModel.shared
    @Environment(\.cheinLang) private var lang

    init(sheet: L19CityLobbyModel.Sheet) {
        self.sheet = sheet
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                content.padding(.horizontal, CheinSpace.side).padding(.bottom, CheinSpace.side)
            }
            .navigationTitle(title.text(lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { model.sheet = nil }
                }
            }
        }
        .presentationDetents(sheet == .everyone || sheet == .team ? [.medium, .large] : [.medium])
        .presentationDragIndicator(.visible)
    }

    private var title: CheinCopy {
        switch sheet {
        case .team: return L19CityLobbyCopy.myTeam
        case .invite: return L19CityLobbyCopy.invite
        case .code: return L19CityLobbyCopy.enterCode
        case .game: return L19CityLobbyCopy.gameName
        case .everyone: return L19CityLobbyCopy.playingTitle
        }
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .team: L19CityTeamSheet()
        case .invite: L19CityInviteSheet()
        case .code: L19CityCodeSheet()
        case .game: L19CityGameSheet()
        case .everyone: L19CityEveryoneSheet()
        }
    }
}

/// A sheet accepts by closing first, so the page can ask "leave first" when the server answers so.
@MainActor private func acceptFromSheet(_ invite: L19CityInvite) {
    L19CityLobbyModel.shared.sheet = nil
    L19CityPlay.shared.accept(invite)
}

// MARK: - Team

/// Four seats, time left, the four phrases, 邀请 · 队伍频道 · 分享, the code with 复制 (leader only), 离开队伍.
struct L19CityTeamSheet: View {
    @ObservedObject private var play = L19CityPlay.shared
    @ObservedObject private var model = L19CityLobbyModel.shared
    @Environment(\.cheinLang) private var lang
    @State private var confirmLeave = false
    @State private var copied = false

    var body: some View {
        if let team = play.team {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let minutes = team.minutesLeft(now: context.date)
                    HStack(spacing: CheinRadius.s) {
                        Label { Text(verbatim: "\(team.count)/\(L19CityTeam.seats)") } icon: {
                            Circle().fill(CheinColor.success).frame(width: 8, height: 8)
                        }
                        Label(L19CityLobbyRules.timeLeft(minutes).text(lang), systemImage: "clock")
                            .accessibilityLabel(Text(verbatim: "\(L19CityLobbyCopy.timeLeft.text(lang)) \(L19CityLobbyRules.timeLeft(minutes).text(lang))"))
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .onChange(of: minutes) { _, left in if left == 0 { play.teamTimeUp() } }
                }
                seats(team)
                if model.showsPhrases { phrases(team) }
                actions(team)
                if L19CityLobbyRules.showsCode(team), let code = team.code { codeRow(code) }
                Button(role: .destructive) { confirmLeave = true } label: {
                    Label(L19CityLobbyCopy.leaveTeam.text(lang), systemImage: "door.left.hand.open")
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .padding(.horizontal, CheinRadius.s)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(.cheinRow)
                .disabled(play.busy)
            }
            .confirmationDialog(L19CityLobbyCopy.leaveTitle.text(lang), isPresented: $confirmLeave, titleVisibility: .visible) {
                Button(L19CityLobbyCopy.leave.text(lang), role: .destructive) {
                    model.sheet = nil
                    play.leaveTeam()
                }
                Button(L19CityLobbyCopy.cancel.text(lang), role: .cancel) {}
            } message: {
                if let detail = L19CityLobbyRules.leaveDetail(team) { Text(detail.text(lang)) }
            }
        } else {
            Color.clear.onAppear { model.sheet = nil }
        }
    }

    private func seats(_ team: L19CityTeam) -> some View {
        let seats = L19CityPlayRules.seats(team: team, people: play.people)
        return HStack(alignment: .top, spacing: CheinRadius.xs) {
            ForEach(Array(seats.enumerated()), id: \.offset) { _, seat in
                VStack(spacing: 6) {
                    if let member = L19CityTeamRow.member(seat, lang: lang) {
                        L19CityFace(name: member.name, avatar: member.avatar, key: member.name, size: 56, isMe: member.me)
                            .accessibilityHidden(true)
                        Text(verbatim: member.name)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                    } else {
                        Button { model.sheet = .invite } label: {
                            Image(systemName: "plus")
                                .font(.chein(.title3))
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(width: 56, height: 56)
                                .overlay(Circle().strokeBorder(CheinColor.separator, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
                        }
                        .buttonStyle(.cheinPill)
                        .accessibilityLabel(Text(L19CityLobbyCopy.invite.text(lang)))
                        .accessibilityValue(Text(L19CityLobbyCopy.openSeat.text(lang)))
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func phrases(_ team: L19CityTeam) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinRadius.xs), GridItem(.flexible())], spacing: CheinRadius.xs) {
                ForEach(L19CityPhrase.allCases) { phrase in
                    let cooling = model.cooling.contains(phrase)
                    Button { model.send(phrase, team: team, play: play) } label: {
                        Text(phrase.title.text(lang))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(cooling ? CheinColor.primaryText : CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(cooling ? CheinColor.primaryFill : CheinColor.secondaryFill,
                                        in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(.cheinPill)
                    .disabled(cooling)
                }
            }
            .accessibilityLabel(Text(L19CityLobbyCopy.phrases.text(lang)))
            if let line = model.phraseLine {
                Text(line.text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
        }
    }

    private func actions(_ team: L19CityTeam) -> some View {
        HStack(spacing: CheinRadius.xs) {
            tile(L19CityLobbyCopy.invite, symbol: "person.badge.plus") { model.sheet = .invite }
            if let chat = model.teamChat?(team.conversationID) {
                NavigationLink { chat } label: { tileLabel(L19CityLobbyCopy.teamChannel, symbol: "bubble.left") }
                    .buttonStyle(.cheinPill)
            }
            if L19CityLobbyRules.showsCode(team), let code = team.code {
                ShareLink(item: L19CityLobbyCopy.shareText(code: code).text(lang)) {
                    tileLabel(L19CityLobbyCopy.share, symbol: "square.and.arrow.up")
                }
                .buttonStyle(.cheinPill)
            }
        }
    }

    private func tile(_ title: CheinCopy, symbol: String, run: @escaping () -> Void) -> some View {
        Button(action: run) { tileLabel(title, symbol: symbol) }.buttonStyle(.cheinPill)
    }

    private func tileLabel(_ title: CheinCopy, symbol: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.chein(.body, weight: .medium))
            Text(title.text(lang)).font(.chein(.caption, weight: .medium))
        }
        .foregroundStyle(CheinColor.textPrimary)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func codeRow(_ code: String) -> some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: "number").font(.chein(.body)).foregroundStyle(CheinColor.textSecondary).accessibilityHidden(true)
            Text(verbatim: code)
                .font(.chein(.subhead, weight: .semibold).monospaced())
                .tracking(1)
                .foregroundStyle(CheinColor.textPrimary)
                .privacySensitive()
                .accessibilityLabel(Text(L19CityLobbyCopy.teamCode.text(lang)))
                .frame(maxWidth: .infinity, alignment: .leading)
            Button((copied ? L19CityLobbyCopy.copied : L19CityLobbyCopy.copy).text(lang)) {
                #if canImport(UIKit)
                UIPasteboard.general.string = code
                #endif
                copied = true
                play.countTap()
            }
            .buttonStyle(.cheinText)
            .frame(minHeight: CheinHit.minimum)
        }
        .padding(.horizontal, CheinRadius.s)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            copied = false
        }
    }
}

// MARK: - Invite

/// The people who can be invited now, and 分享 for the leader; without a team 分享 creates one first.
struct L19CityInviteSheet: View {
    @ObservedObject private var play = L19CityPlay.shared
    @Environment(\.cheinLang) private var lang

    private var people: [L19CityPerson] {
        L19CityPlayRules.ordered(play.people).filter {
            switch L19CityLobbyRules.rowButton(for: $0, sent: play.sent[$0.personRef], received: nil) {
            case .invite, .invited: return true
            default: return false
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ForEach(people) { person in L19CityPersonRow(person: person, accept: acceptFromSheet).padding(.horizontal, -CheinSpace.side) }
            share
            if let notice = play.notice, notice != .codeWrong {
                Text(L19CityLobbyCopy.notice(notice).text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
        }
    }

    @ViewBuilder
    private var share: some View {
        if let team = play.team {
            if L19CityLobbyRules.showsCode(team), let code = team.code {
                ShareLink(item: L19CityLobbyCopy.shareText(code: code).text(lang)) { shareLabel }
                    .buttonStyle(.cheinRow)
            }
        } else {
            Button { play.createTeam() } label: { shareLabel }
                .buttonStyle(.cheinRow)
                .disabled(play.busy)
        }
    }

    private var shareLabel: some View {
        Label(L19CityLobbyCopy.share.text(lang), systemImage: "square.and.arrow.up")
            .font(.chein(.subhead, weight: .medium))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .padding(.horizontal, CheinRadius.s)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
    }
}

// MARK: - Enter a code

/// Ten characters, a big field, 加入. A wrong code: one short line under the field.
struct L19CityCodeSheet: View {
    @ObservedObject private var play = L19CityPlay.shared
    @ObservedObject private var model = L19CityLobbyModel.shared
    @Environment(\.cheinLang) private var lang
    @State private var code = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            TextField(L19CityLobbyCopy.teamCode.text(lang), text: $code)
                .font(.chein(.title2, weight: .semibold).monospaced())
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .textContentType(.oneTimeCode)
                .focused($focused)
                .privacySensitive()
                .padding(.vertical, CheinRadius.s)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                .onChange(of: code) { _, value in
                    let kept = String(value.uppercased().filter { !$0.isWhitespace && $0 != "-" }.prefix(L19CityPlayDecode.codeLength))
                    if kept != value { code = kept }
                    if play.notice != nil { play.clearNotice() }
                }
                .onSubmit(join)
            if let notice = play.notice, [.codeWrong, .teamFull, .unsure, .tryAgain].contains(notice) {
                Text(L19CityLobbyCopy.notice(notice).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(L19CityLobbyCopy.join.text(lang), action: join)
                .buttonStyle(.cheinPrimary)
                .disabled(code.count != L19CityPlayDecode.codeLength || play.busy)
        }
        .padding(.top, CheinRadius.s)
        .onAppear {
            play.clearNotice()
            focused = true
        }
        .onChange(of: play.team != nil) { _, inTeam in if inTeam { model.sheet = .team } }
    }

    private func join() {
        play.join(code: code)
    }
}

// MARK: - The game

/// Picture, name, number and the 公开显示 switch.
struct L19CityGameSheet: View {
    @ObservedObject private var play = L19CityPlay.shared
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            CheinPicture(L19CityLobbyCopy.banner)
                .frame(maxWidth: .infinity)
                .frame(height: 128)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .accessibilityHidden(true)
            HStack(spacing: CheinRadius.s) {
                CheinPicture(L19CityLobbyCopy.icon)
                    .frame(width: 48, height: 48)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L19CityLobbyCopy.gameName.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    if let playing = L19CityLobbyRules.playing(count: play.count) {
                        Label { Text(L19CityLobbyCopy.playing(playing).text(lang)) } icon: {
                            Circle().fill(CheinColor.success).frame(width: 8, height: 8)
                        }
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    }
                }
            }
            Toggle(L19CityLobbyCopy.show.text(lang), isOn: Binding(get: { play.visible }, set: { play.setVisible($0) }))
                .toggleStyle(.chein)
                .font(.chein(.body))
                .frame(minHeight: CheinHit.minimum)
                .disabled(!play.available)
            if play.notice == .visibilityFailed {
                Text(L19CityLobbyCopy.notice(.visibilityFailed).text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
        }
    }
}

// MARK: - Everyone

struct L19CityEveryoneSheet: View {
    @ObservedObject private var play = L19CityPlay.shared

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(L19CityPlayRules.ordered(play.people)) { person in
                L19CityPersonRow(person: person, accept: acceptFromSheet).padding(.horizontal, -CheinSpace.side)
            }
        }
    }
}
