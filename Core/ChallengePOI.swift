import Foundation
import Observation

// MARK: - POI Challenge State Machine & Rules (Ported from pages/play/poi-challenge/index.js)

public enum ChallengePOIState: String, Codable, Equatable, Sendable {
    case loading
    case photo
    case quiz
    case done
    case error
}

public struct ChallengePOIMedal: Codable, Equatable, Sendable {
    public let id: String?
    public let name: String
    public let description: String
    public let iconUrl: String

    public init(id: String? = nil, name: String, description: String = "", iconUrl: String = "") {
        self.id = id
        self.name = name
        self.description = description
        self.iconUrl = iconUrl
    }
}

public struct ChallengePOINode: Codable, Equatable, Sendable {
    public let id: Int
    public let name: String
    public let title: String
    public let description: String
    public let latitude: Double?
    public let longitude: Double?
    public let radiusM: Double
    public let photoRequired: Bool
    public let question: String
    public let options: [String]
    public let completed: Bool
    public let medal: ChallengePOIMedal?
    public let coverUrl: String
    /// Server option ids (A–D) parallel to `options`; the complete call sends the id, as the MP `onPick` does.
    public let optionIDs: [String]?
    /// MP `photoRequireDesc`: the photo step's lead text.
    public let photoRequireDesc: String?
    /// MP `badgeCode`: 查看徽章墙 focuses this badge after the medal screen.
    public let badgeCode: String?

    public init(
        id: Int,
        name: String,
        title: String = "",
        description: String = "",
        latitude: Double? = nil,
        longitude: Double? = nil,
        radiusM: Double = 100,
        photoRequired: Bool = false,
        question: String = "",
        options: [String] = [],
        completed: Bool = false,
        medal: ChallengePOIMedal? = nil,
        coverUrl: String = "",
        optionIDs: [String]? = nil,
        photoRequireDesc: String? = nil,
        badgeCode: String? = nil
    ) {
        self.id = id
        self.name = name
        self.title = title
        self.description = description
        self.latitude = latitude
        self.longitude = longitude
        self.radiusM = radiusM > 0 ? radiusM : 80
        self.photoRequired = photoRequired
        self.question = question
        self.options = options
        self.completed = completed
        self.medal = medal
        self.coverUrl = coverUrl
        self.optionIDs = optionIDs.flatMap { $0.count == options.count ? $0 : nil }
        self.photoRequireDesc = photoRequireDesc
        self.badgeCode = badgeCode
    }

    public static func decode(from raw: PlayWireValue, fallbackNodeId: Int) throws -> ChallengePOINode {
        guard raw.object != nil else { throw PlayExperienceError.malformed }
        let id = raw["id"].tolerantInteger ?? raw["nodeId"].tolerantInteger ?? fallbackNodeId
        guard id > 0 else { throw PlayExperienceError.malformed }
        let name = raw["name"].text ?? raw["title"].text ?? W8Text.t("地标 \(id)", "Landmark \(id)")
        let title = raw["title"].text ?? name
        let desc = raw["description"].text ?? raw["desc"].text ?? ""
        let lat = raw["latitude"].double ?? raw["lat"].double
        let lng = raw["longitude"].double ?? raw["lng"].double
        let radius = raw["radiusM"].double ?? raw["radius"].double ?? 80.0  // MP poi-challenge `Number(n.radiusM || 80)`
        let photoReq = raw["photoRequired"].bool == true || raw["needPhoto"].bool == true
        let question = raw["question"].text ?? raw["quizQuestion"].text ?? ""
        let options: [String] = (raw["options"].array ?? raw["quizOptions"].array ?? []).compactMap { item in
            item.text ?? item["label"].text ?? item["text"].text
        }
        let completed = raw["completed"].bool == true || raw["done"].bool == true
        let coverUrl = ["coverImg", "coverUrl", "imgUrl", "iconUrl", "img", "cover"]
            .lazy
            .compactMap { raw[$0].text?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? ""
        let medalRaw = raw["medal"]
        let medal: ChallengePOIMedal?
        if medalRaw.object != nil, let mName = medalRaw["name"].text ?? medalRaw["title"].text, !mName.isEmpty {
            medal = ChallengePOIMedal(
                id: medalRaw["id"].text ?? medalRaw["id"].tolerantInteger.map(String.init),
                name: mName,
                description: medalRaw["description"].text ?? medalRaw["desc"].text ?? "",
                iconUrl: medalRaw["iconUrl"].text ?? medalRaw["imgUrl"].text ?? ""
            )
        } else {
            medal = nil
        }
        return ChallengePOINode(
            id: id,
            name: name,
            title: title,
            description: desc,
            latitude: lat,
            longitude: lng,
            radiusM: radius,
            photoRequired: photoReq,
            question: question,
            options: options,
            completed: completed,
            medal: medal,
            coverUrl: coverUrl
        )
    }
}

public enum ChallengePOIRules {
    /// MP poi-challenge `_load`: `fail` (network) → retryable; `successStatusAbnormal` → retryable unless the code is
    /// 401 / 403 / 404.
    public static func loadRetryable(_ error: Error) -> Bool {
        switch error {
        case APIError.unauthorized: return false
        case APIError.httpStatus(let code), APIError.businessCode(let code): return ![401, 403, 404].contains(code)
        default: return true
        }
    }

