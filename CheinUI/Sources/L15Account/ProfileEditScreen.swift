import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The page's pictures as 保存 would leave them: the saved ones without those taken out, and the uploads waiting.
enum ProfileStagedPictures {
    static func show(_ staged: L15AStagedPhotos, of saved: L15AEditableProfile, in profile: AccountProfile) -> AccountProfile {
        var next = profile
        let all: [String] = saved.workPictureURLs
        next.pics = kept(staged, of: saved).map { all[$0] }
        next.wechat = saved.hasContactQR && !staged.removesContactQR
        next.stagedAvatar = staged.avatar
        next.stagedWorkCount = staged.workPictures.count
        next.stagedQR = staged.contactQR != nil
        return next
    }

    static func kept(_ staged: L15AStagedPhotos, of saved: L15AEditableProfile) -> [Int] {
        let all = saved.workPictureURLs.indices
        guard let kept = staged.keptWorkPictures else { return Array(all) }
        return kept.filter { all.contains($0) }
    }
}

struct ProfileEditScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    @State private var phase: String
    @State private var prepared = false
    /// Live provider failure text for the 资料没有保存 banner (nil = prototype copy).
    @State private var liveFailure: CheinCopy?
    @State private var reloadTick = 0
    /// The profile was read once on this visit: coming back from 编辑资料 or 裁剪 reads it again.
    @State private var liveLoaded = false
    /// Live: the profile as last read. Its pictures are the ones a removal starts from.
    @State private var savedProfile: L15AEditableProfile?
    /// The server offers phone linking; previews always do.
    @State private var linkOffered = false
    @State private var linking = false
    /// The photo library is opening or a picked photo is on its way: one at a time, and nothing is saved meanwhile.
    @State private var sendingPhoto = false
    private let avatarSize: CGFloat = 111 // .member-ava and its loading placeholder

    init(state: String) {
        self.state = state
        _phase = State(initialValue: ProfilePhoneLink.sampleStates.contains(state) ? "normal" : state)
    }

    var body: some View {
        AccountScreen(ground: .content) {
            ZStack(alignment: .top) {
                ScrollView {
                    if phase == "signed-out" {
                        AccountStatus(
                            systemImage: "person",
                            title: C("登录后查看", "Sign in to view"),
                            detail: C("登录后编辑头像、昵称和路线偏好", "Sign in to edit your avatar, nickname, and route preferences"),
                            actionTitle: C("登录", "Sign in")
                        ) { hub.go("login") }
                        .padding(.top, 20)
                    } else if phase == "loading" {
                        VStack(spacing: AccountMetrics.tight) {
                            Circle().fill(AccountSkeleton.block).frame(width: avatarSize, height: avatarSize)
                            ForEach(0..<5, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                                    .fill(AccountSkeleton.block)
                                    .frame(height: CheinSpace.cta)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            Text(hub.text(C("正在读取个人资料", "Loading profile")))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.top, 10)
                    } else if phase == "error" {
                        AccountStatus(
                            systemImage: "exclamationmark.triangle",
                            title: C("资料暂时不可用", "Profile unavailable right now"),
                            detail: C("请稍后重新加载", "Please reload later"),
                            actionTitle: C("重新加载", "Reload")
                        ) {
                            if L15ALive.data != nil { reloadTick += 1 } else { phase = "normal" }
                        }
                    } else if phase == "offline" {
                        AccountStatus(
                            systemImage: "wifi.slash",
                            title: C("网络没连上", "Not connected to the network"),
                            detail: C("检查网络连接后重试", "Check your network connection and retry"),
                            actionTitle: C("重新加载", "Reload")
                        ) {
                            if L15ALive.data != nil { reloadTick += 1 } else { phase = "normal" }
                        }
                    } else if showsForm {
                        form
                    }
                }
                .padding(.top, showsSave ? 0 : CheinHit.minimum)
                .ignoresSafeArea(edges: showsSave ? .top : [])
                AccountNav(trailing: AnyView(AccountIconButton(systemImage: "ellipsis", label: C("更多", "More"), action: more).cheinMenuSource()), hero: true)
                    .padding(.horizontal, AccountMetrics.thumbGap)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // The approved page (parity-ref profile-edit) shows only the 250 pt hero band; the cards sit on the plain
            // paper ground, so there is no blurred ambient copy of the cover behind the whole page.
            .overlay(alignment: .bottom) {
                if showsSave {
                    // QA-591: the message stands right above the button; under the last group it lay behind it.
                    VStack(spacing: CheinSpace.cardGap) {
                        saveStatus
                            // Solid behind the pale success banner, so no row shows through.
                            .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
                        CheinButton(
                            hub.text(phase == "submitting" ? C("保存中…", "Saving…") : C("保存", "Save")),
                            enabled: phase != "submitting" && !sendingPhoto
                        ) {
                            withAnimation(CheinMotion.glass) { phase = "submitting" }
                        }
                        .overlay(alignment: .trailing) {
                            if phase == "submitting" {
                                AccountSpinner(color: CheinColor.primaryText, size: CheinRadius.m + 2)
                                    .padding(.trailing, CheinSpace.titleToContent)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                    .animation(CheinMotion.pop, value: phase)
                    .padding(.horizontal, CheinSpace.side)
                    .background(alignment: .top) {
                        LinearGradient(
                            colors: [CheinColor.ground.opacity(0), CheinColor.ground],
                            startPoint: .top,
                            endPoint: .center
                        )
                        .padding(.top, -CheinSpace.sectionTop)
                        .allowsHitTesting(false)
                    }
                }
            }
        }
        .task(id: reloadTick) { await liveLoad() }
        .task(id: phase == "normal") {
            guard phase == "normal", let data = L15ALive.data else { return }
            linkOffered = await data.phoneLinkOffered()
        }
        .cheinSheet(isPresented: $linking, kind: .tall) {
            ProfilePhoneLink.form(state: state, finish: linkFinished)
        }
        .task(id: phase) {
            if phase == "refreshing" {
                try? await Task.sleep(for: .seconds(1.4))
                guard phase == "refreshing" else { return }
                withAnimation(CheinMotion.pop) { phase = "normal" }
                return
            }
            guard phase == "submitting" else { return }
            if L15ALive.data != nil {
                await liveSave()
                return
            }
            try? await Task.sleep(for: .seconds(AccountMetrics.settle))
            guard phase == "submitting" else { return }
            withAnimation(CheinMotion.pop) { phase = "success" }
            hub.pulse(.success)
        }
        .onChange(of: hasUnsaved) { _, unsaved in
            if unsaved, phase == "success" { phase = "normal" }
        }
        .task(id: hub.profile.uploading) {
            guard hub.profile.uploading else { return }
            try? await Task.sleep(for: .seconds(AccountMetrics.settle))
            guard hub.profile.uploading else { return }
            hub.profile.uploading = false
            hub.profile.avatar = "member/memoji-2.webp"
            hub.profile.avatarReview = true
            hub.say(C("头像已上传，审核中", "Avatar uploaded, under review"))
        }
        .onAppear {
            guard !prepared else { return }
            prepared = true
            #if DEBUG
            if ProfilePhoneLink.sampleStates.contains(state) { ProfilePhoneLink.seed(state, hub) { linking = true } }
            #endif
            if state == "editing" {
                // proto bind: the 个人介绍 sheet rises 480 ms after the page lands.
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.48))
                    if hub.sheet == nil, hub.stack.last?.pageID ?? "profile-edit" == "profile-edit" { intro() }
                }
            }
            if state == "nick-checking" || state == "nick-error" {
                let probe: ProfileNickProbe = state == "nick-checking" ? .checking : .failed
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.48))
                    if hub.sheet == nil { nameSheet(probe: probe) }
                }
            }
        }
    }

    /// Live read of the own profile into the page's store; does nothing without a registered provider.
    @MainActor private func liveLoad() async {
        guard let data = L15ALive.data else { return }
        guard data.isSignedIn else {
            phase = "signed-out"
            return
        }
        phase = "loading"
        let result: CheinLoad<L15AEditableProfile> = await data.editableProfile()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            var profile = hub.profile
            profile.name = value.name
            profile.intro = value.intro
            profile.phone = value.maskedPhone
            // 路线偏好 chosen here (点保存后生效) and the review notice survive the way back from 裁剪 or 编辑资料.
            let stored: [String] = value.preferences.map { $0.name }
            let unsaved: Bool = liveLoaded && profile.prefs != L15AProfileCache.savedPrefs
            if !unsaved { profile.prefs = stored }
            profile.avatar = value.avatarURL ?? AccountProfile.empty.avatar
            profile.avatarReview = liveLoaded && profile.avatarReview
            profile.uploading = false
            savedProfile = value
            hub.profile = ProfileStagedPictures.show(data.stagedPhotos(), of: value, in: profile)
            L15AProfileCache.remember(value.preferences)
            L15AProfileCache.savedPrefs = stored
            liveLoaded = true
            phase = "normal"
            let options: [L15APreference] = await data.preferenceOptions()
            L15AProfileCache.remember(options)
            if !options.isEmpty { L15AProfileCache.options = options.map { $0.name } }
        case .loading:
            phase = "loading"
        case .empty, .failed:
            // Read before on this visit: the form stays, with what was chosen on it.
            if liveLoaded {
                hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning)
                phase = "normal"
            } else if case .failed(let message) = result, message == "offline" {
                phase = "offline"
            } else {
                phase = "error"
            }
        }
    }

    @MainActor private func liveSave() async {
        guard let data = L15ALive.data else { return }
        liveFailure = nil
        let ids: [Int]? = L15AProfileCache.ids(for: hub.profile.prefs)
        let prefs: [String] = hub.profile.prefs
        let staged: L15AStagedPhotos = data.stagedPhotos()
        let result: L15AWriteResult = await data.saveProfile(name: hub.profile.name, intro: hub.profile.intro, preferenceIDs: ids)
        guard phase == "submitting" else { return }
        if result == .done {
            if ids != nil { L15AProfileCache.savedPrefs = prefs }
            if !staged.isEmpty {
                await showSavedPhotos(data)
                guard phase == "submitting" else { return }
            }
            withAnimation(CheinMotion.pop) { phase = "success" }
            hub.pulse(.success)
        } else {
            let left: L15AStagedPhotos = data.stagedPhotos()
            liveFailure = L15ALive.saveCopy(result, before: staged, after: left)
            showStaged(left)
            withAnimation(CheinMotion.pop) { phase = "failed" }
            hub.pulse(.warning)
        }
    }

    /// The page shows what the provider still holds for 保存, never a photo it gave up.
    private func showStaged(_ staged: L15AStagedPhotos) {
        guard let savedProfile else { return }
        hub.profile = ProfileStagedPictures.show(staged, of: savedProfile, in: hub.profile)
    }

    /// Photos added or taken out that wait for 保存.
    private var hasStagedPhotos: Bool {
        hub.profile.stagedAvatar != nil || hub.profile.stagedWorkCount > 0 || hub.profile.stagedQR || removesPhotos
    }

    private var removesPhotos: Bool {
        guard L15ALive.data != nil, let savedProfile else { return false }
        return hub.profile.pics.count < savedProfile.workPictureURLs.count || (savedProfile.hasContactQR && !hub.profile.wechat)
    }

    /// Something on the page is not saved yet, so 资料已保存 must not stand under it.
    private var hasUnsaved: Bool {
        L15ALive.data != nil && (hasStagedPhotos || hub.profile.prefs != L15AProfileCache.savedPrefs)
    }

    /// Saved uploads are the profile's pictures now, no longer staged ones: read them back. The new avatar goes to
    /// review (others keep seeing the old one).
    @MainActor private func showSavedPhotos(_ data: any L15AccountProfileData) async {
        let fresh: CheinLoad<L15AEditableProfile> = await data.editableProfile()
        var profile = hub.profile
        if profile.stagedAvatar != nil { profile.avatarReview = true }
        if profile.stagedQR { profile.wechat = true }
        if case .loaded(let value) = fresh {
            profile.avatar = value.avatarURL ?? AccountProfile.empty.avatar
            profile.pics = value.workPictureURLs
            profile.wechat = value.hasContactQR
            savedProfile = value
        } else {
            // Saved, only not read back: what the page shows is the profile now.
            savedProfile?.workPictureURLs = profile.pics
            savedProfile?.hasContactQR = profile.wechat
            // The address of a new code is not known yet; the old picture must not stand for it.
            if profile.stagedQR || !profile.wechat { savedProfile?.contactQRURL = nil }
        }
        profile.stagedAvatar = nil
        profile.stagedWorkCount = 0
        profile.stagedQR = false
        hub.profile = profile
    }

    /// Empty is a render of blank fields. The stored profile stays so leaving the page does not wipe it.
    private var shown: AccountProfile {
        guard phase == "empty" else { return hub.profile }
        var blank = AccountProfile.empty
        blank.hero = hub.profile.hero
        return blank
    }

    private var showsForm: Bool {
        ["normal", "editing", "empty", "submitting", "success", "failed", "refreshing", "save-taken", "avatar-rejected", "nick-checking", "nick-error"].contains(phase)
    }

    private var showsSave: Bool {
        showsForm
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            if phase == "refreshing" {
                AccountBanner(tone: .info, text: C("正在确认个人资料…", "Confirming your profile…"), busy: true)
            }
            hero
            profileGroup(0) {
                ProfileLine(title: C("昵称", "Nickname"), trailing: nameValue, trailingEmpty: shown.name.isEmpty, action: { editForm("nick") })
                ProfileLine(
                    title: C("个人介绍", "Bio"),
                    detail: shown.intro.isEmpty ? nil : C(shown.intro, shown.intro),
                    trailing: shown.intro.isEmpty ? C("未填写", "Not set") : nil,
                    trailingEmpty: shown.intro.isEmpty,
                    action: { editForm("bio") }
                )
            }
            profileGroup(1) {
                if hub.profile.phoneJoining, shown.phone.isEmpty {
                    AccountPhoneJoiningRow()
                } else {
                    ProfileLine(title: C("手机号", "Phone number"), trailing: phoneValue, trailingEmpty: shown.phone.isEmpty, spokenTrailing: spokenPhone, action: phoneEditable ? phoneSheet : nil)
                        .cheinMenuSource()
                }
            }
            profileGroup(2) {
                ProfileLine(title: C("探索作品", "Showcase"), pictures: Array(shown.pics.prefix(3)), picturesSpoken: picsSpoken, trailing: picsTrailing, trailingEmpty: shown.pics.isEmpty && shown.stagedWorkCount == 0, action: picsSheet)
                    .cheinMenuSource()
                ProfileLine(title: C("联系二维码", "Contact QR code"), pictures: qrPictures, picturesSpoken: C("已上传", "Uploaded"), trailing: wechatTrailing, trailingEmpty: !shown.wechat && !shown.stagedQR, action: wechatSheet)
                    .cheinMenuSource()
                ProfileLine(title: C("路线偏好", "Route preferences"), chips: prefChips, trailing: shown.prefs.isEmpty ? C("未填写", "Not set") : nil, trailingEmpty: shown.prefs.isEmpty, action: prefsSheet)
            }
        }
        // Clearance above the sticky 保存, and above its message, so the last row can always be scrolled free.
        .padding(.bottom, showsSaveStatus ? 180 : 90)
        .animation(CheinMotion.pop, value: phase)
        .animation(CheinMotion.pop, value: hub.profile.avatarReview)
    }

    private var showsSaveStatus: Bool {
        ["submitting", "success", "failed", "save-taken"].contains(phase)
    }

    @ViewBuilder private var saveStatus: some View {
        if phase == "submitting" {
            AccountBanner(tone: .info, text: C("正在保存资料 · 请勿离开本页", "Saving profile · Don't leave this page"), busy: true)
        } else if phase == "success" {
            AccountBanner(tone: .success, text: C("资料已保存", "Profile saved"))
        } else if phase == "failed" {
            AccountBanner(
                tone: .failure,
                text: C("资料没有保存", "Profile not saved"),
                detail: liveFailure ?? C("网络没连上，请检查后重试", "No connection. Check your network and try again"),
                actionTitle: C("重试保存", "Retry saving")
            ) {
                withAnimation(CheinMotion.glass) { phase = "submitting" }
                hub.pulse(.light)
            }
        } else if phase == "save-taken" {
            AccountBanner(
                tone: .failure,
                text: C("资料没有保存", "Profile not saved"),
                detail: C("昵称已被占用，请换一个", "That nickname is taken. Please choose another"),
                actionTitle: C("改昵称", "Change nickname")
            ) {
                hub.go("profile-edit", params: ["from": "profile", "focus": "nick", "taken": "1"], state: "f-error")
            }
        }
    }

    // The page inserts a 14 pt spacer in addition to the shared group margin.
    private func profileGroup<Rows: View>(_ index: Int, @ViewBuilder rows: () -> Rows) -> some View {
        let group = VStack(spacing: 0, content: rows)
        return AccountGroup(rise: index) { group }
        .padding(.top, index == 0 ? 0 : 14)
    }

    private var hero: some View {
        VStack(spacing: 0) {
            // proto .member-hero: cover photo blurred 2 px at 62 % brightness, fading out from 45 %,
            // under a top scrim (rgba(0,0,0,.25) → 0 at 60 %).
            ZStack {
                CheinPicture(shown.hero)
                    .blur(radius: AccountMetrics.heroBlur)
                    .saturation(AccountMetrics.heroSaturation)
                    .overlay(CheinColor.primaryText.opacity(AccountMetrics.heroShade))
                    .padding(-20)
                    .mask(
                        LinearGradient(
                            stops: [.init(color: CheinColor.ground, location: 0.45), .init(color: CheinColor.ground.opacity(0), location: 1)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                LinearGradient(
                    stops: [.init(color: CheinColor.primaryText.opacity(0.25), location: 0), .init(color: CheinColor.primaryText.opacity(0.05), location: 0.6), .init(color: CheinColor.primaryText.opacity(0), location: 1)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(maxWidth: .infinity)
            .frame(height: 250)
            .clipped()
            .padding(.top, -AccountMetrics.stackGap) // nav 100 minus .member-hero overlap 106
            .id(shown.hero)
            .transition(.opacity)
            .animation(CheinMotion.glass, value: shown.hero)
            // Keep longer names and review notices in flow rather than in a fixed-height overlay.
            VStack(spacing: AccountMetrics.hair) {
                Button(action: avatarSheet) {
                    ZStack(alignment: .bottom) {
                        avatarPicture
                            .background(AccountTint.photoGround, in: Circle())
                            .overlay(Circle().stroke(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha * 1.5), lineWidth: AccountMetrics.thumb))
                            .id(shown.stagedAvatar == nil ? shown.avatar : "staged-\(shown.stagedAvatar?.count ?? 0)")
                            .transition(.opacity)
                            .overlay {
                                if hub.profile.uploading {
                                    // proto .member-ava.uploading::after: 3 pt green ring 5 pt outside, one quarter clear, spinning.
                                    AccountSpinner(color: CheinColor.success, size: avatarSize + 10, line: AccountMetrics.thumb)
                                        .transition(.opacity)
                                }
                            }
                        Image(systemName: "pencil")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(width: CheinRadius.l, height: CheinRadius.l)
                            .background(CheinColor.primaryFill, in: Circle())
                            .offset(y: AccountMetrics.hair)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(AccountPressStyle())
                .accessibilityLabel(Text(hub.text(C("修改头像", "Change avatar"))))
                .cheinMenuSource()
                Text(hub.text(displayName))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, AccountMetrics.hair)
                    .modifier(AccountHeroTitle(title: displayName))
                    .contentTransition(.opacity)
                    .animation(CheinMotion.glass, value: hub.text(displayName))
                if phase == "avatar-rejected" {
                    // `.member-review`: one 12 pt line under the name.
                    Text(hub.text(C("头像未通过图片安全复核，正在撤下，请换一张", "Avatar failed the image safety review and is being removed — please choose another")))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.destructive)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                } else if hub.profile.avatarReview {
                    Text(hub.text(C("新头像审核中，通过前他人仍看到旧头像", "New avatar under review. Others still see the old one until it passes")))
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.warning)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                }
                // zz-opt: 更换背景 is a full-width 44 pt row with 12 pt corners. Live, the cover is not part of the
                // profile (it always ended in 暂不支持修改), so the button is left out.
                if L15ALive.data == nil {
                    Button(action: backgroundSheet) {
                        Label(hub.text(C("更换背景", "Change background")), systemImage: "photo")
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(CheinColor.primaryFill.opacity(AccountMetrics.ruleAlpha), in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(AccountPressStyle())
                    .cheinMenuSource()
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 14)
                }
            }
            .padding(.top, -140)
            .padding(.bottom, 2) // 18 pt before the first group including cardGap
        }
    }

    /// Live: a staged (uploaded, not yet saved) avatar shows from its own bytes until the next read.
    @ViewBuilder private var avatarPicture: some View {
        if let staged = shown.stagedAvatar, !staged.isEmpty {
            L15APhotoView(jpeg: staged)
                .frame(width: avatarSize, height: avatarSize)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            AccountAvatar(path: shown.avatar, size: avatarSize)
        }
    }

    private var picsTrailing: CheinCopy? {
        let count: Int = shown.stagedWorkCount
        if count > 0 { return C("新增 \(count) 张，保存后生效", "\(count) new · applies on Save") }
        return shown.pics.isEmpty ? C("未填写", "Not set") : nil
    }

    private var picsSpoken: CheinCopy {
        let count: Int = shown.pics.count
        let saved = C("\(count) 张", count == 1 ? "1 photo" : "\(count) photos")
        guard shown.stagedWorkCount > 0, let added = picsTrailing else { return saved }
        return C(saved.zh + "，" + added.zh, saved.en + ", " + added.en)
    }

    /// The saved code as its small picture; one that waits for 保存 is named in words.
    private var qrPictures: [String] {
        guard shown.wechat, !shown.stagedQR else { return [] }
        guard L15ALive.data != nil else { return [AccountSample.wechatPicture] }
        guard let url = savedProfile?.contactQRURL, !url.isEmpty else { return [] }
        return [url]
    }

    private var wechatTrailing: CheinCopy? {
        if shown.stagedQR { return C("新二维码，保存后生效", "New QR · applies on Save") }
        if shown.wechat, L15ALive.data != nil { return C("已上传", "Uploaded") }
        return shown.wechat ? nil : C("未填写", "Not set")
    }

    private var displayName: CheinCopy {
        let name = shown.name
        if name.isEmpty || name == "城瘾玩家" { return C("城瘾玩家", "Chein player") }
        return C(name, name)
    }

    private var nameValue: CheinCopy {
        shown.name.isEmpty ? C("未填写", "Not set") : C(shown.name, shown.name)
    }

    private var phoneValue: CheinCopy {
        shown.phone.isEmpty ? C("未绑定", "Not linked") : C(shown.maskedPhone, shown.maskedPhone)
    }

    /// Only with phone linking on: without it the row stays exactly as it was.
    private var spokenPhone: String? {
        guard !shown.phone.isEmpty, linkOffered || L15ALive.data == nil else { return nil }
        return CheinPhoneLinkText.spoken(shown.maskedPhone)
    }

    private var prefChips: [CheinCopy] {
        shown.prefs.map { C($0, ProfilePrefs.english[$0] ?? $0) }
    }

    private func more() {
        // Release and live sessions: no 复制我的城瘾号 with the sample id (nothing real would be copied).
        if L15ALive.data != nil || !CheinData.samplesAllowed {
            hub.choose(nil, [
                AccountAction(title: C("预览我的公开主页", "Preview my public profile")) { hub.go("user-profile", params: ["self": "1"]) },
                AccountAction(title: C("参与人信息", "Participant info")) { hub.go("address-list") }
            ])
            return
        }
        hub.choose(nil, [
            AccountAction(title: C("预览我的公开主页", "Preview my public profile")) { hub.go("user-profile", params: ["self": "1"]) },
            AccountAction(title: C("参与人信息", "Participant info")) { hub.go("address-list") },
            AccountAction(title: C("复制我的城瘾号", "Copy my Chein ID")) {
                hub.say(C("已复制城瘾号 CY208816", "Copied Chein ID CY208816"))
            }
        ])
    }

    private func avatarSheet() {
        if let data = L15ALive.data {
            // Live: the camera or the system photo library → 裁剪 → upload, saved with 保存 (old editor: ProfileAvatarDraftSection).
            // One new avatar waits for 保存 at a time: a second one is refused until the first is saved or given up.
            let waiting: Bool = hub.profile.stagedAvatar != nil
            var items: [AccountAction] = []
            if !waiting, data.avatarCameraOffered {
                items.append(AccountAction(title: C("拍照", "Take photo")) { livePick(.avatar, camera: true) })
            }
            if !waiting {
                items.append(AccountAction(title: C("从相册选择", "Choose from Photos")) { livePick(.avatar) })
            }
            if hasStagedPhotos {
                items.append(AccountAction(title: C("放弃未保存的图片", "Discard unsaved photos"), destructive: true) { liveDiscard() })
            }
            hub.choose(C("修改头像", "Change avatar"), message: waiting ? L15APhotoCache.staged : nil, items)
            return
        }
        hub.choose(C("修改头像", "Change avatar"), [
            AccountAction(title: C("拍照", "Take photo")) { hub.go("crop", params: ["round": "1", "from": "avatar"]) },
            AccountAction(title: C("从相册选择", "Choose from Photos")) { hub.go("crop", params: ["round": "1", "from": "avatar"]) },
            AccountAction(title: C("使用微信头像", "Use WeChat avatar")) {
                hub.profile.uploading = true
            }
        ])
    }

    private func backgroundSheet() {
        if L15ALive.data != nil {
            // The cover is a device-local choice in the app (ProfileLocalCoverSection), not part of the profile save.
            hub.say(L15AProfileCache.notHere, haptic: .warning)
            return
        }
        hub.choose(C("更换背景", "Change background"), [
            AccountAction(title: C("从相册选择", "Choose from Photos")) { hub.go("crop", params: ["from": "hero"]) },
            AccountAction(title: C("恢复默认背景", "Restore default background")) {
                hub.profile.hero = AccountProfile.sample.hero
                hub.say(C("已恢复默认背景", "Background reset"))
            }
        ])
    }

    /// Live without phone linking offered (no change call): the row only shows the number.
    private var phoneEditable: Bool { L15ALive.data == nil || linkOffered }

    private func phoneSheet() {
        if L15ALive.data != nil {
            guard linkOffered else {
                hub.say(L15AProfileCache.notHere, haptic: .warning)
                return
            }
            // 解除绑定 stays with support: the app has no call for it.
            if shown.phone.isEmpty { linking = true }
            else { hub.choose(C("手机号", "Phone number"), [AccountAction(title: C("更换手机号", "Change phone number")) { linking = true }]) }
            return
        }
        if shown.phone.isEmpty {
            linking = true
        } else {
            hub.choose(C("手机号", "Phone number"), [
                AccountAction(title: C("更换手机号", "Change phone number")) { linking = true },
                AccountAction(title: C("解除绑定", "Unlink"), destructive: true) {
                    hub.ask(
                        C("解除绑定手机号？", "Unlink phone number?"),
                        message: C("解绑后将无法通过短信验证注销账号", "After unlinking, you can't delete your account with SMS verification"),
                        confirm: C("解除绑定", "Unlink"),
                        destructive: true
                    ) {
                        hub.profile.phone = ""
                        hub.say(C("已解除绑定", "Unlinked"))
                    }
                }
            ])
        }
    }

    private func linkFinished(_ result: CheinPhoneLinkResult) {
        linking = false
        switch result {
        case .linked(let masked, let memberChanged):
            hub.profile.phone = masked
            hub.profile.phoneJoining = false
            hub.say(CheinPhoneLinkText.linked)
            // The other account was kept: its own profile is read again. Otherwise unsaved edits stay on the page.
            if memberChanged, let data = L15ALive.data {
                data.discardStagedPhotos()
                liveLoaded = false
                reloadTick += 1
            }
        case .contactSupport(let reviewOpen):
            if reviewOpen { hub.profile.phoneJoining = true }
            ProfilePhoneLink.contact(hub)
        case .expired:
            hub.say(CheinPhoneLinkText.expired, haptic: .warning)
        case .signInAgain(let masked):
            ProfilePhoneLink.askSignInAgain(hub, masked)
        case .unavailable:
            linkOffered = false
            hub.say(CheinPhoneLinkText.unavailable, haptic: .warning)
        case .payWith, .closed:
            break
        }
    }

    private func intro() { hub.present(IntroSheet(), form: true) }
    /// 昵称 / 个人介绍 open the 编辑资料 kit form (proto forms-1219g profile-edit), seeded from this profile.
    private func editForm(_ focus: String) {
        hub.go("profile-edit", params: ["from": "profile", "focus": focus], state: "f-filled")
    }
    private func nameSheet(probe: ProfileNickProbe = .idle) { hub.present(NameSheet(probe: probe), form: true) }
    private func picsSheet() {
        if let data = L15ALive.data {
            guard !sendingPhoto, phase != "submitting", let saved = savedProfile else { return }
            let staged: L15AStagedPhotos = data.stagedPhotos()
            hub.present(LivePicsSheet(
                saved: saved.workPictureURLs,
                uploads: staged.workPictures,
                kept: ProfileStagedPictures.kept(staged, of: saved),
                done: { kept, added in stagePictures(kept, added, thenAdd: false) },
                add: { kept, added in stagePictures(kept, added, thenAdd: true) }
            ), full: false)
            return
        }
        hub.present(PicsSheet(), full: false)
    }
    private func wechatSheet() {
        if let data = L15ALive.data {
            guard !sendingPhoto, phase != "submitting", let saved = savedProfile else { return }
            hub.present(LiveQRSheet(
                saved: hub.profile.wechat ? (saved.contactQRURL ?? "") : nil,
                upload: data.stagedPhotos().contactQR,
                done: { removed in stageQR(removed: removed, thenAdd: false) },
                add: { removed in stageQR(removed: removed, thenAdd: true) }
            ), full: false)
            return
        }
        hub.present(WeChatSheet(), full: false)
    }

    /// 完成 (or the add tile) on 探索作品: what was taken out goes with the next 保存.
    private func stagePictures(_ kept: [Int], _ added: [Int], thenAdd: Bool) {
        hub.dismissOverlays()
        guard let data = L15ALive.data, let saved = savedProfile else { return }
        let staged: L15AStagedPhotos = data.stagedPhotos()
        let changed: Bool = kept != ProfileStagedPictures.kept(staged, of: saved) || added.count != staged.workPictures.count
        stage(changed: changed, thenAdd: thenAdd ? .workPicture : nil) {
            await data.stageWorkPictures(shown: saved.workPictureURLs, keeping: kept, uploads: added)
        }
    }

    private func stageQR(removed: Bool, thenAdd: Bool) {
        hub.dismissOverlays()
        guard let data = L15ALive.data else { return }
        stage(changed: removed, thenAdd: thenAdd ? .contactQR : nil) { await data.stageContactQRRemoval() }
    }

    private func stage(changed: Bool, thenAdd kind: L15AMediaKind?, _ write: @escaping @MainActor () async -> L15AWriteResult) {
        guard let data = L15ALive.data, !sendingPhoto, phase != "submitting", changed || kind != nil else { return }
        sendingPhoto = true
        Task { @MainActor in
            if changed {
                let result: L15AWriteResult = await write()
                guard result == .done else {
                    sendingPhoto = false
                    hub.say(L15ALive.copy(result), haptic: .warning)
                    // The saved pictures are others by now: show them.
                    if result == .notSent { reloadTick += 1 }
                    return
                }
                withAnimation(CheinMotion.pop) { showStaged(data.stagedPhotos()) }
                if kind == nil { hub.say(C("点保存后生效", "Tap Save to apply")) }
            }
            // The photo library opens only after the sheet has left the screen.
            if kind != nil { try? await Task.sleep(for: .seconds(0.7)) }
            sendingPhoto = false
            if let kind { livePick(kind) }
        }
    }
    private func prefsSheet() { hub.present(PrefsSheet(), full: false) }

    /// Live: pick from the photo library, or take the avatar with the camera. The avatar goes on to 裁剪; 探索作品 and 联系二维码 upload as picked.
    private func livePick(_ kind: L15AMediaKind, camera: Bool = false) {
        guard let data = L15ALive.data, !sendingPhoto, phase != "submitting" else { return }
        sendingPhoto = true
        Task { @MainActor in
            defer { sendingPhoto = false }
            let result: L15APickResult = camera ? await data.takeAvatarPhoto() : await data.pickPhoto(kind: kind)
            switch result {
            case .picked(let photo):
                if kind == .avatar {
                    L15APhotoCache.picked[photo.id] = photo
                    hub.go("crop", params: ["round": "1", "from": "avatar", "photo": photo.id])
                    return
                }
                hub.say(C("正在上传", "Uploading"), haptic: .light)
                let sent: L15AWriteResult = await data.uploadPhoto(id: photo.id, crop: nil)
                if sent == .done {
                    let staged: L15AStagedPhotos = data.stagedPhotos()
                    withAnimation(CheinMotion.pop) { showStaged(staged) }
                    hub.say(L15APhotoCache.staged)
                } else {
                    hub.say(L15ALive.copy(sent), haptic: .warning)
                }
            case .cancelled:
                break
            case .signedOut:
                hub.say(L15ALive.copy(.signedOut), haptic: .warning)
            case .cameraOff:
                hub.ask(C("去设置里开启相机？", "Turn on camera in Settings?"), confirm: C("打开设置", "Open Settings")) {
                    openSettings()
                }
            case .unavailable:
                hub.say(L15APhotoCache.unavailable, haptic: .warning)
            }
        }
    }

    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        #endif
    }

    private func liveDiscard() {
        guard let data = L15ALive.data else { return }
        guard !sendingPhoto, phase != "submitting" else {
            hub.say(C("正在上传", "Uploading"), haptic: .warning)
            return
        }
        data.discardStagedPhotos()
        withAnimation(CheinMotion.pop) { showStaged(data.stagedPhotos()) }
        hub.say(C("已放弃未保存的图片", "Unsaved photos discarded"), haptic: .light)
    }
}

enum ProfilePrefs {
    static let english = [
        "城市探索": "City exploration",
        "美食寻味": "Food discovery",
        "夜游": "Night tours",
        "摄影": "Photography",
        "历史人文": "History and culture",
        "解谜推理": "Puzzle and deduction",
        "亲子": "Family",
        "户外徒步": "Outdoor hiking",
        "约会": "Date",
        // The server's theme categories (`api/category/list`, type 1) with the words Discover and the publish form use.
        "城市漫步": "City stroll",
        "美食探店": "Food shop hunting",
        "解谜冒险": "Puzzle adventure",
        "摄影打卡": "Photography check-in",
        "亲子同行": "Family outings",
        "艺术展览": "Art exhibitions",
        "城市运动": "City sports",
        "娱乐休闲": "Leisure and entertainment",
        "生活美学": "Lifestyle"
    ]

    /// Several names on one line: 摄影 · 夜游 / Photography · Night tours. A name without an English word stays as sent.
    static func line(_ names: [String]) -> CheinCopy {
        let words: [String] = names.map { english[$0] ?? $0 }
        return C(names.joined(separator: " · "), words.joined(separator: " · "))
    }
}

/// The home city as the server sends it (上海, 上海市), with its English name on the English page.
enum ProfileCityName {
    static let english: [String: String] = [
        "上海": "Shanghai", "北京": "Beijing", "杭州": "Hangzhou", "苏州": "Suzhou", "成都": "Chengdu",
        "广州": "Guangzhou", "深圳": "Shenzhen", "南京": "Nanjing", "武汉": "Wuhan", "西安": "Xi’an",
        "重庆": "Chongqing", "厦门": "Xiamen", "天津": "Tianjin", "长沙": "Changsha", "郑州": "Zhengzhou",
        "青岛": "Qingdao", "昆明": "Kunming", "沈阳": "Shenyang", "济南": "Jinan", "合肥": "Hefei"
    ]

    /// A city without an English name stays as sent.
    static func copy(_ name: String) -> CheinCopy {
        let short: String = name.hasSuffix("市") ? String(name.dropLast()) : name
        return C(name, english[short] ?? name)
    }
}

private struct ProfileEditor<Fields: View>: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var isComplete = true
    var missing: CheinCopy?
    var saving = false
    var form = false
    let onConfirm: () -> Void
    @ViewBuilder let fields: () -> Fields
    @State private var fieldsHeight: CGFloat?

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            AccountSheetHeader(
                title: title,
                isComplete: isComplete,
                missing: missing.map { hub.text($0) } ?? "",
                onConfirm: onConfirm
            )
            .overlay(alignment: .trailing) {
                if saving {
                    AccountSpinner(color: CheinColor.textPrimary, size: CheinRadius.m + 2)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Circle())
                        .padding(.trailing, CheinSpace.side)
                }
            }
            ScrollView {
                fieldStack
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fieldsHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .frame(maxHeight: form ? nil : fieldsHeight)
        }
    }

    private var fieldStack: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            fields()
            CheinCapsuleButton(hub.text(C("完成", "Done")), isLoading: saving) {
                onConfirm()
            }
            .disabled(!isComplete)
            .accessibilityHint(Text(isComplete ? "" : (missing.map { hub.text($0) } ?? "")))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinFormMetrics.dockTop - AccountMetrics.tight)
        }
        .padding(.bottom, CheinHit.minimum)
    }
}

