import Foundation
import CheinDesign
import CheinRoute
import L16Growth

/// Live data for the L16Growth pages (badges, growth, leaderboard, video-bounty, report-list, report-detail,
/// complaint, appeal, invite, character). Built from the same AppSession readers the old screens used:
/// - growth / leaderboard: `growthCenterReader` (GrowthCenterView, GrowthLeaderboardView)
/// - badges: `profileReader.profileBadges()` (SessionCollectionAlbumView → ProfileBadgesView)
/// - invite: `profileInviteHistoryReader` (SocialInviteHistoryView)
/// - character: `characterCardReadback` (CharacterCardReadbackView)
/// - report-list / report-detail: `makeMemberReportProgressReader()` (SquareReportProgressView)
/// - the appeal of a report decision: `CommunityTrustPlayerService.appeal` (ReportAppealSection)
/// - appeal: `makeMemberScoreAppealListClient()` (MemberScoreAppealListView)
/// - complaint: `cooperationFlowReader` + `WP06ComplaintWrite` (ProfileComplaintDeepLinkScreen)
/// - video-bounty: `VideoBountySessionModel` (VideoBountyHost): lists, campaigns, submit (ops-link campaign), appeal, cancel
/// No new endpoints; writes go only through the existing services.
@MainActor final class L16GrowthLive: L16GrowthData {
    private weak var session: AppSession?
    private var reportReader: MemberReportProgressReader?
    private var reportIdentity: AppSession.MemberReportProgressIdentity?
    private var reportRecords: [Int64: MemberReportProgressRecord] = [:]
    private var reportLabels: [Int64: String] = [:]
    /// Report appeals on their way or without an answer, by account and report: the key and the words of the first
    /// send. Only a certain answer, or the server's own stage 申诉中, ends one.
    private var sentAppeals: [String: SentReportAppeal] = [:]
    private struct SentReportAppeal { let requestID: String; let reason: String; var sending: Bool }
    private var complaintTopicCache: [ProfileComplaintTopic] = []
    private var bountyModel: VideoBountySessionModel?

    init(session: AppSession) { self.session = session }

    var isSignedIn: Bool { session?.account != nil }

    /// A read that ended without an answer. The page left it: nothing to show (`.loading`, the page has gone). The
    /// session changed under it (a new token or approval) while the page still waits: a failure with its retry, never
    /// a page that loads for ever.
    static func interrupted<Value: Sendable>(cancelled: Bool = Task.isCancelled) -> CheinLoad<Value> {
        cancelled ? .loading : .failed(message: "")
    }

    // MARK: growth

    private static func badgeDay(_ raw: String?) -> String? {
        guard let moment = GrowthCenterFormatting.badgeMoment(raw) else { return nil }
        return String(moment.prefix(10)).replacingOccurrences(of: "-", with: ".")
    }

    /// QA-459: the day a badge or medal was earned, on the phone's clock (CheinZone rule 1). A day without a time stays.
    static func plainDay(_ raw: String?, zone: TimeZone = CheinZone.player) -> String? {
        guard let raw = CheinZone.wallText(raw, in: zone), raw.count >= 10 else { return nil }
        return String(raw.prefix(10)).replacingOccurrences(of: "-", with: ".")
    }

    private static func growthFailure(_ error: Error) -> String {
        switch GrowthCenterIssue(error) {
        case .login: return "signed-out"
        case .denied: return "no-permission"
        case .server(let text): return text
        default: return ""
        }
    }

