import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// L15Account part a (follow-list, user-profile-self, profile-edit, crop, address-list, address-edit).
// Part b (settings, about, marketing, privacy, legal, deregister) owns its own protocol, so the two parts
// never edit the same data file. The app registers `L15AccountProfileLive` (App/CheinDataL15AccountProfileLive.swift).

/// One row of 关注 / 粉丝.
public struct L15APerson: Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    /// Remote avatar URL, or nil for the default picture.
    public var avatarURL: String?
    /// Following list: always true. Followers list: true when the viewer follows back (互相关注).
    public var followed: Bool

    public init(id: String, name: String, avatarURL: String?, followed: Bool) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.followed = followed
    }
}

/// The rows read so far for one tab, and whether the server has another page.
public struct L15AFollowPage: Sendable, Equatable {
    public var rows: [L15APerson]
    public var hasMore: Bool

    public init(rows: [L15APerson], hasMore: Bool) {
        self.rows = rows
        self.hasMore = hasMore
    }
}

/// One 帖文 card on the viewer's own profile.
public struct L15APost: Sendable, Equatable, Identifiable {
    public var id: String
    public var whereWhen: CheinCopy
    public var text: String
    public var pictureURL: String?
    /// The club of a club post; nil for a community post.
    public var clubID: Int?

    public init(id: String, whereWhen: CheinCopy, text: String, pictureURL: String?, clubID: Int? = nil) {
        self.id = id
        self.whereWhen = whereWhen
        self.text = text
        self.pictureURL = pictureURL
        self.clubID = clubID
    }

    /// The card's line: the place and the time, by the same date rule as the feed and the post page (QA-511).
    public static func line(place: String?, created: String) -> CheinCopy {
        let when: CheinCopy = CheinPostTime.label(created)
        func joined(_ time: String) -> String {
            [place ?? "", time].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        return CheinCopy(zh: joined(when.zh), en: joined(when.en))
    }
}

/// The signed-in viewer's public profile (个人主页, self).
public struct L15ASelfProfile: Sendable, Equatable {
    public var id: String
    public var name: String
    public var avatarURL: String?
    public var intro: String
    /// The account level. It is not the exploration level (`explorationLevel()`) and never stands beside 城市探索者.
    public var level: Int?
    public var city: String?
    public var following: Int?
    public var followers: Int?
    public var likes: Int?
    public var interests: [String]

    public init(id: String, name: String, avatarURL: String?, intro: String, level: Int?, city: String?,
                following: Int?, followers: Int?, likes: Int?, interests: [String]) {
        self.id = id
        self.name = name
        self.avatarURL = avatarURL
        self.intro = intro
        self.level = level
        self.city = city
        self.following = following
        self.followers = followers
        self.likes = likes
        self.interests = interests
    }
}

/// A route preference the viewer can pick (路线偏好).
public struct L15APreference: Sendable, Equatable, Identifiable {
    public var id: Int
    public var name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}

/// The editable own profile (个人资料).
public struct L15AEditableProfile: Sendable, Equatable {
    public var name: String
    public var intro: String
    public var avatarURL: String?
    /// Already masked by the app (e.g. 138****8001); empty when no phone is bound.
    public var maskedPhone: String
    public var hasContactQR: Bool
    public var workPictureURLs: [String]
    public var preferences: [L15APreference]
    /// The saved 联系二维码 picture.
    public var contactQRURL: String?

    public init(name: String, intro: String, avatarURL: String?, maskedPhone: String, hasContactQR: Bool,
                workPictureURLs: [String], preferences: [L15APreference], contactQRURL: String? = nil) {
        self.name = name
        self.intro = intro
        self.avatarURL = avatarURL
        self.maskedPhone = maskedPhone
        self.hasContactQR = hasContactQR
        self.workPictureURLs = workPictureURLs
        self.preferences = preferences
        self.contactQRURL = contactQRURL
    }
}

/// One 参与人 (participant) row.
public struct L15AParticipant: Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var phone: String

    public init(id: String, name: String, phone: String) {
        self.id = id
        self.name = name
        self.phone = phone
    }
}

