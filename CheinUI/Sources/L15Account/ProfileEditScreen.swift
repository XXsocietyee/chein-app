import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct ProfileEditScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    @State private var phase: String
    @State private var prepared = false
    /// Live provider failure text for the 资料没有保存 banner (nil = prototype copy).
    @State private var liveFailure: CheinCopy?
    @State private var reloadTick = 0
    private let avatarSize: CGFloat = 111 // .member-ava and its loading placeholder

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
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
                        .modifier(ProfileStatusFrame())
                        .padding(.top, 20)
                    } else if phase == "loading" {
                        VStack(spacing: AccountMetrics.tight) {
                            Circle().fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha)).frame(width: avatarSize, height: avatarSize)
                            ForEach(0..<5, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                                    .fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha))
                                    .frame(height: CheinSpace.cta)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            Text(hub.text(C("正在读取个人资料", "Loading profile")))
                                .font(.chein(.footnote))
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
                        .modifier(ProfileStatusFrame())
                    } else if phase == "offline" {
                        AccountStatus(
                            systemImage: "wifi.slash",
                            title: C("网络没连上", "Not connected to the network"),
                            detail: C("检查网络连接后重试", "Check your network connection and retry"),
                            actionTitle: C("重新加载", "Reload")
                        ) {
                            if L15ALive.data != nil { reloadTick += 1 } else { phase = "normal" }
                        }
                        .modifier(ProfileStatusFrame())
                    } else if showsForm {
                        form
                    }
                }
                .padding(.top, showsSave ? 0 : CheinHit.minimum)
                .ignoresSafeArea(edges: showsSave ? .top : [])
                AccountNav(trailing: AnyView(AccountIconButton(systemImage: "ellipsis", label: C("更多", "More"), action: more)), hero: true)
                    .padding(.horizontal, AccountMetrics.thumbGap)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                // .amb > i.img uses the same image behind every profile state.
                CheinPicture(shown.hero)
                    .padding(-80)
                    .blur(radius: 46)
                    .saturation(1.35)
                    .overlay(CheinColor.primaryText.opacity(0.28))
                    .opacity(0.9)
                    .overlay {
                        LinearGradient(stops: [
                            .init(color: CheinColor.ground.opacity(0.15), location: 0),
                            .init(color: CheinColor.ground.opacity(0.45), location: 0.38),
                            .init(color: CheinColor.ground, location: 0.78)
                        ], startPoint: .top, endPoint: .bottom)
                    }
                    .clipped()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottom) {
                if showsSave {
                    CheinButton(
                        hub.text(phase == "submitting" ? C("保存中…", "Saving…") : C("保存", "Save")),
                        enabled: phase != "submitting"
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
            profile.pics = value.workPictureURLs
            profile.wechat = value.hasContactQR
            profile.prefs = value.preferences.map { $0.name }
            profile.avatar = value.avatarURL ?? AccountProfile.empty.avatar
            profile.avatarReview = false
            profile.uploading = false
            let staged: L15AStagedPhotos = data.stagedPhotos()
            profile.stagedAvatar = staged.avatar
            profile.stagedWorkCount = staged.workPictures.count
            profile.stagedQR = staged.contactQR != nil
            hub.profile = profile
            L15AProfileCache.remember(value.preferences)
            L15AProfileCache.savedPrefs = profile.prefs
            phase = "normal"
            let options: [L15APreference] = await data.preferenceOptions()
            L15AProfileCache.remember(options)
            if !options.isEmpty { L15AProfileCache.options = options.map { $0.name } }
        case .loading:
            phase = "loading"
        case .empty, .failed:
            phase = "error"
        }
    }

    @MainActor private func liveSave() async {
        guard let data = L15ALive.data else { return }
        liveFailure = nil
        let ids: [Int]? = L15AProfileCache.ids(for: hub.profile.prefs)
        let hadAvatar: Bool = hub.profile.stagedAvatar != nil
        let hadQR: Bool = hub.profile.stagedQR
        let result: L15AWriteResult = await data.saveProfile(name: hub.profile.name, intro: hub.profile.intro, preferenceIDs: ids)
        guard phase == "submitting" else { return }
        if result == .done {
            if ids != nil { L15AProfileCache.savedPrefs = hub.profile.prefs }
            // Saved uploads: the new avatar goes to review (others keep seeing the old one), the staged counts clear.
            if hadAvatar { hub.profile.avatarReview = true }
            if hadQR { hub.profile.wechat = true }
            hub.profile.stagedWorkCount = 0
            hub.profile.stagedQR = false
            withAnimation(CheinMotion.pop) { phase = "success" }
            hub.pulse(.success)
        } else {
            liveFailure = L15ALive.copy(result)
            withAnimation(CheinMotion.pop) { phase = "failed" }
            hub.pulse(.warning)
        }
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
                ProfileLine(title: C("昵称", "Nickname"), trailing: nameValue, trailingEmpty: shown.name.isEmpty, action: { nameSheet() })
                ProfileLine(
                    title: C("个人介绍", "Bio"),
                    detail: shown.intro.isEmpty ? nil : C(shown.intro, shown.intro),
                    trailing: shown.intro.isEmpty ? C("未填写", "Not set") : nil,
                    trailingEmpty: shown.intro.isEmpty,
                    action: intro
                )
            }
            profileGroup(1) {
                ProfileLine(title: C("手机号", "Phone number"), trailing: phoneValue, trailingEmpty: shown.phone.isEmpty, action: phoneSheet)
            }
            profileGroup(2) {
                ProfileLine(title: C("探索作品", "Showcase"), pictures: Array(shown.pics.prefix(3)), trailing: picsTrailing, trailingEmpty: shown.pics.isEmpty && shown.stagedWorkCount == 0, action: picsSheet)
                ProfileLine(title: C("联系二维码", "Contact QR code"), pictures: shown.wechat && L15ALive.data == nil ? [AccountSample.wechatPicture] : [], trailing: wechatTrailing, trailingEmpty: !shown.wechat && !shown.stagedQR, action: wechatSheet)
                ProfileLine(title: C("路线偏好", "Route preferences"), chips: prefChips, trailing: shown.prefs.isEmpty ? C("未填写", "Not set") : nil, trailingEmpty: shown.prefs.isEmpty, action: prefsSheet)
            }
            // proto: the save status sits in a .pad block under the last group, above the sticky 保存.
            if phase == "submitting" {
                AccountBanner(tone: .info, text: C("正在保存资料 · 请勿离开本页", "Saving profile · Don't leave this page"), busy: true)
            } else if phase == "success" {
                AccountBanner(tone: .success, text: C("资料已保存", "Info saved"))
            } else if phase == "failed" {
                AccountBanner(
                    tone: .failure,
                    text: C("资料没有保存", "Profile not saved"),
                    detail: liveFailure ?? C("网络没连上，请检查后重试", "No connection, check your network and retry"),
                    actionTitle: C("重试保存", "Retry saving")
                ) {
                    withAnimation(CheinMotion.glass) { phase = "submitting" }
                    hub.pulse(.light)
                }
            } else if phase == "save-taken" {
                AccountBanner(
                    tone: .failure,
                    text: C("资料没有保存", "Profile not saved"),
                    detail: C("昵称已被占用，请换一个", "That nickname is taken, please choose another"),
                    actionTitle: C("改昵称", "Change nickname")
                ) {
                    nameSheet()
                }
            }
        }
        .padding(.bottom, 90) // prototype clearance above sticky Save
        .animation(CheinMotion.pop, value: phase)
        .animation(CheinMotion.pop, value: hub.profile.avatarReview)
    }

    // The page inserts a 14 pt spacer in addition to the shared group margin.
    private func profileGroup<Rows: View>(_ index: Int, @ViewBuilder rows: () -> Rows) -> some View {
        let group = VStack(spacing: 0, content: rows)
        return AccountGroup(rise: index) {
            group.padding(.vertical, AccountMetrics.stackGap)
        }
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
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hub.text(C("头像已更新，图片安全复核中；未通过会被撤下", "Avatar updated and under image safety review; it will be removed if it fails")))
                        Text(hub.text(C("头像未通过图片安全复核，正在撤下，请换一张", "Avatar failed the image safety review and is being removed — please choose another")))
                    }
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinRadius.s)
                    .background(CheinColor.destructive.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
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
                // zz-opt: 更换背景 is a full-width 44 pt row with 12 pt corners.
                Button(action: backgroundSheet) {
                    Label(hub.text(C("更换背景", "Change background")), systemImage: "photo")
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill.opacity(AccountMetrics.ruleAlpha), in: CheinRadius.continuous(CheinRadius.s))
                }
                .buttonStyle(AccountPressStyle())
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 14)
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

    private var prefChips: [CheinCopy] {
        shown.prefs.map { C($0, ProfilePrefs.english[$0] ?? $0) }
    }

    private func more() {
        if L15ALive.data != nil {
            hub.choose(nil, [
                AccountAction(title: C("预览我的公开主页", "Preview my public profile")) { hub.go("user-profile", params: ["self": "1"]) },
                AccountAction(title: C("参与人信息", "Attendee info")) { hub.go("address-list") }
            ])
            return
        }
        hub.choose(nil, [
            AccountAction(title: C("预览我的公开主页", "Preview my public profile")) { hub.go("user-profile", params: ["self": "1"]) },
            AccountAction(title: C("参与人信息", "Attendee info")) { hub.go("address-list") },
            AccountAction(title: C("复制我的城瘾号", "Copy my Chein ID")) {
                hub.say(C("已复制城瘾号 CY208816", "Copied Chein ID CY208816"))
            }
        ])
    }

    private func avatarSheet() {
        if L15ALive.data != nil {
            // Live: the system photo library → 裁剪 → upload, saved with 保存 (old editor: ProfileAvatarDraftSection).
            var items: [AccountAction] = [
                AccountAction(title: C("从相册选择", "Choose from Photos")) { livePick(.avatar) }
            ]
            if hub.profile.stagedAvatar != nil || hub.profile.stagedWorkCount > 0 || hub.profile.stagedQR {
                items.append(AccountAction(title: C("放弃未保存的图片", "Discard unsaved photos"), destructive: true) { liveDiscard() })
            }
            hub.choose(C("修改头像", "Change avatar"), items)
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

    private func phoneSheet() {
        if L15ALive.data != nil {
            hub.say(L15AProfileCache.notHere, haptic: .warning)
            return
        }
        if shown.phone.isEmpty {
            hub.choose(C("手机号", "Phone number"), [
                AccountAction(title: C("使用微信绑定的手机号", "Use the phone number linked to WeChat")) {
                    hub.profile.phone = AccountSample.devicePhone
                    hub.say(C("已绑定手机号", "Phone number linked"))
                },
                AccountAction(title: C("输入其他手机号", "Enter another phone number")) { hub.go("login") }
            ])
        } else {
            hub.choose(C("手机号", "Phone number"), [
                AccountAction(title: C("更换手机号", "Change phone number")) { hub.go("login") },
                AccountAction(title: C("解除绑定", "Unlink"), destructive: true) {
                    hub.ask(
                        C("解除绑定手机号？", "Unlink phone number?"),
                        message: C("解绑后将无法通过短信验证注销账号", "After unlinking, you can't cancel your account with SMS verification"),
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

    private func intro() { hub.present(IntroSheet(), form: true) }
    private func nameSheet(probe: ProfileNickProbe = .idle) { hub.present(NameSheet(probe: probe), form: true) }
    private func picsSheet() {
        if L15ALive.data != nil {
            guard hub.profile.pics.count + hub.profile.stagedWorkCount < 9 else {
                hub.say(C("最多 9 张", "Up to 9"), haptic: .warning)
                return
            }
            hub.choose(C("探索作品", "Showcase"), [
                AccountAction(title: C("上传路线照片", "Upload route photos")) { livePick(.workPicture) }
            ])
            return
        }
        hub.present(PicsSheet(), full: false)
    }
    private func wechatSheet() {
        if L15ALive.data != nil {
            guard !hub.profile.stagedQR else {
                hub.say(L15APhotoCache.staged, haptic: .light)
                return
            }
            hub.choose(C("联系二维码", "Contact QR code"), [
                AccountAction(title: hub.profile.wechat ? C("更换联系二维码", "Replace contact QR code") : C("上传联系二维码", "Upload contact QR code")) {
                    livePick(.contactQR)
                }
            ])
            return
        }
        hub.present(WeChatSheet(), full: false)
    }
    private func prefsSheet() { hub.present(PrefsSheet(), full: false) }

    /// Live: pick from the photo library. The avatar goes on to 裁剪; 探索作品 and 联系二维码 upload as picked.
    private func livePick(_ kind: L15AMediaKind) {
        guard let data = L15ALive.data else { return }
        Task { @MainActor in
            let result: L15APickResult = await data.pickPhoto(kind: kind)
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
                    withAnimation(CheinMotion.pop) {
                        hub.profile.stagedWorkCount = staged.workPictures.count
                        hub.profile.stagedQR = staged.contactQR != nil
                    }
                    hub.say(L15APhotoCache.staged)
                } else {
                    hub.say(L15ALive.copy(sent), haptic: .warning)
                }
            case .cancelled:
                break
            case .signedOut:
                hub.say(L15ALive.copy(.signedOut), haptic: .warning)
            case .unavailable:
                hub.say(L15APhotoCache.unavailable, haptic: .warning)
            }
        }
    }

    private func liveDiscard() {
        guard let data = L15ALive.data else { return }
        data.discardStagedPhotos()
        withAnimation(CheinMotion.pop) {
            hub.profile.stagedAvatar = nil
            hub.profile.stagedWorkCount = 0
            hub.profile.stagedQR = false
        }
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
        "约会": "Date"
    ]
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
            CheinButton(hub.text(C("完成", "Done")), enabled: !saving) {
                if !isComplete, let missing {
                    hub.say(missing, haptic: .warning)
                } else {
                    onConfirm()
                }
            }
            .padding(.horizontal, CheinSpace.side)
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
            TextField(hub.text(C("介绍一下你自己", "Introduce yourself")), text: $text, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(4...8)
                .frame(minHeight: CheinSpace.fieldHeight * 2)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            Text("\(text.count)/140")
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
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
        issue == C("这个昵称已被占用，换一个试试", "That nickname is taken, try another")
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
            TextField(hub.text(C("请输入昵称", "Enter a nickname")), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background((issue == nil ? CheinColor.surface : CheinColor.destructive.opacity(AccountMetrics.dim)), in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            Text(hub.text(hint))
                .font(.chein(.footnote))
                .foregroundStyle(hintIsError ? CheinColor.destructive : (hintIsReady ? CheinColor.success : CheinColor.textTertiary))
                .fixedSize(horizontal: false, vertical: true)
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
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AccountMetrics.tight), count: 3), spacing: AccountMetrics.tight) {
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
            hub.say(C("探索作品已更新", "Exploration work updated"))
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
                        .accessibilityLabel(Text(hub.text(C("删除这张作品图", "Delete this work image"))))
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
                .font(.chein(.footnote))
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
                .font(.chein(.footnote))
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
    @State private var selected: [String] = []
    @State private var seeded = false

    /// Live category names when the provider supplied them; otherwise the prototype list.
    private var prefOptions: [String] {
        guard L15ALive.data != nil, !L15AProfileCache.options.isEmpty else { return AccountSample.prefOptions }
        var names = L15AProfileCache.options
        for name in hub.profile.prefs where !names.contains(name) { names.append(name) }
        return names
    }

    var body: some View {
        ProfileEditor(title: C("路线偏好", "Route preferences"), onConfirm: {
            hub.profile.prefs = selected
            hub.dismissOverlays()
            hub.say(C("路线偏好已更新", "Route preferences updated"))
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
            Text(hub.text(C("最多选 3 个，会用于推荐主题", "Choose up to 3. Used to recommend themes")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
        }
        .onAppear {
            guard !seeded else { return }
            seeded = true
            selected = hub.profile.prefs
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
                        .font(.chein(.footnote, weight: .semibold))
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
        on ? CheinColor.primaryFill : CheinColor.secondaryFill
    }
}

private struct ProfileLine: View {
    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var detail: CheinCopy?
    var chips: [CheinCopy] = []
    var pictures: [String] = []
    var trailing: CheinCopy?
    var trailingEmpty: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                    Text(hub.text(title))
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    if let detail {
                        Text(hub.text(detail))
                            .font(.chein(.subhead))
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
                } else if !chips.isEmpty {
                    chipWrap
                } else if let trailing {
                    Text(hub.text(trailing))
                        .font(.chein(.subhead))
                        .foregroundStyle(trailingEmpty ? CheinColor.textTertiary : CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.trailing)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.vertical, AccountMetrics.tight)
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
    }

    private var chipWrap: some View {
        ViewThatFits(in: .horizontal) {
            chipRow
            VStack(alignment: .trailing, spacing: AccountMetrics.hair) {
                ForEach(chips.indices, id: \.self) { index in
                    chipLabel(chips[index])
                }
            }
        }
    }

    private var chipRow: some View {
        HStack(spacing: AccountMetrics.hair) {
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

private struct ProfileStatusFrame: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.top, -14)
            .padding(.bottom, CheinSpace.side)
            .padding(.horizontal, AccountMetrics.stackGap)
            .overlay(CheinRadius.continuous(CheinRadius.card)
                .strokeBorder(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha), lineWidth: 0.5)
                .allowsHitTesting(false))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.l)
    }
}
