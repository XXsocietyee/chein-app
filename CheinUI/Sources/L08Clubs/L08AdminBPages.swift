import SwiftUI
import PhotosUI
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

    var body: some View {
        Group {
            switch load {
            case .loading:
                ClubEditPage(state: "loading")
            case .loaded(let profile):
                ClubEditPage(state: "normal", live: L08EditLive(data: data, profile: profile, reload: { attempt += 1 }))
                    .id("\(profile.clubID)-\(attempt)")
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
                        detail: nil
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
            load = await data.editProfile(clubID: clubID)
        }
    }
}

/// A plain state page in the edit form's chrome (back button + large title + state box).
struct L08AdminStatePage: View {
    @EnvironmentObject private var session: L08Session
    let title: CheinCopy
    let symbol: String
    let heading: CheinCopy
    let detail: CheinCopy?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                CheinBackButton { session.leaveForm() }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinRadius.xs)
            .frame(minHeight: CheinHit.minimum)
            L08Text(copy: title, style: .largeTitle, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                .accessibilityAddTraits(.isHeader)
            L08FmStateBox(symbol: symbol, title: heading, detail: detail, primary: L08Strings.back, onPrimary: { session.leaveForm() })
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground)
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
            .foregroundStyle(CheinColor.textPrimary)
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
}

/// The issued code's picture: the issuer's inline PNG, its https image, or the prototype pattern while loading.
struct L08GroupCodeImage: View {
    let ticket: L08GroupCodeTicket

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
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                } else {
                    ProgressView()
                }
            }
        } else {
            L08OpQR(seed: ticket.code)
        }
    }
}