    func growth() async -> CheinLoad<L16LiveGrowth> {
        guard let session else { return .failed(message: "") }
        let reader = session.growthCenterReader
        guard reader.isAuthenticated else { return .failed(message: "signed-out") }
        do {
            let owner = session.account?.id ?? 0
            async let litRead = L01FrameLive.litBadges(session, owner: owner)
            let overview = try await reader.overview()
            let lit: Int? = await litRead
            let center = overview.center.value
            let progress = overview.progress.value
            let badges: [L16LiveBadge] = (center?.badges ?? []).compactMap { (badge: GrowthCenterBadge) -> L16LiveBadge? in
                guard let name = badge.displayName else { return nil }
                return L16LiveBadge(code: badge.code ?? name, name: name, nameEn: nil, iconURL: badge.iconURL,
                                    earnedAt: Self.badgeDay(badge.obtainedAt) ?? "", about: nil, condition: nil, group: "")
            }
            if center == nil && progress == nil && overview.completed.value == nil, let issue = overview.center.issue {
                switch issue {
                case .login: return .failed(message: "signed-out")
                case .denied: return .failed(message: "no-permission")
                default: return .failed(message: "")
                }
            }
            let value = L16LiveGrowth(
                nickname: session.account?.nickname,
                avatarURL: session.account?.avatar,
                level: GrowthCenterFormatting.nonnegative(center?.level ?? progress?.level),
                experience: GrowthCenterFormatting.nonnegative(center?.experience),
                points: GrowthCenterFormatting.nonnegative(center?.points),
                badgeCount: lit,
                completedTopics: overview.completedTopicCount,
                mileageKm: GrowthCenterFormatting.mileage(progress?.totalMileage),
                streakDays: GrowthCenterFormatting.nonnegative(progress?.streakDays),
                pointsRank: overview.rank.value?.me.rank,
                badges: badges
            )
            return .loaded(value)
        } catch is CancellationError {
            return Self.interrupted()
        } catch {
            return .failed(message: Self.growthFailure(error))
        }
    }

    func leaderboard(total: Bool, experience: Bool) async -> CheinLoad<L16LiveBoard> {
        guard let session else { return .failed(message: "") }
        let reader = session.growthCenterReader
        guard reader.isAuthenticated else { return .failed(message: "signed-out") }
        guard reader.offersLeaderboard else { return .failed(message: "no-permission") }
        let query = GrowthBoardQuery(metric: experience ? .exp : .point, period: total ? .total : .week)
        do {
            let board = try await reader.leaderboard(query: query)
            var rows: [L16LiveBoardRow] = []
            for (index, entry) in board.list.enumerated() {
                let name = GrowthCenterFormatting.nonempty(entry.nickname) ?? cheinLiveText("chein.live.player.fallbackName")
                let member = entry.memberID.flatMap { $0 > 0 ? String($0) : nil }
                rows.append(L16LiveBoardRow(rank: entry.rank ?? index + 1, name: name, avatarURL: entry.avatar,
                                            points: max(0, entry.score ?? 0), memberID: member))
            }
            if rows.isEmpty { return .empty }
            let mine = board.me.memberID.flatMap { $0 > 0 ? String($0) : nil }
            return .loaded(L16LiveBoard(rows: rows, myRank: board.me.rank, myPoints: board.me.score, myMemberID: mine))
        } catch is CancellationError {
            return Self.interrupted()
        } catch {
            return .failed(message: Self.growthFailure(error))
        }
    }

    // MARK: badges

    func badgeWall() async -> CheinLoad<L16LiveBadgeWall> {
        guard let session else { return .failed(message: "") }
        let reader = session.profileReader
        guard reader.identity != nil else { return .failed(message: "signed-out") }
        guard reader.isConfigured else { return .failed(message: "") }
        do {
            let wall = try await reader.profileBadges()
            var badges: [L16LiveBadge] = []
            for item in wall.identities {
                let earned: String? = item.unlocked ? (Self.plainDay(item.unlockTime) ?? "") : nil
                badges.append(L16LiveBadge(
                    code: item.badgeCode, name: item.badgeName,
                    nameEn: GrowthCenterFormatting.nonempty(item.nameEn),
                    iconURL: GrowthCenterFormatting.nonempty(item.iconURL),
                    earnedAt: earned,
                    about: GrowthCenterFormatting.nonempty(item.statement),
                    condition: GrowthCenterFormatting.nonempty(item.unlockHint),
                    group: item.category
                ))
            }
            for medal in wall.medals ?? [] {
                badges.append(L16LiveBadge(
                    code: medal.badgeCode, name: medal.medalName, nameEn: nil,
                    iconURL: GrowthCenterFormatting.nonempty(medal.medalImage),
                    earnedAt: Self.plainDay(medal.getTime) ?? "",
                    about: nil,
                    condition: GrowthCenterFormatting.nonempty(medal.displayCondition),
                    group: "medal"
                ))
            }
            return .loaded(L16LiveBadgeWall(badges: badges, partial: wall.isPartial))
        } catch is CancellationError {
            return Self.interrupted()
        } catch {
            return .failed(message: ProfileReadIssueCopy.kind(of: error) == .signIn ? "signed-out" : "")
        }
    }

