import Foundation
import CheinRoute
import L18Publish

/// Live creator studio data (CheinUI `L18CreatorStudioData`) on `MiniTemplateClient`, chengyin
/// `docs/api/mini-template.md` (#421 / #427). Off unless the server flag `miniTemplate` is on.
/// The walk track is simplified in memory before `walk/save`; no raw track is written anywhere.
@MainActor
final class L18CreatorStudioLive: L18CreatorStudioData {
    private weak var session: AppSession?
    /// One request id per draft / fork target until the write lands, so a retry replays instead of duplicating.
    private var submitRequestIDs: [String: String] = [:]
    private var forkRequestIDs: [String: String] = [:]

    init(session: AppSession) { self.session = session }

    private var client: MiniTemplateClient? {
        session?.featureAPIClient(flag: LaunchFeatureFlags.miniTemplateKey).map(MiniTemplateClient.init(api:))
    }

    func l18CreatorStudioEnabled() async -> Bool {
        await session?.creatorFeatureFlags().isOn(LaunchFeatureFlags.miniTemplateKey) ?? false
    }

    func l18ValidateMini(_ draft: L18MiniTemplateDraft) async -> CheinFeatureResult<[CheinFieldIssue]> {
        let request = Self.request(draft)
        let local = MiniTemplateRules.issues(request)
        if !local.isEmpty { return .done(local.map(CreatorsCollectiblesCopy.issue)) }
        guard let client else { return .off }
        do {
            let result = try await client.validate(request)
            return .done(result.valid ? [] : result.issues.map(CreatorsCollectiblesCopy.issue))
        } catch { return CreatorsCollectiblesCopy.creator(error) }
    }

    func l18SubmitMini(_ draft: L18MiniTemplateDraft, publish: Bool) async -> CheinFeatureResult<L18MiniSubmitted> {
        let request = Self.request(draft)
        let local = MiniTemplateRules.issues(request)
        if publish, !local.isEmpty { return .invalid(local.map(CreatorsCollectiblesCopy.issue)) }
        guard let client else { return .off }
        let key = draft.localID + (publish ? ":submit" : ":draft")
        let requestID = submitRequestIDs[key] ?? FeatureAPIClient.newRequestID("mt")
        submitRequestIDs[key] = requestID
        do {
            let result = try await client.submit(request, mode: publish ? .submit : .draft, requestId: requestID)
            submitRequestIDs[key] = nil
            return .done(L18MiniSubmitted(topicID: result.topicId, message: result.message ?? "", reviewState: result.reviewState ?? "",
                                          published: result.published ?? false,
                                          stopTemplateIDs: (result.stops ?? []).sorted { $0.index < $1.index }.compactMap(\.templateId),
                                          replayed: result.replayed ?? false))
        } catch {
            // Keep the id only while the outcome is unknown (network / 原请求结果待确认); anything else is final.
            if let failure = error as? FeatureAPIError, failure.kind != .network, MiniTemplateFailure(failure) != .outcomePending {
                submitRequestIDs[key] = nil
            }
            return CreatorsCollectiblesCopy.creator(error)
        }
    }

    func l18SetAllowForks(topicID: Int, allow: Bool) async -> CheinFeatureResult<Bool> {
        guard let client else { return .off }
        do { return .done(try await client.setAllowForks(topicId: topicID, allowForks: allow).allowForks) }
        catch { return CreatorsCollectiblesCopy.creator(error) }
    }

    func l18WalkConsent() async -> CheinFeatureResult<L18WalkConsent> {
        guard let client else { return .off }
        do { return .done(Self.consent(try await client.walkConsentStatus())) }
        catch { return CreatorsCollectiblesCopy.creator(error) }
    }

    func l18SetWalkConsent(_ agree: Bool) async -> CheinFeatureResult<L18WalkConsent> {
        guard let client else { return .off }
        do { return .done(Self.consent(try await client.setWalkConsent(agree ? .agree : .revoke))) }
        catch { return CreatorsCollectiblesCopy.creator(error) }
    }

