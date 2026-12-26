import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Invitation and arrival views (spec r4-phones.html #ev, phones 1–3)
//
// Display only: `ClubEventPage` and `MeetupCheckinPage` own the data and hand in what the server said.
// Black, white and grey; the photo keeps its own colours only after 我去.

// MARK: invitation (phone 1)

struct ClubArrivalInvite: Equatable {
    enum Over: Equatable { case ended, cancelled }

    var title: CheinCopy
    var hostLine: CheinCopy
    var when: CheinCopy
    var place: CheinCopy
    var cover: String
    var faces: [String]
    var cap: Int?
    /// `¥39`: the button says 我去 · ¥39.
    var price: String?
    /// The line under a paid button: until when the money comes back.
    var refundLine: CheinCopy?
    var full: Bool = false
    var over: Over?
    /// 去过: how many people the server stamped (never the sign-ups). nil: not known, no number shown.
    var went: Int?
    /// Signed out (the link can be forwarded): only the number, no faces, and the row does not open the names.
    var signedIn: Bool = true
    /// 看相册 under an ended event (batch 10, meetup-album): only when there is an album source.
    var album: Bool = false
    /// A guest list this page can open (谁会去). Without one the row is plain text, not a button.
    var guestList: Bool = false
    /// Where 我去 is answered; the terms line shows only when it is this page.
    var replyPlace: ClubArrivalReplyPlace = .here
    /// The text the system share sheet sends (title and the existing share link). Nil: no invitation link, no 邀请好友.
    var share: String?
    /// The server's `clubRsvp` switch. Off: no 我去 / 不去, no own answer, no count or faces (and no gap where they
    /// were); name, time, place and 查看活动 stay.
    var replies: Bool = true
}

enum ClubArrivalInviteAction: Equatable {
    case going, pay, undo, queue, unqueue, calendar, maps, guests, next, login, album
}

struct ClubArrivalInvitationView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let invite: ClubArrivalInvite
    let rsvp: ClubArrivalRSVP
    let act: (ClubArrivalInviteAction) -> Void

    private let photoHeight: CGFloat = 492
    private let faceSide: CGFloat = 38

    /// Colour only after the server said yes, and never for an event that is over.
    private var colour: Bool { rsvp.mine && invite.over == nil }

    var body: some View {
        ViewThatFits(in: .vertical) {
            column(fill: true)
            ScrollView { column(fill: false) }
        }
        .background(alignment: .top) { photo }
        .background(Color.black.ignoresSafeArea())
    }

    private var photo: some View {
        L08Photo(path: invite.cover)
            .frame(maxWidth: .infinity)
            .frame(height: photoHeight)
            .clipped()
            .grayscale(colour ? 0 : 1)
            .brightness(colour ? 0 : -0.12)
            .scaleEffect(colour || reduceMotion ? 1 : 1.05)
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.52), .init(color: .clear, location: 0.97)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay {
                LinearGradient(stops: [.init(color: .black.opacity(0.42), location: 0), .init(color: .clear, location: 0.24),
                                       .init(color: .clear, location: 0.5), .init(color: .black.opacity(0.5), location: 0.84),
                                       .init(color: .clear, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 1.1), value: colour)
            .ignoresSafeArea(edges: .top)
            .accessibilityElement()
            .accessibilityLabel(Text(colour ? invite.title.text(lang) : CheinCopy(zh: "\(invite.title.zh)，黑白照片", en: "\(invite.title.en), black and white").text(lang)))
    }

    private func column(fill: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if fill { Spacer(minLength: photoHeight * 0.55) } else { Color.clear.frame(height: photoHeight * 0.55) }
            if let over = invite.over {
                Text(over == .ended ? CheinCopy(zh: "已结束", en: "Ended").text(lang) : CheinCopy(zh: "已取消", en: "Canceled").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.16), in: Capsule())
                    .padding(.bottom, 8)
            }
            Text(invite.hostLine.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(Color.white.opacity(0.84))
            Text(invite.title.text(lang))
                .font(.chein(.largeTitle, weight: .heavy))
                .foregroundStyle(Color.white)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 3)
                .padding(.bottom, 10)
                .accessibilityAddTraits(.isHeader)
            Text(invite.when.text(lang))
                .font(.chein(.title3, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Color.white)
            // No place: no pin (an empty one would open Maps with nothing to find).
            if !invite.place.text(lang).trimmingCharacters(in: .whitespaces).isEmpty {
                Button { act(.maps) } label: {
                    Label(invite.place.text(lang), systemImage: "mappin.and.ellipse")
                        .font(.chein(.subhead))
                        .foregroundStyle(Color.white.opacity(0.8))
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text(CheinCopy(zh: "在地图中打开", en: "Opens in Maps").text(lang)))
            }
            if invite.replies {
                who
                    .padding(.top, 6)
                    .padding(.bottom, 14)
            } else {
                Color.clear.frame(height: 14)
            }
            actions
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: who is going (count, free places and faces as the server gave them)

    @ViewBuilder private var who: some View {
        if invite.signedIn && invite.guestList {
            Button { act(.guests) } label: {
                HStack(spacing: 11) {
                    faces
                    counts
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text(CheinCopy(zh: "看谁会去", en: "See who's going").text(lang)))
        } else {
            counts
                .frame(minHeight: CheinHit.minimum, alignment: .leading)
                .accessibilityElement(children: .combine)
        }
    }

    private var counts: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let count = shownCount {
                Text(countLine(count).text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
            }
            if !subLine.text(lang).isEmpty {
                Text(subLine.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(Color.white.opacity(0.78))
            }
        }
    }

    /// 去过 is the stamped count; everything else is the server's sign-up count.
    private var shownCount: Int? { invite.over == .ended ? invite.went : rsvp.going }

    private var faces: some View {
        HStack(spacing: -11) {
            if rsvp.mine {
                Text(CheinCopy(zh: "我", en: "Me").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(Color.black)
                    .frame(width: faceSide, height: faceSide)
                    .background(Color.white, in: Circle())
                    .overlay(Circle().strokeBorder(Color.black, lineWidth: 2.5))
                    .transition(reduceMotion ? AnyTransition.opacity
                                : AnyTransition.offset(y: 74).combined(with: AnyTransition.scale(scale: 1.5)).combined(with: AnyTransition.opacity))
            }
            ForEach(Array(invite.faces.prefix(rsvp.mine ? 3 : 4).enumerated()), id: \.offset) { _, path in
                L08Face(path: path, side: faceSide)
                    .overlay(Circle().strokeBorder(Color.black, lineWidth: 2.5))
            }
            if let going = rsvp.going {
                let more = max(0, going - min(invite.faces.count, rsvp.mine ? 3 : 4) - (rsvp.mine ? 1 : 0))
                if more > 0 {
                    Text(verbatim: "+\(more)")
                        .font(.chein(.caption, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(Color.white.opacity(0.84))
                        .frame(width: faceSide, height: faceSide)
                        .background(Color(white: 0.17), in: Circle())
                        .overlay(Circle().strokeBorder(Color.black, lineWidth: 2.5))
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.72), value: rsvp.mine)
        .accessibilityHidden(true)
    }

    private func countLine(_ going: Int) -> CheinCopy {
        if invite.over == .ended { return CheinCopy(zh: "\(going) 人去过", en: "\(going) went") }
        if invite.over == .cancelled { return CheinCopy(zh: "\(going) 人报过名", en: "\(going) signed up") }
        return CheinCopy(zh: "\(going) 人去", en: "\(going) going")
    }

    private var subLine: CheinCopy {
        switch invite.over {
        case .ended: return CheinCopy(zh: "", en: "")
        case .cancelled: return CheinCopy(zh: "", en: "")
        case nil: break
        }
        if rsvp.mine { return CheinCopy(zh: "有你", en: "Including you") }
        if invite.full || rsvp.free(cap: invite.cap) == 0 {
            if rsvp.queued { return CheinCopy(zh: "已满 · 候补第 \(rsvp.queue + 1) 位", en: "Full · #\(rsvp.queue + 1) on waitlist") }
            if rsvp.queue > 0 { return CheinCopy(zh: "已满 · 候补 \(rsvp.queue) 人", en: "Full · \(rsvp.queue) on waitlist") }
            return CheinCopy(zh: "已满", en: "Full")
        }
        if let free = rsvp.free(cap: invite.cap) { return CheinCopy(zh: "剩余 \(free) 位", en: "\(cheinCount(free, "spot", "spots")) left") }
        return CheinCopy(zh: "", en: "")
    }

    // MARK: the buttons

    @ViewBuilder private var actions: some View {
        VStack(spacing: 0) {
            if rsvp.refused {
                Text(CheinCopy(zh: "未成功，请重试", en: "Failed. Try again").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 10)
            }
            if !invite.replies && invite.over == nil {
                // RSVP is switched off: the event's own page, where the registration lives.
                primary(CheinCopy(zh: "查看活动", en: "View event"), .going)
            } else if invite.over != nil {
                primary(CheinCopy(zh: "看下一场", en: "See the next one"), .next)
                if invite.over == .ended && invite.album {
                    Button { act(.album) } label: { Text(CheinCopy(zh: "看相册", en: "View album").text(lang)) }
                        .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                        .padding(.top, 9)
                }
                if invite.over == .cancelled, invite.price != nil {
                    // Only an event that had a price has money to give back.
                    foot(CheinCopy(zh: "已付的钱原路退回", en: "Payments go back the way they came"))
                }
            } else if rsvp.mine {
                HStack(spacing: 9) {
                    Button { act(.calendar) } label: {
                        Label(CheinCopy(zh: "加到日历", en: "Add to Calendar").text(lang), systemImage: "calendar")
                    }
                    .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                    if let share = invite.share {
                        ShareLink(item: share) {
                            Label(CheinCopy(zh: "邀请好友", en: "Invite").text(lang), systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                    }
                }
                textButton(CheinCopy(zh: "不去了", en: "Not going"), .undo)
            } else if rsvp.queued {
                Button {} label: { Text(CheinCopy(zh: "候补中", en: "On waitlist").text(lang)) }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(true)
                textButton(CheinCopy(zh: "退出候补", en: "Leave waitlist"), .unqueue)
            } else if invite.full || rsvp.free(cap: invite.cap) == 0 {
                primary(CheinCopy(zh: "加入候补", en: "Join waitlist"), .queue)
            } else if let price = invite.price {
                primary(CheinCopy(zh: "我去 · \(price)", en: "I'm going · \(price)"), invite.signedIn ? .pay : .login)
                if let refund = invite.refundLine { foot(refund) }
            } else {
                primary(CheinCopy(zh: "我去", en: "I'm going"), invite.signedIn ? .going : .login)
                if invite.replyPlace.showsTerms {
                    foot(CheinCopy(zh: "回复即同意《用户协议》《隐私政策》", en: "By replying you agree to the Terms and Privacy Policy"))
                }
            }
        }
    }

    private func primary(_ title: CheinCopy, _ action: ClubArrivalInviteAction) -> some View {
        Button { act(action) } label: {
            ZStack {
                Text(title.text(lang)).opacity(rsvp.waiting ? 0 : 1)
                if rsvp.waiting { ProgressView().tint(Color.black) }
            }
        }
        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
        .disabled(rsvp.waiting)
        .accessibilityValue(rsvp.waiting ? Text(CheinCopy(zh: "正在确认", en: "Waiting for the answer").text(lang)) : Text(""))
    }

    private func textButton(_ title: CheinCopy, _ action: ClubArrivalInviteAction) -> some View {
        Button { act(action) } label: {
            Text(title.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(Color.white.opacity(0.66))
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
        .disabled(rsvp.waiting)
    }

    private func foot(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.caption))
            .foregroundStyle(Color.white.opacity(0.58))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
    }
}

// MARK: arrival (phone 2)

struct ClubArrivalStampView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    let title: CheinCopy
    let place: CheinCopy
    let startLine: CheinCopy
    let cover: String
    let glyph: String
    /// The event's zone (else the phone's) for every time shown.
    let zone: TimeZone
    /// nil: ready to hold.
    let answer: ClubArrivalAnswer?
    let waiting: Bool
    let codeOffered: Bool
    let onHold: () -> Void
    let onAction: (ClubArrivalWords.Action) -> Void
    let onAfterYes: () -> Void

    @State private var progress: CGFloat = 0
    @State private var landed = false

    private let cardHeight: CGFloat = 262
    private let stampSide: CGFloat = 224
    private let overlap: CGFloat = 104

    private var stamp: ClubArrivalStamp? { if case .stamped(let s) = answer { return s } else { return nil } }
    private var closed: Bool {
        switch answer {
        case .some(.ended), .some(.notSignedUp), .some(.signedOut), .some(.notOpen): return true
        default: return false
        }
    }
    private var canHold: Bool { !waiting && stamp == nil && !closed }
    private var words: ClubArrivalWords {
        if waiting {
            return ClubArrivalWords(title: CheinCopy(zh: "正在确认", en: "Checking"), detail: CheinCopy(zh: "", en: ""), action: nil)
        }
        return ClubArrivalWords.of(answer, place: place, startLine: startLine, zone: zone)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                card
                    .padding(.horizontal, 26)
                stampButton
                    .padding(.top, -overlap)
                    .zIndex(1)
                VStack(spacing: 5) {
                    Text(words.title.text(lang))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(Color.white)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    if !words.detail.text(lang).isEmpty {
                        Text(words.detail.text(lang))
                            .font(.chein(.subhead))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.opacity(0.64))
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 22)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .combine)
                if canHold && (voiceOver || switchControl || reduceMotion) {
                    Button { onHold() } label: { Text(CheinCopy(zh: "盖章", en: "Stamp").text(lang)) }
                        .buttonStyle(CheinButtonStyle(.secondary))
                        .padding(.top, 14)
                }
            }
            .padding(.top, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .background(Color.black.ignoresSafeArea())
        .onChange(of: stamp) { _, new in
            guard new != nil else { landed = false; return }
            if reduceMotion { landed = true } else { withAnimation(.spring(response: 0.42, dampingFraction: 0.55)) { landed = true } }
        }
        .onAppear { if stamp != nil { landed = true } }
        .cheinHaptic(.success, trigger: landed)
    }

    /// 262 pt at the usual sizes; the title and place set the height when large text needs more (`minHeight`).
    private var card: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.text(lang)).font(.chein(.title3, weight: .bold))
            Text(place.text(lang)).font(.chein(.subhead))
        }
        .foregroundStyle(Color.white)
        .shadow(color: Color.black.opacity(0.5), radius: 10)
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .frame(maxWidth: .infinity, minHeight: cardHeight, alignment: .topLeading)
        .background {
            L08Photo(path: cover)
                .grayscale(closed ? 1 : 0)
                .overlay {
                    LinearGradient(colors: [Color.black.opacity(0.05), Color.black.opacity(0.62)], startPoint: .center, endPoint: .bottom)
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: the stamp: hold 0.8 s; the metal one drops only on the server's yes

    private var stampButton: some View {
        ZStack {
            Circle().stroke(Color(white: 0.23), lineWidth: 5)
                .opacity(stamp == nil ? 1 : 0)
            Circle()
                .trim(from: 0, to: waiting ? 1 : progress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(stamp == nil ? 1 : 0)
            ClubArrivalMedal(glyph: glyph, line: nil, metal: false)
                .padding(14)
                .scaleEffect(1 - progress * 0.05)
                .opacity(stamp == nil ? 1 : 0)
            if let stamp {
                ClubArrivalMedal(glyph: glyph, line: stamp.at.map { "\(ClubArrivalClock.day($0, zone: zone)) \(CheinCopy(zh: "到场", en: "here").text(lang))" }, metal: true)
                    .padding(14)
                    .rotationEffect(.degrees(-8))
                    .scaleEffect(landed || reduceMotion ? 1 : 1.55)
                    .opacity(landed ? 1 : 0)
            }
        }
        .frame(width: stampSide, height: stampSide)
        .opacity(closed ? 0.55 : 1)
        .contentShape(Circle())
        .onLongPressGesture(minimumDuration: 0.8, maximumDistance: 40, perform: {
            guard canHold else { return }
            onHold()
        }, onPressingChanged: { pressing in
            guard let target = ClubArrivalHold.target(pressing: pressing, canHold: canHold) else { return }
            withAnimation(pressing ? .linear(duration: 0.8) : .easeOut(duration: 0.2)) { progress = CGFloat(target) }
        })
        .accessibilityElement()
        .accessibilityLabel(Text(stamp != nil ? CheinCopy(zh: "已盖章", en: "Stamped").text(lang) : CheinCopy(zh: "按住盖章，表示到了", en: "Hold to stamp: you're here").text(lang)))
        .accessibilityAddTraits(canHold ? .isButton : [])
        .accessibilityAction {
            if canHold { onHold() }
        }
    }

    // MARK: footer

    private var footer: some View {
        VStack(spacing: 4) {
            if stamp != nil {
                Button { onAfterYes() } label: { Text(CheinCopy(zh: "看安排", en: "See the plan").text(lang)) }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            } else if !waiting {
                if let action = words.action {
                    Button { onAction(action) } label: { Text(label(action).text(lang)) }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                }
                if answer == .noPermission {
                    link(CheinCopy(zh: "定位设置", en: "Location settings")) { onAction(.settings) }
                }
                if codeOffered && words.action != .code {
                    link(CheinCopy(zh: "输入签到码", en: "Enter code")) { onAction(.code) }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, 8)
        // The arrival page is drawn on black, so the fade ends in black.
        .cheinBottomFade(ground: Color.black)
    }

    private func link(_ title: CheinCopy, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(Color.white.opacity(0.64))
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(.plain)
    }

    private func label(_ action: ClubArrivalWords.Action) -> CheinCopy {
        switch action {
        case .meetingPoint: CheinCopy(zh: "去集合点", en: "Go to the meeting point")
        case .code: CheinCopy(zh: "输入签到码", en: "Enter code")
        case .nextEvent: CheinCopy(zh: "看下一场", en: "See the next one")
        case .invitation: CheinCopy(zh: "看邀请", en: "See the invitation")
        case .retry: CheinCopy(zh: "重试", en: "Try again")
        case .login: CheinCopy(zh: "登录", en: "Sign in")
        case .settings: CheinCopy(zh: "定位设置", en: "Location settings")
        }
    }
}

/// The round stamp: dark before, brushed metal after the yes. Grey only.
struct ClubArrivalMedal: View {
    let glyph: String
    let line: String?
    let metal: Bool

    var body: some View {
        ZStack {
            if metal {
                Circle()
                    .fill(RadialGradient(stops: [
                        .init(color: Color(white: 1), location: 0), .init(color: Color(white: 0.92), location: 0.18),
                        .init(color: Color(white: 0.73), location: 0.46), .init(color: Color(white: 0.57), location: 0.62),
                        .init(color: Color(white: 0.85), location: 0.78), .init(color: Color(white: 0.46), location: 1)
                    ], center: UnitPoint(x: 0.32, y: 0.26), startRadius: 0, endRadius: 200))
                    .shadow(color: Color.black.opacity(0.55), radius: 11, y: 8)
                Circle().strokeBorder(Color(white: 0.26).opacity(0.45), lineWidth: 1.5).padding(18)
            } else {
                Circle().fill(Color(white: 0.05).opacity(0.94))
                Circle().strokeBorder(Color(white: 0.35), lineWidth: 1.5)
                Circle().strokeBorder(Color(white: 0.23), lineWidth: 1.5).padding(18)
            }
            Text(verbatim: glyph)
                .font(.cheinSerif(84, relativeTo: .largeTitle))
                .fontWeight(.heavy)
                .minimumScaleFactor(0.4)
                .foregroundStyle(metal ? Color(white: 0.19) : Color(white: 0.95))
                .shadow(color: metal ? Color.white.opacity(0.75) : Color.clear, radius: 0, y: 1)
            if metal, let line {
                VStack {
                    Spacer()
                    Text(verbatim: line)
                        .font(.chein(.caption, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(Color(white: 0.24))
                        .padding(.bottom, 28)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: no signal: the leader's six characters (phone 3)

struct ClubArrivalCodeView: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let glyph: String
    let zone: TimeZone
    var startsWrong = false
    /// Sends the code; the page decides what a yes does.
    let submit: @MainActor (String) async -> ClubArrivalAnswer

    @State private var text = ""
    @State private var answer: ClubArrivalAnswer?
    @State private var waiting = false
    @State private var shake = 0
    @FocusState private var focused: Bool

    private let ringSide: CGFloat = 118
    private let cellHeight: CGFloat = 56

    private var code: String { ClubArrivalCode.clean(text) }
    private var wrong: Bool { answer == .wrongCode }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ring
                    .padding(.top, 24)
                // A refusal or no answer names itself (签到码错误, 未确认…); the six characters stay in the field.
                Text(answer.flatMap { $0.isYes ? nil : ClubArrivalWords.of($0, place: CheinCopy(zh: "", en: ""), startLine: CheinCopy(zh: "", en: ""), zone: zone).title.text(lang) }
                     ?? CheinCopy(zh: "签到码", en: "Check-in code").text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .padding(.top, 18)
                    .accessibilityAddTraits(.isHeader)
                if let answer, !answer.isYes {
                    Text(ClubArrivalWords.of(answer, place: CheinCopy(zh: "", en: ""), startLine: CheinCopy(zh: "", en: ""), zone: zone).detail.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(Color.white.opacity(0.64))
                        .multilineTextAlignment(.center)
                        .padding(.top, 5)
                }
                field
                    .padding(.top, 18)
                    .modifier(ClubArrivalShake(phase: CGFloat(shake)))
                Button { send() } label: {
                    ZStack {
                        Text(CheinCopy(zh: "盖章", en: "Stamp").text(lang)).opacity(waiting ? 0 : 1)
                        if waiting { ProgressView().tint(Color.black) }
                    }
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(code.count < ClubArrivalCode.length || wrong || waiting)
                .padding(.top, 28)
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.never)
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            if startsWrong {
                lastSent = "K7Q3ZD"
                text = "K7Q3ZD"
                answer = .wrongCode
            }
            focused = true
        }
        .cheinHaptic(.error, trigger: shake)
    }

    /// The ring fills with every character.
    private var ring: some View {
        ZStack {
            Circle().stroke(Color(white: 0.17), lineWidth: 5)
            Circle()
                .trim(from: 0, to: CGFloat(code.count) / CGFloat(ClubArrivalCode.length))
                .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: code.count)
            Text(verbatim: glyph)
                .font(.cheinSerif(46, relativeTo: .title))
                .fontWeight(.heavy)
                .minimumScaleFactor(0.5)
                .foregroundStyle(Color.white)
        }
        .frame(width: ringSide, height: ringSide)
        .accessibilityHidden(true)
    }

    /// One system text field, drawn as six cells. VoiceOver reads the one field.
    private var field: some View {
        ZStack {
            HStack(spacing: 7) {
                ForEach(0..<ClubArrivalCode.length, id: \.self) { index in
                    let chars = Array(code)
                    let filled = index < chars.count
                    Text(verbatim: filled ? String(chars[index]) : " ")
                        .font(.system(.title, design: .monospaced).weight(.bold))
                        .foregroundStyle(filled ? (wrong ? Color.white : Color.black) : Color.white)
                        .frame(maxWidth: .infinity, minHeight: cellHeight)
                        .background(filled ? (wrong ? Color(white: 0.23) : Color.white) : Color(white: 0.11),
                                    in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay {
                            if index == chars.count && focused {
                                RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Color.white, lineWidth: 2)
                            }
                        }
                }
            }
            .accessibilityHidden(true)
            TextField(CheinCopy(zh: "领队的六位码", en: "Leader's six-character code").text(lang), text: $text)
                .focused($focused)
                #if os(iOS)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.characters)
                #endif
                .autocorrectionDisabled()
                .foregroundStyle(Color.clear)
                .tint(Color.clear)
                .frame(maxWidth: .infinity, minHeight: cellHeight)
                .accessibilityLabel(Text(CheinCopy(zh: "领队的六位码", en: "Leader's six-character code").text(lang)))
                .accessibilityValue(Text(code.map(String.init).joined(separator: " ")))
                .onChange(of: text) { _, new in
                    let clean = ClubArrivalCode.clean(new)
                    if clean != new { text = clean }
                    if answer != nil && clean != ClubArrivalCode.clean(lastSent) { answer = nil }
                }
                .onSubmit { if code.count == ClubArrivalCode.length { send() } }
        }
    }

    @State private var lastSent = ""

    private func send() {
        guard ClubArrivalCode.isComplete(code), !waiting else { return }
        waiting = true
        lastSent = code
        Task { @MainActor in
            let result = await submit(code)
            waiting = false
            answer = result
            if result == .wrongCode {
                if reduceMotion { shake += 1 } else { withAnimation(.linear(duration: 0.36)) { shake += 1 } }
            }
        }
    }
}

private struct ClubArrivalShake: GeometryEffect {
    var phase: CGFloat
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(phase * .pi * 3), y: 0))
    }
}

// MARK: the arrival form with its flow (both pages use this)

enum ClubArrivalExit: Equatable { case tonight, nextEvent, invitation, login, meetingPoint, settings }

/// Hold → one position → the server's answer; the code page is pushed with the system back.
struct ClubArrivalPanel: View {
    let eventID: String
    let title: CheinCopy
    let place: CheinCopy
    let startLine: CheinCopy
    let cover: String
    let glyph: String
    let zone: TimeZone
    /// What the page already knows (a prototype state, or nil: ready).
    var seed: ClubArrivalAnswer?
    var startsWithCode = false
    var startsWrong = false
    let signedUp: Bool
    let source: any ClubArrivalSource
    let exit: (ClubArrivalExit) -> Void

    @State private var answer: ClubArrivalAnswer?
    @State private var seeded = false
    @State private var checking = false
    @State private var codeShown = false
    /// The prototype's code states open the code page once; coming back (after a yes) must show the stamp fall.
    @State private var codeOpened = false

    private var shown: ClubArrivalAnswer? { seeded ? answer : seed }

    var body: some View {
        ClubArrivalStampView(
            title: title, place: place, startLine: startLine, cover: cover, glyph: glyph, zone: zone,
            answer: shown, waiting: checking,
            codeOffered: ClubArrivalCode.offered(signedUp: signedUp, answer: shown),
            onHold: hold,
            onAction: act,
            onAfterYes: { exit(.tonight) }
        )
        .navigationDestination(isPresented: $codeShown) {
            ClubArrivalCodeView(glyph: glyph, zone: zone, startsWrong: startsWrong) { code in
                let result = await source.checkIn(eventID: eventID, code: ClubArrivalCode.clean(code))
                if result.isYes {
                    seeded = true
                    answer = result
                    codeShown = false
                }
                return result
            }
        }
        .onAppear {
            guard startsWithCode, !codeOpened else { return }
            codeOpened = true
            codeShown = true
        }
    }

    private func hold() {
        guard !checking else { return }
        seeded = true
        answer = nil
        checking = true
        Task { @MainActor in
            let result = await ClubArrivalCheck.run(source: source, eventID: eventID)
            checking = false
            answer = result
        }
    }

    private func act(_ action: ClubArrivalWords.Action) {
        switch action {
        case .code: codeShown = true
        case .retry:
            seeded = true
            answer = nil
        case .meetingPoint: exit(.meetingPoint)
        case .nextEvent: exit(.nextEvent)
        case .invitation: exit(.invitation)
        case .login: exit(.login)
        case .settings: exit(.settings)
        }
    }
}

/// The system close of the full-height invitation sheet (leading, `.cancellationAction`).
struct ClubArrivalClose: ToolbarContent {
    let lang: CheinLang
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if #available(iOS 26.0, macOS 26.0, *) {
                Button(role: .close, action: action)
            } else {
                Button(CheinCopy(zh: "关闭", en: "Close").text(lang), action: action)
                    .foregroundStyle(Color.white)
            }
        }
    }
}

// MARK: - Previews (the round 4 states)

#Preview("club-event going-full") { L08Screen(pageID: "club-event", state: "going-full") }
#Preview("club-event arrive") { L08Screen(pageID: "club-event", state: "arrive") }
#Preview("club-event stamped") { L08Screen(pageID: "club-event", state: "stamped") }
#Preview("club-event too-far") { L08Screen(pageID: "club-event", state: "too-far") }
#Preview("club-event code") { L08Screen(pageID: "club-event", state: "code") }
#Preview("club-event wrong-code") { L08Screen(pageID: "club-event", state: "wrong-code") }
#Preview("club-event not-signed-up") { L08Screen(pageID: "club-event", state: "not-signed-up") }
#Preview("club-event offline") { L08Screen(pageID: "club-event", state: "offline") }
#Preview("club-event loading") { L08Screen(pageID: "club-event", state: "loading") }
#Preview("club-event signed-out") { L08Screen(pageID: "club-event", state: "signed-out") }
#Preview("meetup-checkin ended") { L08Screen(pageID: "meetup-checkin", state: "ended") }
