import CheinDesign
import Foundation

/// Square 广场帖文 composer rules, matching the mini-program `cy-post-compose` and the
/// native workspace create path (`SquareWorkspaceDraft.validate(publishing:)`).
enum L06PostComposeRules {
    /// Mini-program default when the signed-in player has no nickname (`app.getNickname()`).
    static let fallbackName = "城瘾玩家"
    /// Prototype sample identity. Live compose must never show this.
    static let sampleName = "探索者"
    /// Workspace publishing body limit (community / legacy create).
    static let maxBody = 5000
    /// Square posts: at most 6 pictures (`MAX_PICS` in cy-post-compose).
    static let maxPhotos = 6
    /// `SquareWorkspaceService.maximumUploadImageBytes`.
    static let maxPhotoBytes = 10 * 1024 * 1024

    /// Signed-in composer name: nickname, else the mini-program default. Never the sample 探索者.
    static func identityName(liveRegistered: Bool, signedIn: Bool, viewerName: String?, accountName: String?, preview: Bool) -> String? {
        if liveRegistered {
            guard signedIn else { return nil }
            let live = trimmed(viewerName)
            if !live.isEmpty { return live }
            let account = trimmed(accountName)
            if !account.isEmpty { return account }
            return fallbackName
        }
        let account = trimmed(accountName)
        if !account.isEmpty { return account }
        return preview ? sampleName : fallbackName
    }

    static func isDirty(text: String, photoCount: Int) -> Bool {
        !trimmed(text).isEmpty || photoCount > 0
    }

    /// Square posts need a body. Pictures alone are not enough (workspace validate publishing).
    static func canSubmit(text: String, photoCount: Int, editing: Bool) -> Bool {
        let body = trimmed(text)
        guard (1...maxBody).contains(body.count) else { return false }
        if editing { return photoCount == 0 }
        return photoCount <= maxPhotos
    }

    enum CancelDecision: Equatable {
        case close
        case confirmDiscard
    }

    /// 取消: nothing written closes at once; new text or pictures ask 要保存为草稿吗？ (post.js `cmpCancel`). Editing a
    /// post asks 放弃这篇帖文？ only when the body was changed: post.js closes at once, but changes are never lost silently.
    static func cancelDecision(dirty: Bool, editing: Bool = false, changed: Bool = false) -> CancelDecision {
        if editing { return changed ? .confirmDiscard : .close }
        return dirty ? .confirmDiscard : .close
    }

    /// The edited body differs from the one read. Before the read answered, any text counts as a change.
    static func editChanged(text: String, original: String?) -> Bool {
        guard let original else { return !trimmed(text).isEmpty }
        return trimmed(text) != trimmed(original)
    }

    /// O8: the done page after 发布 (proto channel/post.js `success` / `review`). A post is published first and
    /// reviewed after; while it is reviewed the page says how long that usually takes.
    struct DoneCopy: Equatable {
        let bar: CheinCopy
        let title: CheinCopy
        let detail: CheinCopy
    }

    static func doneCopy(underReview: Bool) -> DoneCopy {
        underReview
            ? DoneCopy(bar: CheinCopy(zh: "已提交", en: "Submitted"),
                       title: CheinCopy(zh: "内容审核中", en: "Content under review"),
                       detail: CheinCopy(zh: "通常 10 分钟内完成", en: "Usually within 10 minutes"))
            : DoneCopy(bar: CheinCopy(zh: "已发布", en: "Published"),
                       title: CheinCopy(zh: "帖文已发布", en: "Post published"),
                       detail: CheinCopy(zh: "已出现在帖文最上面", en: "Now at the top of Posts"))
    }

    /// The done page (post.js `success` / `review`: bar `[empty] 已发布 完成`) has no 取消: the post is sent, nothing to keep.
    static func showsCancel(phase: String) -> Bool { phase != "success" && phase != "review" }

    /// What the feed says on arrival from 去广场看看: 已发布 only for a post that is out; one in review says nothing.
    static func feedArrival(phase: String) -> CheinCopy? {
        phase == "success" ? CheinCopy(zh: "已发布到 帖文", en: "Published to Posts") : nil
    }

    /// 去广场看看 and 再发一条 (proto `gotoFeed` / `cmpAgain`).
    static let visitFeed = CheinCopy(zh: "去广场看看", en: "Visit the Plaza")
    static let postAgain = CheinCopy(zh: "再发一条", en: "Post another")

    /// One toast for every delete path (proto post.js: 动态已删除).
    static let deletedToast = CheinCopy(zh: "动态已删除", en: "Post deleted")

    static func remainingPhotoSlots(current: Int) -> Int {
        max(0, maxPhotos - current)
    }

    static func trimmed(_ value: String?) -> String {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Every library picture is drawn new without place, time or device (`L06PictureFile`, QA-589): a JPEG, or a PNG
    /// when it has transparency. The draft on the phone keeps this version too.
    static func uploadImage(from data: Data) -> L06PostComposeImage? {
        guard let clean = L06PictureFile.redrawn(data) else { return nil }
        return sized(clean.data, mime: clean.mimeType)
    }

    private static func sized(_ data: Data, mime: String) -> L06PostComposeImage? {
        guard data.count <= maxPhotoBytes else { return nil }
        return L06PostComposeImage(data: data, mimeType: mime)
    }
}
