import SwiftUI

/// The one prominent action of the event detail (S2). Built by `ActivityDetailContentView` from the
/// same rules as its footer pill, so the paid-registration gate, the guest sign-in, the wallet and the
/// host cancel stay exactly where they were.
struct CityOrientationEventCTA {
    let titleKey: String
    let identifier: String
    let enabled: Bool
    var destructive = false
    let action: () -> Void
}

/// Topic-linked activity detail. Section order follows `scene-play-activity-detail`: status, title and date,
/// then a cancel banner, 分类 / 集合点 / 已报名, 主题路线, 关于, people and plays, 票种, 写评价, reviews.
/// The bottom bar is 分享 plus the one primary action. Read-only; every action is a closure from the detail screen.
@MainActor struct CityOrientationEventDetailList<More: View>: View {
    @Environment(\.locale) private var locale
    let detail: ActivityDetail
    let priceLine: Text?
    /// Nil when this entry point does not offer registration (same `registrationEnabled` gate as before).
    let cta: CityOrientationEventCTA?
    var onDirections: (() -> Void)? = nil
    var onReview: (() -> Void)? = nil
    var topicDestination: AnyView? = nil
    /// MP order (scene-play-activity-detail index.wxml): 主理人 / N 人已报名 / 关联玩法模板 sit between 关于 and 票种.
    var people: AnyView? = nil
    /// MP 评价 block follows 票种.
    var reviews: AnyView? = nil
    var channel: AnyView? = nil
    @ViewBuilder var more: () -> More

    private var facts: ActivityDetailHeaderFacts { ActivityDetailHeaderFacts(detail: detail) }

    var body: some View {
        // The host may pass a price summary and an in-game channel. The live detail paints neither:
        // price sits on each ticket, and there is no channel row.
        let _ = (channel, priceLine)
        List {
            // MP activity-hero copy: status, title, date. No countdown and no directions/share pills
            // (分享 is the bottom action; 集合点 opens the map).
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    if let state = E1ActivityState.of(start: detail.summary.startDate, end: detail.summary.endDate) {
                        state.chip(CoreLoopCopy(locale: locale))
                            .accessibilityIdentifier("activity.detail.state")
                    }
                    Text(verbatim: detail.summary.name).font(.title2.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let time = timeText {
                        Text(verbatim: time).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("activity.detail.when")
                    }
                }
                .padding(.vertical, 4)
            }
            if detail.isCancelled {
                Section {
                    Label("activity.cancelled.title", systemImage: "xmark.octagon").foregroundStyle(CYColor.dangerText)
                    if let reason = detail.cancelReason { Text("activity.cancelled.reason \(reason)") }
                } footer: {
                    Text("activity.cancelled.hint")
                }
                .accessibilityIdentifier("activity.detail.cancelled")
            }
            // MP activity-meta rows, in order, with no section title: 分类, 集合点, 已报名.
            Section {
                LabeledContent("activityParity.header.category") {
                    Text(verbatim: facts.categoryText ?? "—")
                }
                .accessibilityIdentifier("activity.detail.category")
                // MP `openLocation`: the 集合点 row opens Maps (the page has no embedded map).
                if let onDirections, detail.summary.hasValidCoordinates {
                    Button(action: onDirections) {
                        LabeledContent("nativeR2.city.event.meetingPoint") { meetingPointText }
                            .foregroundStyle(.primary)
                    }
                    .accessibilityHint(Text("activity.meetingPoint.openMaps"))
                    .accessibilityIdentifier("activity.detail.meetingPoint")
                } else {
                    LabeledContent("nativeR2.city.event.meetingPoint") { meetingPointText }
                        .accessibilityIdentifier("activity.detail.meetingPoint")
                }
                LabeledContent("nativeR2.city.event.registered") {
                    Text(verbatim: facts.registrationCount.map(String.init) ?? "—").monospacedDigit()
                        .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: facts.registrationCount.map(String.init)))
                }
                .accessibilityIdentifier("activity.detail.registeredCount")
            }
            if let topicDestination {
                Section {
                    NavigationLink { topicDestination } label: { Label("activity.viewTopic", systemImage: "map") }
                        .accessibilityIdentifier("activity.openTopic")
                }
            }
            if let about = detail.summary.description?.trimmingCharacters(in: .whitespacesAndNewlines), !about.isEmpty {
                Section("activity.about") {
                    Text(verbatim: about).textSelection(.enabled)
                }
            }
            if let people { people }
            Section("nativeR2.city.event.tickets") {
                if detail.tickets.isEmpty {
                    Text("activity.source.noTickets").foregroundStyle(.secondary)
                }
                ForEach(detail.tickets) { ticket in
                    ActivityTicketRow(ticket: ticket, startsExpanded: ticket.id == onlySelectableTicketID)
                }
            }
            // MP activity-review-head puts 写评价 with the score, above the comments. The reviews view
            // is already built, so the button is the section immediately before it.
            if let onReview {
                Section {
                    Button(action: onReview) { Label("context.review.title", systemImage: "square.and.pencil") }
                        .accessibilityIdentifier("activity.openReview")
                }
            }
            if let reviews { reviews }
            more()
        }
        .listStyle(.insetGrouped)
        .navigationTitle(Text("activity.details"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // MP activity-action: 分享, then the one primary (报名 / 去玩 / 取消活动并退款 / disabled).
            ToolbarItemGroup(placement: .bottomBar) {
                ShareLink(item: shareItem) {
                    Label("nativeR2.city.finish.share", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("activity.detail.share")
                if let cta {
                    Button(role: cta.destructive ? .destructive : nil, action: cta.action) {
                        Text(LocalizedStringKey(cta.titleKey)).frame(maxWidth: .infinity)
                    }
                    // The one white primary (std-refs §5); 取消活动并退款 keeps the red destructive capsule.
                    .buttonStyle(.cy(cta.destructive ? .destructive : .primary))
                    .disabled(!cta.enabled)
                    .accessibilityIdentifier(cta.identifier)
                }
            }
        }
        .accessibilityIdentifier("activity.detail.content")
    }

    /// MP `onlyTicket`: the lineup starts open only when this is the one ticket still on sale.
    private var onlySelectableTicketID: Int? {
        let selectable = detail.tickets.filter { ticket in
            !ticket.isSoldOut && TicketWindowRule.state(for: ticket) == .available
        }
        return selectable.count == 1 ? selectable[0].id : nil
    }

    private var shareText: String {
        [detail.summary.name, timeText].compactMap { $0 }.joined(separator: " · ")
    }

    /// Name · time, then the `pages/activity/detail/index?id=` universal link when it parses back (else text only).
    private var shareItem: String {
        guard let url = PublicContentShareLink.activity(id: detail.summary.id) else { return shareText }
        return shareText + "\n" + url.absoluteString
    }

    private var timeText: String? {
        let parts = [detail.summary.startDate, detail.summary.endDate]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " – ")
    }

    @ViewBuilder private var meetingPointText: some View {
        switch facts.meetingPoint {
        case .named(let place): Text(verbatim: place)
        case .mapOnly: Text("nativeR2.city.event.onMap")
        case .unconfirmed: Text(verbatim: "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))
        }
    }
}