    // MARK: invite

    /// QA-164: MP subpackageMember/myinvite/myinvite.js shares `/pages/index/index?inviter=<userId>`.
    var inviteLink: String? {
        guard let id = session?.account?.id, id > 0 else { return nil }
        return CheinShareLink.link("pages/index/index?inviter=\(id)")
    }

    /// The same market check as the legal documents (#945): a US player is asked for an e-mail address.
    var contactIsEmail: Bool {
        UserMarketMemory.legalDocumentMarket(deployment: session?.operationalMarket) == .unitedStates
    }

    func invites(page: Int) async -> CheinLoad<L16LiveInvitePage> {
        guard let session else { return .failed(message: "") }
        let reader = session.profileInviteHistoryReader
        guard reader.identity.accountID != nil else { return .failed(message: "signed-out") }
        guard reader.isConfigured else { return .failed(message: "") }
        do {
            let history = try await reader.invitationHistory(page: max(1, page))
            let invitees: [L16LiveInvitee] = history.page.members.map { member in
                let reward: L16LiveInviteReward
                switch history.status(for: member) {
                case .earned(let value): reward = .earned(points: NSDecimalNumber(decimal: value.points).stringValue)
                case .pendingFirstPurchase: reward = .pendingFirstPurchase
                case .notSynchronized: reward = .notSynced
                }
                return L16LiveInvitee(id: String(member.id), name: GrowthCenterFormatting.nonempty(member.nickname),
                                      avatarURL: member.avatar,
                                      joinedAt: CheinZone.wallText(member.createdAt, in: CheinZone.player), reward: reward)
            }
            let fetched = history.page.pageNumber * history.page.pageSize
            let hasMore: Bool
            if let total = history.page.total { hasMore = fetched < total } else { hasMore = history.page.members.count >= history.page.pageSize }
            if invitees.isEmpty && page <= 1 { return .empty }
            // The ledger is read whole on every page: its own count and sum, whatever part of the list is loaded.
            let ledger: [SocialInviteReward]? = history.rewardsReady ? history.rewardScan.map { Array($0.rewards.values) } : nil
            let paid: Decimal? = ledger.map { rows in rows.reduce(Decimal(0)) { $0 + $1.points } }
            return .loaded(L16LiveInvitePage(invitees: invitees, total: history.page.total, hasMore: hasMore,
                                             rewardsReady: history.rewardsReady, paidCount: ledger?.count,
                                             paidPoints: paid.map { NSDecimalNumber(decimal: $0).stringValue }))
        } catch is CancellationError {
            return Self.interrupted()
        } catch {
            return .failed(message: error as? APIError == .unauthorized ? "signed-out" : "")
        }
    }

    /// `points` of `api/growth/center` is the server's spendable balance (`GrowthServiceImpl.getCenter`: `UmsMember.point`).
    func pointsBalance() async -> Int? {
        guard let reader = session?.growthCenterReader, reader.isAuthenticated else { return nil }
        guard let overview = try? await reader.overview() else { return nil }
        return GrowthCenterFormatting.nonnegative(overview.center.value?.points)
    }

    // MARK: character

