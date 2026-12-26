import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(UIKit)
import UIKit
#endif

// UI-3 12-22: the 新建帖文 / 编辑帖文 editor as approved (proto/studio-1221 `proto/pages/channel/threads.js` 新建帖文,
// class `th2-cmp`, and the sheets of `post.js`). Bar · failed line · rail (avatar, thread line, small avatar) beside
// the column (name › 社群或话题, text, pictures, chips, icon row) · foot (帖子选项, who can see, n/limit, 发布).
// Colours are the app's black, white and grey; red only for the failed line and a destructive choice.

// MARK: - Plain rules (unit tested)

/// Who can see the post (post.js `VIS`). `sent` = the live publish call sends this choice today.
enum U3PostAudience: Int, CaseIterable, Identifiable, Sendable {
    case everyone, followers, clubMembers, onlyMe

    var id: Int { rawValue }

    var title: CheinCopy {
        switch self {
        case .everyone: return CheinCopy(zh: "公开", en: "Public")
        case .followers: return CheinCopy(zh: "仅关注者", en: "Followers only")
        case .clubMembers: return CheinCopy(zh: "仅俱乐部成员", en: "Club members only")
        case .onlyMe: return CheinCopy(zh: "仅自己可见", en: "Only me")
        }
    }

    /// post.js `cmpVis`: a lock for 仅自己可见, the globe for every other choice.
    var systemImage: String { self == .onlyMe ? "lock" : "globe" }

    /// `CheinDataL06MessagesLive.preparePost` answers `.invalid` for club members: it needs a community id the
    /// editor does not pick.
    var sent: Bool { self != .clubMembers }

    var live: L06PostComposeVisibility {
        switch self {
        case .everyone: return .everyone
        case .followers: return .followers
        case .clubMembers: return .clubMembers
        case .onlyMe: return .onlyMe
        }
    }

    /// The choices of the 谁可以看 sheet. `extras` = controls the live call does not send yet (previews only).
    /// `limited` = 仅关注者 and 仅自己可见 can be sent now (`L06MessagesData.allowsLimitedAudience`); off, only 公开 is offered.
    static func choices(extras: Bool, limited: Bool = true) -> [U3PostAudience] {
        allCases.filter { (extras || $0.sent) && (extras || limited || $0 == .everyone) }
    }
}

/// What the editor shows (threads.js render). `extras`: 社群或话题, place, activity, club — not sent by the live
/// publish call, so only the preview pages show them.
struct U3PostEditorLayout: Equatable, Sendable {
    var drafts: Bool
    var more: Bool
    var target: Bool
    var pictures: Bool
    var icons: Bool
    var moreIcon: Bool
    var options: Bool
    var audience: Bool
    var failed: Bool
    var action: CheinCopy

    static func make(editing: Bool, extras: Bool, failed: Bool) -> U3PostEditorLayout {
        U3PostEditorLayout(
            drafts: !editing,
            more: !editing && extras,
            target: !editing && extras,
            pictures: !editing,
            icons: !editing,
            moreIcon: !editing && extras,
            // An edit sends the text only, so who can see it is not offered there.
            options: !editing,
            audience: !editing,
            failed: failed,
            action: editing ? CheinCopy(zh: "保存", en: "Save") : CheinCopy(zh: "发布", en: "Post")
        )
    }

    /// threads.js `${text.length}/8000`; the limit is the one the publish call checks.
    static func counter(_ count: Int, limit: Int = L06PostComposeRules.maxBody) -> String {
        "\(min(max(0, count), limit))/\(limit)"
    }

    /// One short failed line in the page's own words, never the lane's text (no code, no number, 失败 once):
    /// the lane names a reason only when a picture did not upload (`uploadFailure`), so any reason reads 图片没有上传成功;
    /// without one it is the network line (#943).
    static func failedText(reason: String?) -> CheinCopy {
        L06PostComposeRules.trimmed(reason).isEmpty
            ? CheinCopy(zh: "发布失败，请检查网络", en: "Couldn't post. Check your connection.")
            : CheinCopy(zh: "图片没有上传成功", en: "The photos weren't uploaded")
    }