/// Outcome of a write.
public enum L15AWriteResult: Sendable, Equatable {
    case done
    case signedOut
    /// The server refused it; `message` is the server's own explanation when it sent one.
    case rejected(message: String?)
    /// The server refused the nickname itself: another player has it, or it breaks the rules (`NICKNAME_INVALID`).
    case nameRefused(taken: Bool, message: String?)
    /// Not sent (network, conflicting change, nothing to save).
    case notSent
    /// Sent, but the result is unknown; the page must not claim success.
    case unknown
}

/// What the server says about a nickname before it is saved.
public enum L15ANicknameCheck: Sendable, Equatable {
    case available
    case taken
    case invalid
    /// No answer: nothing is known about the name.
    case failed
}

/// Free nicknames the server offers; `cursor` asks for the next ones.
public struct L15ANicknameSuggestions: Sendable, Equatable {
    public var names: [String]
    public var cursor: Int?

    public init(names: [String], cursor: Int?) {
        self.names = names
        self.cursor = cursor
    }
}

/// Which profile picture a photo replaces or adds (头像 / 探索作品 / 联系二维码).
public enum L15AMediaKind: String, Sendable, Equatable {
    case avatar
    case workPicture
    case contactQR
}

/// One photo the viewer picked from the system library or took with the camera, held by the provider until it is uploaded or cancelled.
public struct L15APickedPhoto: Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: L15AMediaKind
    /// Sanitised JPEG bytes (upright, metadata-free) for the on-page preview.
    public var jpeg: Data
    public var width: Int
    public var height: Int

    public init(id: String, kind: L15AMediaKind, jpeg: Data, width: Int, height: Int) {
        self.id = id
        self.kind = kind
        self.jpeg = jpeg
        self.width = width
        self.height = height
    }
}

public enum L15APickResult: Sendable, Equatable {
    case picked(L15APickedPhoto)
    /// The viewer closed the picker without choosing.
    case cancelled
    /// Uploads are not available here now (no upload grant, editor busy, profile not loaded, limit reached).
    case unavailable
    /// The camera is switched off for the app in the phone's settings.
    case cameraOff
    case signedOut
}

/// The square crop window inside the source photo: travel 0...1 on each axis, zoom 1...4 (1 = largest square).
public struct L15ACrop: Sendable, Equatable {
    public var horizontal: Double
    public var vertical: Double
    public var zoom: Double

    public init(horizontal: Double, vertical: Double, zoom: Double) {
        self.horizontal = horizontal
        self.vertical = vertical
        self.zoom = zoom
    }

    public static let centred = L15ACrop(horizontal: 0.5, vertical: 0.5, zoom: 1)
}

/// Uploaded and removed photos waiting for 保存 (they are part of the next profile save, not yet the profile).
public struct L15AStagedPhotos: Sendable, Equatable {
    public var avatar: Data?
    public var workPictures: [Data]
    public var contactQR: Data?
    /// Which saved 探索作品 stay, as positions in `workPictureURLs`; nil = all of them.
    public var keptWorkPictures: [Int]?
    /// The saved 联系二维码 goes with the next save.
    public var removesContactQR: Bool

    public init(avatar: Data?, workPictures: [Data], contactQR: Data?, keptWorkPictures: [Int]? = nil,
                removesContactQR: Bool = false) {
        self.avatar = avatar
        self.workPictures = workPictures
        self.contactQR = contactQR
        self.keptWorkPictures = keptWorkPictures
        self.removesContactQR = removesContactQR
    }

    public static let none = L15AStagedPhotos(avatar: nil, workPictures: [], contactQR: nil)
    public var isEmpty: Bool {
        avatar == nil && workPictures.isEmpty && contactQR == nil && keptWorkPictures == nil && !removesContactQR
    }
}

@MainActor public protocol L15AccountProfileData: AnyObject {
    var isSignedIn: Bool { get }

    /// First page of 关注 (`followers == false`) or 粉丝; `more` appends the next page to the rows read so far.
    func followPage(followers: Bool, more: Bool) async -> CheinLoad<L15AFollowPage>
    /// Follow or unfollow; `.done` once the server confirmed the new state.
    func setFollow(memberID: String, follow: Bool) async -> L15AWriteResult