    /// `AppSession.characterCardReadback` (CharacterCardReadbackView): `GET api/play/character?topicId=`, one lease a
    /// read, retired straight after. The card has no theme name; the theme's own read gives it, or the line is gone.
    func character(topicID: String) async -> CheinLoad<L16LiveCharacter> {
        guard let session else { return .failed(message: "") }
        guard isSignedIn else { return .failed(message: "signed-out") }
        guard let topic = Int(topicID), topic > 0 else { return .failed(message: "missing-param") }
        guard let model = session.characterCardReadback(topicID: topic, activityID: nil, scope: .topic(topic)) else {
            return .failed(message: "not-open")
        }
        defer { model.dismiss() }
        async let name = Self.topicName(topic, session: session)
        await model.load()
        guard let card = model.cardIfCurrent() else {
            guard let issue = model.issue else { return Self.interrupted() }
            return .failed(message: Self.characterFailure(CharacterCardFailure(issue), signedIn: isSignedIn))
        }
        return .loaded(Self.liveCharacter(card, topicName: await name))
    }

    private static func topicName(_ topic: Int, session: AppSession) async -> String? {
        let reader = session.topicReader
        guard reader.isConfigured, let detail = try? await reader.topicDetail(id: topic) else { return nil }
        return GrowthCenterFormatting.nonempty(detail.name)
    }

    /// The page's state for a failed read. The lease also says 登录 when the token or the approval changed under it;
    /// an account that is still signed in then only reads again.
    static func characterFailure(_ failure: CharacterCardFailure, signedIn: Bool) -> String {
        switch failure {
        case .signIn: return signedIn ? "session-changed" : "signed-out"
        case .sessionChanged: return "session-changed"
        case .forbidden: return "no-permission"
        case .unavailable: return "unavailable"
        case .missingLink: return "missing-param"
        case .upgrade: return "upgrade"
        case .error: return ""
        }
    }

    static func liveCharacter(_ card: CharacterCard, topicName: String?) -> L16LiveCharacter {
        let sheet = card.rpgSheet
        let facets = (sheet?.facets ?? []).map { L16LiveCharacterTrait(label: $0.label, about: GrowthCenterFormatting.nonempty($0.desc), run: false) }
        let aspects = (sheet?.aspects ?? []).map { L16LiveCharacterTrait(label: $0.label, about: GrowthCenterFormatting.nonempty($0.desc), run: true) }
        return L16LiveCharacter(
            topicName: topicName, created: card.created, running: card.running,
            attributes: card.attributes.map { row -> L16LiveCharacterAttribute in
                let level = row.levelLabel(levels: card.attributeLevels[row.stateKey] ?? [])
                return L16LiveCharacterAttribute(key: row.stateKey, label: row.label, value: row.value, min: row.min, max: row.max,
                                                 kind: row.displayType, kept: row.persistScope == "topic",
                                                 level: GrowthCenterFormatting.nonempty(level))
            },
            momentum: sheet?.momentum.map { L16LiveCharacterMeter(label: nil, value: $0.value, total: $0.max) },
            clocks: (sheet?.clocks ?? []).map { L16LiveCharacterMeter(label: $0.label, value: $0.value, total: $0.segments) },
            traits: facets + aspects
        )
    }

    // MARK: reports

    /// The check of 设置 › 我的举报.
    var reportHistoryOpen: Bool {
        guard let session else { return false }
        return L15SettingsLive.helpAvailable("report-list", session: session)
    }

    func reportCase(memberID: Int) -> String? {
        guard let token = session?.token else { return nil }
        return UGCReportLedger.shared.caseNumber(target: .member(memberID: memberID), token: token)
    }

    private func currentReportReader() -> MemberReportProgressReader? {
        guard let session else { return nil }
        let identity = session.memberReportProgressIdentity
        if let reportReader, reportReader.isCurrent, reportIdentity == identity { return reportReader }
        reportReader = session.makeMemberReportProgressReader()
        reportIdentity = identity
        reportRecords = [:]
        reportLabels = [:]
        return reportReader
    }

