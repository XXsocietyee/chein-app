import SwiftUI

/// Session-picker sheet for a topic. It only displays the activities already
/// loaded with the topic and forwards a chosen, real `activity.id` to the
/// host-injected activity destination (the existing activity detail and its
/// sign-up flow). It performs no request and no enrollment itself.
/// Native sheet drag-to-dismiss replaces topic.sessionSelection.close toolbar button.
@MainActor
struct TopicSessionSelectionView: View {
    let detail: TopicDetail
    let scope: UUID
    var activityDestination: ((Int) -> AnyView)? = nil
    /// R7-PC-B1-13: the ticket the player tapped on the topic page (MP preselects it by name).
    var preferredTicketName: String? = nil
    /// MP `goGateClub`: the sheet closes first, then the host opens the club. Nil hides 去加入俱乐部.
    var onJoinClub: ((Int) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// R7-PC-B1-13: MP pages/topic/index/index.js:1312-1351 goes from a picked session straight to baoming (checkout).
    @Environment(\.topicSessionRegistrationDestination) private var registrationDestination
    /// MP session-picker `pickActivity` → `POST /api/activity/info`. Nil keeps the topic ticket list (fixtures).
    @Environment(\.topicSessionActivityDetail) private var activityDetail

    @State private var flow = TopicSessionSelectionFlow()
    @State private var path: [Int] = []
    @State private var pickedActivityID: Int?
    @State private var pickedTicketOffset: Int?
    @State private var selectionTick = 0
    @State private var confirmTick = 0
    @State private var ticketRead: ActivityTicketRead = .skipped
    @State private var ticketRequest = 0

    /// Result of one activity-info read. `.skipped` means this host has no reader, so the topic tickets stay.
    private enum ActivityTicketRead: Equatable {
        case skipped
        case idle
        case loading
        case ready
        case failed
        case gate(message: String, clubID: Int?)
    }

    private var paymentsOpen: Bool { ReleaseMoneyWriteSwitch.paymentEnabled }

    private var hasDestination: Bool { activityDestination != nil || registrationDestination != nil }

    private var resolution: TopicSessionSelectionResolution {
        TopicSessionSelectionResolution.resolve(activities: detail.activities, hasDestination: hasDestination)
    }

    private func isPaidLocked(_ ticket: TopicTicket) -> Bool {
        guard !paymentsOpen else { return false }
        guard let price = ticket.price else { return true }
        return price > 0
    }

    private func isTicketSelectable(_ ticket: TopicTicket) -> Bool {
        ticket.remaining != 0 && !isPaidLocked(ticket)
    }

    /// MP session-picker title: 选择票种 when the topic has one day, else 选择场次.
    private var isSingleDay: Bool { resolution.activities.count == 1 }

    private var activeActivity: TopicActivitySummary? {
        if let pickedActivityID, let matched = resolution.activities.first(where: { $0.id == pickedActivityID }) {
            return matched
        }
        return resolution.activities.first
    }

    private var activeTicket: TopicTicket? {
        guard !detail.tickets.isEmpty else { return nil }
        if let offset = pickedTicketOffset, detail.tickets.indices.contains(offset) {
            return detail.tickets[offset]
        }
        if let preferred = preferredTicketName?.trimmingCharacters(in: .whitespacesAndNewlines), !preferred.isEmpty,
           let matched = detail.tickets.first(where: { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) == preferred && isTicketSelectable($0) }) {
            return matched
        }
        return detail.tickets.first(where: { isTicketSelectable($0) }) ?? detail.tickets.first
    }

    private var effectivePreferredTicketName: String? {
        activeTicket?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? preferredTicketName
    }

    private var isAllTicketsSoldOut: Bool {
        !detail.tickets.isEmpty && detail.tickets.allSatisfy { $0.remaining == 0 }
    }

    /// Owner 2026-12-01 (v1 without IAP): with payment closed, paid or unknown-price tickets cannot be purchased.
    private var paidSessionLocked: Bool {
        guard !paymentsOpen else { return false }
        if !detail.tickets.isEmpty {
            guard let ticket = activeTicket else { return true }
            return isPaidLocked(ticket)
        }
        return !ReleaseCommerce.offersFreeSignUp(ticketPrices: [], minimumAmount: detail.selfPlayPrice)
    }