private struct IntroSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var text = ""
    @State private var seeded = false

    var body: some View {
        ProfileEditor(title: C("个人介绍", "Bio"), form: true, onConfirm: {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            hub.profile.intro = value
            hub.dismissOverlays()
            hub.say(value.isEmpty ? C("已清空个人介绍", "Bio cleared") : C("个人介绍已更新", "Bio updated"))
        }) {
            CheinTextField(
                hub.text(C("个人介绍（选填）", "Bio (optional)")),
                text: $text,
                limit: 140,
                multiline: true
            )
            .padding(.horizontal, CheinSpace.side)
        }
        .onAppear {
            guard !seeded else { return }
            seeded = true
            text = hub.profile.intro
        }
        .onChange(of: text) { _, newValue in
            if newValue.count > 140 { text = String(newValue.prefix(140)) }
        }
    }
}

enum ProfileNickProbe {
    case idle, checking, failed
}

private struct NameSheet: View {
    @EnvironmentObject private var hub: AccountHub
    var probe: ProfileNickProbe = .idle
    @State private var text = ""
    @State private var seeded = false
    @State private var batch = 0
    @State private var saving = false
    @State private var more = false
    @State private var checking = false
    @State private var checkFailed = false
    @State private var checkReady = false
    @State private var seededText = ""

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var issue: CheinCopy? {
        guard !trimmed.isEmpty else { return nil }
        // Live: the server decides whether a nickname is taken when 保存 is tapped; only the local rules apply here.
        let current: String = L15ALive.data != nil ? trimmed : hub.profile.name
        return AccountSample.nicknameIssue(text, current: current)
    }

