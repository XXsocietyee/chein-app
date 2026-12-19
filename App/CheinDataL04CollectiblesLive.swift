import Foundation
import CheinRoute
import L04Passport
import L18Publish

/// Live scan-to-collectible data on `CollectibleClient`, chengyin `docs/api/collectibles.md` (#425).
/// Off unless the server flag `collectibles` is on. Player side: CheinUI `L04CollectiblesData`;
/// merchant side: `L18MerchantCollectiblesData` (models / thumbnails through `TemplateScanMediaUploader`).
@MainActor
final class L04CollectiblesLive: L04CollectiblesData {
    private weak var session: AppSession?
    /// One request id per item until the collect lands (a repeat returns the original find anyway).
    private var collectRequestIDs: [Int: String] = [:]

    init(session: AppSession) { self.session = session }

    private var client: CollectibleClient? {
        session?.featureAPIClient(flag: LaunchFeatureFlags.collectiblesKey).map(CollectibleClient.init(api:))
    }

    func l04CollectiblesEnabled() async -> Bool {
        await session?.creatorFeatureFlags().isOn(LaunchFeatureFlags.collectiblesKey) ?? false
    }

    func l04CollectibleShop(merchantID: Int) async -> CheinLoad<L04CollectibleShop> {
        guard let client else { return .empty }
        do {
            let shop = try await client.shop(merchantId: merchantID)
            return shop.items.isEmpty ? .empty : .loaded(L04CollectibleShop(merchantID: shop.merchantId, merchantName: shop.merchantName ?? "",
                                                                            items: shop.items.map(Self.item)))
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: true) }
    }

    func l04Collect(_ attempt: L04CollectAttempt) async -> CheinFeatureResult<L04Collected> {
        let requestID = collectRequestIDs[attempt.itemID] ?? FeatureAPIClient.newRequestID("collect")
        let fix = attempt.location.map { CollectibleLocation(lat: $0.lat, lng: $0.lng, coordSystem: .wgs84, accuracyM: $0.accuracyMeters) }
        guard let body = CollectibleCollectBody(itemId: attempt.itemID, requestId: requestID, shopCode: attempt.shopCode,
                                                location: fix, recordLocation: attempt.recordLocation) else {
            // Neither a code nor a usable fix: ask for the shop code, as the server's LOCATION_UNKNOWN would.
            return .failed(reason: CollectibleFailure.locationUnknown.rawValue,
                           message: CreatorsCollectiblesCopy.text(CollectibleFailure.locationUnknown.labelKey))
        }
        guard let client else { return .off }
        collectRequestIDs[attempt.itemID] = requestID
        do {
            let result = try await client.collect(body)
            collectRequestIDs[attempt.itemID] = nil
            let find = L04CollectibleFind(findID: result.findId, collectorNo: result.collectorNo, foundAt: CreatorsCollectiblesCopy.date(result.foundAt),
                                          proof: result.proof ?? "", locationRecorded: result.locationRecorded ?? false)
            return .done(L04Collected(already: result.already, find: find, item: result.item.map(Self.item)))
        } catch {
            if (error as? FeatureAPIError)?.kind != .network { collectRequestIDs[attempt.itemID] = nil }
            return CreatorsCollectiblesCopy.collectible(error)
        }
    }

    func l04Collection(city: String?, district: String?) async -> CheinLoad<L04CollectibleCollection> {
        guard let client else { return .empty }
        do {
            let collection = try await client.collection(city: city, district: district)
            guard collection.total > 0 else { return .empty }
            return .loaded(L04CollectibleCollection(
                city: collection.cityName ?? "", district: collection.districtName ?? "",
                districts: collection.districts.map { .init(name: $0.districtName, total: $0.total, found: $0.found) },
                total: collection.total, found: collection.found, items: collection.items.map(Self.item)))
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: true) }
    }

    func l04CollectibleCities() async -> CheinLoad<[L04CollectibleCity]> {
        guard let client else { return .empty }
        do {
            let cities = try await client.cities().cities.map { L04CollectibleCity(name: $0.cityName, live: $0.liveCount, found: $0.foundCount) }
            return cities.isEmpty ? .empty : .loaded(cities)
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: true) }
    }

    func l04CollectibleItem(_ itemID: Int) async -> CheinLoad<L04CollectibleItem> {
        guard let client else { return .empty }
        do { return .loaded(Self.item(try await client.item(itemID))) }
        catch { return CreatorsCollectiblesCopy.load(error, collectible: true) }
    }

    func l04DeleteFind(_ findID: Int) async -> CheinFeatureResult<Bool> {
        guard let client else { return .off }
        do { return .done(try await client.deleteFind(findID).deleted) }
        catch { return CreatorsCollectiblesCopy.collectible(error) }
    }

    func l04ClearFindLocations() async -> CheinFeatureResult<Int> {
        guard let client else { return .off }
        do { return .done(try await client.clearLocationHistory().cleared) }
        catch { return CreatorsCollectiblesCopy.collectible(error) }
    }

    static func item(_ item: PlayerCollectible) -> L04CollectibleItem {
        let place = item.place
        return L04CollectibleItem(
            id: item.itemId, rarity: item.rarity.rawValue, availability: item.availability?.rawValue ?? "", locked: item.locked,
            silhouette: item.silhouette, name: item.name ?? "", story: item.story ?? "", hint: item.hint ?? "",
            thumbnailURL: item.thumbnailUrl ?? "", modelURL: item.model?.url ?? "", modelFormat: item.model?.format ?? "",
            windowStart: CreatorsCollectiblesCopy.date(item.window?.startsAt), windowEnd: CreatorsCollectiblesCopy.date(item.window?.endsAt),
            merchantID: place?.merchantId ?? 0, merchantName: place?.merchantName ?? "", address: place?.address ?? "",
            city: place?.cityName ?? "", district: place?.districtName ?? "",
            found: item.found.map { L04CollectibleFind(findID: $0.findId, collectorNo: $0.collectorNo, foundAt: CreatorsCollectiblesCopy.date($0.foundAt),
                                                       proof: $0.proof ?? "", locationRecorded: $0.locationRecorded ?? false) })
    }
}