    private var canProceed: Bool {
        switch ticketRead {
        case .skipped, .ready: break
        case .idle, .loading, .failed, .gate: return false
        }
        guard case .ready = resolution, activeActivity != nil, !paidSessionLocked else { return false }
        if !detail.tickets.isEmpty {
            guard let ticket = activeTicket, isTicketSelectable(ticket) else { return false }
        }
        return true
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.section) {
                    topicHeaderCard
                    sessionContent
                    ticketContent
                }
                .padding(.top, CYDS.Space.x3)
                .padding(.bottom, CYDS.Space.x8)
            }
            .cyLiquidCanvas()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if case .gate(_, let clubID) = ticketRead, let clubID, clubID > 0, onJoinClub != nil {
                    clubGateBar(clubID)
                } else if case .ready = resolution {
                    stickyCheckoutBar
                }
            }
            .appNavigationTitle(isSingleDay ? "topic.sessionSelection.ticketTitle" : "topic.sessionSelection.title")
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .navigationDestination(for: Int.self) { activityID in
                if let registrationDestination {
                    registrationDestination(activityID, effectivePreferredTicketName)
                } else if let activityDestination {
                    activityDestination(activityID)
                } else {
                    Text("topic.sessionSelection.destinationUnavailable")
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
        }
        .accessibilityIdentifier("topic.sessionSelection")
        .sensoryFeedback(.selection, trigger: selectionTick)
        .sensoryFeedback(.impact(weight: .medium), trigger: confirmTick)
        .onAppear {
            flow.open(scope: scope, activityIDs: resolution.activities.map(\.id))
            seedInitialSelection()
        }
        .onChange(of: path) { _, newPath in
            if newPath.isEmpty { flow.returnedFromActivity() }
        }
        .onChange(of: scope) { _, newScope in
            if flow.scopeChanged(to: newScope) { dismiss() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active, flow.isPresented { flow.backgrounded(); dismiss() }
        }
        .cyDomainScreen(.player)
    }

    // MARK: - Top Visual Topic Header Card

    private var topicHeaderCard: some View {
        let fallback = detail.productType == 2 ? MPAsset.BannerCover.feNight : MPAsset.BannerCover.routeCityCover
        let thumbShape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return HStack(alignment: .center, spacing: CYDS.Space.x3) {
            E1CoverArt(
                seed: detail.name,
                symbol: "ticket",
                imageURL: detail.imageURL,
                debugLabel: false,
                fallbackImage: fallback,
                fallbackFills: true
            )
            .scaledToFill()
            .frame(width: 68, height: 68)
            .clipShape(thumbShape)
            .contentShape(thumbShape)

            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: detail.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let meta = topicHeaderMeta {
                    Text(verbatim: meta)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.card, in: cardShape)
        .overlay(cardShape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var topicHeaderMeta: String? {
        var parts: [String] = []
        if let address = detail.addressName?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
            parts.append(address)
        } else if let club = detail.clubName?.trimmingCharacters(in: .whitespacesAndNewlines), !club.isEmpty {
            parts.append(club)
        }
        if let seconds = detail.totalTimeSeconds, seconds > 0 {
            let minutes = max(1, seconds / 60)
            let isChinese = LocaleDisplay.isChinese(locale)
            let formatted = OfficialRouteFormat.duration(minutes, chinese: isChinese)
            if !formatted.isEmpty { parts.append(formatted) }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    // MARK: - Sessions & Horizontal Date Selector

    @ViewBuilder
    private var sessionContent: some View {
        switch resolution {
        case .missingData:
            stateCard(
                title: "topic.sessionSelection.missingData",
                systemImage: "calendar.badge.exclamationmark",
                identifier: "topic.sessionSelection.missingData"
            )
        case .empty:
            stateCard(
                title: "topic.sessionSelection.empty",
                systemImage: "calendar",
                identifier: "topic.sessionSelection.empty"
            )
        case .destinationUnavailable(let activities):
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("topic.sessionSelection.destinationUnavailable")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(CYDS.Space.x4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .accessibilityIdentifier("topic.sessionSelection.destinationUnavailable")
                    .padding(.horizontal, CYDS.Space.pageX)
                ForEach(activities) { activity in
                    sessionDetailCard(activity, interactive: false)
                }
            }
        case .ready(let activities):
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if activities.count > 1 {
                    sectionHeader("topic.sessionSelection.dates")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CYDS.Space.x2) {
                            ForEach(activities) { activity in
                                dateCard(activity, isSelected: activeActivity?.id == activity.id)
                            }
                        }
                        .padding(.horizontal, CYDS.Space.pageX)
                    }
                    if let current = activeActivity {
                        sessionDetailCard(current, interactive: false)
                    }
                } else if let only = activities.first {
                    sessionDetailCard(only, interactive: true)
                }
            }
        }
    }

    private func dateCard(_ activity: TopicActivitySummary, isSelected: Bool) -> some View {
        let chip = SessionDateChip.from(activity: activity, windowEnd: windowEndText(activity), locale: locale)
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return Button {
            selectActivity(activity)
        } label: {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                if !chip.topLine.isEmpty {
                    Text(verbatim: chip.topLine)
                        .cyText(.micro, weight: .medium)
                        .foregroundStyle(isSelected ? CYDS.Tone.onAccent.opacity(0.65) : CYDS.Tone.text2)
                        .lineLimit(1)
                }
                Text(verbatim: chip.mainLine)
                    .cyText(.numericTitle, monospacedDigit: true)
                    .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                    .lineLimit(1)
                if !chip.bottomLine.isEmpty {
                    Text(verbatim: chip.bottomLine)
                        .cyText(.micro)
                        .foregroundStyle(isSelected ? CYDS.Tone.onAccent.opacity(0.7) : CYDS.Tone.text3)
                        .lineLimit(1)
                }
            }
            .frame(minWidth: 92, alignment: .leading)
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x3)
            .background(isSelected ? CYDS.Tone.accent : CYDS.Tone.card, in: shape)
            .overlay(shape.strokeBorder(isSelected ? CYDS.Tone.accent : CYDS.Tone.hairline, lineWidth: isSelected ? 1.5 : 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("topic.sessionSelection.activity.\(activity.id)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func sessionDetailCard(_ activity: TopicActivitySummary, interactive: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        let card = VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(verbatim: activity.name)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            if let until = windowEndText(activity) {
                Label {
                    Text("topic.sessionSelection.anyTime \(until)")
                } icon: {
                    Image(systemName: "calendar.badge.clock").accessibilityHidden(true)
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .accessibilityIdentifier("topic.sessionSelection.anyTime.\(activity.id)")
            } else if let range = sessionTimeRange(activity) {
                Label {
                    Text(verbatim: range)
                } icon: {
                    Image(systemName: "clock").accessibilityHidden(true)
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            }
            if let address = activity.addressName?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
                Label {
                    Text(verbatim: address)
                } icon: {
                    Image(systemName: "mappin.and.ellipse").accessibilityHidden(true)
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: shape)
        .overlay(shape.strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
        .padding(.horizontal, CYDS.Space.pageX)

        return Group {
            if interactive {
                Button { selectActivity(activity) } label: { card }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("topic.sessionSelection.activity.\(activity.id)")
            } else {
                card
            }
        }
    }

    // MARK: - Tactile Ticket Tier Cards

    @ViewBuilder
    private var ticketContent: some View {
        switch ticketRead {
        case .idle:
            stateCard(title: "topic.sessionSelection.pickDate", systemImage: "calendar", identifier: "topic.sessionSelection.pickDate")
        case .loading:
            CYSkeleton(variant: .card, label: "topic.sessionSelection.tickets")
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("topic.sessionSelection.ticketsLoading")
        case .failed:
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                ContentUnavailableView {
                    Label("topic.sessionSelection.ticketsFailed", systemImage: "exclamationmark.triangle")
                } actions: { CYStateActions {
                    Button("action.retry") {
                        if let id = pickedActivityID { Task { await loadActivityTickets(id) } }
                    }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("topic.sessionSelection.ticketsRetry")
                } }
                .accessibilityIdentifier("topic.sessionSelection.ticketsFailed")
            }
            .padding(.horizontal, CYDS.Space.pageX)
        case .gate(let message, _):
            Text(verbatim: message.isEmpty ? appLocalized("activity.clubRequired", locale: locale) : message)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("topic.sessionSelection.gate")
        case .skipped, .ready:
            topicTicketList
        }
    }

    @ViewBuilder
    private var topicTicketList: some View {
        if detail.tickets.isEmpty, case .ready = resolution {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                sectionHeader("topic.sessionSelection.tickets")
                ContentUnavailableView {
                    Label("topic.sessionSelection.ticketsEmpty", systemImage: "ticket")
                } description: {
                    Text(isSingleDay ? "topic.sessionSelection.ticketsEmpty.singleDay" : "topic.sessionSelection.ticketsEmpty.otherDay")
                }
                .padding(.vertical, CYDS.Space.x4)
                .frame(maxWidth: .infinity)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("topic.sessionSelection.ticketsEmpty")
            }
        } else if !detail.tickets.isEmpty {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                sectionHeader("topic.sessionSelection.tickets")
                VStack(spacing: CYDS.Space.x3) {
                    ForEach(Array(detail.tickets.enumerated()), id: \.offset) { offset, ticket in
                        ticketCard(ticket, offset: offset)
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                Text("topic.sessionSelection.ticketDependency")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("topic.sessionSelection.ticketDependency")
            }
        }
    }

    private func ticketCard(_ ticket: TopicTicket, offset: Int) -> some View {
        let soldOut = ticket.remaining == 0
        let locked = isPaidLocked(ticket)
        let unavailable = soldOut || locked
        let isSelected = !unavailable && isTicketSelected(offset: offset, ticket: ticket)
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        return Button {
            guard !unavailable else { return }
            selectionTick += 1
            withAnimation(reduceMotion ? nil : CYMotion.snappy) {
                pickedTicketOffset = offset
            }
        } label: {
            HStack(alignment: .center, spacing: CYDS.Space.x3) {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: ticket.name)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let rule = ticket.refundRule?.trimmingCharacters(in: .whitespacesAndNewlines), !rule.isEmpty {
                        Text(verbatim: rule)
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                            .lineLimit(2)
                    }
                    ticketMetaRow(ticket, soldOut: soldOut)
                }
                Spacer(minLength: CYDS.Space.x2)
                VStack(alignment: .trailing, spacing: CYDS.Space.x2) {
                    ticketPriceView(ticket)
                    if !locked {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .cyText(.cardTitle)
                            .foregroundStyle(isSelected ? CYDS.Tone.text : CYDS.Tone.text3)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(CYDS.Space.x4)
            .background(isSelected ? CYDS.Tone.raised : CYDS.Tone.card, in: shape)
            .overlay(shape.strokeBorder(isSelected ? CYDS.Tone.text : CYDS.Tone.hairline, lineWidth: isSelected ? 1.5 : 0.5))
            .opacity(unavailable ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(unavailable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func ticketMetaRow(_ ticket: TopicTicket, soldOut: Bool) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            if soldOut {
                Text("topic.sessionSelection.soldOut")
                    .cyText(.micro, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.danger)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(CYDS.Tone.raised, in: Capsule())
            } else if let remaining = ticket.remaining, remaining > 0 {
                Text(verbatim: "\(remaining)")
                    .cyText(.micro, weight: .medium)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(CYDS.Tone.bg.opacity(0.6), in: Capsule())
            }
            if let window = ticketTimeWindow(ticket) {
                Text(verbatim: window)
                    .cyText(.micro)
                    .foregroundStyle(CYDS.Tone.text3)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func ticketPriceView(_ ticket: TopicTicket) -> some View {
        if !paymentsOpen {
            if ticket.price == Decimal.zero {
                Text("topicXcx.bar.free")
                    .cyText(.numericTitle)
                    .foregroundStyle(CYDS.Tone.text)
            }
        } else if let formatted = E1Money.yuan(ticket.price, locale: locale) {
            Text(verbatim: formatted)
                .cyText(.numericTitle, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
        } else {
            Text("topic.priceUnknown")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
    }

    private func clubGateBar(_ clubID: Int) -> some View {
        Button("activity.requiredClub.open") {
            onJoinClub?(clubID)
        }
        .buttonStyle(.cy(.primary, fullWidth: true))
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x4)
        .padding(.bottom, CYDS.Space.x3)
        .accessibilityIdentifier("topic.sessionSelection.joinClub")
    }

    // MARK: - Floating Bottom Sticky CTA Bar

    private var stickyCheckoutBar: some View {
        Group {
            if paidSessionLocked {
                Label { Text("registration.noiap.chooseAvailableTicket") } icon: { Image(systemName: "ticket") }
                    .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x4)
                    .padding(.vertical, CYDS.Space.x3)
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                    .background(CYDS.Tone.card, in: Capsule())
                    .accessibilityIdentifier("topic.sessionSelection.paidLocked")
            } else {
                HStack(alignment: .center, spacing: CYDS.Space.x4) {
                    VStack(alignment: .leading, spacing: 2) {
                        if !paymentsOpen {
                            if activeTicket?.price == Decimal.zero {
                                Text("topicXcx.bar.free")
                                    .cyText(.numericTitle)
                                    .foregroundStyle(CYDS.Tone.text)
                            }
                        } else if let formatted = E1Money.yuan(activeTicket?.price, locale: locale) {
                            Text(verbatim: formatted)
                                .cyText(.numericTitle, monospacedDigit: true)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        if let label = activeTicket?.name ?? activeActivity?.name {
                            Text(verbatim: label)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                                .lineLimit(1)
                        }
                    }
                    .frame(minWidth: 72, alignment: .leading)

                    Button {
                        proceedToSelectedActivity()
                    } label: {
                        Text(isAllTicketsSoldOut ? "topic.sessionSelection.soldOut" : "topicXcx.cta.signUp")
                    }
                    .buttonStyle(.cy(.primary, fullWidth: true))
                    .disabled(!canProceed)
                    .accessibilityIdentifier("topic.sessionSelection.confirm")
                }
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x4)
        .padding(.bottom, CYDS.Space.x3)
        .background {
            LinearGradient(
                stops: [
                    .init(color: CYDS.Tone.bg.opacity(0), location: 0),
                    .init(color: CYDS.Tone.bg.opacity(0.92), location: 0.28),
                    .init(color: CYDS.Tone.bg, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .cyText(.meta, weight: .semibold)
            .foregroundStyle(CYDS.Tone.text2)
            .padding(.horizontal, CYDS.Space.pageX)
            .accessibilityAddTraits(.isHeader)
    }

    private func stateCard(title: LocalizedStringKey, systemImage: String, identifier: String) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        }
        .padding(.vertical, CYDS.Space.x6)
        .frame(maxWidth: .infinity)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityIdentifier(identifier)
    }

    private func seedInitialSelection() {
        let readsActivity = activityDetail != nil
        if pickedActivityID == nil {
            // MP: one day goes straight to its tickets; several days wait on 先选一个日期.
            if readsActivity && resolution.activities.count > 1 {
                ticketRead = .idle
            } else {
                pickedActivityID = resolution.activities.first?.id
            }
        }
        if readsActivity, resolution.activities.count == 1, let id = pickedActivityID {
            Task { await loadActivityTickets(id) }
        }
        if pickedTicketOffset == nil, !detail.tickets.isEmpty {
            let preferred = preferredTicketName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !preferred.isEmpty,
               let idx = detail.tickets.firstIndex(where: { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) == preferred && isTicketSelectable($0) }) {
                pickedTicketOffset = idx
            } else {
                pickedTicketOffset = detail.tickets.firstIndex(where: { isTicketSelectable($0) }) ?? 0
            }
        }
    }

    private func selectActivity(_ activity: TopicActivitySummary) {
        selectionTick += 1
        withAnimation(reduceMotion ? nil : CYMotion.snappy) {
            pickedActivityID = activity.id
        }
        if activityDetail != nil {
            Task { await loadActivityTickets(activity.id) }
        }
    }

    /// MP `pickActivity`: a `gate` reply replaces the tickets. A missing reader never reaches this.
    private func loadActivityTickets(_ activityID: Int) async {
        guard let activityDetail else { ticketRead = .skipped; return }
        ticketRequest += 1
        let request = ticketRequest
        ticketRead = .loading
        do {
            let access = try await activityDetail(activityID)
            guard request == ticketRequest, pickedActivityID == activityID else { return }
            switch access {
            case .clubRequired(let clubID, let message):
                let text = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                ticketRead = .gate(message: text, clubID: clubID)
            case .allowed:
                ticketRead = .ready
            case .cancelled:
                ticketRead = .failed
            }
        } catch {
            guard request == ticketRequest else { return }
            ticketRead = .failed
        }
    }

    private func proceedToSelectedActivity() {
        guard !paidSessionLocked, let activity = activeActivity else { return }
        if let selected = flow.select(activityID: activity.id, hasDestination: hasDestination) {
            confirmTick += 1
            path.append(selected)
        }
    }

    private func isTicketSelected(offset: Int, ticket: TopicTicket) -> Bool {
        if let pickedTicketOffset { return pickedTicketOffset == offset }
        let preferred = preferredTicketName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !preferred.isEmpty {
            return ticket.name.trimmingCharacters(in: .whitespacesAndNewlines) == preferred
        }
        return offset == 0
    }

    private func windowEndText(_ activity: TopicActivitySummary) -> String? {
        guard let end = TopicSessionSelectionResolution.windowEnd(activity) else { return nil }
        return LocaleDisplay.monthDay(month: end.month, day: end.day, year: end.year, locale: locale)
    }

    private func sessionTimeRange(_ activity: TopicActivitySummary) -> String? {
        switch (activity.startDate, activity.endDate) {
        case let (s?, e?):
            return "\(LocaleDisplay.civil(s, locale: locale)) – \(LocaleDisplay.civil(e, locale: locale))"
        case let (s?, nil):
            return LocaleDisplay.civil(s, locale: locale)
        case let (nil, e?):
            return LocaleDisplay.civil(e, locale: locale)
        case (nil, nil):
            return nil
        }
    }

    private func ticketTimeWindow(_ ticket: TopicTicket) -> String? {
        if let placed = PlaceTimeLive.civilWindow(PlaceTimeLive.fields(ticket.placeTime, parent: detail.placeTime), start: ticket.startTime, end: ticket.endTime, locale: locale) { return placed }
        switch (ticket.startTime, ticket.endTime) {
        case let (s?, e?):
            return "\(LocaleDisplay.civil(s, locale: locale)) – \(LocaleDisplay.civil(e, locale: locale))"
        case let (s?, nil):
            return LocaleDisplay.civil(s, locale: locale)
        case let (nil, e?):
            return LocaleDisplay.civil(e, locale: locale)
        case (nil, nil):
            return nil
        }
    }
}

private struct SessionDateChip {
    let topLine: String
    let mainLine: String
    let bottomLine: String

    static func from(activity: TopicActivitySummary, windowEnd: String?, locale: Locale) -> SessionDateChip {
        if let windowEnd {
            return SessionDateChip(topLine: "", mainLine: windowEnd, bottomLine: activity.addressName ?? "")
        }
        guard let raw = activity.startDate else {
            return SessionDateChip(topLine: "", mainLine: String(activity.name.prefix(8)), bottomLine: "")
        }
        let parts = raw.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard parts.count >= 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else {
            return SessionDateChip(topLine: "", mainLine: String(activity.name.prefix(8)), bottomLine: "")
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
        let weekday: String
        if let date {
            var style = Date.FormatStyle().weekday(.abbreviated).locale(locale)
            style.timeZone = calendar.timeZone
            weekday = date.formatted(style)
        } else {
            weekday = ""
        }
        let dayLabel = "\(parts[1]).\(parts[2])"
        let clock: String
        if parts.count >= 5, !(parts[3] == 0 && parts[4] == 0) {
            clock = String(format: "%02d:%02d", parts[3], parts[4])
        } else {
            clock = ""
        }
        return SessionDateChip(topLine: weekday, mainLine: dayLabel, bottomLine: clock)
    }
}

private struct TopicSessionRegistrationDestinationKey: EnvironmentKey { static let defaultValue: ((Int, String?) -> AnyView)? = nil }
extension EnvironmentValues {
    /// R7-PC-B1-13: activity id + preferred ticket name → the activity detail with the registration sheet open
    /// (same as the `pages/activity/baoming/baoming` route). Nil falls back to the plain activity destination.
    var topicSessionRegistrationDestination: ((Int, String?) -> AnyView)? {
        get { self[TopicSessionRegistrationDestinationKey.self] }
        set { self[TopicSessionRegistrationDestinationKey.self] = newValue }
    }
}