    private var taken: Bool {
        issue == C("这个昵称已被占用，换一个试试", "That nickname is taken. Try another")
    }

    private var suggestions: [String] {
        guard taken || more else { return [] }
        let pool = AccountSample.suggestions(for: text)
        guard !pool.isEmpty else { return [] }
        let start = batch % pool.count
        return (0..<min(3, pool.count)).map { pool[($0 + start) % pool.count] }
    }

    private var hint: CheinCopy {
        if checking { return C("正在检查昵称是否可用…", "Checking the nickname…") }
        if checkFailed { return C("暂时没查到昵称是否可用，可以重试或直接保存", "Couldn't check the nickname — retry or just save") }
        if let issue { return issue }
        if checkReady || (!trimmed.isEmpty && trimmed != hub.profile.name && L15ALive.data == nil) {
            return C("这个昵称可以用", "This nickname is available")
        }
        return C("2–24 个字，可用中英文、数字", "2–24 characters. Chinese, English, and numbers are fine.")
    }

    private var hintIsError: Bool { !checking && !checkFailed && issue != nil }
    private var hintIsReady: Bool { !checking && !checkFailed && issue == nil && (checkReady || (!trimmed.isEmpty && trimmed != hub.profile.name)) }

    var body: some View {
        ProfileEditor(
            title: C("昵称", "Nickname"),
            isComplete: issue == nil && trimmed.count >= 2,
            missing: issue ?? C("昵称至少 2 个字", "Nickname must be at least 2 characters"),
            saving: saving,
            form: true,
            onConfirm: {
                guard !saving, let sheetID = hub.sheet?.id else { return }
                let value = trimmed
                saving = true
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.7))
                    guard hub.sheet?.id == sheetID else { return }
                    saving = false
                    hub.profile.name = value
                    hub.dismissOverlays()
                    hub.say(L15ALive.data != nil ? C("点保存后生效", "Tap Save to apply") : C("昵称已更新", "Nickname updated"))
                }
            }
        ) {
            CheinTextField(
                hub.text(C("昵称", "Nickname")),
                text: $text,
                helper: hintIsError ? nil : hub.text(hint),
                limit: 24,
                error: hintIsError ? hub.text(hint) : nil,
                keyboard: .name,
                submitLabel: .done
            )
            .padding(.horizontal, CheinSpace.side)
            if checkFailed {
                Button(action: startCheck) {
                    Text(hub.text(C("重新检查", "Recheck")))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(AccountPressStyle())
                .padding(.horizontal, CheinSpace.side)
            }
            if !suggestions.isEmpty {
                HStack {
                    Text(hub.text(C("可以用这些昵称", "You can use these nicknames")))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                    Button {
                        more = true
                        withAnimation(CheinMotion.pop) { batch += 1 }
                        hub.pulse(.selection)
                    } label: {
                        Text(hub.text(C("换一批", "Shuffle")))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(AccountPressStyle())
                }
                .padding(.horizontal, CheinSpace.side)
                FlowChips(titles: suggestions) { pick in
                    text = pick
                    hub.pulse(.selection)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .onAppear {
            guard !seeded else { return }
            seeded = true
            let initial = probe == .idle ? hub.profile.name : "夜行城瘾玩家"
            text = initial
            seededText = initial
            if probe == .checking {
                startCheck()
            } else if probe == .failed {
                checkFailed = true
            }
        }
        .onChange(of: text) { _, newValue in
            if newValue.count > 24 {
                text = String(newValue.prefix(24))
                return
            }
            guard seeded, newValue != seededText else { return }
            if checking || checkFailed || checkReady {
                checking = false
                checkFailed = false
                checkReady = false
            }
        }
    }

    private func startCheck() {
        checking = true
        checkFailed = false
        checkReady = false
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard checking else { return }
            checking = false
            checkReady = true
        }
    }
}

private struct ProfileMediaGrid<Tiles: View>: View {
    @ViewBuilder let tiles: () -> Tiles

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AccountMetrics.hair), count: 3), spacing: AccountMetrics.hair) {
            tiles()
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

private struct PicsSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var pics: [String] = []
    @State private var seeded = false

    var body: some View {
        ProfileEditor(title: C("探索作品", "Showcase"), onConfirm: {
            hub.profile.pics = pics
            hub.dismissOverlays()
            hub.say(C("探索作品已更新", "Showcase updated"))
        }) {
            ProfileMediaGrid {
                ForEach(pics.indices, id: \.self) { index in
                    ZStack(alignment: .topTrailing) {
                        // proto .member-tile img: aspect-fill square, 12 pt corners.
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { CheinPicture(pics[index]) }
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        Button {
                            withAnimation(CheinMotion.pop) { _ = pics.remove(at: index) }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                .background(CheinColor.ground.opacity(AccountMetrics.cropScrim), in: Circle())
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(AccountPressStyle())
                        .accessibilityLabel(Text(hub.text(C("删除这张作品图", "Delete this photo"))))
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .transition(.asymmetric(insertion: .scale(scale: 0.98).combined(with: .opacity).combined(with: .offset(y: 8)), removal: .scale(scale: 0.6).combined(with: .opacity)))
                }
                if pics.count < 9 {
                    Button {
                        let next: String = AccountSample.picPool[pics.count % AccountSample.picPool.count]
                        withAnimation(CheinMotion.pop) { pics.append(next) }
                        hub.say(C("已上传 1 张", "1 uploaded"), haptic: .light)
                    } label: {
                        VStack(spacing: AccountMetrics.hair) {
                            Image(systemName: "plus")
                                .font(.chein(.title3, weight: .semibold))
                            Text(hub.text(C("上传路线照片", "Upload route photos")))
                                .font(.chein(.caption))
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
                        // proto .member-tile.add: 1 pt dashed rule at 20 % white.
                        .overlay(CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.textPrimary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    }
                    .buttonStyle(AccountPressStyle())
                }
            }
            Text(hub.text(C("最多 9 张，点 × 删除", "Up to 9. Tap × to delete")))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
        }
        .onAppear {
            guard !seeded else { return }
            seeded = true
            pics = hub.profile.pics
        }
    }
}

/// A square picture of 探索作品 or 联系二维码 with its × (proto .member-tile).
private struct LiveMediaTile<Picture: View>: View {
    @EnvironmentObject private var hub: AccountHub
    let removeLabel: CheinCopy
    let remove: () -> Void
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { picture() }
                .clipShape(CheinRadius.continuous(CheinRadius.s))
            Button {
                withAnimation(CheinMotion.pop) { remove() }
                hub.pulse(.light)
            } label: {
                Image(systemName: "xmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                    .background(CheinColor.ground.opacity(AccountMetrics.cropScrim), in: Circle())
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            .accessibilityLabel(Text(hub.text(removeLabel)))
        }
        .aspectRatio(1, contentMode: .fit)
        .transition(.scale(scale: 0.6).combined(with: .opacity))
    }
}

/// The dashed add tile (proto .member-tile.add).
private struct LiveAddTile: View {
    @EnvironmentObject private var hub: AccountHub
    let systemImage: String
    let title: CheinCopy
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: AccountMetrics.hair) {
                Image(systemName: systemImage)
                    .font(.chein(.title3, weight: .semibold))
                Text(hub.text(title))
                    .font(.chein(.caption))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
            .overlay(CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.textPrimary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        }
        .buttonStyle(AccountPressStyle())
    }
}

/// 探索作品 in the live app: the saved pictures and the uploads waiting, each with ×. 完成 hands the choice back.
private struct LivePicsSheet: View {
    @EnvironmentObject private var hub: AccountHub
    let saved: [String]
    let uploads: [Data]
    let done: ([Int], [Int]) -> Void
    let add: ([Int], [Int]) -> Void
    @State private var kept: [Int]
    @State private var added: [Int]

    init(saved: [String], uploads: [Data], kept: [Int],
         done: @escaping ([Int], [Int]) -> Void, add: @escaping ([Int], [Int]) -> Void) {
        self.saved = saved
        self.uploads = uploads
        self.done = done
        self.add = add
        _kept = State(initialValue: kept)
        _added = State(initialValue: Array(uploads.indices))
    }

    var body: some View {
        ProfileEditor(title: C("探索作品", "Showcase"), onConfirm: { done(kept, added) }) {
            ProfileMediaGrid {
                ForEach(kept, id: \.self) { index in
                    LiveMediaTile(removeLabel: C("删除这张作品图", "Delete this photo"), remove: { kept.removeAll { $0 == index } }) {
                        L15ARemotePicture(path: saved[index])
                    }
                }
                ForEach(added, id: \.self) { index in
                    LiveMediaTile(removeLabel: C("删除这张作品图", "Delete this photo"), remove: { added.removeAll { $0 == index } }) {
                        L15APhotoView(jpeg: uploads[index])
                    }
                }
                if kept.count + added.count < 9 {
                    LiveAddTile(systemImage: "plus", title: C("上传路线照片", "Upload route photos")) { add(kept, added) }
                }
            }
            Text(hub.text(C("最多 9 张，点 × 删除", "Up to 9. Tap × to delete")))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
        }
    }
}

/// 联系二维码 in the live app: the new one waiting for 保存, else the saved one, with ×.
private struct LiveQRSheet: View {
    @EnvironmentObject private var hub: AccountHub
    /// The saved picture's address; nil = none.
    let saved: String?
    let upload: Data?
    let done: (Bool) -> Void
    let add: (Bool) -> Void
    @State private var removed = false

    var body: some View {
        ProfileEditor(title: C("联系二维码", "Contact QR code"), onConfirm: { done(removed) }) {
            ProfileMediaGrid {
                if !removed, saved != nil || upload != nil {
                    LiveMediaTile(removeLabel: C("清除联系二维码", "Remove contact QR code"), remove: { removed = true }) {
                        if let upload {
                            L15APhotoView(jpeg: upload)
                        } else {
                            L15ARemotePicture(path: saved ?? "", symbol: "qrcode")
                        }
                    }
                } else {
                    LiveAddTile(systemImage: "qrcode", title: C("上传联系二维码", "Upload contact QR code")) { add(removed) }
                }
            }
            Text(hub.text(C("仅互相关注的玩家可以看到", "Visible only to players who follow each other")))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
        }
    }
}

private struct WeChatSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var on = false
    @State private var seeded = false

    var body: some View {
        ProfileEditor(title: C("联系二维码", "Contact QR code"), onConfirm: {
            hub.profile.wechat = on
            hub.dismissOverlays()
            hub.say(C("联系二维码已更新", "Contact QR code updated"))
        }) {
            ProfileMediaGrid {
                if on {
                    ZStack(alignment: .topTrailing) {
                        // proto wxTile: the uploaded QR picture in a square .member-tile.
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { CheinPicture(AccountSample.wechatPicture) }
                            .background(CheinColor.secondaryFill)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        Button {
                            // proto delWx: clears the stored QR right away.
                            withAnimation(CheinMotion.pop) { on = false }
                            hub.profile.wechat = false
                            hub.pulse(.light)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                .background(CheinColor.ground.opacity(AccountMetrics.cropScrim), in: Circle())
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(AccountPressStyle())
                        .accessibilityLabel(Text(hub.text(C("清除联系二维码", "Remove contact QR code"))))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.scale.combined(with: .opacity))
                } else {
                    Button {
                        // proto addWx: stores the QR and re-renders the row behind the sheet at once.
                        withAnimation(CheinMotion.pop) { on = true }
                        hub.profile.wechat = true
                        hub.say(C("已上传联系二维码", "Contact QR code uploaded"), haptic: .light)
                    } label: {
                        VStack(spacing: AccountMetrics.tight) {
                            Image(systemName: "qrcode")
                                .font(.chein(.title2))
                            Text(hub.text(C("上传联系二维码", "Upload contact QR code")))
                                .font(.chein(.footnote))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
                        .overlay(CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.textPrimary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    }
                    .buttonStyle(AccountPressStyle())
                }
            }
            Text(hub.text(C("仅互相关注的玩家可以看到", "Visible only to players who follow each other")))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
        }
        .onAppear {
            guard !seeded else { return }
            seeded = true
            on = hub.profile.wechat
        }
    }
}

private struct PrefsSheet: View {
    @EnvironmentObject private var hub: AccountHub
    /// The 编辑资料 form edits its own copy; nil writes the profile directly.
    var target: Binding<[String]>? = nil
    @State private var selected: [String] = []
    @State private var seeded = false
    /// Live: the server's categories. The page reads them after the profile, so they may be missing here.
    @State private var liveOptions: [String] = L15AProfileCache.options
    @State private var optionsFailed = false
    @State private var optionsTick = 0

    /// Live category names when the provider supplied them; otherwise the prototype list.
    private var prefOptions: [String] {
        // Live: only the server's categories (a sample name has no id and would never be saved).
        guard L15ALive.data != nil else { return AccountSample.prefOptions }
        var names = liveOptions
        for name in hub.profile.prefs where !names.contains(name) { names.append(name) }
        return names
    }

    var body: some View {
        ProfileEditor(title: C("路线偏好", "Route preferences"), onConfirm: {
            if let target { target.wrappedValue = selected } else { hub.profile.prefs = selected }
            hub.dismissOverlays()
            // Live, nothing is saved before 保存: the sheet says so instead of 已更新. The form edits its own copy.
            if target == nil {
                hub.say(L15ALive.data != nil ? C("点保存后生效", "Tap Save to apply") : C("路线偏好已更新", "Route preferences updated"))
            }
        }) {
            FlowChips(titles: prefOptions, selected: Set(selected)) { title in
                if selected.contains(title) {
                    selected.removeAll { $0 == title }
                } else if selected.count >= 3 {
                    hub.say(C("最多选 3 个", "Choose up to 3"), haptic: .warning)
                } else {
                    selected.append(title)
                    hub.pulse(.selection)
                }
            }
            if optionsFailed {
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("列表加载失败", "Couldn't load list"),
                    actionTitle: C("重试", "Retry")
                ) { optionsTick += 1 }
            }
            Text(hub.text(C("最多选 3 个，会用于推荐主题", "Choose up to 3. Used to recommend themes")))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
        }
        .onAppear {
            guard !seeded else { return }
            seeded = true
            selected = target?.wrappedValue ?? hub.profile.prefs
        }
        .task(id: optionsTick) {
            guard liveOptions.isEmpty, let data = L15ALive.data else { return }
            optionsFailed = false
            let read: [L15APreference] = await data.preferenceOptions()
            guard !Task.isCancelled else { return }
            L15AProfileCache.remember(read)
            L15AProfileCache.options = read.map { $0.name }
            liveOptions = L15AProfileCache.options
            optionsFailed = read.isEmpty
        }
    }
}

private struct FlowChips: View {
    @EnvironmentObject private var hub: AccountHub
    let titles: [String]
    var selected: Set<String> = []
    let tap: (String) -> Void

    var body: some View {
        WrappingRow(spacing: AccountMetrics.hair, rowSpacing: 0) {
            ForEach(titles, id: \.self) { title in
                let on = selected.contains(title)
                Button { tap(title) } label: {
                    Text(hub.text(C(title, ProfilePrefs.english[title] ?? title)))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: CheinHit.minimum - AccountMetrics.hair)
                        .padding(.horizontal, CheinSpace.side)
                        .background(chipFill(on: on), in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AccountPressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func chipFill(on: Bool) -> Color {
        on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha)
    }
}

private struct ProfileLine: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: CheinCopy
    var detail: CheinCopy?
    var chips: [CheinCopy] = []
    var pictures: [String] = []
    /// What VoiceOver says for `pictures`.
    var picturesSpoken: CheinCopy? = nil
    var trailing: CheinCopy?
    var trailingEmpty: Bool = false
    /// VoiceOver's version of `trailing` when the text is not speakable (a masked number).
    var spokenTrailing: String? = nil
    /// nil: the row only shows its value (no button trait, no chevron).
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button(action: action) { content }
                .buttonStyle(AccountPressStyle())
        } else {
            content
                .accessibilityElement(children: .combine)
        }
    }

    private var content: some View {
            // QA-387: stacked at accessibility sizes.
            AccountRowLayout.line(typeSize, spacing: CheinSpace.side).callAsFunction {
                // `.member-intro`: 13 pt, 4 pt under the title.
                VStack(alignment: .leading, spacing: AccountMetrics.thumbGap) {
                    AccountRowTitle(text: hub.text(title))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                    if let detail {
                        Text(hub.text(detail))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !pictures.isEmpty {
                    // proto .member-thumbs: 30 pt squares, 8 pt corners, 4 pt apart.
                    HStack(spacing: AccountMetrics.thumbGap) {
                        ForEach(Array(pictures.enumerated()), id: \.offset) { _, path in
                            L15ARemotePicture(path: path)
                                .frame(width: AccountMetrics.thumbSide, height: AccountMetrics.thumbSide)
                                .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(picturesSpoken.map { hub.text($0) } ?? ""))
                } else if !chips.isEmpty {
                    chipWrap
                } else if let trailing {
                    Text(hub.text(trailing))
                        .font(.chein(.subhead))
                        .foregroundStyle(trailingEmpty ? CheinColor.textTertiary : CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                        .accessibilityLabel(Text(spokenTrailing ?? hub.text(trailing)))
                }
                if action != nil {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, AccountMetrics.tight)
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, 18)
            .contentShape(Rectangle())
    }

    private var chipWrap: some View {
        ViewThatFits(in: .horizontal) {
            chipRow
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: AccountMetrics.thumbGap) {
                ForEach(chips.indices, id: \.self) { index in
                    chipLabel(chips[index])
                }
            }
        }
    }

    private var chipRow: some View {
        HStack(spacing: AccountMetrics.thumbGap) {
            ForEach(chips.indices, id: \.self) { index in
                chipLabel(chips[index])
            }
        }
    }

    private func chipLabel(_ chip: CheinCopy) -> some View {
        Text(hub.text(chip))
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, AccountMetrics.hair)
            .padding(.vertical, AccountMetrics.ring)
            .background(CheinColor.secondaryFill, in: Capsule())
    }
}


// MARK: - 编辑资料 · kit form (proto zzzzz-forms-1219g/10-forms.js W('profile-edit'))

/// 昵称 · 个人介绍 · 路线偏好 · 常驻城市 on the form kit, 保存 docked. Pushed from the profile rows
/// (`params["from"] == "profile"`, seeded from the profile) or opened straight on a kit state. The page's older
/// states map onto the kit: editing → f-focused, submitting / nick-checking → f-loading, nick-error / save-taken → f-error.
struct ProfileKitForm: View {
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var presence = AccountPagePresence()
    @StateObject private var checker = NicknameChecker()
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    let params: [String: String]
    @State private var nick = ""
    @State private var bio = ""
    @State private var prefs: [String] = []
    @State private var city = ""
    /// The saved nickname (a taken check never flags the player's own name).
    @State private var original = ""
    /// The nickname the server (or the sample list) refused; the error clears as soon as the text changes.
    @State private var takenName: String?
    /// Why the server refused `takenName`.
    @State private var refusal = ProfileKitForm.takenCopy
    @State private var nickCap = 16
    @State private var bioCap = 60
    @State private var busy: Bool
    @State private var seeded = false
    @State private var citySheet = false
    @FocusState private var nickFocus: Bool
    @FocusState private var bioFocus: Bool

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _busy = State(initialValue: state == "f-loading")
    }

    static func kitState(_ state: String) -> String? {
        switch state {
        case "f-empty", "f-focused", "f-filled", "f-error", "f-loading": return state
        case "editing": return "f-focused"
        case "submitting", "nick-checking": return "f-loading"
        case "nick-error", "save-taken": return "f-error"
        default: return nil
        }
    }

    static let takenCopy = C("这个昵称已被使用", "That nickname is already taken")

    static let cities: [(zh: String, en: String, code: String)] = [
        ("上海", "Shanghai", "沪"), ("北京", "Beijing", "京"), ("杭州", "Hangzhou", "浙"), ("苏州", "Suzhou", "苏"),
        ("成都", "Chengdu", "川"), ("广州", "Guangzhou", "粤"), ("深圳", "Shenzhen", "粤"), ("南京", "Nanjing", "苏"),
        ("武汉", "Wuhan", "鄂"), ("西安", "Xi’an", "陕"), ("重庆", "Chongqing", "渝"), ("厦门", "Xiamen", "闽")
    ]

    /// Prototype values only outside the live app and only when the page was opened on a kit state directly.
    private var fixture: Bool {
        L15ALive.data == nil && params["from"] == nil && CheinData.showsSample("profile-edit")
    }

    private var trimmed: String { nick.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var nickError: CheinCopy? {
        if let takenName, takenName == trimmed { return refusal }
        guard !trimmed.isEmpty else { return nil }
        if usesRefusedSigns {
            return C("昵称只能用文字、数字和 _ # - . · 空格", "Nicknames can only use letters, numbers, _ # - . · and spaces")
        }
        switch checked {
        case .taken: return Self.takenCopy
        case .invalid: return L15ALive.copy(.nameRefused(taken: false, message: nil))
        case .idle, .checking, .available, .failed: break
        }
        // Live: the server's check above, and its last word when 保存 is tapped.
        if L15ALive.data == nil, AccountSample.takenNicknames.contains(trimmed), trimmed != original { return Self.takenCopy }
        return nil
    }

    private var usesRefusedSigns: Bool {
        trimmed.contains(where: { "<>{}\\".contains($0) })
    }

    /// What the server said about the name in the field.
    private var checked: NicknameChecker.State {
        checker.name == trimmed ? checker.state : .idle
    }

    private var nicknameReads: NicknameChecker.Reads? {
        guard let data = L15ALive.data, data.checksNicknames else { return nil }
        return NicknameChecker.Reads(
            check: { await data.checkNickname($0) },
            suggest: { await data.nicknameSuggestions(for: $0, after: $1) }
        )
    }

    private func checkNickname() {
        let asks: Bool = trimmed != original && trimmed.count >= 2 && trimmed.count <= nickCap && !usesRefusedSigns
        checker.typed(trimmed, reads: asks ? nicknameReads : nil)
    }

    /// No server rule stands behind the HTML's 30 天内可修改 3 次: live leaves it out.
    private var nickHelp: String? {
        guard L15ALive.data != nil else { return hub.text(C("30 天内可修改 3 次", "You can change it 3 times in 30 days")) }
        switch checked {
        case .checking: return hub.text(C("正在检查昵称是否可用…", "Checking the nickname…"))
        case .available: return hub.text(C("这个昵称可以用", "This nickname is available"))
        case .failed: return hub.text(C("暂时没查到昵称是否可用，可以重试或直接保存", "Couldn't check the nickname — retry or just save"))
        case .idle, .taken, .invalid: return nil
        }
    }

    private var ready: Bool {
        trimmed.count >= 2 && trimmed.count <= nickCap && nickError == nil && bio.count <= bioCap
    }

    var body: some View {
        AccountScreen {
            AccountNav()
                .padding(.vertical, -(CheinSpace.rowHeight - CheinHit.minimum) / 2)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    AccountLargeTitle(title: C("编辑资料", "Edit profile"), subtitle: C("其他玩家在你的主页看到", "Other players see this on your profile"))
                    VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                        fields
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.interactively)
            .cheinFormDock {
                CheinCapsuleButton(hub.text(C("保存", "Save")), isLoading: busy) { save() }
                    .disabled(!ready && !busy)
            }
        }
        .onAppear(perform: seed)
        .onAppear { presence.appeared() }
        .onDisappear { presence.left() }
        .onDisappear { checker.stop() }
        .onChange(of: trimmed) { _, _ in checkNickname() }
        .task { await liveLoad() }
        .cheinSheet(isPresented: $citySheet, kind: .tall) {
            CheinSearchSheet(
                title: hub.text(C("常驻城市", "Home city")),
                options: Self.cities.map { CheinPickerOption(id: $0.zh, title: hub.text(C($0.zh, $0.en)), code: $0.code) },
                selectedID: city.isEmpty ? nil : city
            ) { option in
                city = option.id
                citySheet = false
            }
        }
    }

    @ViewBuilder private var fields: some View {
        CheinTextField(
            hub.text(C("昵称", "Nickname")),
            text: $nick,
            helper: nickHelp,
            limit: nickCap,
            rule: CheinFieldRule(minLength: 2, maxLength: nickCap),
            error: nickError.map(hub.text),
            keyboard: .name,
            focus: $nickFocus,
            onSubmit: { bioFocus = true }
        )
        if checked == .failed {
            Button { checker.recheck(reads: nicknameReads) } label: {
                Text(hub.text(C("重新检查", "Recheck")))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
        } else if checked == .taken, !checker.suggestions.isEmpty {
            nicknameSuggestions
        }
        CheinTextField(
            hub.text(C("个人介绍（选填）", "Bio (optional)")),
            text: $bio,
            limit: bioCap,
            rule: CheinFieldRule(required: false, maxLength: bioCap),
            multiline: true,
            focus: $bioFocus
        )
        CheinPickerField(hub.text(C("路线偏好", "Route preferences")), value: prefsText) {
            nickFocus = false
            bioFocus = false
            hub.present(PrefsSheet(target: $prefs), full: false)
        }
        // `saveProfile(name:intro:preferenceIDs:)` has no home-city field yet, so the live app hides it rather than
        // accept a value it would drop. The sample path (previews / CheinHost) keeps the prototype form.
        if L15ALive.data == nil {
            CheinPickerField(hub.text(C("常驻城市", "Home city")), value: cityText) {
                nickFocus = false
                bioFocus = false
                citySheet = true
            }
        }
    }

    /// proto account.js M.inp.nick: a taken name brings free ones; 换一批 asks for others.
    private var nicknameSuggestions: some View {
        VStack(alignment: .leading, spacing: 0) {
            AccountRowLayout.line(typeSize, spacing: CheinSpace.side).callAsFunction {
                Text(hub.text(C("可以用这些昵称", "You can use these nicknames")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    hub.pulse(.selection)
                    Task { @MainActor in
                        if await checker.more(reads: nicknameReads) { return }
                        hub.say(C("加载失败，请稍后重试", "Couldn't load. Try again in a moment"), haptic: .warning)
                    }
                } label: {
                    Text(hub.text(C("换一批", "Shuffle")))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AccountPressStyle())
                .disabled(checker.suggesting)
                .opacity(checker.suggesting ? 0.38 : 1)
            }
            FlowChips(titles: checker.suggestions) { pick in
                // The server's names may be longer than the counter; one it offers is never cut.
                nickCap = max(nickCap, pick.count)
                checker.picked(pick)
                nick = pick
                hub.pulse(.selection)
            }
            .padding(.horizontal, -CheinSpace.side)
        }
    }

    private var prefsText: String? {
        guard !prefs.isEmpty else { return nil }
        return prefs.map { hub.text(C($0, ProfilePrefs.english[$0] ?? $0)) }.joined(separator: hub.lang == .en ? ", " : "、")
    }

    private var cityText: String? {
        guard !city.isEmpty else { return nil }
        let en = Self.cities.first { $0.zh == city }?.en ?? city
        return hub.text(C(city, en))
    }

    private func seed() {
        guard !seeded else { return }
        seeded = true
        if fixture {
            let filled = state != "f-empty" && state != "f-focused"
            nick = state == "f-error" || state == "f-focused" ? "城瘾" : (filled ? "城瘾玩家" : "")
            bio = filled ? "周末在老城厢走路的人" : ""
            prefs = filled ? ["城市探索"] : []
            city = filled ? "上海" : ""
            original = filled && state != "f-error" ? nick : ""
            if state == "f-error" { takenName = nick }
        } else {
            fill(name: hub.profile.name, intro: hub.profile.intro, prefs: hub.profile.prefs)
            city = hub.profile.city
            if params["taken"] == "1" || state == "f-error" { takenName = trimmed }
        }
        guard state == "f-focused" || params["focus"] != nil else { return }
        let bioFirst = params["focus"] == "bio"
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.35))
            if bioFirst { bioFocus = true } else { nickFocus = true }
        }
    }

    private func fill(name: String, intro: String, prefs picked: [String]) {
        nick = name
        bio = intro
        prefs = picked
        original = name
        // A longer saved value is never cut by the counter.
        let caps = Self.caps(live: L15ALive.data != nil)
        nickCap = max(caps.nick, name.count)
        bioCap = max(caps.bio, intro.count)
    }

    /// Live: 24 and 140, as the mini-program and the server take them. The HTML's counters (16, 60) stay on the samples.
    nonisolated static func caps(live: Bool) -> (nick: Int, bio: Int) {
        live ? (nick: 24, bio: 140) : (nick: 16, bio: 60)
    }

    /// Opened straight (not from the profile rows) in the live app: read the profile to edit.
    @MainActor private func liveLoad() async {
        guard params["from"] == nil, let data = L15ALive.data, data.isSignedIn else { return }
        let result: CheinLoad<L15AEditableProfile> = await data.editableProfile()
        guard !Task.isCancelled, case .loaded(let value) = result else { return }
        fill(name: value.name, intro: value.intro, prefs: value.preferences.map { $0.name })
        L15AProfileCache.remember(value.preferences)
        L15AProfileCache.savedPrefs = prefs
    }

    private func save() {
        guard ready, !busy else { return }
        nickFocus = false
        bioFocus = false
        busy = true
        let name = trimmed
        let intro = bio.trimmingCharacters(in: .whitespacesAndNewlines)
        let picked = prefs
        let home = city
        Task { @MainActor in
            if let data = L15ALive.data {
                let ids: [Int]? = L15AProfileCache.ids(for: picked)
                let staged: L15AStagedPhotos = data.stagedPhotos()
                let result: L15AWriteResult = await data.saveProfile(name: name, intro: intro, preferenceIDs: ids)
                busy = false
                switch result {
                case .done:
                    if ids != nil { L15AProfileCache.savedPrefs = picked }
                    if staged.avatar != nil { hub.profile.avatarReview = true }
                    if staged.contactQR != nil { hub.profile.wechat = true }
                    // Saved, so no longer an unsaved photo; the profile page reads the new address on the way back.
                    hub.profile.stagedAvatar = nil
                    hub.profile.stagedWorkCount = 0
                    hub.profile.stagedQR = false
                    commit(name: name, intro: intro, prefs: picked, city: home)
                case .nameRefused(let taken, _) where presence.onScreen:
                    refuse(name, because: taken ? Self.takenCopy : L15ALive.copy(result))
                case .rejected(let message) where presence.onScreen && Self.isTaken(message):
                    refuse(name, because: Self.takenCopy)
                default:
                    hub.say(L15ALive.saveCopy(result, before: staged, after: data.stagedPhotos()), haptic: .warning)
                }
                return
            }
            try? await Task.sleep(for: .seconds(AccountMetrics.settle))
            busy = false
            if AccountSample.takenNicknames.contains(name), name != original {
                takenName = name
                hub.pulse(.error)
                return
            }
            commit(name: name, intro: intro, prefs: picked, city: home)
        }
    }

    /// The reason stays under 昵称 until the text changes.
    private func refuse(_ name: String, because reason: CheinCopy) {
        refusal = reason
        takenName = name
        if reason == Self.takenCopy { checker.refused(name, reads: nicknameReads) }
        hub.pulse(.error)
    }

    private func commit(name: String, intro: String, prefs picked: [String], city home: String) {
        hub.profile.name = name
        hub.profile.intro = intro
        hub.profile.prefs = picked
        hub.profile.city = home
        original = name
        hub.say(C("已保存", "Saved"))
        if presence.onScreen, !hub.stack.isEmpty { hub.back(haptic: false) }
    }

    /// A refusal whose message says that the nickname is taken (a server without `NICKNAME_TAKEN`). A message that only
    /// names the nickname, such as one about its words, is another reason and is shown as it is.
    nonisolated static func isTaken(_ message: String?) -> Bool {
        guard let message = message?.lowercased() else { return false }
        return ["占用", "已被使用", "已存在", "taken"].contains { message.contains($0) }
    }
}