    /// QA-541: the failed line when it was not the network. A refusal shows the server's sentence on the Chinese page
    /// when a player may read it (`CheinSafety.serverSentence`), else our own line; any other failure a neutral one.
    static func failedText(_ failure: L06PostComposeFailure) -> CheinCopy {
        switch failure {
        case .refused(let server):
            let own = CheinCopy(zh: "发布未通过，请修改后再试", en: "The post wasn't accepted. Edit it and try again.")
            guard let sentence = CheinSafety.serverSentence(server) else { return own }
            return CheinCopy(zh: sentence, en: own.en)
        case .other:
            return CheinCopy(zh: "发布失败，请稍后再试", en: "Couldn't post. Try again later.")
        }
    }

    /// The bar title (新建帖文 / 编辑帖文).
    static func title(editing: Bool) -> CheinCopy {
        editing ? CheinCopy(zh: "编辑帖文", en: "Edit post") : CheinCopy(zh: "新建帖文", en: "New post")
    }
}

/// QA-541: why a post or edit did not go out when it was not the network, carried in `.failed(message:)` of
/// `L06PostComposePrepared` / `L06PostComposeResult` (an empty message stays the network, any other unmarked text the
/// photos). The live adapter writes it with `message`, the editor reads it back with `init(message:)`.
public enum L06PostComposeFailure: Equatable, Sendable {
    /// The server answered and refused; its sentence, when it sent one.
    case refused(String?)
    /// Not the network and not a refusal (an unreadable answer, a read that failed for another reason).
    case other

    private static let refusedMark = "\u{1}post-refused:"
    private static let otherMark = "\u{1}post-failed"

    public var message: String {
        switch self {
        case .refused(let server): return Self.refusedMark + (server ?? "")
        case .other: return Self.otherMark
        }
    }

    public init?(message: String) {
        if message == Self.otherMark { self = .other; return }
        guard message.hasPrefix(Self.refusedMark) else { return nil }
        let server: String = String(message.dropFirst(Self.refusedMark.count))
        self = .refused(server.isEmpty ? nil : server)
    }
}

/// One draft as the 草稿箱 page lists it (post.js `drafts`).
struct U3PostDraftEntry: Equatable, Identifiable, Sendable {
    let id: String
    let text: String
    let pictures: Int
    let savedAt: Date?
    /// The time as the prototype writes it (preview samples only); else `savedAt`.
    var when: CheinCopy? = nil
    /// A preview sample, not a file on the phone.
    var sample = false

    init(id: String = "", text: String, pictures: Int, savedAt: Date?, when: CheinCopy? = nil, sample: Bool = false) {
        self.id = id
        self.text = text
        self.pictures = pictures
        self.savedAt = savedAt
        self.when = when
        self.sample = sample
    }

    init(entry: L06PostComposeDraftStore.Entry) {
        self.init(id: entry.id, text: entry.text, pictures: entry.pictures, savedAt: entry.savedAt)
    }

    /// post.js draft times: 刚刚, 22:14 today, 昨天 22:14, 12月8日 this year, 2025年12月8日 before.
    static func savedTime(_ date: Date, now: Date = Date(), lang: CheinLang, calendar: Calendar = .current) -> String {
        let en = lang == .en
        if now.timeIntervalSince(date) < 60, now >= date { return en ? "Just now" : "刚刚" }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: en ? "en_US_POSIX" : "zh_CN")
        if calendar.isDate(date, inSameDayAs: now) {
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: date)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            formatter.dateFormat = "HH:mm"
            return (en ? "Yesterday " : "昨天 ") + formatter.string(from: date)
        }
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        formatter.dateFormat = en ? (sameYear ? "MMM d" : "MMM d, yyyy") : (sameYear ? "M月d日" : "yyyy年M月d日")
        return formatter.string(from: date)
    }

    /// `昨天 22:14 · 1 张图片`
    func detail(_ lang: CheinLang, now: Date = Date()) -> String {
        var parts: [String] = []
        if let when {
            parts.append(when.text(lang))
        } else if let savedAt {
            parts.append(Self.savedTime(savedAt, now: now, lang: lang))
        }
        if pictures > 0 {
            parts.append(CheinCopy(zh: "\(pictures) 张图片", en: pictures == 1 ? "1 photo" : "\(pictures) photos").text(lang))
        }
        return parts.joined(separator: " · ")
    }
}