    private func liveReport(_ record: MemberReportProgressRecord, reason: String?) -> L16LiveReport {
        let events: [L16LiveReportEvent] = (record.timeline ?? []).map { event -> L16LiveReportEvent in
            // report-common/view.js `eventTitle`: the kind of the event names 提交 and 申诉, else the new stage does.
            let kind = event.eventType.uppercased()
            let named = kind == "SUBMITTED" || kind == "APPEALED"
            return L16LiveReportEvent(stageKey: named ? kind : event.stageKey, note: GrowthCenterFormatting.nonempty(event.publicNote),
                                      time: event.createTime?.display())
        }
        // The record has no field of its own for it: the server's stage decides, as in the old report page.
        let appealable = CommunityTrustPlayerService.appealableStages.contains(record.stageKey) && session?.playerCapabilityClient() != nil
        let appealKey = sentAppealKey(record.id)
        if record.stageKey == "APPEALED", let appealKey { sentAppeals[appealKey] = nil }
        return L16LiveReport(
            id: String(record.id), targetKey: record.targetKey, reason: reason, stageKey: record.stageKey,
            created: record.createTime?.display(), eta: record.estimatedResolveAt?.display(),
            decided: record.isDecided, decision: GrowthCenterFormatting.nonempty(record.decisionSummary),
            description: GrowthCenterFormatting.nonempty(record.description), timeline: events,
            appealable: appealable, appealUnconfirmed: appealable && appealKey.flatMap { sentAppeals[$0] } != nil
        )
    }

    private func sentAppealKey(_ reportID: Int64) -> String? {
        session?.account.map { "\($0.id)-\(reportID)" }
    }

    private func loadReportHistory(_ reader: MemberReportProgressReader) async throws -> [MemberReportProgressRecord] {
        let records = try await reader.history()
        var labels: [Int64: String] = [:]
        if reader.allows(.taxonomy), let taxonomy = try? await reader.taxonomy() {
            for record in records { if let label = taxonomy.label(for: record) { labels[record.id] = label } }
        }
        var byID: [Int64: MemberReportProgressRecord] = [:]
        for record in records { byID[record.id] = record }
        reportRecords = byID
        reportLabels = labels
        return records
    }

    /// The page's state for a failed read, else the server's own sentence when a player may read it (report-detail
    /// `errorSub`); empty without one.
    private static func reportFailure(_ error: Error, reader: MemberReportProgressReader) -> String {
        if error as? APIError == .unauthorized { return "signed-out" }
        if error as? MemberReportProgressFailure == .denied { return "no-permission" }
        return CheinSafety.serverSentence(reader.failureMessage) ?? ""
    }

    func reports() async -> CheinLoad<[L16LiveReport]> {
        guard isSignedIn else { return .failed(message: "signed-out") }
        guard let reader = currentReportReader(), reader.allows(.history) else { return .failed(message: "not-open") }
        do {
            let records = try await loadReportHistory(reader)
            if records.isEmpty { return .empty }
            return .loaded(records.map { liveReport($0, reason: reportLabels[$0.id]) })
        } catch is CancellationError {
            return Self.interrupted()
        } catch {
            return .failed(message: Self.reportFailure(error, reader: reader))
        }
    }

    func report(id: String) async -> CheinLoad<L16LiveReport> {
        guard isSignedIn else { return .failed(message: "signed-out") }
        guard let key = Int64(id), key > 0 else { return .empty }
        guard let reader = currentReportReader(), reader.allows(.history) else { return .failed(message: "not-open") }
        do {
            if reportRecords[key] == nil { _ = try await loadReportHistory(reader) }
            guard let original = reportRecords[key] else { return .failed(message: "no-permission") }
            var record = original
            if reader.allows(.detail) { record = try await reader.detail(for: original) }
            return .loaded(liveReport(record, reason: reportLabels[key]))
        } catch is CancellationError {
            return Self.interrupted()
        } catch {
            return .failed(message: Self.reportFailure(error, reader: reader))
        }
    }