@MainActor
final class L18MerchantCollectiblesLive: L18MerchantCollectiblesData {
    private weak var session: AppSession?
    private var createRequestIDs: [String: String] = [:]

    init(session: AppSession) { self.session = session }

    private var client: CollectibleClient? {
        session?.featureAPIClient(flag: LaunchFeatureFlags.collectiblesKey).map(CollectibleClient.init(api:))
    }

    func l18MerchantCollectiblesEnabled() async -> Bool {
        await session?.creatorFeatureFlags().isOn(LaunchFeatureFlags.collectiblesKey) ?? false
    }

    func l18MerchantCollectibles() async -> CheinLoad<L18MerchantCollectibleList> {
        guard let client else { return .empty }
        do {
            let list = try await client.merchantList()
            return list.items.isEmpty ? .empty : .loaded(L18MerchantCollectibleList(items: list.items.map(Self.item), activeLimit: list.activeLimit))
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: true) }
    }

    func l18MerchantCollectibleStats(itemID: Int) async -> CheinLoad<L18MerchantCollectibleStats> {
        guard let client else { return .empty }
        do {
            let stats = try await client.merchantStats(itemId: itemID)
            return .loaded(L18MerchantCollectibleStats(itemID: stats.itemId, weekFinds: stats.weekFinds, collectors: stats.collectors))
        } catch { return CreatorsCollectiblesCopy.load(error, collectible: true) }
    }

    func l18SaveMerchantCollectible(_ draft: L18MerchantCollectibleDraft) async -> CheinFeatureResult<L18MerchantCollectible> {
        let wire = Self.draft(draft)
        if let issue = wire.issue {
            return .failed(reason: issue.rawValue, message: CreatorsCollectiblesCopy.text(issue.labelKey))
        }
        guard let client else { return .off }
        do {
            if let itemID = draft.itemID, let version = draft.version {
                return .done(Self.item(try await client.update(wire, itemId: itemID, version: version)))
            }
            let requestID = createRequestIDs[draft.localID] ?? FeatureAPIClient.newRequestID("make")
            createRequestIDs[draft.localID] = requestID
            let item = try await client.create(wire, requestId: requestID)
            createRequestIDs[draft.localID] = nil
            return .done(Self.item(item))
        } catch {
            // Keep the id while the outcome is unknown (network) or the same create is still racing (IN_FLIGHT).
            if let failure = error as? FeatureAPIError, failure.kind != .network, CollectibleFailure(failure) != .inFlight {
                createRequestIDs[draft.localID] = nil
            }
            return CreatorsCollectiblesCopy.collectible(error)
        }
    }

    func l18MerchantCollectible(_ action: L18MerchantCollectibleAction, itemID: Int, version: Int) async -> CheinFeatureResult<L18MerchantCollectible> {
        guard let client else { return .off }
        let transition: CollectibleClient.Transition
        switch action {
        case .submit: transition = .submit
        case .pause: transition = .pause
        case .resume: transition = .resume
        case .retire: transition = .retire
        case .regenerateShopCode: transition = .regenerateShopCode
        }
        do { return .done(Self.item(try await client.transition(transition, itemId: itemID, version: version))) }
        catch { return CreatorsCollectiblesCopy.collectible(error) }
    }

    func l18SetHiddenSwitch(itemID: Int, version: Int, on: Bool) async -> CheinFeatureResult<L18MerchantCollectible> {
        guard let client else { return .off }
        do { return .done(Self.item(try await client.setHiddenSwitch(itemId: itemID, version: version, on: on))) }
        catch { return CreatorsCollectiblesCopy.collectible(error) }
    }

    func l18UploadCollectibleModel(_ data: Data, fileName: String) async -> CheinFeatureResult<L18UploadedAsset> {
        guard let session, await l18MerchantCollectiblesEnabled() else { return .off }
        // Collectibles take `.usdz` (primary) and `.glb`; `.reality` is for 显形 stations only.
        let formats = TemplateScanAR.serverModelExtensions(flags: await session.creatorFeatureFlags()).intersection(["usdz", "glb"])
        guard let ext = TemplateScanAR.modelExtension(fileName), formats.contains(ext) else {
            return .failed(reason: CollectibleFailure.mediaInvalid.rawValue, message: CreatorsCollectiblesCopy.text("collectible.upload.type"))
        }
        return await upload(data, kind: .model(fileName: fileName), session: session)
    }

    func l18UploadCollectibleThumbnail(_ data: Data, png: Bool) async -> CheinFeatureResult<L18UploadedAsset> {
        guard let session, await l18MerchantCollectiblesEnabled() else { return .off }
        return await upload(data, kind: .image(png: png), session: session)
    }

    private func upload(_ data: Data, kind: TemplateScanMediaUploader.Kind, session: AppSession) async -> CheinFeatureResult<L18UploadedAsset> {
        guard let source = session.makeTemplateScanMediaSource() else { return .off }
        do {
            let request = try source.uploader.uploadRequest(data, kind: kind, token: source.token())
            let (body, status) = try await source.transport.send(request)
            let receipt = try TemplateScanMediaUploader.parseReceipt(body, status: status)
            guard let assetID = Int(receipt.assetID) else { throw TemplateScanMediaUploader.Failure.unknown }
            switch receipt.outcome {
            case .approved(let url): return .done(L18UploadedAsset(assetID: assetID, reviewState: "APPROVED", url: url))
            case .reviewing: return .done(L18UploadedAsset(assetID: assetID, reviewState: "HOLD", url: ""))
            case .rejected(_, let reason):
                return .failed(reason: CollectibleFailure.mediaInvalid.rawValue, message: reason ?? CreatorsCollectiblesCopy.text(CollectibleFailure.mediaInvalid.labelKey))
            }
        } catch let failure as TemplateScanMediaUploader.Failure {
            switch failure {
            case .oversize: return .failed(reason: "oversize", message: CreatorsCollectiblesCopy.text("scanAR.upload.oversize"))
            case .wrongType: return .failed(reason: CollectibleFailure.mediaInvalid.rawValue, message: CreatorsCollectiblesCopy.text("collectible.upload.type"))
            case .notSignedIn: return .signedOut
            case .rejected(let words): return .failed(reason: CollectibleFailure.mediaInvalid.rawValue, message: words ?? CreatorsCollectiblesCopy.text("scanAR.upload.failed"))
            case .unknown: return .failed(reason: CollectibleFailure.server.rawValue, message: CreatorsCollectiblesCopy.text("scanAR.upload.failed"))
            }
        } catch {
            return .failed(reason: CollectibleFailure.network.rawValue, message: CreatorsCollectiblesCopy.text(CollectibleFailure.network.labelKey))
        }
    }

    static func draft(_ draft: L18MerchantCollectibleDraft) -> MerchantCollectibleDraft {
        let rarity = CollectibleRarity(rawValue: draft.rarity) ?? .common
        let window: CollectibleWindow? = rarity == .limited ? both(draft.windowStart, draft.windowEnd).map {
            CollectibleWindow(startsAt: CreatorsCollectiblesCopy.iso($0.0, timeZone: draft.timeZone), endsAt: CreatorsCollectiblesCopy.iso($0.1, timeZone: draft.timeZone))
        } : nil
        let rule: CollectibleHiddenRule? = rarity == .hidden ? draft.hiddenRule.flatMap { rule in
            CollectibleHiddenRule.Kind(rawValue: rule.kind).map {
                CollectibleHiddenRule(type: $0, fromMinute: rule.fromMinute, toMinute: rule.toMinute, days: rule.days.isEmpty ? nil : rule.days)
            }
        } : nil
        return MerchantCollectibleDraft(
            name: draft.name.trimmingCharacters(in: .whitespacesAndNewlines), story: draft.story, rarity: rarity,
            variantOfItemId: rarity == .hidden ? draft.variantOfItemID : nil, hiddenRule: rule,
            hiddenHint: rarity == .hidden && !draft.hiddenHint.isEmpty ? draft.hiddenHint : nil, window: window,
            timeZone: draft.timeZone, cityName: draft.city.isEmpty ? nil : draft.city, districtName: draft.district.isEmpty ? nil : draft.district,
            location: CollectibleLocation(lat: draft.lat, lng: draft.lng, coordSystem: CreatorCoordSystem(rawValue: draft.coordSystem) ?? .wgs84,
                                          radiusM: draft.radiusMeters),
            modelAssetId: draft.modelAssetID, thumbnailAssetId: draft.thumbnailAssetID)
    }

    static func item(_ item: MerchantCollectible) -> L18MerchantCollectible {
        L18MerchantCollectible(id: item.itemId, status: item.status.rawValue, version: item.version, name: item.name, story: item.story ?? "",
                               rarity: item.rarity.rawValue, hiddenHint: item.hiddenHint ?? "", hiddenSwitchOn: item.hiddenSwitchOn ?? false,
                               shopCode: item.shopCode ?? "", modelReview: item.model?.reviewState ?? "",
                               thumbnailReview: item.thumbnail?.reviewState ?? "", thumbnailURL: item.thumbnail?.url ?? "",
                               reviewReason: item.reviewReason ?? "", collectors: item.collectors ?? 0, weekFinds: item.weekFinds ?? 0)
    }
}

private func both<A, B>(_ a: A?, _ b: B?) -> (A, B)? {
    guard let a, let b else { return nil }
    return (a, b)
}

enum L04CollectiblesLiveRegistration {
    @MainActor static func register(_ session: AppSession) {
        CheinData.register(L04CollectiblesData.self, L04CollectiblesLive(session: session))
    }
}