/// Place, activity, topic and club of the post (post.js `CH.compose`). Previews only until the publish call sends them.
struct U3PostExtras: Equatable, Sendable {
    var place = ""
    var activity = ""
    var topic = ""
    var club = ""

    /// The `› 社群或话题` button: the topic, else the club, else the prompt.
    var targetTitle: String? {
        if !topic.isEmpty { return topic }
        if !club.isEmpty { return club }
        return nil
    }

    var isEmpty: Bool { place.isEmpty && activity.isEmpty && topic.isEmpty && club.isEmpty }
}

enum U3PostExtraKind: String, CaseIterable, Identifiable, Sendable {
    case place, activity, topic, club
    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .place: return "mappin"
        case .activity: return "flag"
        case .topic: return "number"
        case .club: return "person.2"
        }
    }
}

/// The editor's sheets (post.js `sheets`).
enum U3PostEditorSheet: String, Identifiable {
    case topic, activity, club
    var id: String { rawValue }
}

// MARK: - Preview samples (never in a Release build)

enum U3PostEditorSamples {
    #if DEBUG
    static let topics = ["#外滩夜行", "#城市漫步", "#胶片计划", "#街头寻味", "#圣诞颂歌", "#周末去哪儿"]
    static let places = ["老码头", "外滩源", "四行仓库", "豫园", "武康大楼"]
    static let activities: [(title: CheinCopy, when: CheinCopy)] = [
        (CheinCopy(zh: "外滩夜行 · 第三站", en: "Bund Night Walk · Stop 3"), CheinCopy(zh: "12月20日", en: "Dec 20")),
        (CheinCopy(zh: "胶片计划 · 武康路", en: "Film Project · Wukang Road"), CheinCopy(zh: "12月6日", en: "Dec 6"))
    ]
    static let clubs: [(name: CheinCopy, members: Int)] = [
        (CheinCopy(zh: "夜行者俱乐部", en: "Night Walkers Club"), 128),
        (CheinCopy(zh: "胶片冲洗社", en: "Film Lab Club"), 46)
    ]
    /// post.js `CH.drafts`.
    static let drafts: [U3PostDraftEntry] = [
        U3PostDraftEntry(id: "d1", text: "外滩夜行第三站的线索，我觉得在老码头附近……", pictures: 1, savedAt: nil,
                         when: CheinCopy(zh: "昨天 22:14", en: "Yesterday 22:14"), sample: true),
        U3PostDraftEntry(id: "d2", text: "胶片计划第二站，光线刚刚好。", pictures: 0, savedAt: nil,
                         when: CheinCopy(zh: "12月6日", en: "Dec 6"), sample: true)
    ]
    static let place = "老码头"
    #else
    static let topics: [String] = []
    static let places: [String] = []
    static let activities: [(title: CheinCopy, when: CheinCopy)] = []
    static let clubs: [(name: CheinCopy, members: Int)] = []
    static let drafts: [U3PostDraftEntry] = []
    static let place = ""
    #endif
}

// MARK: - Rail

/// threads.js `.th2-rail`: my avatar (36), the thin thread line, the small avatar (18, faded) — the same rail as the
/// post cards of post-detail.
struct U3PostEditorRail: View {
    let avatarData: Data?
    /// Preview pages show the prototype's account picture.
    let sample: Bool

    var body: some View {
        VStack(spacing: 6) {
            U3PostEditorFace(avatarData: avatarData, sample: sample, size: 36)
            Capsule()
                .fill(CheinColor.separator)
                .frame(width: 2)
                .frame(minHeight: 40, maxHeight: .infinity)
            U3PostEditorFace(avatarData: avatarData, sample: sample, size: 18)
                .opacity(0.45)
        }
        .frame(width: 36)
        .accessibilityHidden(true)
    }
}

/// The signed-in account's picture (the host's approved thumbnail), else the person stand-in.
struct U3PostEditorFace: View {
    let avatarData: Data?
    let sample: Bool
    let size: CGFloat

    var body: some View {
        picture
            .frame(width: size, height: size)
            .background(CheinColor.secondaryFill)
            .clipShape(Circle())
    }