    func selfProfile() async -> CheinLoad<L15ASelfProfile>
    /// The viewer's exploration level (Lv.N 城市探索者), as 我的 and the passport show it; nil when it cannot be read.
    func explorationLevel() async -> Int?
    func selfPosts() async -> CheinLoad<[L15APost]>
    /// What the viewer posted in clubs; `selfPosts` holds the community posts only. Nil when it could not be read.
    func selfClubPosts() async -> [L15APost]?

    func editableProfile() async -> CheinLoad<L15AEditableProfile>
    func preferenceOptions() async -> [L15APreference]
    /// Opens the system photo picker for one upload. Nothing is sent yet.
    func pickPhoto(kind: L15AMediaKind) async -> L15APickResult
    /// This phone has a camera for a new avatar.
    var avatarCameraOffered: Bool { get }
    /// Opens the system camera for one avatar. Nothing is sent yet.
    func takeAvatarPhoto() async -> L15APickResult
    /// Uploads the picked photo (`crop` only for the avatar; nil = centred square) and stages it for the next
    /// 保存. `.done` = uploaded and staged; the profile itself changes only when `saveProfile` succeeds.
    func uploadPhoto(id: String, crop: L15ACrop?) async -> L15AWriteResult
    /// Drops a picked photo that was not uploaded.
    func cancelPhoto(id: String)
    /// Photos uploaded and staged for the next save.
    func stagedPhotos() -> L15AStagedPhotos
    /// Forgets every staged upload and removal (the uploaded files stay unused on the server, as in the old editor).
    func discardStagedPhotos()
    /// 探索作品 for the next 保存: of the saved pictures `shown` only those at `keeping` stay, and of the uploads waiting
    /// only those at `uploads`. `.notSent` when the saved pictures are no longer the ones shown.
    func stageWorkPictures(shown: [String], keeping: [Int], uploads: [Int]) async -> L15AWriteResult
    /// No 联系二维码 after the next 保存: neither the saved one nor an upload waiting.
    func stageContactQRRemoval() async -> L15AWriteResult

    /// Whether nicknames can be checked in this session. False: no check and no suggestions are shown.
    var checksNicknames: Bool { get }
    func checkNickname(_ name: String) async -> L15ANicknameCheck
    /// Free names like `name`; nil when none came.
    func nicknameSuggestions(for name: String, after cursor: Int?) async -> L15ANicknameSuggestions?

    /// `preferenceIDs == nil` keeps the stored preferences unchanged. Staged photos are saved with it.
    func saveProfile(name: String, intro: String, preferenceIDs: [Int]?) async -> L15AWriteResult

    func participants() async -> CheinLoad<[L15AParticipant]>
    func participant(id: String) async -> CheinLoad<L15AParticipant>
    /// `id == nil` adds a participant.
    func saveParticipant(id: String?, name: String, phone: String) async -> L15AWriteResult
    func deleteParticipant(id: String) async -> L15AWriteResult

    /// Whether this server lets the signed-in member link or change a phone. False keeps the row as it was.
    func phoneLinkOffered() async -> Bool
    /// The link form for a sheet; nil when it cannot be offered.
    func phoneLinkForm(finish: @escaping (CheinPhoneLinkResult) -> Void) -> AnyView?
}

public extension L15AccountProfileData {
    func explorationLevel() async -> Int? { nil }
    func selfClubPosts() async -> [L15APost]? { [] }
    var avatarCameraOffered: Bool { false }
    func takeAvatarPhoto() async -> L15APickResult { .unavailable }
    var checksNicknames: Bool { false }
    func checkNickname(_ name: String) async -> L15ANicknameCheck { .failed }
    func nicknameSuggestions(for name: String, after cursor: Int?) async -> L15ANicknameSuggestions? { nil }
    func stageWorkPictures(shown: [String], keeping: [Int], uploads: [Int]) async -> L15AWriteResult { .notSent }
    func stageContactQRRemoval() async -> L15AWriteResult { .notSent }
    func phoneLinkOffered() async -> Bool { false }
    func phoneLinkForm(finish: @escaping (CheinPhoneLinkResult) -> Void) -> AnyView? { nil }
}

enum L15ALive {
    @MainActor static var data: (any L15AccountProfileData)? { CheinData.resolve((any L15AccountProfileData).self) }