    /// Pre-write rejection codes from `pages/play/poi-challenge/index.js` (`PREWRITE_REJECTIONS`).
    /// `applyCompletionResult` still treats these codes as a settled wrong answer. The HTTP complete
    /// path does not: the live page matches `msg` against `rejectionMessages` and ignores the code.
    public static let prewriteRejectionCodes: Set<Int> = [1001, 1002, 1003, 1004, 1009, 1011, 1013]

    public static func isPrewriteRejection(_ code: Int) -> Bool {
        prewriteRejectionCodes.contains(code)
    }

    /// Live `REJECTIONS` (`pages/play/poi-challenge/index.js`). Exact `msg` match.
    public static let rejectionMessages: Set<String> = [
        "离据点太远，请到店后再完成",
        "答案不正确",
        "请上传拍照打卡照片",
        "照片地址不合法，请重新上传",
        "照片未上传成功或不属于当前账号，请重新拍摄上传",
        "照片校验暂不可用，请稍后重试",
        "据点未开放或已下线",
        "节点未上线",
        "缺少定位",
    ]

    /// `fail` → toast 网络异常，请重试.
    public static var networkFailureNotice: String { W8Text.t("网络异常，请重试", "Network error. Please retry.") }
    /// Success callback when the body is not a receipt and not a rejection, and an abnormal status with an empty msg.
    public static var unconfirmedNotice: String { W8Text.t("结果还没确认，请稍后重试", "Result is not confirmed yet. Please try again.") }

    /// Haversine distance in meters matching `pages/play/poi-challenge/index.js`.
    public static func haversineDistanceMeters(
        lat1: Double,
        lon1: Double,
        lat2: Double,
        lon2: Double
    ) -> Double {
        let r = 6_371_000.0
        let dLat = (lat2 - lat1) * .pi / 180.0
        let dLon = (lon2 - lon1) * .pi / 180.0
        let a = sin(dLat / 2.0) * sin(dLat / 2.0)
            + cos(lat1 * .pi / 180.0) * cos(lat2 * .pi / 180.0) * sin(dLon / 2.0) * sin(dLon / 2.0)
        let c = 2.0 * atan2(a.squareRoot(), max(0.0, 1.0 - a).squareRoot())
        return r * c
    }

    /// Checks whether user location is within `radiusM + 30` meters tolerance.
    public static func checkArrival(
        node: ChallengePOINode,
        userLatitude: Double?,
        userLongitude: Double?
    ) -> (withinRange: Bool, distanceMeters: Int?) {
        guard let nLat = node.latitude, let nLon = node.longitude else {
            return (true, nil)
        }
        guard let uLat = userLatitude, let uLon = userLongitude else {
            return (false, nil)
        }
        let dist = haversineDistanceMeters(lat1: uLat, lon1: uLon, lat2: nLat, lon2: nLon)
        let rounded = Int(dist.rounded())
        let allowed = dist <= (node.radiusM + 30.0)
        return (allowed, rounded)
    }

    /// WP-09 / CT05.e: the +30 m tolerance in `checkArrival` is a navigation/UX allowance only.
    /// Authoritative arrival is the node radius itself; tolerance never counts as arrival.
    public enum ArrivalAssessment: Equatable {
        case authoritativeArrival(distanceMeters: Int?)
        case withinNavigationTolerance(distanceMeters: Int)
        case outOfRange(distanceMeters: Int?)
    }
    public static let navigationToleranceMeters = 30.0

