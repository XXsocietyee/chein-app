import CheinDesign
import CheinRoute
import SwiftUI

/// The in-game channel of City Orienteering (design/ui1-1222, ui1-citygame C1, C2, C3, C5): who else is in this game now,
/// invites, and the team of up to four. A full-height system sheet over the game, Close leading. Everything shown comes
/// from `L19CityPlay`; nobody's place, distance, station or progress is ever shown. Public for lane city-messages, which
/// opens the same sheet from the team strip and from 找人一起玩.
public struct L19CityChannel: View {
    let visit: CheinCityShell.Visit
    let close: () -> Void
    let signIn: () -> Void

    @ObservedObject private var play = L19CityPlay.shared
    @State private var selected: String?
    @State private var joining = false
    @State private var codeInput = ""
    @State private var confirmLeave = false
    @State private var acceptAsking: L19CityInvite?
    @State private var blocking: L19CityPerson?
    @State private var reporting: L19CityPerson?
    @State private var floating = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinMe) private var me

    private var lang: CheinLang { visit.lang }
    private var others: [L19CityPerson] { L19CityPlayRules.ordered(play.people) }
    /// VoiceOver and accessibility text sizes get a plain list instead of the circle.
    private var plain: Bool { voiceOver || typeSize.isAccessibilitySize }

    public init(visit: CheinCityShell.Visit, close: @escaping () -> Void, signIn: @escaping () -> Void) {
        self.visit = visit
        self.close = close
        self.signIn = signIn
    }

    public var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(L19CityChannelPalette.ground)
                .navigationTitle(L19CityChannelCopy.channel.text(lang))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        if #available(iOS 26.0, macOS 26.0, *) {
                            Button(role: .close) { close() }
                        } else {
                            Button(L19CityChannelCopy.close.text(lang)) { close() }
                        }
                    }
                    if play.phase == .ready {
                        ToolbarItem(placement: .primaryAction) { moreMenu }
                    }
                }
        }
        .overlay { if play.needsAsk { ask } }
        .tint(Color.white)
        .environment(\.colorScheme, .dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onChange(of: play.joined) { _, _ in joining = false; codeInput = "" }
        // ALREADY_IN_TEAM on accept, team unchanged: the existing "leave first" question.
        .onChange(of: play.leaveFirst) { _, invite in
            guard let invite else { return }
            acceptAsking = invite
            play.leaveFirstShown()
        }
        .onChange(of: play.people) { _, people in
            if let selected, !people.contains(where: { $0.personRef == selected }) { self.selected = nil }
        }
        .onAppear { if !reduceMotion { floating = true } }
        .confirmationDialog(L19CityChannelCopy.leaveTitle.text(lang), isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(L19CityChannelCopy.leave.text(lang), role: .destructive) { play.leaveTeam() }
            Button(L19CityChannelCopy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text((play.team?.isLeader ?? false ? L19CityChannelCopy.leaveLeader : L19CityChannelCopy.leaveMember).text(lang))
        }
        .confirmationDialog(L19CityChannelCopy.leaveForInvite.text(lang), isPresented: shown($acceptAsking), titleVisibility: .visible,
                            presenting: acceptAsking) { invite in
            Button(L19CityChannelCopy.leaveAndJoin.text(lang), role: .destructive) { play.accept(invite, leavingCurrent: true) }
            Button(L19CityChannelCopy.cancel.text(lang), role: .cancel) {}
        } message: { _ in
            Text(L19CityChannelCopy.leaveForInviteDetail.text(lang))
        }
        .confirmationDialog(blocking.map { L19CityChannelCopy.blockTitle($0.nickname).text(lang) } ?? "",
                            isPresented: shown($blocking), titleVisibility: .visible, presenting: blocking) { person in
            Button(L19CityChannelCopy.block.text(lang), role: .destructive) { play.block(person) }
            Button(L19CityChannelCopy.cancel.text(lang), role: .cancel) {}
        } message: { _ in
            Text(L19CityChannelCopy.blockDetail.text(lang))
        }
        .confirmationDialog(L19CityChannelCopy.reportTitle.text(lang), isPresented: shown($reporting), titleVisibility: .visible,
                            presenting: reporting) { person in
            ForEach(L19CityChannelCopy.reasons.indices, id: \.self) { index in
                let reason = L19CityChannelCopy.reasons[index]
                Button(reason.1.text(lang)) { play.report(person, reason: reason.0.rawValue) }
            }
            Button(L19CityChannelCopy.cancel.text(lang), role: .cancel) {}
        }
        .alert(L19CityChannelCopy.haveCode.text(lang), isPresented: $joining) {
            TextField(L19CityChannelCopy.codeField.text(lang), text: $codeInput)
                .modifier(L19CityCodeField())
                .autocorrectionDisabled()
                .privacySensitive()
            Button(L19CityChannelCopy.join.text(lang)) { play.join(code: codeInput) }
            Button(L19CityChannelCopy.cancel.text(lang), role: .cancel) { codeInput = "" }
        }
    }

    private func shown<T>(_ item: Binding<T?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }

    // MARK: - States

    @ViewBuilder private var content: some View {
        switch play.phase {
        case .loading:
            VStack(spacing: CheinSpace.cardGap) {
                ProgressView()
                Text(L19CityChannelCopy.loading.text(lang)).font(.subheadline).foregroundStyle(L19CityChannelPalette.secondary)
            }
            .accessibilityElement(children: .combine)
        case .failed:
            message(L19CityChannelCopy.failed, button: L19CityChannelCopy.retry) { play.retry() }
        case .signedOut:
            message(L19CityChannelCopy.signedOut, button: L19CityChannelCopy.signIn) { signIn() }
        case .offline:
            message(L19CityChannelCopy.offline, button: L19CityChannelCopy.retry) { play.retry() }
        case .ready:
            ready
        }
    }

    private func message(_ text: CheinCopy, button: CheinCopy, action: @escaping () -> Void) -> some View {
        VStack(spacing: CheinSpace.side) {
            Text(text.text(lang))
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(L19CityChannelPalette.name)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: action) {
                Text(button.text(lang)).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(L19CityPillStyle(kind: .white))
        }
        .padding(.horizontal, 32)
    }

    @ViewBuilder private var ready: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if let notice = play.notice {
                    Text(L19CityChannelCopy.notice(notice).text(lang))
                        .font(.footnote)
                        .foregroundStyle(L19CityChannelPalette.name)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                if !play.invites.isEmpty { inviteRows }
                if let team = play.team {
                    teamBody(team)
                } else if others.isEmpty {
                    seatsOrbit(team: nil, pose: 3)
                } else if plain {
                    peopleList
                } else {
                    peopleOrbit
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottom }
    }

    // MARK: - Title (`.big2`)

    @ViewBuilder private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let team = play.team {
                Text(L19CityChannelCopy.ourTeam.text(lang)).font(.largeTitle.weight(.heavy))
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(L19CityChannelCopy.teamLine(count: team.count, minutes: team.minutesLeft(now: context.date)).text(lang))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(L19CityChannelPalette.secondary)
                        .onChange(of: team.ended(now: context.date), initial: true) { _, ended in if ended { play.teamTimeUp() } }
                }
            } else if others.isEmpty {
                Text(L19CityChannelCopy.alone.text(lang)).font(.largeTitle.weight(.heavy))
                Text(L19CityChannelCopy.aloneDetail.text(lang)).font(.subheadline).foregroundStyle(L19CityChannelPalette.secondary)
            } else {
                Text(L19CityChannelCopy.alsoHere.text(lang)).font(.largeTitle.weight(.heavy))
                Text(L19CityChannelCopy.peopleCount(others.count).text(lang))
                    .font(.subheadline).monospacedDigit().foregroundStyle(L19CityChannelPalette.secondary)
            }
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Invites for this player (first rows; the pill is L19CityInviteNotice)

    private var inviteRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(play.invites.reversed()) { invite in
                L19CityInviteRow(invite: invite, lang: lang) {
                    if play.team != nil { acceptAsking = invite } else { play.accept(invite) }
                } decline: {
                    play.decline(invite)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 14)
    }

    // MARK: - C2: the circle of people

    private var peopleOrbit: some View {
        ZStack {
            L19CityFigure(pose: 0)
            ForEach(others) { person in
                let slot = play.slots[person.personRef] ?? 0
                let point = L19CityOrbit.point(slot)
                let size = L19CityOrbit.size(slot)
                let on = selected == person.personRef
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.7)) { selected = person.personRef }
                } label: {
                    VStack(spacing: 5) {
                        L19CityFace(name: person.nickname, avatar: person.avatar, key: person.personRef, size: size)
                            .scaleEffect(on ? 1.1 : 1)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: on ? 3 : 0).padding(-6))
                        Text(verbatim: person.nickname)
                            .font(size < 60 ? .caption2 : .footnote.weight(.medium))
                            .foregroundStyle(L19CityChannelPalette.name)
                            .lineLimit(1)
                            .frame(maxWidth: size + 40)
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .offset(x: point.x, y: point.y + (floating && !reduceMotion ? -3 : 3))
                .animation(reduceMotion ? nil : .easeInOut(duration: 2.5).repeatForever(autoreverses: true)
                    .delay(Double(slot % 4) * 0.6), value: floating)
                .contextMenu { personMenu(person) }
                .accessibilityLabel(Text(verbatim: person.nickname))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: L19CityOrbit.height)
        .padding(.top, 8)
    }

    /// The same people as a plain list, friends first (VoiceOver, accessibility text sizes).
    private var peopleList: some View {
        VStack(spacing: 0) {
            ForEach(others) { person in
                HStack(spacing: 12) {
                    L19CityFace(name: person.nickname, avatar: person.avatar, key: person.personRef, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: person.nickname).font(.headline)
                        Text(L19CityChannelCopy.relation(person.relation).text(lang))
                            .font(.subheadline).foregroundStyle(L19CityChannelPalette.secondary)
                    }
                    Spacer(minLength: 8)
                    inviteControl(person, compact: true)
                    if play.safetyAvailable {
                        Menu { personMenu(person) } label: {
                            Image(systemName: "ellipsis").frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel(Text(L19CityChannelCopy.more.text(lang)))
                    }
                }
                .padding(.vertical, 8)
                .accessibilityElement(children: .contain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    /// A face in the team state: a tap opens the same small menu as the long press (拉黑 / 举报), so both have a visible way
    /// in. Without block and report (a 404) the face is only a face.
    @ViewBuilder private func personTap<Label: View>(_ person: L19CityPerson, @ViewBuilder label: () -> Label) -> some View {
        if play.safetyAvailable {
            Menu { personMenu(person) } label: { label().frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .contextMenu { personMenu(person) }
        } else {
            label()
        }
    }

    @ViewBuilder private func personMenu(_ person: L19CityPerson) -> some View {
        // 查看资料 is not offered: a `personRef` is not a member id, so the app has no profile to open for it.
        if play.safetyAvailable {
            Button(role: .destructive) { blocking = person } label: { Label(L19CityChannelCopy.block.text(lang), systemImage: "hand.raised") }
            Button { reporting = person } label: { Label(L19CityChannelCopy.report.text(lang), systemImage: "exclamationmark.bubble") }
        }
    }

    /// 邀请一起玩 / 已邀请 · N 分钟内有效 + 撤回 / 已过期 for one person. `UNAVAILABLE`: nothing, only the name.
    @ViewBuilder private func inviteControl(_ person: L19CityPerson, compact: Bool) -> some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            switch L19CityPlayRules.button(for: person, sent: play.sent[person.personRef], received: play.received(from: person),
                                            now: context.date) {
            case .invite:
                Button { play.invite(person) } label: {
                    Text(L19CityChannelCopy.invite.text(lang))
                        .font(compact ? .subheadline.weight(.semibold) : .headline)
                        .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 44 : 50)
                        .padding(.horizontal, compact ? 12 : 0)
                }
                .buttonStyle(L19CityPillStyle(kind: .white))
                .disabled(play.busy)
                .accessibilityLabel(Text(L19CityChannelCopy.invitePerson(person.nickname).text(lang)))
            case .sent(let minutes):
                HStack(spacing: 8) {
                    Text(L19CityChannelCopy.sent(minutes).text(lang))
                        .font(compact ? .footnote : .headline)
                        .foregroundStyle(L19CityChannelPalette.name)
                        .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 44 : 50)
                        .padding(.horizontal, compact ? 8 : 0)
                        .background(Capsule().fill(compact ? Color.clear : L19CityChannelPalette.raised))
                    if play.sent[person.personRef] != nil {
                        Button(L19CityChannelCopy.withdraw.text(lang)) { play.cancelInvite(to: person) }
                            .font(.subheadline.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
            case .expired:
                HStack(spacing: 8) {
                    Text(L19CityChannelCopy.expired.text(lang)).font(.subheadline).foregroundStyle(L19CityChannelPalette.secondary)
                    if person.invite == .canInvite || play.sent[person.personRef]?.state == .expired {
                        Button(L19CityChannelCopy.inviteAgain.text(lang)) { play.invite(person) }
                            .font(.subheadline.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                            .disabled(play.busy)
                    }
                }
            case .accept(let invite):
                // They invited this player already: accept their invite (the player taps; never by itself).
                Button {
                    if play.team != nil { acceptAsking = invite } else { play.accept(invite) }
                } label: {
                    Text(L19CityChannelCopy.accept.text(lang))
                        .font(compact ? .subheadline.weight(.semibold) : .headline)
                        .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 44 : 50)
                        .padding(.horizontal, compact ? 12 : 0)
                }
                .buttonStyle(L19CityPillStyle(kind: .white))
                .disabled(play.busy)
                .accessibilityLabel(Text(L19CityChannelCopy.invitedBy(person.nickname).text(lang)))
            case .inTeam:
                Text(L19CityChannelCopy.inTeam.text(lang)).font(.subheadline).foregroundStyle(L19CityChannelPalette.secondary)
            case .none:
                EmptyView()
            }
        }
    }

    /// `.sel`: the chosen person, then one button with their name above it.
    @ViewBuilder private var selection: some View {
        if let ref = selected, let person = others.first(where: { $0.personRef == ref }) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    L19CityFace(name: person.nickname, avatar: person.avatar, key: person.personRef, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: person.nickname).font(.headline)
                        Text(L19CityChannelCopy.relation(person.relation).text(lang))
                            .font(.subheadline).foregroundStyle(L19CityChannelPalette.secondary)
                    }
                    Spacer(minLength: 8)
                    if play.safetyAvailable {
                        Menu { personMenu(person) } label: {
                            Image(systemName: "ellipsis").font(.body.weight(.semibold)).frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel(Text(L19CityChannelCopy.more.text(lang)))
                    }
                }
                .padding(.horizontal, 4)
                inviteControl(person, compact: false)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(L19CityChannelPalette.control))
        } else {
            Text(L19CityChannelCopy.choosePerson.text(lang))
                .font(.subheadline)
                .foregroundStyle(L19CityChannelPalette.secondary)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    /// `.vis`: off takes effect at once on screen; a failed call puts the switch back and says so (`notice`).
    private var visibilitySwitch: some View {
        Toggle(isOn: Binding(get: { play.visible }, set: { play.setVisible($0) })) {
            Text(L19CityChannelCopy.visibleSwitch.text(lang)).font(.subheadline)
        }
        .toggleStyle(.chein)
        .frame(minHeight: 44)
        .padding(.horizontal, 4)
    }

    // MARK: - C3 / C5: the seats

    private func seatsOrbit(team: L19CityTeam?, pose: Int) -> some View {
        let seats = L19CityPlayRules.seats(team: team, people: play.people)
        return ZStack {
            L19CityFigure(pose: pose)
            ForEach(Array(seats.enumerated()), id: \.offset) { index, seat in
                let point = L19CityOrbit.seat(index)
                Group {
                    switch seat {
                    case .me:
                        L19CityFace(name: me?.nickname ?? L19CityChannelCopy.me.text(lang), avatar: nil, size: 66, isMe: true)
                            .accessibilityElement()
                            .accessibilityLabel(Text(L19CityChannelCopy.me.text(lang)))
                    case .mate(let person):
                        personTap(person) {
                            VStack(spacing: 5) {
                                L19CityFace(name: person.nickname, avatar: person.avatar, key: person.personRef)
                                Text(verbatim: person.nickname).font(.footnote.weight(.medium)).foregroundStyle(L19CityChannelPalette.name).lineLimit(1)
                            }
                        }
                        .accessibilityLabel(Text(verbatim: person.nickname))
                    case .taken:
                        L19CityFace(name: "", avatar: nil, key: "\(index)")
                            .accessibilityElement()
                            .accessibilityLabel(Text(L19CityChannelCopy.takenSeat.text(lang)))
                    case .open:
                        L19CityOpenSeat()
                            .accessibilityElement()
                            .accessibilityLabel(Text(L19CityChannelCopy.openSeat.text(lang)))
                    }
                }
                .offset(x: point.x, y: point.y)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 290)
        .padding(.top, 8)
    }

    @ViewBuilder private func teamBody(_ team: L19CityTeam) -> some View {
        seatsOrbit(team: team, pose: team.count > 1 ? 1 : 3)
        if team.isLeader, let code = team.code, team.count == 1 {
            codeCard(code, team: team)
                .padding(.horizontal, 16)
                .padding(.top, 8)
        }
        let alsoHere = others
        if !alsoHere.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(L19CityChannelCopy.alsoHere.text(lang)).font(.headline).padding(.horizontal, 20)
                // Wraps onto a second line instead of scrolling sideways: the screen beside it is swiped sideways.
                L19CityWrap(spacing: 14) {
                    ForEach(alsoHere) { person in alsoFace(person, full: team.count >= L19CityTeam.seats) }
                }
                .padding(.horizontal, 20)
            }
            .padding(.top, 18)
        }
    }

    /// `.also .l div`: a face with + to invite. A full team or `UNAVAILABLE` shows no +.
    private func alsoFace(_ person: L19CityPerson, full: Bool) -> some View {
        let state = L19CityPlayRules.button(for: person, sent: play.sent[person.personRef], received: play.received(from: person))
        return VStack(spacing: 5) {
            ZStack(alignment: .bottomTrailing) {
                personTap(person) {
                    L19CityFace(name: person.nickname, avatar: person.avatar, key: person.personRef, size: 50)
                }
                .accessibilityLabel(Text(verbatim: person.nickname))
                if !full, state == .invite {
                    Button { play.invite(person) } label: {
                        Image(systemName: "plus")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Color.black)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Color.white))
                            .frame(minWidth: 44, minHeight: 44, alignment: .bottomTrailing)
                    }
                    .buttonStyle(.plain)
                    .offset(x: 4, y: 2)
                    .disabled(play.busy)
                    .accessibilityLabel(Text(L19CityChannelCopy.invitePlus(person.nickname).text(lang)))
                }
            }
            Text(verbatim: person.nickname).font(.caption).foregroundStyle(L19CityChannelPalette.name).lineLimit(1)
            if case .sent = state {
                Text(L19CityChannelCopy.sent(0).text(lang)).font(.caption2).foregroundStyle(L19CityChannelPalette.secondary)
            } else if state == .expired {
                Text(L19CityChannelCopy.expired.text(lang)).font(.caption2).foregroundStyle(L19CityChannelPalette.secondary)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// `.cod`: the code (leader only). The phone's bar under it is left out: the contract gives `expiresAt` and no start
    /// time, so a fraction would be invented. Never written to a log.
    private func codeCard(_ code: String, team: L19CityTeam) -> some View {
        VStack(spacing: 6) {
            Text(L19CityChannelCopy.code.text(lang)).font(.subheadline).foregroundStyle(L19CityChannelPalette.secondary)
            Text(verbatim: code)
                .font(.system(.title, design: .monospaced).weight(.bold))
                .tracking(1.5)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .textSelection(.enabled)
                .privacySensitive()
                .accessibilityLabel(Text(verbatim: code.map(String.init).joined(separator: " ")))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(L19CityChannelPalette.control))
    }

    // MARK: - Bottom (`.btm`, `.sel` + `.vis`)

    @ViewBuilder private var bottom: some View {
        if play.phase == .ready {
            VStack(spacing: 4) {
                if let team = play.team {
                    // C3 after 创建队伍: the code and 发给朋友. Once others joined (C5) only 去聊天 stays here; 发给朋友 is in ⋯.
                    if team.isLeader, let code = team.code, team.count == 1 {
                        ShareLink(item: shareText(code)) {
                            Text(L19CityChannelCopy.sendToFriend.text(lang)).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        }
                        .buttonStyle(L19CityPillStyle(kind: .white))
                    }
                    if team.count > 1 || !team.isLeader {
                        Button {
                            close()
                            visit.show(.messages)
                        } label: {
                            Text(L19CityChannelCopy.toChat.text(lang)).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        }
                        .buttonStyle(L19CityPillStyle(kind: .white))
                    }
                } else if others.isEmpty {
                    Button { play.createTeam() } label: {
                        Text((play.createPending ? L19CityChannelCopy.retry : L19CityChannelCopy.createTeam).text(lang))
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(L19CityPillStyle(kind: .white))
                    .disabled(play.busy)
                    Button { joining = true } label: {
                        Text(L19CityChannelCopy.haveCode.text(lang)).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .foregroundStyle(Color.white)
                    .disabled(play.busy)
                } else {
                    if !plain { selection }
                    visibilitySwitch.padding(.horizontal, 4).padding(.top, 8)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .padding(.top, 8)
            .background(L19CityChannelPalette.ground)
        }
    }

    private func shareText(_ code: String) -> String {
        L19CityChannelCopy.shareText(code: code, game: L19CityChannelCopy.gameName.text(lang)).text(lang)
    }

    /// ⋯: create / join while there is no team, the switch away from C2, 离开队伍 in a team (with its question).
    private var moreMenu: some View {
        Menu {
            if play.team == nil {
                if !others.isEmpty {
                    Button { play.createTeam() } label: { Label(L19CityChannelCopy.createTeam.text(lang), systemImage: "person.badge.plus") }
                    Button { joining = true } label: { Label(L19CityChannelCopy.haveCode.text(lang), systemImage: "number") }
                }
            } else {
                if let team = play.team, team.isLeader, let code = team.code, (2..<L19CityTeam.seats).contains(team.count) {
                    ShareLink(item: shareText(code)) { Label(L19CityChannelCopy.sendToFriend.text(lang), systemImage: "square.and.arrow.up") }
                }
                Button(role: .destructive) { confirmLeave = true } label: {
                    Label(L19CityChannelCopy.leaveTeam.text(lang), systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
            if play.team != nil || others.isEmpty {
                Toggle(isOn: Binding(get: { play.visible }, set: { play.setVisible($0) })) {
                    Text(L19CityChannelCopy.visibleSwitch.text(lang))
                }
                .toggleStyle(.automatic)
            }
        } label: {
            Image(systemName: "ellipsis").font(.body.weight(.bold)).frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(Text(L19CityChannelCopy.more.text(lang)))
        .disabled(play.busy)
    }

    // MARK: - C1: asked once per game

    private var ask: some View {
        ZStack {
            Color.black.opacity(0.62).ignoresSafeArea()
                .accessibilityHidden(true)
            ScrollView {
                VStack(spacing: 0) {
                    L19CityFace(name: me?.nickname ?? L19CityChannelCopy.me.text(lang), avatar: nil, size: 84, isMe: true)
                        .padding(5)
                        .overlay(Circle().strokeBorder(L19CityChannelPalette.dashed, lineWidth: 2))
                    if let nickname = me?.nickname {
                        Text(verbatim: nickname).font(.subheadline.weight(.semibold)).foregroundStyle(L19CityChannelPalette.name).padding(.top, 14)
                    }
                    Text(L19CityChannelCopy.askTitle.text(lang))
                        .font(.title2.weight(.bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 18)
                        .padding(.horizontal, 8)
                        .accessibilityAddTraits(.isHeader)
                    Text(L19CityChannelCopy.askDetail.text(lang))
                        .font(.subheadline)
                        .foregroundStyle(L19CityChannelPalette.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 8)
                        .padding(.bottom, 20)
                    Button { play.setVisible(true) } label: {
                        Text(L19CityChannelCopy.askYes.text(lang)).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(L19CityPillStyle(kind: .white))
                    Button { play.setVisible(false) } label: {
                        Text(L19CityChannelCopy.askNo.text(lang)).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(L19CityPillStyle(kind: .raised))
                    .padding(.top, 10)
                }
                .padding(EdgeInsets(top: 26, leading: 18, bottom: 18, trailing: 18))
                .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(L19CityChannelPalette.control))
                .padding(.horizontal, 16)
                .padding(.top, 120)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .environment(\.colorScheme, .dark)
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }
}

/// Capital letters for the code field (iOS only); the code is normalised anyway, so paste works with any case.
struct L19CityCodeField: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        content.textInputAutocapitalization(.characters).keyboardType(.asciiCapable)
        #else
        content
        #endif
    }
}

/// The phones' round buttons: `.wbtn` white, `.gbtn` #1C1C1E, the sheet's #2C2C2E.
struct L19CityPillStyle: ButtonStyle {
    enum Kind { case white, grey, raised }
    let kind: Kind
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(kind == .white ? Color.black : Color.white)
            .background(Capsule().fill(fill))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
            .contentShape(Capsule())
    }

    private var fill: Color {
        switch kind {
        case .white: return .white
        case .grey: return L19CityChannelPalette.control
        case .raised: return L19CityChannelPalette.raised
        }
    }
}

/// Lays faces out in rows that wrap, so nothing scrolls sideways.
struct L19CityWrap: Layout {
    var spacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}