    func l18SaveWalk(_ walk: L18WalkRecording) async -> CheinFeatureResult<L18WalkSaved> {
        let track = walk.track.map { WalkTrackPoint(lng: $0.lng, lat: $0.lat) }
        let stops = walk.stops.map { WalkStop(lng: $0.point.lng, lat: $0.point.lat, name: $0.name.isEmpty ? nil : $0.name,
                                             note: $0.note.isEmpty ? nil : $0.note) }
        guard let body = WalkSaveBody.simplified(name: walk.name, track: track, durationS: walk.durationSeconds, stops: stops) else {
            return .failed(reason: "trackTooShort", message: CreatorsCollectiblesCopy.text("miniTemplate.error.trackTooShort"))
        }
        guard let client else { return .off }
        do {
            let saved = try await client.saveWalk(body)
            return .done(L18WalkSaved(trackDraftID: saved.trackDraftId, storedPoints: saved.storedPointCount ?? body.points.count,
                                      distanceMeters: Int((saved.distanceM ?? 0).rounded())))
        } catch { return CreatorsCollectiblesCopy.creator(error) }
    }

    func l18Walks() async -> CheinLoad<[L18WalkRow]> {
        guard let client else { return .empty }
        do {
            let rows = try await client.walks().map {
                L18WalkRow(id: $0.trackDraftId, name: $0.name ?? "", distanceMeters: Int(($0.distanceM ?? 0).rounded()),
                           durationSeconds: $0.durationS ?? 0, stops: $0.stops ?? 0, converted: $0.status == .converted,
                           createdAt: CreatorsCollectiblesCopy.date($0.createdAt))
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: false) }
    }

    func l18DeleteWalk(_ id: Int) async -> CheinFeatureResult<Bool> {
        guard let client else { return .off }
        do { try await client.deleteWalk(id); return .done(true) }
        catch { return CreatorsCollectiblesCopy.creator(error) }
    }

    func l18WalkToMini(_ id: Int) async -> CheinFeatureResult<L18MiniTemplateDraft> {
        guard let client else { return .off }
        do { return .done(Self.draft(try await client.walkToMini(id))) }
        catch { return CreatorsCollectiblesCopy.creator(error) }
    }

    func l18Fork(topicID: Int, cityCode: String) async -> CheinFeatureResult<L18ForkCreated> {
        guard let client else { return .off }
        let key = "\(topicID):\(cityCode)"
        let requestID = forkRequestIDs[key] ?? FeatureAPIClient.newRequestID("fork")
        forkRequestIDs[key] = requestID
        do {
            let fork = try await client.fork(sourceTopicId: topicID, targetCityCode: cityCode, requestId: requestID)
            forkRequestIDs[key] = nil
            return .done(L18ForkCreated(topicID: fork.topicId, forkedFromTopicID: fork.forkedFromTopicId ?? topicID, depth: fork.depth ?? 1,
                                        newCity: fork.bindingIntent == "NEW_CITY", pendingRebindSlots: fork.pendingRebindSlotKeys ?? []))
        } catch {
            if let failure = error as? FeatureAPIError, failure.kind != .network, MiniTemplateFailure(failure) != .outcomePending {
                forkRequestIDs[key] = nil
            }
            return CreatorsCollectiblesCopy.creator(error)
        }
    }

