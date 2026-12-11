import SwiftUI

/// Source `pages/coop/list` chapter-application block, shown above both tabs. Owner leg always; the
/// merchant-only `mine` leg is skipped silently when the account is not a merchant (permission failure).
@MainActor struct CoopChapterApplicationSection: View {
    let reader: any CoopFlowReading
    let direction: CooperationDirection
    var operationScope: String? = nil
    var topicFilter: CoopTopicFilterSeed = .init()
    /// MC8-30-7: the topic screen for a chapter-application row (MP rows navigate to topic/merchantinfo).
    var topicDestination: ((Int) -> AnyView)? = nil
    @State private var rows: [CoopChapterApplication] = []
    @State private var failed = false
    @State private var loading = false
    @State private var loadedSession: CoopFlowSession?
    @State private var refresh = UUID()
    var body: some View {
        let visible = loadedSession == reader.session ? topicFilter.filter(rows.filter { $0.direction == direction }, topic: \.topicID) : []
        Group {
            if loading || failed || !visible.isEmpty {
                // vf 12-11: MP coop/list wxml:52-64 — 正在加载章节承接记录… inline state, the failure, then one `.inv` card per
                // record, 12 pt apart (no section header). One Section, so the load task stays on one view.
                Section {
                    if loading {
                        Text("cooperation.list.chapter.loading").cyText(.caption, weight: .medium).foregroundStyle(CYColor.textSecondary)
                            .coopListInlineState()
                    }
                    if failed {
                        CYSectionFailure {
                            Text("cooperation.list.chapter.failed")
                        } actions: {
                            Button("cooperation.refresh") { refresh = UUID() }.accessibilityIdentifier("cooperation.list.chapter.retry")
                        }.accessibilityIdentifier("cooperation.list.chapter.failed")
                    }
                    ForEach(visible) { row in
                        if let topic = row.topicID, topic > 0, let topicDestination {
                            NavigationLink { topicDestination(topic) } label: { chapterRow(row) }
                                .questifyHidesLinkIndicator()
                                .accessibilityIdentifier("cooperation.list.chapter.open.\(row.id)")
                                .coopListCardRow(gap: CoopInvMetric.cardGap)
                        } else {
                            chapterRow(row).coopListCardRow(gap: CoopInvMetric.cardGap)
                        }
                    }
                }
            }
        }
        .task(id: "\(reader.session?.accountID ?? 0):\(reader.session?.epoch ?? 0):\(refresh)") { await load() }
    }
    private func chapterRow(_ row: CoopChapterApplication) -> some View {
        // MP `.inv` (chapter variant): `.inv-top` status text, `.inv-title`, `.inv-sub` "chapter · merchant", then the
        // `.inv-acts` secondary label (查看退出记录 / 查看承接 / 查看与补供给) right-aligned; gap 16.
        VStack(alignment: .leading, spacing: CoopInvMetric.rowGap) {
            Text(LocalizedStringKey("cooperation.list.chapter.status." + row.status.rawValue)).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary)
            VStack(alignment: .leading, spacing: CoopInvMetric.infoGap) {
                Text(verbatim: row.topicName ?? "#" + String(row.topicID ?? 0)).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                if let chapter = row.chapterName {
                    Text(verbatim: row.leg == .owner && row.merchantName != nil ? chapter + " · " + (row.merchantName ?? "") : chapter)
                        .cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary)
                }
            }
            // MC7-30-3 / MC8-30-7: the whole row is the link when the host supplies the topic screen.
            CoopInvButtonLabel(title: LocalizedStringKey("cooperation.list.chapter.action." + row.action.rawValue))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cooperation.list.chapter.\(row.id)")
    }
    private func load() async {
        rows = []; failed = false; loadedSession = nil
        guard let session = reader.session else { return }
        loading = true
        defer { if reader.session == session { loading = false } }
        var collected: [CoopChapterApplication] = [], legFailed = false
        do { let owned = try await reader.read(.chapterApplicationsOwned(scope: operationScope)); collected += try CoopChapterApplication.rows(owned, leg: .owner) }
        catch { guard !Task.isCancelled, reader.session == session else { return }; legFailed = true }
        do { let mine = try await reader.read(.chapterApplicationsMine); collected += try CoopChapterApplication.rows(mine, leg: .mine) }
        catch {
            guard !Task.isCancelled, reader.session == session else { return }
            if !CoopListReadFailure.isPermission(error) { legFailed = true }
        }
        guard !Task.isCancelled, reader.session == session else { return }
        rows = collected; failed = legFailed; loadedSession = session
    }
}

