import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// The arriving invite as the approved page's pill (`.dcx-inv`, without a map): closed by default, 拒绝 and 接受 when open.
struct L19CityInvitePill: View {
    let invite: L19CityInvite
    let accept: (L19CityInvite) -> Void
    @ObservedObject private var model = L19CityLobbyModel.shared
    @ObservedObject private var play = L19CityPlay.shared
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(invite: L19CityInvite, accept: @escaping (L19CityInvite) -> Void) {
        self.invite = invite
        self.accept = accept
    }

    /// The sender's `personRef` when a row already linked this invite, so the face has the same colour as in 在玩.
    private var faceKey: String {
        play.incoming.first { $0.value.inviteID == invite.inviteID }?.key ?? invite.fromNickname
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { model.inviteOpen.toggle() }
            } label: {
                HStack(spacing: 10) {
                    L19CityFace(name: invite.fromNickname, avatar: invite.fromAvatar, key: faceKey, size: 30)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: invite.fromNickname)
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(L19CityLobbyCopy.invitesYou.text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 24, height: 24)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .rotationEffect(.degrees(model.inviteOpen ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cheinRow)
            .accessibilityValue(Text((model.inviteOpen ? L19CityLobbyCopy.expanded : L19CityLobbyCopy.collapsed).text(lang)))
            if model.inviteOpen {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    // `invite.title` is the game's name, not the team's: the heading is always 某某的队伍.
                    Text(L19CityLobbyCopy.teamOf(invite.fromNickname).text(lang))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    HStack(spacing: CheinRadius.xs) {
                        Button { play.decline(invite) } label: {
                            Text(L19CityLobbyCopy.decline.text(lang)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cheinSecondary)
                        Button { accept(invite) } label: {
                            Text(L19CityLobbyCopy.accept.text(lang)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.cheinPrimary)
                        .disabled(play.busy)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
                .transition(.opacity)
            }
        }
        .background(reduceTransparency ? AnyShapeStyle(CheinColor.raised) : AnyShapeStyle(.ultraThinMaterial),
                    in: CheinRadius.continuous(22))
        .overlay(CheinRadius.continuous(22).stroke(CheinColor.separator, lineWidth: 0.5))
        .padding(.horizontal, 12)
        .padding(.top, 12)
    }
}

/// One person of 在玩 (`.lb-mem`): face with the green dot, name, relation, one button. A tap on the row offers 邀请,
/// 举报 and 拉黑; what blocking does is said before the player confirms it.
struct L19CityPersonRow: View {
    let person: L19CityPerson
    let accept: (L19CityInvite) -> Void
    @ObservedObject private var play = L19CityPlay.shared
    @Environment(\.cheinLang) private var lang
    @State private var menu = false
    @State private var withdrawing = false
    @State private var reporting = false
    @State private var blocking = false

    init(person: L19CityPerson, accept: @escaping (L19CityInvite) -> Void) {
        self.person = person
        self.accept = accept
    }

    private var button: L19CityLobbyRules.RowButton {
        L19CityLobbyRules.rowButton(for: person, sent: play.sent[person.personRef], received: play.received(from: person))
    }

    private var relation: CheinCopy? { L19CityLobbyCopy.relation(person.relation) }

    var body: some View {
        HStack(spacing: 12) {
            Button { menu = true } label: {
                HStack(spacing: 12) {
                    L19CityFace(name: person.nickname, avatar: person.avatar, key: person.personRef, size: 38)
                        .overlay(alignment: .bottomTrailing) {
                            Circle()
                                .fill(CheinColor.success)
                                .frame(width: 13, height: 13)
                                .overlay(Circle().stroke(CheinColor.ground, lineWidth: 3))
                                .offset(x: 2, y: 2)
                        }
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: person.nickname)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        if let relation {
                            Text(relation.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cheinRow)
            .accessibilityLabel(Text(([person.nickname] + (relation.map { [$0.text(lang)] } ?? [])).joined(separator: ", ")))
            .accessibilityValue(Text(state?.text(lang) ?? ""))
            trailing
        }
        .padding(.vertical, 3)
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, 14)
        .confirmationDialog(person.nickname, isPresented: $menu, titleVisibility: .visible) {
            switch button {
            case .invite: Button(L19CityLobbyCopy.invite.text(lang)) { play.invite(person) }
            case .invited(withdraw: true): Button(L19CityLobbyCopy.withdraw.text(lang)) { play.cancelInvite(to: person) }
            case .accept(let invite): Button(L19CityLobbyCopy.accept.text(lang)) { accept(invite) }
            default: EmptyView()
            }
            if play.safetyAvailable {
                Button(L19CityLobbyCopy.report.text(lang)) { reporting = true }
                Button(L19CityLobbyCopy.block.text(lang), role: .destructive) { blocking = true }
            }
            Button(L19CityLobbyCopy.cancel.text(lang), role: .cancel) {}
        }
        .confirmationDialog(person.nickname, isPresented: $withdrawing, titleVisibility: .visible) {
            Button(L19CityLobbyCopy.withdraw.text(lang)) { play.cancelInvite(to: person) }
            Button(L19CityLobbyCopy.cancel.text(lang), role: .cancel) {}
        }
        .confirmationDialog(L19CityLobbyCopy.reportTitle.text(lang), isPresented: $reporting, titleVisibility: .visible) {
            ForEach(L19CityLobbyCopy.reasons, id: \.0) { reason in
                Button(reason.1.text(lang)) { play.report(person, reason: reason.0.rawValue) }
            }
            Button(L19CityLobbyCopy.cancel.text(lang), role: .cancel) {}
        }
        .alert(L19CityLobbyCopy.blockTitle(person.nickname).text(lang), isPresented: $blocking) {
            Button(L19CityLobbyCopy.block.text(lang), role: .destructive) { play.block(person) }
            Button(L19CityLobbyCopy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(L19CityLobbyCopy.blockDetail.text(lang))
        }
    }

    /// The state VoiceOver reads after the name.
    private var state: CheinCopy? {
        switch button {
        case .invited: return L19CityLobbyCopy.invited
        case .mate: return L19CityLobbyCopy.mate
        case .accept: return L19CityLobbyCopy.invitesYou
        case .invite, .none: return nil
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch button {
        case .invite:
            pill(L19CityLobbyCopy.invite, filled: true) { play.invite(person) }
                .disabled(play.busy)
        case .invited(let withdraw):
            pill(L19CityLobbyCopy.invited, filled: false) { if withdraw { withdrawing = true } }
                .disabled(!withdraw)
        case .accept(let invite):
            pill(L19CityLobbyCopy.accept, filled: true) { accept(invite) }
                .disabled(play.busy)
        case .mate:
            Text(L19CityLobbyCopy.mate.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
        case .none:
            EmptyView()
        }
    }

    /// `.lb-inv`: a 32 pt capsule inside a 44 pt target.
    private func pill(_ title: CheinCopy, filled: Bool, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(filled ? CheinColor.textPrimary : CheinColor.textTertiary)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(filled ? CheinColor.secondaryFill : Color.clear, in: Capsule())
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cheinPill)
        .accessibilityLabel(Text(verbatim: "\(title.text(lang)), \(person.nickname)"))
    }
}

// MARK: - Sheet heads

/// `.dcx-sh` head: the banner, the game's icon over its lower edge, the heading.
struct L19CityLobbyHero: View {
    let title: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            CheinPicture(L19CityLobbyCopy.banner)
                .frame(maxWidth: .infinity)
                .frame(height: 120)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .overlay(alignment: .bottomLeading) {
                    CheinPicture(L19CityLobbyCopy.icon)
                        .frame(width: 56, height: 56)
                        .clipShape(CheinRadius.continuous(14))
                        .overlay(CheinRadius.continuous(14).stroke(CheinColor.sheet, lineWidth: 3))
                        .offset(x: CheinSpace.side, y: 28)
                }
                .padding(.bottom, 28)
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

// MARK: - The game's sheet

/// Picture, name, number and the 公开显示 switch (`lb-server`, without the parts the server cannot do).
struct L19CityGameSheet: View {
    @ObservedObject private var play = L19CityPlay.shared
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L19CityLobbyHero(title: L19CityLobbyCopy.gameName)
                if let playing = L19CityLobbyRules.playing(count: play.count) {
                    Label { Text(L19CityLobbyCopy.playing(playing).text(lang)) } icon: {
                        Circle().fill(CheinColor.success).frame(width: 8, height: 8)
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                }
            }
            Toggle(isOn: Binding(get: { play.visible }, set: { play.setVisible($0) })) {
                Label(L19CityLobbyCopy.show.text(lang), systemImage: "person")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .toggleStyle(.chein)
            .frame(minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinRadius.s)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            .disabled(!play.available)
            if play.notice == .visibilityFailed {
                Text(L19CityLobbyCopy.notice(.visibilityFailed).text(lang)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
        }
    }
}