    @ViewBuilder private var picture: some View {
        #if canImport(UIKit)
        if let avatarData, let image = UIImage(data: avatarData) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            fallback
        }
        #else
        fallback
        #endif
    }

    @ViewBuilder private var fallback: some View {
        if sample, let path = L06People.picture(L06People.me) {
            CheinPicture(path)
        } else {
            // No thumbnail: the account's own picture address (QA-550), else the person stand-in.
            CheinRemotePicture(url: L06Me.pictureURL) { state in
                CheinPicturePlaceholder(state, symbol: "person.fill", fill: CheinPaper.card, ink: CheinPaper.ink2)
            }
        }
    }
}

// MARK: - Lines

/// threads.js `.banner.err`: one failed line with 重试 on the right.
struct U3PostFailedLine: View {
    /// The lane said why (a picture did not upload); only whether it said so is shown, never its words.
    var reason: String?
    /// QA-541: a refusal or another failure that was not the network; drawn instead of `reason`.
    var failure: L06PostComposeFailure? = nil
    let retry: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.destructive)
                .accessibilityHidden(true)
            Text((failure.map { U3PostEditorLayout.failedText($0) } ?? U3PostEditorLayout.failedText(reason: reason)).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinRadius.xs)
            Button(action: retry) {
                Text(CheinCopy(zh: "重试", en: "Retry").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            .accessibilityIdentifier("post-compose.retry")
        }
        .padding(.leading, CheinRadius.s)
        .padding(.trailing, CheinRadius.xs / 2)
        .background(CheinColor.destructive.opacity(CheinColor.bannerOpacity), in: CheinRadius.continuous(CheinRadius.s))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("post-compose.failed")
    }
}

/// `my name › 社群或话题` (threads.js `.who`). The button is shown only where the choice is sent.
struct U3PostWhoRow: View {
    let name: String
    let target: String?
    let showsTarget: Bool
    let pick: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { parts }
            VStack(alignment: .leading, spacing: 0) { parts }
        }
    }

    @ViewBuilder private var parts: some View {
        Text(name)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
        if showsTarget {
            Button(action: pick) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                    Text(target ?? CheinCopy(zh: "社群或话题", en: "Community or topic").text(lang))
                        .font(.chein(.subhead, weight: target == nil ? .regular : .medium))
                        .foregroundStyle(target == nil ? CheinColor.textTertiary : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            // threads.js `.th2-ecol .who` is one 15 px line with the text right under it: the 44 pt target stays,
            // but takes no more room than the line (it pushed 有什么新鲜事？ 11 pt down).
            .padding(.vertical, -(CheinHit.minimum - 20) / 2)
            .accessibilityIdentifier("post-compose.destination")
        }
    }
}

// MARK: - Pictures and chips

/// One chip (post.js `.channel-chip`): icon, label, and its clear button.
struct U3PostChip: View {
    let kind: U3PostExtraKind
    let label: String
    let open: () -> Void
    let clear: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 0) {
            Button(action: open) {
                HStack(spacing: 5) {
                    // 地点: the kit's drop pin (the approved `I('pin')`), not SF `mappin`.
                    if kind == .place {
                        CheinPin(style: .footnote)
                    } else {
                        Image(systemName: kind.systemImage)
                            .font(.chein(.footnote))
                            .accessibilityHidden(true)
                    }
                    Text(label)
                        .font(.chein(.footnote))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.leading, 10)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            L06ComposeRemoveButton(label: CheinCopy(zh: "清除\(label)", en: "Clear \(label)"), filled: false, action: clear)
        }
        .background {
            Capsule()
                .fill(CheinColor.surface)
                .overlay(Capsule().strokeBorder(CheinColor.separator, lineWidth: 0.5))
                .padding(.vertical, 7)
        }
    }
}

/// The icon row under the text (threads.js `.th2-tools`): 图片, and 更多 where it has something to offer.
struct U3PostIconRow: View {
    let canAddPhoto: Bool
    let showsMore: Bool
    let addPhoto: () -> Void
    /// 添加地点 opens at its button (also when ⋯ or the place chip asks for it).
    @Binding var placeShown: Bool
    let placeActions: [CheinPopupAction]

