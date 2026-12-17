import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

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
    public var whereWhen: String
    public var text: String
    public var pictureURL: String?

    public init(id: String, whereWhen: String, text: String, pictureURL: String?) {
        self.id = id
        self.whereWhen = whereWhen
        self.text = text
        self.pictureURL = pictureURL
    }
}

/// The signed-in viewer's public profile (个人主页, self).
public struct L15ASelfProfile: Sendable, Equatable {
    public var id: String
    public var name: String
    public var avatarURL: String?
    public var intro: String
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

    public init(name: String, intro: String, avatarURL: String?, maskedPhone: String, hasContactQR: Bool,
                workPictureURLs: [String], preferences: [L15APreference]) {
        self.name = name
        self.intro = intro
        self.avatarURL = avatarURL
        self.maskedPhone = maskedPhone
        self.hasContactQR = hasContactQR
        self.workPictureURLs = workPictureURLs
        self.preferences = preferences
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
    /// Not sent (network, conflicting change, nothing to save).
    case notSent
    /// Sent, but the result is unknown; the page must not claim success.
    case unknown
}

@MainActor public protocol L15AccountProfileData: AnyObject {
    var isSignedIn: Bool { get }

    /// First page of 关注 (`followers == false`) or 粉丝; `more` appends the next page to the rows read so far.
    func followPage(followers: Bool, more: Bool) async -> CheinLoad<L15AFollowPage>
    /// Follow or unfollow; `.done` once the server confirmed the new state.
    func setFollow(memberID: String, follow: Bool) async -> L15AWriteResult

    func selfProfile() async -> CheinLoad<L15ASelfProfile>
    func selfPosts() async -> CheinLoad<[L15APost]>

    func editableProfile() async -> CheinLoad<L15AEditableProfile>
    func preferenceOptions() async -> [L15APreference]
    /// `preferenceIDs == nil` keeps the stored preferences unchanged.
    func saveProfile(name: String, intro: String, preferenceIDs: [Int]?) async -> L15AWriteResult

    func participants() async -> CheinLoad<[L15AParticipant]>
    func participant(id: String) async -> CheinLoad<L15AParticipant>
    /// `id == nil` adds a participant.
    func saveParticipant(id: String?, name: String, phone: String) async -> L15AWriteResult
    func deleteParticipant(id: String) async -> L15AWriteResult
}

enum L15ALive {
    @MainActor static var data: (any L15AccountProfileData)? { CheinData.resolve((any L15AccountProfileData).self) }

    static func copy(_ result: L15AWriteResult) -> CheinCopy {
        switch result {
        case .done: return C("已完成", "Done")
        case .signedOut: return C("请先登录", "Sign in first")
        case .rejected(let message):
            if let message, !message.isEmpty { return C(message, message) }
            return C("没有通过，请检查后重试", "Not accepted. Check and try again")
        case .notSent: return C("没有发送，请稍后重试", "Not sent. Try again in a moment")
        case .unknown: return C("结果未确认，请刷新后查看", "Result not confirmed. Refresh to check")
        }
    }
}

/// A profile picture that may be a bundled prototype asset or a remote URL from the live service.
struct L15ARemotePicture: View {
    let path: String

    var body: some View {
        if path.hasPrefix("http://") || path.hasPrefix("https://"), let url = URL(string: path) {
            AsyncImage(url: url) { image in
                image.resizable().aspectRatio(contentMode: .fill)
            } placeholder: {
                Color.gray.opacity(0.2)
            }
            .clipped()
            .accessibilityHidden(true)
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

    static let notHere = C("暂不支持在这里修改，请稍后再试", "This can't be changed here yet")
}
