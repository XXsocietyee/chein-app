import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import L10Teams
import L18Publish

/// Live 找队友 (pick-up teams) for the L10 lane over Core `ClubLoopClient`, behind the `pickupTeams` switch.
/// Join retries after an unknown outcome reuse the same `requestId` (kept by the client per team).
@MainActor final class L10PickupLive: L10PickupData {
    private let flags: ClubLoopFlags
    private let client: ClubLoopClient

    init(session: AppSession, flags: ClubLoopFlags) {
        self.flags = flags
        self.client = ClubLoopFlags.client(session: session, flags: flags)
    }

    func isOn() async -> Bool { await flags.isOn(.pickupTeams) }

    func pickupBoard(activityID: Int) async -> CheinLoad<L10PickupBoard> {
        do {
            let list = try await client.pickupTeams(activityID: activityID)
            let teams = list.teams.map { team in
                L10PickupBoardTeam(id: team.teamId, title: team.title ?? "", joinedCount: team.joinedCount,
                              maxMembers: min(team.maxMembers, L10PickupRule.memberRange.upperBound),
                              full: team.full ?? (team.joinedCount >= team.maxMembers), mine: team.mine == true,
                              members: (team.members ?? []).map {
                                  L10PickupMember(name: $0.nickname ?? "", avatarURL: $0.avatar ?? "", verified: $0.verified == true,
                                                  leader: $0.leader == true)
                              },
                              canJoin: team.canJoin == true, joinBlockers: team.joinBlockers ?? [])
            }
            return .loaded(L10PickupBoard(activityID: list.activity.activityId, activityName: list.activity.name ?? "",
                                          startsAt: list.activity.startAt.map(ClubLoopTime.date(epochMs:)),
                                          dissolvesAt: list.activity.dissolveAt.map(ClubLoopTime.date(epochMs:)),
                                          recruitOpen: list.activity.recruitOpen, hasTicket: list.viewer.hasTicket,
                                          verified: list.viewer.verified, myTeamID: list.viewer.myTeamId,
                                          canCreate: list.viewer.canCreate == true,
                                          maxMembers: L10PickupRule.clampedMax(list.maxMembersLimit), teams: teams))
        } catch {
            switch ClubLoopMapping.failure(error) {
            case .featureOff, .notConfigured, .productionRefused: return .failed(message: L10PickupFail.off)
            case .signedOut: return .failed(message: L10PickupFail.signedOut)
            default: return .failed(message: L10PickupFail.offline)
            }
        }
    }

    func createPickupTeam(activityID: Int, maxMembers: Int, title: String?) async -> L10PickupWrite {
        guard L10PickupRule.memberRange.contains(maxMembers) else {
            return .notSent(message: CheinCopy(zh: "找队友队伍人数须为 2–4 人", en: "Pick-up teams hold 2–4 people"))
        }
        do {
            let created = try await client.createPickupTeam(activityID: activityID, maxMembers: maxMembers, title: title)
            return .done(teamID: created.teamId, inviteCode: created.inviteCode, alreadyJoined: false)
        } catch {
            return Self.write(ClubLoopMapping.failure(error))
        }
    }

    func joinPickupTeam(teamID: Int) async -> L10PickupWrite {
        do {
            let joined = try await client.joinPickupTeam(teamID: teamID)
            return .done(teamID: joined.teamId, inviteCode: nil, alreadyJoined: joined.alreadyJoined == true)
        } catch {
            return Self.write(ClubLoopMapping.failure(error))
        }
    }

    private static func write(_ failure: ClubLoopFailure) -> L10PickupWrite {
        switch failure {
        case .featureOff: return .off
        case .signedOut: return .signedOut
        case .rejected(_, let reason, _, _): return .rejected(code: reason, message: ClubLoopMapping.copy(failure))
        case .unknown, .offline, .malformed: return .unknown(message: ClubLoopMapping.copy(failure))
        case .notConfigured, .productionRefused, .invalidInput: return .notSent(message: ClubLoopMapping.copy(failure))
        }
    }
}

@MainActor
enum L10PickupLiveRegistration {
    static func register(_ session: AppSession, flags: ClubLoopFlags) {
        CheinData.register(L10PickupData.self, L10PickupLive(session: session, flags: flags))
        // 项目 console for a club's owner and leaders (`L10ThemeConsoleData`, below).
        CheinData.register(L10ThemeConsoleData.self, L10ThemeConsoleLive(session: session))
    }
}

// MARK: - 项目 console (L10 `L10ThemeConsoleData`)

