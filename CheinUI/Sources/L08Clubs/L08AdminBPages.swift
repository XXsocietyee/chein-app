import SwiftUI
import PhotosUI
import CheinAssets
import CheinDesign
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Wave 3 live hosts (club-edit, club-ai-plan, club-group-code)
//
// With `L08ClubAdminData` registered these hosts read the club's real data and hand it to the prototype pages,
// which keep their layout, motion, haptics and copy. Without a provider the pages render their samples.

/// The loaded club profile and the provider, handed to `ClubEditPage`.
struct L08EditLive {
    let data: L08ClubAdminData
    let profile: L08EditProfile
    /// Re-reads the profile (after a save, or 放弃本机草稿).
    let reload: () -> Void
}

/// club-edit with live data: loading / error / offline / no-permission come from the read, then the form.
struct L08LiveClubEdit: View {
    let clubID: String?
    let data: L08ClubAdminData
    @State private var load: CheinLoad<L08EditProfile> = .loading
    @State private var attempt = 0
    /// Reads that have answered. The form is rebuilt when a fresh profile is here, not when it is asked for.
    @State private var landed = 0

    var body: some View {
        Group {
            switch load {
            case .loading:
                ClubEditPage(state: "loading")
            case .loaded(let profile):
                ClubEditPage(state: "normal", live: L08EditLive(data: data, profile: profile, reload: { attempt += 1 }))
                    .id("\(profile.clubID)-\(landed)")
            case .empty:
                L08AdminStatePage(
                    title: CheinCopy(zh: "编辑资料", en: "Edit profile"),
                    symbol: "person.3",
                    heading: CheinCopy(zh: "你还没有自己的俱乐部", en: "You don't have a club yet"),
                    detail: CheinCopy(zh: "创建俱乐部后就能编辑它的资料", en: "Create a club to edit its profile")
                )
            case .failed(let message):
                if message == L08LiveFail.forbidden {
                    ClubEditPage(state: "no-permission")
                } else if message == L08LiveFail.signedOut {
                    L08AdminStatePage(
                        title: CheinCopy(zh: "编辑资料", en: "Edit profile"),
                        symbol: "person.crop.circle",
                        heading: CheinCopy(zh: "登录后编辑俱乐部资料", en: "Sign in to edit the club profile"),
                        detail: nil,
                        signIn: true
                    )
                } else if message == L08LiveFail.gone {
                    L08AdminStatePage(
                        title: CheinCopy(zh: "编辑资料", en: "Edit profile"),
                        symbol: "questionmark.folder",
                        heading: CheinCopy(zh: "这个俱乐部已不存在", en: "This club no longer exists"),
                        detail: nil
                    )
                } else {
                    ClubEditPage(state: message == L08LiveFail.offline ? "offline" : "error", onReload: { attempt += 1 })
                        .id("failed-\(attempt)")
                }
            }
        }
        .task(id: attempt) {
            var keep = false
            if case .loaded = load { keep = attempt > 0 }
            if !keep { load = .loading }
            let fresh: CheinLoad<L08EditProfile> = await data.editProfile(clubID: clubID)
            guard !Task.isCancelled else { return }
            load = fresh
            landed += 1
        }
    }
}

/// A plain state page in the edit form's chrome (title on the bar + state box).
struct L08AdminStatePage: View {
    @EnvironmentObject private var session: L08Session
    let title: CheinCopy
    let symbol: String
    let heading: CheinCopy
    let detail: CheinCopy?
    /// Signed out: the box's action is 登录 (the form's own `gate-login`), not 返回.
    var signIn: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if signIn {
                L08FmStateBox(symbol: symbol, title: heading, detail: detail, primary: L08ClubCopy.logIn,
                              onPrimary: { session.leaveForm(to: CheinLink.to("login")) })
            } else {
                L08FmStateBox(symbol: symbol, title: heading, detail: detail, primary: L08Strings.back, onPrimary: { session.leaveForm() })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinPaper.ground)
        .l08FormChrome(title, guarded: false) { session.leaveForm() }
    }
}

/// 从相册选择: a grey pill that hands back the picked photo's bytes (the provider crops and uploads it).
struct L08AdminPhotoPick: View {
    @Environment(\.cheinLang) private var lang
    let title: CheinCopy
    var busy: Bool = false
    let onPick: (Data?) -> Void
    @State private var item: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $item, matching: .images) {
            HStack(spacing: CheinRadius.xs) {
                if busy {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "photo.on.rectangle")
                        .font(.chein(.body, weight: .semibold))
                }
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
            }
            .foregroundStyle(CheinPaper.ink)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .disabled(busy)
        .onChange(of: item) { _, next in
            guard let next else { return }
            item = nil
            Task { @MainActor in
                let bytes: Data? = try? await next.loadTransferable(type: Data.self)
                onPick(bytes)
            }
        }
    }
}

/// club-ai-plan live context.
struct L08AIPlanLive {
    let data: L08ClubAdminData
    let clubID: String?
}

/// club-group-code live context: the theme and (optionally) the session it was opened for.
struct L08GroupCodeLive {
    let data: L08ClubAdminData
    let clubID: String?
    let topicID: String?
    let activityID: String?

    /// What the page does first.
    enum Start: Equatable {
        /// A session: its code straight away, with or without a theme.
        case issue
        /// A theme: its sessions (one session is issued directly).
        case sessions
        /// A club: its running themes.
        case themes
        /// None of the three: 缺少路线或场次信息.
        case invalid
    }

    var start: Start { Self.start(clubID: clubID, topicID: topicID, activityID: activityID) }

    static func start(clubID: String?, topicID: String?, activityID: String?) -> Start {
        if activityID != nil { return .issue }
        if topicID != nil { return .sessions }
        return clubID == nil ? .invalid : .themes
    }
}

/// The issued code's picture: the issuer's inline PNG, its https image, or the prototype pattern while loading.
struct L08GroupCodeImage: View {
    let ticket: L08GroupCodeTicket
    @Environment(\.cheinLang) private var lang

    var body: some View {
        #if canImport(UIKit)
        if let bytes = ticket.imagePNG, let image = UIImage(data: bytes) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.none)
                .aspectRatio(contentMode: .fit)
        } else {
            remote
        }
        #else
        remote
        #endif
    }

    @ViewBuilder private var remote: some View {
        if let url = URL(string: ticket.imageURL), ticket.imageURL.hasPrefix("https://") {
            CheinRemotePicture(url: url, mode: .fit, label: CheinCopy(zh: "团核销码", en: "Group redemption code").text(lang),
                               exactPixels: true) { state in
                if state == .loading {
                    ProgressView()
                } else {
                    // Dark on the code's white card.
                    CheinPicturePlaceholder(state, title: CheinCopy(zh: "二维码加载失败", en: "QR code unavailable").text(lang),
                                            symbol: "qrcode", fill: Color.clear, ink: CheinPaper.onPrimary)
                }
            }
        } else {
            // No picture from the issuer: never a drawn pattern that looks like a code but cannot be scanned.
            CheinPicturePlaceholder(.failed, title: CheinCopy(zh: "二维码加载失败", en: "QR code unavailable").text(lang),
                                    symbol: "qrcode", fill: Color.clear, ink: CheinPaper.onPrimary)
        }
    }
}
