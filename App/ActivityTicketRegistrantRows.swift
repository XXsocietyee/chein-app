import SwiftUI

/// mp-home r3 continue 87 — MP scene-play-activity-detail/index.wxml:81-97: the ticket card, then ticket__more
/// 查看阵容与截止时间 / 收起阵容 opening description, 报名截止 and the lineup. MP `expandedTicketId = onlyTicket`:
/// it starts open only when this is the one selectable ticket.
struct ActivityTicketRow: View {
    let ticket: ActivityTicket
    var startsExpanded = false
    @State private var expandedChoice: Bool?
    @Environment(\.locale) private var locale
    private var copy: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    private var expanded: Binding<Bool> {
        Binding(get: { expandedChoice ?? startsExpanded }, set: { expandedChoice = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ActivityTicketCard(ticket: ticket)
            DisclosureGroup(isExpanded: expanded) {
                detail
            } label: {
                Text(verbatim: expanded.wrappedValue ? copy.t("收起阵容", "Hide lineup") : copy.t("查看阵容与截止时间", "Lineup and deadline"))
                    .font(.subheadline)
                    .accessibilityLabel(Text(verbatim: copy.t("查看阵容与截止时间", "Lineup and deadline") + ", " + ticket.name))
            }
            .accessibilityIdentifier("activity.ticket.more.\(ticket.id)")
        }
    }

    @ViewBuilder private var detail: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let description = ActivityPresentation.nonempty(ticket.description) {
                Text(verbatim: description)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let deadline = ActivityPresentation.nonempty(ticket.signupDeadline) {
                Text(verbatim: copy.t("报名截止 \(deadline)", "Registration closes \(deadline)"))
                    .monospacedDigit()
                    .accessibilityIdentifier("activity.ticket.deadline.\(ticket.id)")
            }
            if let meeting = ActivityPresentation.nonempty(ticket.meetingPoint) {
                Label { Text(verbatim: meeting) } icon: { Image(systemName: "mappin.and.ellipse") }
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        ActivityTicketRegistrantRows(ticket: ticket)
    }
}

/// R11-PC-C-4: MP scene-play-activity-detail/index.wxml:89-98 — one avatar + nickname per registrant, each opening
/// that member's page (`goUserInfo`); an empty lineup says 这个票种还没有人报名. Kept out of the presentation-only
/// ActivityPresentationComponents file; rows stay outside the ticket card's combined accessibility element.
struct ActivityTicketRegistrantRows: View {
    let ticket: ActivityTicket
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .subheadline) private var avatarSide: CGFloat = 28
    private var copy: CoreLoopCopy { CoreLoopCopy(locale: locale) }

    var body: some View {
        if ticket.registrants.isEmpty {
            Text(verbatim: copy.t("这个票种还没有人报名", "No one has signed up for this ticket yet"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("activity.ticket.registrants.empty.\(ticket.id)")
        } else {
            ForEach(Array(ticket.registrants.enumerated()), id: \.offset) { _, person in
                if person.memberID > 0 {
                    NavigationLink {
                        MPReviewedPageScreen(page: "pages/userinfo/userinfo", query: ["userId": String(person.memberID)])
                    } label: { registrantLabel(person) }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("activity.ticket.registrant.\(person.memberID)")
                } else {
                    registrantLabel(person)
                }
            }
        }
    }
    private func registrantLabel(_ person: TopicRegistrant) -> some View {
        Label {
            Text(verbatim: person.nickname.isEmpty ? copy.t("报名用户", "Participant") : person.nickname)
                .foregroundStyle(.primary)
        } icon: {
            AsyncImage(url: person.avatar.flatMap(URL.init(string:))) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
            }
            .frame(width: avatarSide, height: avatarSide)
            .clipShape(Circle())
            .accessibilityHidden(true)
        }
        .font(.subheadline)
    }
}