    static func copy(_ result: L15AWriteResult) -> CheinCopy {
        switch result {
        case .done: return C("已完成", "Done")
        case .signedOut: return C("请先登录", "Sign in first")
        case .rejected(let message):
            return serverCopy(message, or: C("没有通过，请检查后重试", "Not accepted. Check and try again"))
        case .nameRefused(let taken, let message):
            if taken { return C("这个昵称已被占用，换一个试试", "That nickname is taken. Try another") }
            return serverCopy(message, or: C("昵称不符合规则", "This nickname doesn't meet the rules."))
        case .notSent: return C("没有发送，请稍后重试", "Not sent. Try again in a moment")
        case .unknown: return C("结果未确认，请刷新后查看", "Result not confirmed. Refresh to check")
        }
    }

    /// A profile that changed elsewhere refuses the save, and Core gives up the photo changes chosen for the earlier one.
    static func saveCopy(_ result: L15AWriteResult, before: L15AStagedPhotos, after: L15AStagedPhotos) -> CheinCopy {
        if result == .notSent, !before.isEmpty, after.isEmpty {
            return C("资料已在别处更改，请重新选择图片", "Profile changed elsewhere. Choose the photos again")
        }
        return copy(result)
    }

    /// The server explains a refusal in Chinese. The English page shows its own line then, never the Chinese one.
    static func serverCopy(_ message: String?, or own: CheinCopy) -> CheinCopy {
        guard let message, !message.isEmpty else { return own }
        let chinese: Bool = message.unicodeScalars.contains { scalar in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
        return C(message, chinese ? own.en : message)
    }
}

/// A profile picture that may be a bundled prototype asset or a remote URL from the live service.
struct L15ARemotePicture: View {
    let path: String
    var symbol = "photo"

    var body: some View {
        if path.hasPrefix("http://") || path.hasPrefix("https://"), let url = URL(string: path) {
            CheinRemotePicture(url: url, symbol: symbol, fill: CheinColor.raised, ink: CheinColor.textSecondary)
        } else if path.isEmpty {
            CheinPicturePlaceholder(.noAddress, symbol: symbol, fill: CheinColor.raised, ink: CheinColor.textSecondary)
        } else {
            CheinPicture(path)
        }
    }
}

/// Live preference ids for the profile editor, keyed by the names the chips show.
@MainActor enum L15AProfileCache {
    static var preferenceIDs: [String: Int] = [:]
    static var options: [String] = []
    static var savedPrefs: [String] = []

    static func remember(_ values: [L15APreference]) {
        for value in values { preferenceIDs[value.name] = value.id }
    }

    /// Nil when the selection is unchanged or a name has no known id (the stored preferences stay as they are).
    static func ids(for names: [String]) -> [Int]? {
        if names == savedPrefs { return nil }
        var result: [Int] = []
        for name in names {
            guard let id = preferenceIDs[name] else { return nil }
            result.append(id)
        }
        return result
    }

    static let notHere = C("暂不支持修改", "Can't be changed yet")
}

/// Whether a page is still on screen when its write is answered: only then the page may close itself. A page that was
/// left already would close the one below it.
@MainActor final class AccountPagePresence: ObservableObject {
    private(set) var onScreen = false

    func appeared() { onScreen = true }
    func left() { onScreen = false }
}

/// Photos picked in this session, keyed by id, so 裁剪 can show the photo 个人资料 picked.
@MainActor enum L15APhotoCache {
    static var picked: [String: L15APickedPhoto] = [:]

    static let unavailable = C("暂时无法上传图片，请稍后再试", "Photos can't be uploaded right now. Try again later")
    static let staged = C("已上传，点保存后生效", "Uploaded. Tap Save to apply")
}

/// A picked or staged JPEG drawn from its bytes.
struct L15APhotoView: View {
    let jpeg: Data

    var body: some View {
        #if canImport(UIKit)
        if let image = UIImage(data: jpeg) {
            Image(uiImage: image).resizable().aspectRatio(contentMode: .fill)
        } else {
            Color.gray.opacity(0.2)
        }
        #elseif canImport(AppKit)
        if let image = NSImage(data: jpeg) {
            Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
        } else {
            Color.gray.opacity(0.2)
        }
        #else
        Color.gray.opacity(0.2)
        #endif
    }
}
