import CheinDesign
import CheinRoute
import SwiftUI

/// Phone C4: an invite that just came in, as a pill under the bar over the game, for 8 seconds. Then it
/// lives on as the number on the channel button and as the first row of the channel. ✓ accepts, ✕ declines, both 44 pt
/// with a haptic. Accepting while in another team asks once whether to leave that one. It takes touches only where it draws.
public struct L19CityInviteNotice: View {
    let visit: CheinCityShell.Visit
    @ObservedObject private var play = L19CityPlay.shared
    @State private var askLeave: L19CityInvite?
    /// "你在木木的队里了" for a moment, once the server confirmed the join.
    @State private var joinedWith: String?
    /// ✓ was tapped: the inviter's name and `play.joined` at the tap. Shown only when `joined` moves; dropped otherwise.
    @State private var pendingJoin: L19CityJoinWait?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(visit: CheinCityShell.Visit) {
        self.visit = visit
    }

    private var lang: CheinLang { visit.lang }

    public var body: some View {
        VStack(spacing: 0) {
            if play.available, let invite = play.arriving {
                L19CityInviteRow(invite: invite, lang: lang, floating: true) {
                    if play.team != nil {
                        askLeave = invite
                    } else {
                        accept(invite)
                    }
                } decline: {
                    play.decline(invite)
                }
                .padding(.horizontal, 12)
                .padding(.top, 4)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                .id(invite.inviteID)
                .task(id: invite.inviteID) {
                    AccessibilityNotification.Announcement(L19CityLobbyCopy.invitedBy(invite.fromNickname).text(lang)).post()
                    try? await Task.sleep(nanoseconds: UInt64(L19CityPlayRules.noticeSeconds * 1_000_000_000))
                    guard !Task.isCancelled, askLeave == nil else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { play.noticeShown() }
                }
            } else if let name = joinedWith, play.team != nil {
                L19CityJoinedPill(name: name, lang: lang)
                    .padding(.horizontal, 12)
                    .padding(.top, 4)
                    .transition(.opacity)
                    .task {
                        try? await Task.sleep(nanoseconds: 3_000_000_000)
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { joinedWith = nil }
                    }
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.85), value: play.arriving?.inviteID)
        // ALREADY_IN_TEAM on an accept from the pill, team unchanged: ask "leave first". While the channel sheet is open
        // (it holds the game), the sheet asks instead.
        .onChange(of: play.leaveFirst) { _, invite in
            guard let invite, !CheinCityShell.shared.held else { return }
            askLeave = invite
            play.leaveFirstShown()
        }
        .onChange(of: play.notice) { _, notice in
            if notice != nil {
                joinedWith = nil
                pendingJoin = nil
            }
        }
        .onChange(of: play.joined) { settleJoin() }
        .onChange(of: play.busy) { settleJoin() }
        .confirmationDialog(L19CityChannelCopy.leaveForInvite.text(lang),
                            isPresented: Binding(get: { askLeave != nil }, set: { if !$0 { askLeave = nil } }),
                            titleVisibility: .visible, presenting: askLeave) { invite in
            Button(L19CityChannelCopy.leaveAndJoin.text(lang), role: .destructive) {
                accept(invite, leavingCurrent: true)
            }
            // The 8 seconds may be over while the question was open: the pill goes now and lives on as the number.
            Button(L19CityChannelCopy.cancel.text(lang), role: .cancel) { play.noticeShown() }
        } message: { _ in
            Text(L19CityChannelCopy.leaveForInviteDetail.text(lang))
        }
        .cheinHoldsCityGame(while: askLeave != nil)
    }

    /// ✓ sends; the pill waits for the server's answer.
    private func accept(_ invite: L19CityInvite, leavingCurrent: Bool = false) {
        guard play.available, !play.busy else { return }
        joinedWith = nil
        pendingJoin = L19CityJoinWait(name: invite.fromNickname, mark: play.joined)
        play.accept(invite, leavingCurrent: leavingCurrent)
        // Nothing was sent: no name waits for a later answer.
        if !play.busy { pendingJoin = nil }
    }

    /// The accept is answered: in a new team (`joined` moved) the pill shows; any other answer drops the name.
    private func settleJoin() {
        guard let pending = pendingJoin else { return }
        switch pending.settle(joined: play.joined, busy: play.busy) {
        case .wait:
            break
        case .show(let name):
            pendingJoin = nil
            joinedWith = name
        case .drop:
            pendingJoin = nil
        }
    }
}

/// The joined pill waits for the server: `L19CityPlay.joined` moves only when an answer put the player in a new team.
/// Pure, tested in L19GamesTests/CityPlayTests.
struct L19CityJoinWait: Equatable, Sendable {
    let name: String
    /// `joined` at the tap.
    let mark: Int

    enum Outcome: Equatable, Sendable {
        case wait
        case show(String)
        case drop
    }

    func settle(joined: Int, busy: Bool) -> Outcome {
        if joined != mark { return .show(name) }
        return busy ? .wait : .drop
    }
}

/// `.inv`: face, "木木邀请你加入队伍", time left, ✕ and ✓. Used by the pill and as the first rows of the channel.
struct L19CityInviteRow: View {
    let invite: L19CityInvite
    let lang: CheinLang
    var floating = false
    let accept: () -> Void
    let decline: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            L19CityFace(name: invite.fromNickname, avatar: invite.fromAvatar, key: invite.inviteID, size: 44)
            VStack(alignment: .leading, spacing: 1) {
                Text(L19CityLobbyCopy.invitedBy(invite.fromNickname).text(lang))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .fixedSize(horizontal: false, vertical: true)
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let minutes = max(1, Int((invite.expiresAt.timeIntervalSince(context.date) / 60).rounded(.up)))
                    Text(L19CityChannelCopy.validFor(minutes).text(lang))
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(L19CityChannelPalette.name)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 4)
            Button(action: decline) {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(L19CityChannelPalette.decline))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L19CityLobbyCopy.decline.text(lang)))
            Button(action: accept) {
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.black)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L19CityLobbyCopy.accept.text(lang)))
        }
        .padding(.leading, 11)
        .padding(.trailing, 8)
        .padding(.vertical, 9)
        .background(Capsule().fill(L19CityChannelPalette.raised))
        .shadow(color: floating ? Color.black.opacity(0.7) : .clear, radius: 20, y: 16)
    }
}

/// After ✓: "你在木木的队里了 · 故事停在刚才的地方".
struct L19CityJoinedPill: View {
    let name: String
    let lang: CheinLang

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "checkmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.black)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.white))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(L19CityChannelCopy.inTeamOf(name).text(lang)).font(.subheadline.weight(.semibold)).foregroundStyle(Color.white)
                Text(L19CityChannelCopy.storyKept.text(lang)).font(.footnote).foregroundStyle(L19CityChannelPalette.name)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 11)
        .background(Capsule().fill(L19CityChannelPalette.raised))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