    var body: some View {
        HStack(spacing: 0) {
            tool("photo", CheinCopy(zh: "图片", en: "Photo"), action: addPhoto)
                .disabled(!canAddPhoto)
                .opacity(canAddPhoto ? 1 : 0.35)
                .accessibilityIdentifier("post-compose.photos")
            if showsMore {
                tool("ellipsis", CheinCopy(zh: "更多", en: "More")) { placeShown = true }
                    .accessibilityIdentifier("post-compose.tools-more")
                    .cheinActions(CheinCopy(zh: "添加地点", en: "Add a place").text(lang), isPresented: $placeShown, actions: placeActions)
            }
        }
        // The first icon lines up with the text above it (threads.js margin-left: -6px on a 34 pt button).
        .padding(.leading, -(CheinHit.minimum - 22) / 2)
    }

    /// threads.js `.th2-tools button`: a grey 22 pt symbol in a 44 pt target.
    private func tool(_ systemName: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textTertiary)
                // At the largest text sizes the symbol outgrows 44 pt: the target grows with it (QA-563).
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }

    @Environment(\.cheinLang) private var lang
}

// MARK: - Foot

/// threads.js `.th2-cfoot`: 帖子选项, who can see it, n/limit, and the 发布 / 保存 capsule on the right.
struct U3PostFoot: View {
    /// QA-563: at the accessibility text sizes the choices scroll with the text and only n/limit and 发布 stay on the
    /// keyboard, so the photo button and the text keep their room.
    enum Part { case all, choices, send }

    var part: Part = .all
    let layout: U3PostEditorLayout
    let audience: U3PostAudience
    let count: Int
    let canPublish: Bool
    let busy: Bool
    /// 谁可以看 opens at the group 帖子选项 + who-can-see pill.
    @Binding var audienceShown: Bool
    let audienceActions: [CheinPopupAction]
    let publish: () -> Void
    @Environment(\.cheinLang) private var lang
    @State var taps = 0

    private func options() { audienceShown = true }