/// Source `pages/coop/list` official merchant invites (received tab). Accept/decline open dormant reviews only.
@MainActor struct CoopOfficialInviteSection: View {
    let reader: any CoopFlowReading
    @Environment(\.locale) private var locale
    @State private var rows: [CoopOfficialInvite] = []
    @State private var failed = false
    @State private var loadedSession: CoopFlowSession?
    @State private var refresh = UUID()
    var body: some View {
        Group {
            if failed || (loadedSession == reader.session && !rows.isEmpty) {
                // vf 12-11: MP coop/list wxml:177-198 — one `.inv` card per official invite, 12 pt apart (no section header),
                // the failure after the cards. One Section, so the load task stays on one view.
                Section {
                    ForEach(rows) { row in
                        // MP `.inv` (official): badge + 来自 平台, cover box + title + deadline sub line, terms, acts.
                        VStack(alignment: .leading, spacing: CoopInvMetric.rowGap) {
                            HStack(alignment: .center, spacing: CoopInvMetric.actionGap) {
                                CooperationStatus(key: "cooperation.list.official.stage." + row.stage.rawValue, symbol: row.actionable ? "clock" : "circle")
                                    .fixedSize(horizontal: true, vertical: false)
                                Spacer(minLength: 0)
                                Text("cooperation.list.official.from").cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary)
                            }
                            HStack(alignment: .center, spacing: CoopInvMetric.mainGap) {
                                CoopInvCover(url: nil)
                                VStack(alignment: .leading, spacing: CoopInvMetric.infoGap) {
                                    Text(verbatim: row.title).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                                    Text(verbatim: deadline(row.deadline)).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Text(verbatim: reward(row.reward)).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("cooperation.list.official.\(row.id)")
                        .coopListCardRow(dim: !row.actionable, piece: row.actionable ? .top : .whole, gap: CoopInvMetric.cardGap)
                        if row.actionable {
                            // MP `.inv-acts--official` (wxml:191-194): 拒绝 (secondary) then 接受合作, the card's one solid action.
                            // Each stays its own row (two links in one List row would share one tap).
                            NavigationLink { CoopFlowHandleEditor(inviteID: row.id, action: .reject, currentStatus: 0) } label: { CoopInvButtonLabel(title: "cooperation.detail.reject") }
                                .buttonStyle(.cyPressable)
                                .questifyHidesLinkIndicator()
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .accessibilityIdentifier("cooperation.list.official.reject.\(row.id)")
                                .coopListCardRow(piece: .middle)
                            NavigationLink { CoopFlowRequestPreview(operation: .handle(inviteID: row.id, action: .accept, reason: "")) } label: { CoopInvButtonLabel(title: "cooperation.detail.accept", primary: true) }
                                .buttonStyle(.cyPressable)
                                .questifyHidesLinkIndicator()
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .accessibilityIdentifier("cooperation.list.official.accept.\(row.id)")
                                .coopListCardRow(piece: .bottom, gap: CoopInvMetric.cardGap)
                        }
                    }
                    if failed {
                        CYSectionFailure {
                            Text("cooperation.list.official.failed").accessibilityIdentifier("cooperation.list.official.failed")
                        } actions: {
                            Button("cooperation.refresh") { refresh = UUID() }.accessibilityIdentifier("cooperation.list.official.retry")
                        }
                    }
                }
            }
        }
        .task(id: "\(reader.session?.accountID ?? 0):\(reader.session?.epoch ?? 0):\(refresh)") {
            rows = []; failed = false; loadedSession = nil
            guard let session = reader.session else { return }
            do {
                let value = try await reader.read(.officialMerchantInvites)
                guard !Task.isCancelled, reader.session == session else { return }
                rows = CoopOfficialInvite.rows(value); loadedSession = session
            } catch { guard !Task.isCancelled, reader.session == session else { return }; failed = true; loadedSession = session }
        }
    }
    private func deadline(_ value: CoopOfficialInvite.Deadline) -> String {
        switch value {
        case .unconfirmed: return appLocalized("cooperation.list.official.deadline.unconfirmed", locale: locale)
        case .monthDay(let month, let day): return appLocalized("cooperation.list.official.deadline \(month) \(day)", locale: locale)
        case .verbatim(let text): return text
        }
    }
    private func reward(_ value: CoopOfficialInvite.Reward) -> String {
        switch value {
        case .share(let rate): return appLocalized("cooperation.list.official.reward.share \(rate)", locale: locale)
        case .fixed(let fee): return appLocalized("cooperation.list.official.reward.fixed \(fee)", locale: locale)
        case .resources: return appLocalized("cooperation.list.official.reward.resources", locale: locale)
        case .unconfirmed: return appLocalized("cooperation.list.official.reward.unconfirmed", locale: locale)
        }
    }
}

/// Source list card summary lines: party direction, terms, viewer party, deposit due and an incomplete-decision notice.
struct CooperationInviteCardDetails: View {
    let view: CooperationInvitePresentation
    /// vf 12-11: false when the card draws the MP `.inv-main` (title, type · countdown) itself; then this view starts
    /// at the viewer party and `.inv-terms`.
    var showsHeadline = true
    var body: some View {
        let invite = view.invite
        // Mini `.inv-terms` / `.inv-contact` / `.deposit-due` / `.inv-msg`: 12 pt label lines, gap 16 like the card rows.
        VStack(alignment: .leading, spacing: showsHeadline ? CYSpacing.sm : CoopInvMetric.rowGap) {
            if showsHeadline {
                if let name = invite.topicName { Text(verbatim: name).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary) }
                CooperationInvitePartyText(view: view).cyText(.meta).foregroundStyle(CYColor.textTertiary)
                // MC8-30-8: MP `.inv-sub` countdown (pending invites only).
                if let countdown = CoopInviteCountdown.value(status: invite.status, expire: invite.expireTime) {
                    CoopInviteCountdownText(value: countdown).cyText(.meta)
                        .foregroundStyle(countdown == .expired ? CYColor.warningText : CYColor.textTertiary)
                }
            }
            if let party = invite.viewerPartyName {
                // MP `.inv-sub` 接收俱乐部：X / 发起俱乐部：X.
                Group {
                    if view.direction == .received { Text("vfo.coop.list.viewerParty.received \(party)") }
                    else { Text("vfo.coop.list.viewerParty.sent \(party)") }
                }
                .cyText(.caption, weight: .medium).foregroundStyle(CYColor.textTertiary)
            }
            CooperationInviteTermsText(terms: view.terms).cyText(.caption, weight: .medium).foregroundStyle(CYColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            // MC7-30-4 (part): MP `.inv-terms` 核销据点 · {name} line.
            if let station = invite.supplyStationName {
                Text("merchantCoop.list.supplyStation \(station)").cyText(.caption, weight: .medium).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // MC7-30-5: MP `.inv-contact` (leaderName · phone) once the contact is released; 复制 is the row's context menu.
            if case .visible(let contact) = view.contact {
                Text(verbatim: contact).cyText(.caption).foregroundStyle(CYColor.textSecondary).monospacedDigit()
                    .frame(minHeight: CYSpacing.minTouchTarget)
            }
            if case .owed = view.deposit {
                // MP `.deposit-due`: danger text on the danger soft strip, radius `--cy-radius-sm`.
                CYMiniDueStrip { CooperationInviteDepositText(deposit: view.deposit).fixedSize(horizontal: false, vertical: true) }
            }
            // MC8-30-8: MP `.inv-msg` — the invite message under the terms.
            if let message = invite.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                Text(verbatim: message).cyText(.caption).foregroundStyle(CYColor.textSecondary).lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // MC8-30-6: the hint stays as the MP `.inv-terms` line; 再邀别人 is the row under the card when the host can open 找商家.
            if view.direction == .sent && invite.status == 2 {
                Text("cooperation.list.sent.declinedHint").cyText(.caption, weight: .medium).foregroundStyle(CYColor.textSecondary)
            }
            if invite.status == 0 && view.direction == .received && !invite.legacyReadonly && !view.decisionReady {
                Label("cooperation.list.incomplete", systemImage: "exclamationmark.triangle").cyText(.caption, weight: .medium).foregroundStyle(CYColor.warningText)
            }
        }
    }
}