    public static func assessArrival(
        node: ChallengePOINode,
        userLatitude: Double?,
        userLongitude: Double?
    ) -> ArrivalAssessment {
        guard let nLat = node.latitude, let nLon = node.longitude else {
            return .authoritativeArrival(distanceMeters: nil)
        }
        guard let uLat = userLatitude, let uLon = userLongitude else { return .outOfRange(distanceMeters: nil) }
        let dist = haversineDistanceMeters(lat1: uLat, lon1: uLon, lat2: nLat, lon2: nLon)
        let rounded = Int(dist.rounded())
        if dist <= node.radiusM { return .authoritativeArrival(distanceMeters: rounded) }
        if dist <= node.radiusM + navigationToleranceMeters { return .withinNavigationTolerance(distanceMeters: rounded) }
        return .outOfRange(distanceMeters: rounded)
    }

    public static func initialStep(for node: ChallengePOINode) -> ChallengePOIState {
        if node.completed { return .done }
        if node.photoRequired { return .photo }
        return .quiz
    }
}

@available(macOS 14.0, *)
@MainActor @Observable public final class ChallengePOICoordinator {
    public let nodeId: Int
    public private(set) var state: ChallengePOIState = .loading
    public private(set) var node: ChallengePOINode?
    public private(set) var distanceMeters: Int?
    public private(set) var withinRange: Bool = true
    public var uploadedPhotoUrl: String = ""
    public var selectedOptionIndex: Int?
    public var textAnswer: String = ""
    public private(set) var medal: ChallengePOIMedal?
    public private(set) var alreadyClaimed: Bool = false
    public private(set) var errorMessage: String = ""
    /// MP 8a9e0242 (fix/1130-ui-b poi-challenge `retryable`): false when a retry cannot change the answer (missing
    /// place, another node on a 200, 暂未开放, not configured, HTTP / business 401 · 403 · 404). The error state then
    /// offers only 返回地图.
    public private(set) var retryable = true
    public private(set) var submitting: Bool = false
    /// L02-002: the last complete was neither a receipt nor a `REJECTIONS` message.
    /// The quiz stays on this step. This does not block another `POST /api/city/nodes/{id}/complete`.
    public private(set) var unknownSubmission: Bool = false

    public init(nodeId: Int) {
        self.nodeId = nodeId
    }

    public func applyLoadedNode(_ loaded: ChallengePOINode, userLat: Double? = nil, userLon: Double? = nil) {
        self.node = loaded
        self.medal = loaded.medal
        self.alreadyClaimed = loaded.completed
        let arrival = ChallengePOIRules.checkArrival(node: loaded, userLatitude: userLat, userLongitude: userLon)
        self.withinRange = arrival.withinRange
        self.distanceMeters = arrival.distanceMeters
        self.state = ChallengePOIRules.initialStep(for: loaded)
        self.errorMessage = ""
        self.retryable = true
        self.unknownSubmission = false
    }

    public func applyLoadError(_ message: String, retryable: Bool = true) {
        self.retryable = retryable
        self.state = .error
        self.errorMessage = message.isEmpty ? W8Text.t("加载挑战失败，请重试", "Could not load the challenge. Please retry.") : message
    }

    /// MP `_load`: a photo-only place that already has a photo stays on the skeleton until the empty-answer complete returns.
    public func holdForPhotoOnlySubmit() {
        state = .loading
        retryable = true
        errorMessage = ""
    }

    /// The complete was not sent. Leave the skeleton and return to the photo or quiz step.
    public func cancelPhotoOnlySubmitHold() {
        guard state == .loading, let node else { return }
        state = ChallengePOIRules.initialStep(for: node)
        errorMessage = ""
        retryable = true
        unknownSubmission = false
    }

    /// MP photo-only callback: a failed complete shows `errorText` and can be retried. It must not stay on the skeleton.
    public func presentPhotoOnlySubmitFailure(_ message: String) {
        unknownSubmission = false
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        applyLoadError(text.isEmpty ? ChallengePOIRules.unconfirmedNotice : text, retryable: true)
    }

    /// MP poi-challenge photo refusals that arrive after the answer was accepted.
    public static let photoRejections: Set<String> = ["照片未上传成功或不属于当前账号，请重新拍摄上传", "照片校验暂不可用，请稍后重试"]

    /// MP `retakePhoto`: drop the refused photo and go back to the photo step.
    public func retakePhoto() {
        uploadedPhotoUrl = ""
        errorMessage = W8Text.t("请重新拍摄照片", "Please take the photo again")
        if node?.photoRequired == true { state = .photo }
    }

    public func confirmPhotoUploaded(_ url: String) {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = W8Text.t("请先上传现场照片", "Upload an on-site photo first")
            return
        }
        uploadedPhotoUrl = trimmed
        errorMessage = ""
        if let node, !node.question.isEmpty || !node.options.isEmpty {
            state = .quiz
        }
    }