    /// `POST api/community-trust/reports/appeal` with the key written before the first send. No answer keeps the key and
    /// the words, so 再试一次 repeats the same request; a refusal ends them, and a corrected appeal is a new one.
    func appealReport(id: String, reason: String) async -> L16LiveWrite {
        guard let session, isSignedIn else { return .signedOut }
        guard let report = Int(id), report > 0, let kept = sentAppealKey(Int64(report)) else { return .unavailable }
        guard let client = session.playerCapabilityClient() else { return .unavailable }
        let earlier = sentAppeals[kept]
        if earlier?.sending == true { return .pending(message: "") }
        guard let send = CommunityTrustPlayerService.appealSubmission(existingRequestID: earlier?.requestID ?? "",
                                                                      lockedReason: earlier?.reason ?? "",
                                                                      reason: reason, reportID: report) else {
            return .rejected(message: "")
        }
        sentAppeals[kept] = SentReportAppeal(requestID: send.requestID, reason: send.reason, sending: true)
        do {
            _ = try await CommunityTrustPlayerService(client: client).appeal(
                reportID: report, reason: send.reason, requestID: send.requestID,
                stageLabel: { CommunityTrustPlayerService.stageLabels[$0] })
            sentAppeals[kept] = nil
            return .done
        } catch PlayerCapabilityFailure.rejected(_, let message) {
            sentAppeals[kept] = nil
            return .rejected(message: message ?? "")
        } catch PlayerCapabilityFailure.signedOut {
            // This send was refused before it was read; an earlier one without an answer stays open.
            sentAppeals[kept] = earlier
            return .signedOut
        } catch PlayerCapabilityFailure.invalid {
            sentAppeals[kept] = nil
            return .rejected(message: "")
        } catch {
            sentAppeals[kept]?.sending = false
            return .pending(message: "")
        }
    }

    // MARK: appeals

    func appeals() async -> CheinLoad<L16LiveAppeals> {
        guard let session else { return .failed(message: "") }
        guard isSignedIn else { return .failed(message: "signed-out") }
        guard let client = session.makeMemberScoreAppealListClient(), client.allows(.list) else { return .failed(message: "not-open") }
        do {
            var rows: [MemberScoreAppealRow] = []
            var page = 1
            while page <= 10 {
                let result = try await client.list(page: page, filter: .all)
                rows.append(contentsOf: result.rows)
                if result.rows.isEmpty || rows.count >= result.total { break }
                page += 1
            }
            var restricted: Bool?
            if client.allows(.reputation), let reputation = try? await client.reputation() {
                restricted = reputation == .restricted
            }
            let items: [L16LiveAppeal] = rows.map { row in
                L16LiveAppeal(id: row.id, kindKey: row.kind.rawValue, node: row.nodeID.map { Int($0) },
                              statusKey: row.status.rawValue, topicName: GrowthCenterFormatting.nonempty(row.title),
                              created: CheinZone.wallText(row.createTime, in: CheinZone.player), sessionID: row.sessionID.map { String($0) })
            }
            return .loaded(L16LiveAppeals(items: items, restricted: restricted))
        } catch is CancellationError {
            return Self.interrupted()
        } catch {
            return .failed(message: error as? APIError == .unauthorized ? "signed-out" : "")
        }
    }

    // MARK: complaint

    private static func complaintFailure(_ issue: ProfileComplaintReadIssue, message: String?) -> String {
        switch issue {
        case .signIn: return "signed-out"
        case .denied: return "no-permission"
        // QA-192: the app refused the read before it was sent (route not configured). Say so; it is not a network fault.
        case .unavailable: return "unavailable"
        default: return message ?? ""
        }
    }

