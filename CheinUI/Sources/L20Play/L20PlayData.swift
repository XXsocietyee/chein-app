import Foundation
import CheinRoute

// Live data for the L20Play pages that used to open an old app screen when signed in.
//
// - poi-challenge: `GET /api/city/nodes/{poiId}` (place, photo rule, quiz A–D, completed, badge),
//   the scoped photo upload, and `POST /api/city/nodes/{id}/complete`. The app maps the Core roam
//   reader / ChallengePOI writer into these lane types (`App/CheinDataL20PlayLive.swift`).
// - play-circle needs no data: the retired 商圈探索 link only reads its own `topicId` query.
//
// When nothing is registered (previews, CheinHost, tests) the pages keep their prototype sample data.

/// One quiz option, in server order (A–D). `id` is what the complete call sends.
public struct L20PoiOption: Sendable, Equatable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

/// MP `_load`: status ≠ 1 is 暂未开放; neither photo nor quiz is 还没有配置挑战.
public enum L20PoiAvailability: Sendable, Equatable {
    case open
    case notOpen
    case notConfigured
}

/// The place a POI challenge is about, as the page needs it.
public struct L20PoiNode: Sendable, Equatable {
    public let id: Int
    public let name: String
    /// The place description / address line shown above the photo step.
    public let address: String
    public let photoRequired: Bool
    /// MP `photoRequireDesc`; nil uses the prototype lead 拍下你到达这里的样子.
    public let photoRequirement: String?
    public let question: String
    public let options: [L20PoiOption]
    public let completed: Bool
    public let availability: L20PoiAvailability
    public let latitude: Double?
    public let longitude: Double?
    public let badgeCode: String?

    public init(
        id: Int,
        name: String,
        address: String,
        photoRequired: Bool,
        photoRequirement: String?,
        question: String,
        options: [L20PoiOption],
        completed: Bool,
        availability: L20PoiAvailability,
        latitude: Double?,
        longitude: Double?,
        badgeCode: String?
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.photoRequired = photoRequired
        self.photoRequirement = photoRequirement
        self.question = question
        self.options = options
        self.completed = completed
        self.availability = availability
        self.latitude = latitude
        self.longitude = longitude
        self.badgeCode = badgeCode
    }

    public var hasQuiz: Bool { !question.isEmpty || !options.isEmpty }
}

/// Result of the scoped on-site photo upload.
public enum L20PoiPhotoResult: Sendable, Equatable {
    /// The uploaded photo's https URL (only the scoped uploader can produce it).
    case uploaded(url: String)
    /// Upload failed; `message` is shown under the photo (照片没有上传成功，请重拍).
    case failed(message: String)
    /// Photo upload is not available for this account or build (signed out, writes not approved).
    case unavailable
}

/// Result of `POST /api/city/nodes/{id}/complete`.
public enum L20PoiSubmitResult: Sendable, Equatable {
    /// Medal granted, or already collected (`alreadyClaimed`).
    case done(medalName: String, alreadyClaimed: Bool)
    /// A settled rejection (wrong answer…): stay on the step and show `message`.
    case rejected(message: String)
    /// The answer passed but the photo was refused: back to the photo step.
    case retakePhoto(message: String)
    /// Outside the place radius; `gapMeters` is 还差 N 米 when the distance is known.
    case tooFar(gapMeters: Int?, message: String)
    /// Missing location, missing photo/answer, network or an unconfirmed answer; can be sent again.
    case failed(message: String)
    /// No write route for this account (signed out, other market or role).
    case unavailable
}

@MainActor
public protocol L20PlayData: AnyObject {
    /// True when a player account is signed in.
    var l20SignedIn: Bool { get }
    /// `.loaded` — the node; `.empty` — no such place / cannot open (a retry would not change it);
    /// `.failed` — network or server trouble, retryable.
    func l20PoiNode(id: Int) async -> CheinLoad<L20PoiNode>
    /// Uploads one on-site JPEG for the challenge photo step.
    func l20PoiUploadPhoto(id: Int, jpeg: Data, width: Int, height: Int) async -> L20PoiPhotoResult
    /// Completes the challenge with the uploaded photo and the picked option (server order index).
    func l20PoiSubmit(node: L20PoiNode, photoURL: String?, optionIndex: Int?) async -> L20PoiSubmitResult
}