/// The live 项目 console over the same governance reads the old console (`ClubGovernanceReadView`, topic overview)
/// used: the club access check, the theme with its sessions, the manage stats and the sign-up trend by day.
/// Reads only; prices, settlement, payout, pin and settings stay out.
@MainActor final class L10ThemeConsoleLive: L10ThemeConsoleData {
    private weak var session: AppSession?

    init(session: AppSession) {
        self.session = session
    }

    /// The China host only (a US build has none), with a configured governance reader.
    var themeConsoleAvailable: Bool {
        guard let session else { return false }
        return RegionalLaunchConfiguration.storefrontMarket == .china && session.clubGovernanceAccess.isConfigured
    }

    var themeConsoleAccount: String? {
        guard let identity: ClubReadIdentity = session?.clubGovernanceAccess.identity,
              let accountID: Int = identity.accountID, accountID > 0 else { return nil }
        return "\(accountID)|\(identity.epoch)"
    }

    func themeConsole(clubID: Int, topicID: Int) async -> L10ThemeConsoleResult {
        guard let session, clubID > 0, topicID > 0 else { return .failed(offline: false) }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID)
        do {
            let overview: ClubGovernanceSnapshot = try await access.read(.topicOverview, scope: scope, options: [:])
            // Leaders only: the club's activity managers, or a session role on this theme (the old console's audience).
            guard let permissions: ClubGovernancePermissions = overview.permissions,
                  Self.leads(permissions, scope: scope) else { return .refused }
            let stats: ClubGovernanceSnapshot = try await access.read(.topicStats, scope: scope, options: [:])
            guard access.identity == identity else { return .failed(offline: false) }
            let owner: Bool = permissions.allows("OWNER", scope: scope)
            let answers: Bool = permissions.allows(ClubGovernanceRead.nodeAnswer.permission, scope: scope)
            return .loaded(Self.console(topicID: topicID, overview: overview.value, stats: stats.value,
                                        owner: owner, seesAnswers: answers))
        } catch {
            return Self.consoleFailure(error)
        }
    }

    func themeSignupTrend(clubID: Int, topicID: Int) async -> L10ThemeTrendResult {
        guard let session, topicID > 0 else { return .unavailable }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused }
        do {
            let trend: ClubParticipationTrend = try await access.readParticipationTrend(topicID: topicID, check: {})
            guard access.identity == identity, trend.topicID == topicID else { return .failed(offline: false) }
            return .loaded(trend.rows.map { (row: ClubParticipationTrend.Row) -> L10TrendDay in
                L10TrendDay(date: row.date, count: row.count)
            })
        } catch {
            if error is ClubParticipationTrendDenied { return .refused }
            if let failure = error as? ClubGovernanceFailure {
                switch failure {
                case .notConfigured: return .unavailable
                case .forbidden, .signedOut: return .refused
                default: return .failed(offline: false)
                }
            }
            return .failed(offline: error is URLError)
        }
    }

    // MARK: customers, switches, story (the old console's topic-customers, topic-setting and node-answer reads)

    /// Only parts whose routes the China build admits as live; editing only where the edit page reads live data.
    var themeConsoleParts: Set<L10ThemePart> {
        guard themeConsoleAvailable else { return [] }
        var parts: Set<L10ThemePart> = []
        if Self.admits(ClubGovernanceRead.topicCustomers.path) { parts.insert(.customers) }
        if Self.admits(ClubGovernanceRead.topicSettings.path), Self.admits(ClubGovernanceMutation.saveTopicSettings.path) {
            parts.insert(.settings)
        }
        if Self.admits(ClubGovernanceRead.topicOverview.path) { parts.insert(.story) }
        if CheinData.resolve(L18PublishData.self) != nil { parts.insert(.edit) }
        return parts
    }

    func themeCustomers(clubID: Int, topicID: Int, filter: L10ThemeCustomerFilter) async -> L10ThemeLoad<L10ThemeCustomers> {
        guard let session, clubID > 0, topicID > 0, Self.admits(ClubGovernanceRead.topicCustomers.path) else { return .unavailable }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused(message: nil) }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID)
        let options: [String: ClubGovernanceValue] = ["filter": .string(filter.rawValue)]
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.topicCustomers, scope: scope, options: options)
            guard access.identity == identity else { return .failed(offline: false) }
            return .loaded(Self.customers(snapshot.value))
        } catch {
            return Self.loadFailure(error)
        }
    }

    func themeSettings(clubID: Int, topicID: Int) async -> L10ThemeLoad<L10ThemeSettings> {
        guard let session, clubID > 0, topicID > 0, Self.admits(ClubGovernanceRead.topicSettings.path) else { return .unavailable }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused(message: nil) }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID)
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.topicSettings, scope: scope, options: [:])
            guard access.identity == identity else { return .failed(offline: false) }
            guard let settings: L10ThemeSettings = Self.settings(snapshot.value) else { return .failed(offline: false) }
            return .loaded(settings)
        } catch {
            return Self.loadFailure(error)
        }
    }

    /// The old inline switches' save: all three values to topic-setting/save through the reviewed coordinator.
    func saveThemeSettings(clubID: Int, topicID: Int, settings: L10ThemeSettings) async -> L10ThemeSave {
        guard let session, clubID > 0, topicID > 0, settings.canManage,
              Self.admits(ClubGovernanceMutation.saveTopicSettings.path) else { return .notSent }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID)
        let values: [String: ClubGovernanceValue] = [
            "coopOpen": .bool(settings.coopOpen),
            "pinned": .bool(settings.pinned),
            "memberOnly": .bool(settings.memberOnly)
        ]
        let coordinator: ClubGovernanceCoordinator = session.clubGovernanceCoordinator
        let command: ClubGovernanceCommand
        do {
            command = try ClubGovernanceCommand(operation: .saveTopicSettings, scope: scope, values: values)
        } catch {
            return .notSent
        }
        let review: ClubGovernanceReview
        do {
            review = try await coordinator.prepare(command)
        } catch {
            // Nothing was sent yet.
            return Self.saveFailure(error, sent: false)
        }
        do {
            let confirmed: ClubGovernanceValue = try await coordinator.confirm(review)
            guard let saved: L10ThemeSettings = Self.settings(confirmed) else { return .saved(settings) }
            // A save reply without the epoch keeps the one read before (a switch save ends nothing).
            return .saved(saved.endEpoch == nil ? Self.keepingEpoch(saved, from: settings) : saved)
        } catch {
            return Self.saveFailure(error, sent: true)
        }
    }

    // MARK: 结束主题 (the old topic settings' end-topic command, same form and pipeline)

    /// The end route admitted as live and the host-cancel refund switch on (`ClubMPFirstGovernance.moneyOpen`).
    var themeEndOffered: Bool {
        themeConsoleAvailable && Self.admits(ClubGovernanceMutation.endTopic.path)
            && ClubMPFirstGovernance.moneyOpen(.endTopic)
    }

    /// The governance command form for `.endTopic`, seeded as the old topic settings seed it (the read's
    /// cancellationEpoch and the theme's name). Its coordinator keeps the durable intent and the lock, asks the
    /// confirmation and reads the reply with `ClubTopicEndSummary`.
    func themeEndPage(_ target: L10ThemeEndTarget) -> AnyView? {
        guard let session, themeEndOffered, target.clubID > 0, target.topicID > 0 else { return nil }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return nil }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: target.clubID, topicID: target.topicID)
        let seed: [String: ClubGovernanceValue] = [
            "cancellationEpoch": .string(target.epoch),
            "topicName": .string(target.name)
        ]
        let route: ClubGovernanceFormRoute = ClubGovernanceFormRoute(operation: .endTopic, scope: scope, seed: seed)
        let form: ClubGovernanceCommandForm = ClubGovernanceCommandForm(route: route, identity: identity, access: access,
                                                                        coordinator: session.clubGovernanceCoordinator)
        return AnyView(NavigationStack { form }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible))
    }

    func themeStory(clubID: Int, topicID: Int) async -> L10ThemeLoad<L10ThemeStory> {
        guard let session, clubID > 0, topicID > 0, Self.admits(ClubGovernanceRead.topicOverview.path) else { return .unavailable }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused(message: nil) }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID)
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.topicOverview, scope: scope, options: [:])
            guard access.identity == identity else { return .failed(offline: false) }
            // The reader is for the theme's managers only, as the console.
            guard let permissions: ClubGovernancePermissions = snapshot.permissions,
                  Self.leads(permissions, scope: scope) else { return .refused(message: nil) }
            let presentation: ClubStoryPresentation = try ClubStoryPresentation(snapshot: snapshot)
            let answers: Bool = permissions.allows(ClubGovernanceRead.nodeAnswer.permission, scope: scope)
                && Self.admits(ClubGovernanceRead.nodeAnswer.path)
            return .loaded(Self.story(presentation, seesAnswers: answers))
        } catch {
            return Self.loadFailure(error)
        }
    }

    func themeNodeAnswer(clubID: Int, topicID: Int, nodeID: Int) async -> L10ThemeLoad<L10NodeAnswer> {
        guard let session, clubID > 0, topicID > 0, nodeID > 0, Self.admits(ClubGovernanceRead.nodeAnswer.path) else { return .unavailable }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity: ClubReadIdentity = access.identity, identity.isSignedIn else { return .refused(message: nil) }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID, nodeID: nodeID)
        do {
            let snapshot: ClubGovernanceSnapshot = try await access.read(.nodeAnswer, scope: scope, options: [:])
            guard access.identity == identity else { return .failed(offline: false) }
            // A host's grant only: without it nothing of the answer is passed on.
            guard snapshot.permissions?.allows(ClubGovernanceRead.nodeAnswer.permission, scope: scope) == true else {
                return .refused(message: nil)
            }
            let value: ClubGovernanceValue = snapshot.value
            let hints: [String] = (value["hints"].array ?? []).compactMap { (hint: ClubGovernanceValue) -> String? in Self.text(hint) }
            return .loaded(L10NodeAnswer(question: Self.text(value["question"]), answer: Self.text(value["answerReveal"]),
                                         hints: hints, feedback: Self.text(value["feedbackText"])))
        } catch {
            return Self.loadFailure(error)
        }
    }

    // MARK: mapping

    private static func admits(_ path: String) -> Bool {
        ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path)
    }

    private static func text(_ value: ClubGovernanceValue) -> String? {
        guard let raw: String = value.string else { return nil }
        let trimmed: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "—" ? nil : trimmed
    }

    private static func customers(_ value: ClubGovernanceValue) -> L10ThemeCustomers {
        let rows: [ClubGovernanceValue] = value["sessions"].array ?? []
        var sessions: [L10ThemeCustomerSession] = []
        for (index, session) in rows.enumerated() {
            let people: [ClubGovernanceValue] = session["rows"].array ?? []
            var customers: [L10ThemeCustomer] = []
            for (place, row) in people.enumerated() {
                // A number only for a viewer the server lets call: a masked or withheld number is not shown.
                let callable: Bool = row["phoneCallable"] == .bool(true)
                let phone: String? = callable ? ClubPhoneCall.callableNumber(row["phoneText"].string) : nil
                let rowID: Int? = row["registrationId"].int ?? row["memberId"].int ?? row["id"].int
                let id: String = rowID.map { (raw: Int) -> String in "r\(raw)" } ?? "s\(index)-\(place)"
                customers.append(L10ThemeCustomer(id: id, name: Self.text(row["displayName"]) ?? "", phone: phone,
                                                  status: Self.text(row["statusText"]), checkedAt: Self.text(row["timeText"])))
            }
            let title: String? = Self.text(session["timeText"]) ?? Self.text(session["name"])
            let sessionID: String = session["activityId"].int.map { (raw: Int) -> String in "a\(raw)" } ?? "i\(index)"
            sessions.append(L10ThemeCustomerSession(id: sessionID, title: title, customers: customers))
        }
        return L10ThemeCustomers(sold: Self.count(value["soldCount"]), pending: Self.count(value["pendingCount"]),
                                 verified: Self.count(value["verifiedCount"]), sessions: sessions)
    }

    private static func settings(_ value: ClubGovernanceValue) -> L10ThemeSettings? {
        guard let pinned: Bool = value["pinned"].bool, let memberOnly: Bool = value["memberOnly"].bool,
              let coop: Bool = value["coopOpen"].bool else { return nil }
        return L10ThemeSettings(pinned: pinned, memberOnly: memberOnly, coopOpen: coop, canManage: value["canManage"].bool == true,
                                endEpoch: value["cancellationEpoch"].text)
    }

    private static func keepingEpoch(_ saved: L10ThemeSettings, from sent: L10ThemeSettings) -> L10ThemeSettings {
        L10ThemeSettings(pinned: saved.pinned, memberOnly: saved.memberOnly, coopOpen: saved.coopOpen,
                         canManage: saved.canManage, endEpoch: sent.endEpoch)
    }

    private static func story(_ presentation: ClubStoryPresentation, seesAnswers: Bool) -> L10ThemeStory {
        let chapters: [L10StoryChapter] = presentation.chapters.map { (chapter: ClubStoryChapter) -> L10StoryChapter in
            let stops: [L10StoryStop] = chapter.stops.map { (stop: ClubStoryStop) -> L10StoryStop in
                L10StoryStop(id: stop.id, seq: stop.sequence, name: stop.name, address: stop.address, hours: stop.businessTime,
                             walkMinutes: stop.estimatedWalkingMinutes, latitude: stop.latitude, longitude: stop.longitude)
            }
            let plays: [L10StoryPlay] = chapter.gameplay.map { (play: ClubStoryGameplay) -> L10StoryPlay in
                let node: Int? = seesAnswers && play.isAnswerable ? play.nodeID : nil
                return L10StoryPlay(id: play.id, title: play.title, stopName: play.nodeName,
                                    method: play.validationMethodLabel, answerNodeID: node)
            }
            return L10StoryChapter(id: chapter.id, name: chapter.name, detail: chapter.description, stops: stops, plays: plays)
        }
        return L10ThemeStory(chapters: chapters, seesAnswers: seesAnswers)
    }

    private static func loadFailure<Value: Equatable & Sendable>(_ error: Error) -> L10ThemeLoad<Value> {
        if error is URLError { return .failed(offline: true) }
        if let failure = error as? ClubGovernanceFailure {
            switch failure {
            case .notConfigured: return .unavailable
            case .forbidden, .signedOut: return .refused(message: nil)
            case .rejected(_, let message): return .refused(message: message)
            default: return .failed(offline: false)
            }
        }
        if let api = error as? APIError, api == .unauthorized { return .refused(message: nil) }
        return .failed(offline: false)
    }

    /// After the request went out, a lost answer is an unclear outcome, never a failure.
    private static func saveFailure(_ error: Error, sent: Bool) -> L10ThemeSave {
        if let url = error as? URLError {
            if !sent || url.code == .notConnectedToInternet { return .failed(offline: true) }
            return .unknown
        }
        if let failure = error as? ClubGovernanceFailure {
            switch failure {
            case .outcomeLocked, .unknown: return .unknown
            case .busy: return .notSent
            case .rejected(_, let message), .conflict(let message): return .refused(message: message)
            case .forbidden, .signedOut: return .refused(message: nil)
            default: return sent ? .unknown : .failed(offline: false)
            }
        }
        return sent ? .unknown : .failed(offline: false)
    }

    private static func leads(_ permissions: ClubGovernancePermissions, scope: ClubGovernanceScope) -> Bool {
        if permissions.allows("club:activity:read", scope: scope) { return true }
        return permissions.eventAccesses.contains { (access: ClubGovernanceValue) -> Bool in
            access["topicId"].int == scope.topicID
        }
    }

    private static func console(topicID: Int, overview: ClubGovernanceValue, stats: ClubGovernanceValue,
                                owner: Bool, seesAnswers: Bool) -> L10ThemeConsole {
        let rawName: String = overview["name"].string ?? overview["title"].string ?? ""
        let timezone: String? = overview["timezone"].string
        let rows: [ClubGovernanceValue] = overview["activityList"].array ?? []
        let sessions: [L10ThemeSession] = rows.compactMap { (row: ClubGovernanceValue) -> L10ThemeSession? in
            guard let id: Int = row["id"].int, id > 0 else { return nil }
            // The start at the session's place, as the old 接下来 list showed it.
            let start: (date: String?, time: String?) = ClubTopicPlaceTime.start(
                date: row["startDate"].string, time: row["startTime"].string, timezone: timezone)
            let split: (date: String?, time: String?) = Self.split(start)
            return L10ThemeSession(id: id, name: row["name"].string ?? "", date: split.date, time: split.time,
                                   place: row["addressName"].string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
        }
        let numbers: L10ThemeNumbers = L10ThemeNumbers(
            stops: Self.count(stats["nodeCount"]),
            waitingCheckin: Self.count(stats["pendingVerifyCount"]),
            checkedByMe: Self.count(stats["verifiedByMeCount"]))
        return L10ThemeConsole(topicID: topicID, name: rawName.trimmingCharacters(in: .whitespacesAndNewlines),
                               numbers: numbers, sessions: sessions, owner: owner, seesAnswers: seesAnswers)
    }

    /// `ClubTopicPlaceTime.start` gives either the two parts or one `yyyy-MM-dd HH:mm` text: always two parts here.
    private static func split(_ start: (date: String?, time: String?)) -> (date: String?, time: String?) {
        guard start.time == nil, let text: String = start.date, text.count >= 16 else { return start }
        return (String(text.prefix(10)), String(text.dropFirst(11).prefix(5)))
    }

    /// A whole count of zero or more, or nil (never a guessed 0).
    private static func count(_ value: ClubGovernanceValue) -> Int? {
        guard let number: Double = value.number, number.isFinite, number >= 0,
              number <= 9_007_199_254_740_991, let whole = Int(exactly: number) else { return nil }
        return whole
    }

    private static func consoleFailure(_ error: Error) -> L10ThemeConsoleResult {
        if error is URLError { return .failed(offline: true) }
        if let failure = error as? ClubGovernanceFailure, failure == .forbidden || failure == .signedOut { return .refused }
        if let api = error as? APIError, api == .unauthorized { return .refused }
        return .failed(offline: false)
    }
}