    func l18ForkCredits(topicID: Int) async -> CheinLoad<L18ForkCredits> {
        guard let client else { return .empty }
        do {
            let credits = try await client.forkCredits(topicId: topicID)
            return .loaded(L18ForkCredits(
                topicID: credits.topicId, allowForks: credits.allowForks,
                chain: credits.chain.map { .init(topicID: $0.topicId, memberID: $0.authorMemberId ?? 0, nickname: $0.authorNickname ?? "",
                                                 avatarURL: $0.authorAvatar ?? "", cityCode: $0.cityCode ?? "") },
                runningCities: credits.runningCities.count, cityCodes: credits.runningCities.cities.map(\.cityCode),
                forkCount: credits.forkCount))
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: false) }
    }

    func l18CreatorStats(memberID: Int?) async -> CheinLoad<L18CreatorStats> {
        guard let client else { return .empty }
        do {
            let stats = try await client.stats(memberId: memberID)
            return .loaded(L18CreatorStats(memberID: stats.memberId, templates: stats.templates, plays: stats.plays,
                                           completions: stats.completions, cities: stats.cities, forks: stats.forks, isNew: stats.isNewCreator))
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: false) }
    }

    func l18CreatorTemplates(forkedFromMe: Bool) async -> CheinLoad<[L18CreatorTemplateRow]> {
        guard let client else { return .empty }
        do {
            let rows = try await client.templates(forkedFromMe ? .forkedFromMe : .mine).map {
                L18CreatorTemplateRow(id: $0.topicId, title: $0.title ?? "", cityCode: $0.cityCode ?? "", coverURL: $0.coverUrl ?? "",
                                      origin: $0.origin?.rawValue ?? "", allowForks: $0.allowForks ?? false,
                                      reviewState: $0.reviewState ?? "", forkedFromTopicID: $0.forkedFromTopicId)
            }
            return rows.isEmpty ? .empty : .loaded(rows)
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: false) }
    }

    // MARK: Mapping

    static func request(_ draft: L18MiniTemplateDraft) -> MiniTemplateRequest {
        MiniTemplateRequest(
            topicId: draft.topicID, title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: draft.about, coverUrl: draft.coverURL,
            difficulty: MiniTemplateRequest.Difficulty(rawValue: draft.difficulty) ?? .normal,
            cityCode: draft.cityCode.isEmpty ? nil : draft.cityCode, allowForks: draft.allowForks, coordSystem: .wgs84,
            trackDraftId: draft.trackDraftID,
            stops: draft.stops.map { stop in
                MiniTemplateStop(name: stop.name.trimmingCharacters(in: .whitespacesAndNewlines), lng: stop.point.lng, lat: stop.point.lat,
                                 address: stop.address.isEmpty ? nil : stop.address, task: stop.task.map(Self.task),
                                 templateId: stop.templateID, nodeId: stop.nodeID)
            })
    }

    static func task(_ task: L18MiniTask) -> MiniTemplateTask {
        let kind = MiniTemplateTask.Kind(rawValue: task.kind.rawValue) ?? .question
        guard kind == .question else { return MiniTemplateTask(type: kind, prompt: task.prompt) }
        if task.options.isEmpty { return MiniTemplateTask(type: kind, prompt: task.prompt, answer: task.answer) }
        let letter = task.correct.flatMap { (0..<4).contains($0) ? String(UnicodeScalar(UInt8(65 + $0))) : nil }
        return MiniTemplateTask(type: kind, prompt: task.prompt, options: task.options, correctOption: letter)
    }

    static func draft(_ prefill: MiniTemplatePrefill) -> L18MiniTemplateDraft {
        L18MiniTemplateDraft(
            title: prefill.title ?? "", trackDraftID: prefill.trackDraftId,
            stops: prefill.stops.map { stop in
                L18MiniStop(name: stop.name, point: .init(lat: stop.lat, lng: stop.lng), address: stop.address ?? "",
                            task: stop.task.map { task in
                                let correct = task.correctOption.flatMap { $0.unicodeScalars.first.map { Int($0.value) - 65 } }
                                return L18MiniTask(kind: L18MiniTask.Kind(rawValue: task.type.rawValue) ?? .question, prompt: task.prompt,
                                                   answer: task.answer ?? "", options: task.options ?? [], correct: correct)
                            })
            },
            route: (prefill.routeGeometry ?? []).compactMap { $0.count == 2 ? L18GeoPoint(lat: $0[1], lng: $0[0]) : nil })
    }

    static func consent(_ state: WalkConsentState) -> L18WalkConsent {
        L18WalkConsent(agreed: state.agreed, docVersion: state.docVersion ?? "")
    }
}

enum L18CreatorStudioLiveRegistration {
    @MainActor static func register(_ session: AppSession) {
        CheinData.register(L18CreatorStudioData.self, L18CreatorStudioLive(session: session))
        CheinData.register(L18MerchantCollectiblesData.self, L18MerchantCollectiblesLive(session: session))
    }
}