    public func buildCompletionPayload(userLat: Double?, userLon: Double?) throws -> [String: PlayWireValue] {
        guard let node else {
            throw PlayExperienceError.invalidAction
        }
        if node.latitude != nil && node.longitude != nil {
            // MP poi-challenge `_submit`: wx.getLocation fail → 需要定位才能确认你到了这里.
            guard userLat != nil, userLon != nil else {
                throw NSError(domain: "ChallengePOI", code: 1, userInfo: [NSLocalizedDescriptionKey: W8Text.t("需要定位才能确认你到了这里", "Location is needed to confirm you're here")])
            }
            let arrival = ChallengePOIRules.checkArrival(node: node, userLatitude: userLat, userLongitude: userLon)
            withinRange = arrival.withinRange
            distanceMeters = arrival.distanceMeters
            guard arrival.withinRange else {
                // MP roam-place-map `gapText(away - radius)`: 还差 N 米 (at least 1).
                let gap = arrival.distanceMeters.map { max(1, Int((Double($0) - node.radiusM).rounded())) }
                let text = gap.map { W8Text.t("还差 \($0) 米", "\($0) m to go") }
                    ?? W8Text.t("需要定位才能确认你到了这里", "Location is needed to confirm you're here")
                throw NSError(domain: "ChallengePOI", code: 1, userInfo: [NSLocalizedDescriptionKey: text])
            }
        }
        if node.photoRequired && uploadedPhotoUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw NSError(domain: "ChallengePOI", code: 2, userInfo: [NSLocalizedDescriptionKey: W8Text.t("请先完成拍照打卡", "Complete the photo check-in first")])
        }
        var answer = textAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !node.options.isEmpty {
            guard let idx = selectedOptionIndex, node.options.indices.contains(idx) else {
                throw NSError(domain: "ChallengePOI", code: 3, userInfo: [NSLocalizedDescriptionKey: W8Text.t("请选择一个答案", "Choose an answer")])
            }
            answer = node.optionIDs?[idx] ?? node.options[idx]
        } else if !node.question.isEmpty && answer.isEmpty {
            throw NSError(domain: "ChallengePOI", code: 4, userInfo: [NSLocalizedDescriptionKey: W8Text.t("请填写答案", "Enter an answer")])
        }

        var payload: [String: PlayWireValue] = [
            "nodeId": .int(node.id)
        ]
        if !uploadedPhotoUrl.isEmpty {
            payload["photoUrl"] = .string(uploadedPhotoUrl)
        }
        if !answer.isEmpty {
            payload["answer"] = .string(answer)
        }
        if let selectedOptionIndex {
            payload["optionIndex"] = .int(selectedOptionIndex)
        }
        if let userLat, let userLon {
            payload["latitude"] = .number(userLat)
            payload["longitude"] = .number(userLon)
        }
        return payload
    }

    public func applyCompletionResult(code: Int, data: PlayWireValue, message: String?) {
        if code == 200 {
            let medalRaw = data["medal"].object != nil ? data["medal"] : data
            // MP poi-challenge `_finish`: name = badgeName || templateTitle || name || '地点勋章'; sub = the place name.
            func nonEmpty(_ text: String?) -> String? {
                guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
                return text
            }
            let mName = nonEmpty(data["badgeName"].text) ?? nonEmpty(medalRaw["name"].text) ?? nonEmpty(medalRaw["medalName"].text)
                ?? nonEmpty(node?.title) ?? nonEmpty(node?.name) ?? W8Text.t("地点勋章", "Place medal")
            medal = ChallengePOIMedal(
                id: medalRaw["id"].text ?? medalRaw["medalId"].tolerantInteger.map(String.init),
                name: mName,
                description: nonEmpty(medalRaw["description"].text) ?? nonEmpty(medalRaw["desc"].text) ?? nonEmpty(node?.name) ?? "",
                iconUrl: medalRaw["iconUrl"].text ?? medalRaw["imgUrl"].text ?? ""
            )
            alreadyClaimed = data["alreadyClaimed"].bool == true
            unknownSubmission = false
            errorMessage = ""
            state = .done
            return
        }
        if ChallengePOIRules.isPrewriteRejection(code) {
            unknownSubmission = false
            errorMessage = message ?? W8Text.t("未通过挑战，请核对后重试", "Challenge not passed. Check and try again.")
            return
        }
        // L02-002: unknown re-opens this step. A later complete is allowed; nothing here throws.
        unknownSubmission = true
        errorMessage = message ?? ChallengePOIRules.unconfirmedNotice
    }
}