    private var anchoredLeading: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { leading }
            VStack(alignment: .leading, spacing: 0) { leading }
        }
            .cheinActions(CheinCopy(zh: "谁可以看", en: "Who can see").text(lang), isPresented: $audienceShown, actions: audienceActions)
    }

    var body: some View {
        if part == .choices {
            anchoredLeading
        } else {
            bar
        }
    }

    private var bar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                if part == .all { anchoredLeading }
                Spacer(minLength: 0)
                counter
                publishButton
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if part == .all, layout.options || layout.audience {
                    anchoredLeading
                }
                HStack(spacing: 10) {
                    counter
                    Spacer(minLength: 0)
                    publishButton
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinRadius.xs)
        .background(CheinColor.ground.ignoresSafeArea(edges: .bottom))
    }

    @ViewBuilder private var leading: some View {
        if layout.options {
            Button(action: options) {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.chein(.body))
                        .accessibilityHidden(true)
                    Text(CheinCopy(zh: "帖子选项", en: "Post options").text(lang))
                        .font(.chein(.footnote))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.textTertiary)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            .disabled(busy)
            .accessibilityIdentifier("post-compose.options")
        }
        if layout.audience {
            Button(action: options) {
                HStack(spacing: 5) {
                    Image(systemName: audience.systemImage)
                        .font(.chein(.caption))
                        .accessibilityHidden(true)
                    Text(audience.title.text(lang))
                        .font(.chein(.footnote))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: 32)
                .overlay(Capsule().strokeBorder(CheinColor.separator, lineWidth: 0.5))
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            .disabled(busy)
            .accessibilityLabel(Text(CheinCopy(zh: "谁可以看", en: "Who can see").text(lang)))
            .accessibilityValue(Text(audience.title.text(lang)))
            .accessibilityIdentifier("post-compose.visibility")
        }
    }

    private var counter: some View {
        Text(U3PostEditorLayout.counter(count))
            .font(.chein(.caption))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textTertiary)
            .accessibilityLabel(Text(CheinCopy(zh: "\(count) 字，最多 \(L06PostComposeRules.maxBody) 字",
                                               en: "\(count) of \(L06PostComposeRules.maxBody) characters").text(lang)))
            .accessibilityIdentifier("post-compose.count")
    }

    /// post.js `.channel-pub`: a white capsule, 36 high, 64 wide at least; dim while it cannot post, a spinner while busy.
    private var publishButton: some View {
        Button {
            guard !busy else { return }
            taps += 1
            publish()
        } label: {
            ZStack {
                Text(layout.action.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(CheinColor.primaryText)
            .padding(.horizontal, 18)
            .frame(minWidth: 64, minHeight: 36)
            .background(CheinColor.primaryFill, in: Capsule(style: .continuous))
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .disabled(!canPublish)
        // Switched off: the finished pill fades once as one picture, at the kit's `CheinButton.disabledOpacity` (46 %,
        // 4.6:1 on black), so the word stays dark on the faded white instead of the fill showing through it.
        .compositingGroup()
        .opacity(canPublish || busy ? 1 : CheinButton.disabledOpacity)
        .allowsHitTesting(!busy)
        .cheinHaptic(.success, trigger: taps)
        .accessibilityLabel(Text(layout.action.text(lang)))
        .accessibilityValue(busy ? Text(CheinCopy(zh: "正在处理", en: "In progress").text(lang)) : Text(""))
        .accessibilityIdentifier("post-compose.publish")
    }
}

// MARK: - Sheets

/// post.js `topic`: the topic chips and a custom topic of at most 12 characters.
struct U3PostTopicSheet: View {
    let pick: (String) -> Void
    let close: () -> Void
    @State var custom = ""
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinSheetRoot {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                ViewThatFits(in: .horizontal) {
                    topicRows(perRow: 3)
                    topicRows(perRow: 2)
                    topicRows(perRow: 1)
                }
                CheinSheetField(CheinCopy(zh: "自定义话题，例如：城市夜跑", en: "Your own topic, e.g. City night run").text(lang), text: $custom)
                    .onChange(of: custom) { _, value in
                        if value.count > 12 { custom = String(value.prefix(12)) }
                    }
                CheinCapsuleButton(CheinCopy(zh: "添加", en: "Add").text(lang), haptic: .light) {
                    let value = L06PostComposeRules.trimmed(custom).replacingOccurrences(of: "#", with: "")
                    guard !value.isEmpty else { return }
                    pick("#" + value)
                }
                .disabled(L06PostComposeRules.trimmed(custom).isEmpty)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            .cheinSheetBody()
            .cheinSheetBar(CheinCopy(zh: "添加话题", en: "Add a topic").text(lang), close: close)
        }
    }

    private func topicRows(perRow: Int) -> some View {
        let topics = U3PostEditorSamples.topics
        let rows = stride(from: 0, to: topics.count, by: perRow).map { Array(topics[$0..<min($0 + perRow, topics.count)]) }
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: CheinRadius.xs) {
                    ForEach(rows[index], id: \.self) { topic in
                        Button { pick(topic) } label: {
                            Text(topic)
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize()
                                .padding(.horizontal, CheinRadius.s)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.surface, in: Capsule())
                        }
                        .buttonStyle(L06PressStyle())
                    }
                }
            }
        }
    }
}

/// post.js `activity` and `club`: one row per choice.
struct U3PostPickSheet: View {
    struct Row: Identifiable {
        let id: String
        let title: String
        let detail: String
    }

    let title: CheinCopy
    let rows: [Row]
    var foot: CheinCopy?
    let pick: (String) -> Void
    let close: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinSheetRoot {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows) { row in
                    Button { pick(row.title) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(.chein(.body, weight: .medium))
                                .foregroundStyle(CheinColor.textPrimary)
                            Text(row.detail)
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L06PressStyle())
                }
                if let foot {
                    Text(foot.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                        .padding(10)
                }
            }
            .padding(.bottom, CheinSpace.side)
            .cheinSheetBody()
            .cheinSheetBar(title.text(lang), close: close)
        }
    }

    static func activities(_ lang: CheinLang) -> [Row] {
        U3PostEditorSamples.activities.map {
            Row(id: $0.title.zh, title: $0.title.text(lang),
                detail: CheinCopy(zh: "\($0.when.zh) · 你参加过", en: "\($0.when.en) · You took part").text(lang))
        }
    }

    static func clubs(_ lang: CheinLang) -> [Row] {
        U3PostEditorSamples.clubs.map {
            Row(id: $0.name.zh, title: $0.name.text(lang),
                detail: CheinCopy(zh: "\($0.members) 位成员", en: "\($0.members) members").text(lang))
        }
    }
}