    func complaintTopics() async -> CheinLoad<[L16LiveComplaintTopic]> {
        guard let session else { return .failed(message: "") }
        let reader = session.cooperationFlowReader
        guard reader.session != nil else { return .failed(message: "signed-out") }
        let controller = ProfileComplaintPreparationController(reader: reader, isCurrent: { true })
        await controller.load()
        if let issue = controller.issue {
            return .failed(message: Self.complaintFailure(issue, message: controller.issueServerMessage))
        }
        guard let topics = controller.topics else { return .failed(message: "") }
        complaintTopicCache = topics
        if topics.isEmpty { return .empty }
        return .loaded(topics.map { topic in
            L16LiveComplaintTopic(id: String(topic.id), name: GrowthCenterFormatting.nonempty(topic.name) ?? "")
        })
    }

    func complaintHistory() async -> CheinLoad<[L16LiveComplaint]> {
        guard let session else { return .failed(message: "") }
        let reader = session.cooperationFlowReader
        guard reader.session != nil else { return .failed(message: "signed-out") }
        let controller = ProfileComplaintProgressController(reader: reader, isCurrent: { true })
        await controller.load()
        // complaint/index.js `historyAccessError`: a refusal carries the server's sentence.
        if case .denied(let sentence)? = controller.issue { return .failed(message: sentence ?? "") }
        if controller.issue != nil || controller.loadFailed { return .failed(message: "") }
        if controller.rows.isEmpty { return .empty }
        return .loaded(controller.rows.map { row in
            L16LiveComplaint(id: String(row.id), topic: row.topicName, status: row.statusText, reason: row.reason, note: row.handleNote)
        })
    }

    func submitComplaint(topicID: String, kind: String?, reason: String, contact: String) async -> L16LiveWrite {
        guard let session else { return .unavailable }
        guard session.cooperationFlowReader.session != nil else { return .signedOut }
        var draft = ProfileComplaintDraft()
        draft.topicID = Int(topicID)
        draft.kind = kind.flatMap { ProfileComplaintKind(rawValue: $0) }
        draft.reason = reason
        draft.contact = contact
        if let invalid = draft.validation(topics: complaintTopicCache) {
            switch invalid {
            case .topic: return .rejected(message: cheinLiveText("chein.live.complaint.pickEvent"))
            case .reasonShort: return .rejected(message: cheinLiveText("chein.live.complaint.reasonShort"))
            case .reasonLong: return .rejected(message: cheinLiveText("chein.live.complaint.reasonLong"))
            case .contactLong: return .rejected(message: cheinLiveText("chein.live.complaint.contactLong"))
            }
        }
        guard let review = draft.review(topics: complaintTopicCache) else { return .rejected(message: "") }
        WP06ComplaintWrite.install()
        guard let submitter = WP06ComplaintWrite.make(session) ?? ProfileComplaintPreparationLink.submitterFactory?(session) else {
            return .unavailable
        }
        do {
            try await submitter.submit(topicID: review.topic.id, reason: review.reason)
            return .done
        } catch {
            switch ProfileComplaintSubmitFailure.map(error) {
            case .notAvailable: return .unavailable
            case .signIn: return .signedOut
            case .rejected(let message): return .rejected(message: message ?? "")
            case .network, .ambiguous: return .pending(message: "")
            }
        }
    }

    // MARK: video bounty

    private func bounty() -> VideoBountySessionModel? {
        guard let session else { return nil }
        if let bountyModel { return bountyModel }
        let created = VideoBountySessionModel(session: session)
        bountyModel = created
        return created
    }

    private static func isLoading<Value: Equatable>(_ load: MPLoad<Value>) -> Bool {
        if case .loading = load { return true }
        return false
    }

    /// The model publishes its reads through `state`; wait (bounded) until both lists settle.
    private func settle(_ model: VideoBountySessionModel) async {
        var waited = 0
        while (Self.isLoading(model.state.submissions) || Self.isLoading(model.state.accruals)) && waited < 300 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            waited += 1
        }
    }

    func bounties() async -> CheinLoad<L16LiveBounties> {
        guard isSignedIn, let model = bounty() else { return .failed(message: "signed-out") }
        model.load()
        await settle(model)
        if model.state.signedOut { return .failed(message: "signed-out") }
        let submissions: [L16LiveBounty]? = model.state.submissions.value.map { rows in
            rows.map { row in
                L16LiveBounty(id: row.id, platform: row.platform?.label ?? "", statusKey: row.status.rawValue,
                              url: row.sourceURL ?? "", windowEnd: row.windowEndText, note: row.reviewNote,
                              canAppeal: row.canAppeal, canCancel: row.canCancel)
            }
        }
        let accruals: [L16LiveAccrual]? = model.state.accruals.value.map { rows in
            rows.map { row in L16LiveAccrual(id: row.id, amount: row.amountText, views: row.views, groupViews: row.groupViews) }
        }
        let campaigns: [L16LiveBountyCampaign]? = model.campaigns.value.map { rows in
            rows.map { row in
                L16LiveBountyCampaign(key: row.campaignKey, title: GrowthCenterFormatting.nonempty(row.title),
                                      about: GrowthCenterFormatting.nonempty(row.description), windowDays: row.windowDays)
            }
        }
        if submissions == nil && accruals == nil { return .failed(message: "") }
        if (submissions ?? []).isEmpty && (accruals ?? []).isEmpty && submissions != nil {
            // Keep the campaign list: a player with no entries yet can still submit from an ops link.
            if campaigns == nil || campaigns?.isEmpty == true { return .empty }
        }
        return .loaded(L16LiveBounties(submissions: submissions, accruals: accruals, campaigns: campaigns))
    }

    /// Waits (bounded) for the model's in-flight write, then maps its sentence to a write result.
    private func bountyWriteResult(_ model: VideoBountySessionModel) async -> L16LiveWrite {
        var waited = 0
        while model.state.submitting && waited < 300 {
            try? await Task.sleep(nanoseconds: 100_000_000)
            waited += 1
        }
        if model.state.submitting { return .pending(message: VideoBountyCopy.pending) }
        if let field = model.state.fieldError { return .rejected(message: field.text) }
        guard let message = model.state.submitError else { return .done }
        if message == VideoBountyCopy.pending || message == VideoBountyCopy.pendingSubmit { return .pending(message: message) }
        return .rejected(message: message)
    }

    func submitBounty(campaignKey: String, topicID: String, platform: String, url: String, group: String) async -> L16LiveWrite {
        guard isSignedIn, let model = bounty() else { return .signedOut }
        guard !campaignKey.isEmpty, !topicID.isEmpty else { return .unavailable }
        guard !model.state.submitting else { return .pending(message: VideoBountyCopy.pendingSubmit) }
        let before = model.state.submitRevision
        model.submit(campaignKey: campaignKey, topicID: topicID, platform: VideoBountyPlatform(rawValue: platform),
                     sourceURL: url, originGroupKey: group)
        let result = await bountyWriteResult(model)
        if case .done = result, model.state.submitRevision == before { return .pending(message: VideoBountyCopy.pendingSubmit) }
        return result
    }

    func appealBounty(id: String, note: String) async -> L16LiveWrite {
        guard isSignedIn, let model = bounty() else { return .signedOut }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .rejected(message: "") }
        guard !model.state.submitting else { return .pending(message: VideoBountyCopy.pending) }
        model.appeal(submissionID: id, note: String(trimmed.prefix(140)))
        return await bountyWriteResult(model)
    }

    func cancelBounty(id: String) async -> L16LiveWrite {
        guard isSignedIn, let model = bounty() else { return .signedOut }
        guard !model.state.submitting else { return .pending(message: "") }
        model.cancel(submissionID: id)
        return await bountyWriteResult(model)
    }
}

@MainActor enum L16GrowthLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register((any L16GrowthData).self, L16GrowthLive(session: session))
    }
}
