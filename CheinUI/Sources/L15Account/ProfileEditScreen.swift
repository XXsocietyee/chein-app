import CheinDesign
import SwiftUI

struct ProfileEditScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    @State private var phase: String
    @State private var prepared = false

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
                            title: C("登录后查看", "Log in to view"),
                            detail: C("登录后编辑头像、昵称和路线偏好", "Log in to edit your avatar, nickname, and route preferences"),
                            actionTitle: C("登录", "Sign in")
                        ) { hub.go("login") }
                    } else if phase == "loading" {
                        VStack(spacing: AccountMetrics.tight) {
                            Circle().fill(CheinColor.surface).frame(width: AccountMetrics.profilePhoto, height: AccountMetrics.profilePhoto)
                            AccountSkeleton()
                            Text(hub.text(C("正在读取个人资料", "Loading profile")))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.top, CheinSpace.sectionTop)
                    } else if phase == "error" {
                        AccountStatus(
                            systemImage: "exclamationmark.triangle",
                            title: C("个人资料没有加载出来", "Profile didn't load"),
                            detail: C("网络开小差了，你的资料没有丢失", "Network hiccup; your info isn’t lost"),
                            actionTitle: C("重新加载", "Reload")
                        ) { phase = "normal" }
                    } else {
                        form
                    }
                }
                AccountNav(trailing: AnyView(AccountIconButton(systemImage: "ellipsis", label: C("更多", "More"), action: more)))
            }
            if showsSave {
                AccountPrimaryBar(
                    title: phase == "submitting" ? C("保存中…", "Saving…") : C("保存", "Save"),
                    enabled: phase != "submitting"
                ) { phase = "submitting" }
            }
        }
        .task(id: phase) {
            guard phase == "submitting" else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            guard phase == "submitting" else { return }
            phase = "success"
            hub.say(C("资料已保存", "Info saved"))
        }
        .onAppear {
            guard !prepared else { return }
            prepared = true
            if state == "empty" { hub.profile = .empty }
            if state == "editing" { intro() }
        }
    }

    private var showsSave: Bool {
        !["signed-out", "loading", "error"].contains(phase)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            hero
            if phase == "submitting" {
                AccountBanner(tone: .info, text: C("正在保存资料 · 请勿离开本页", "Saving profile · Don't leave this page"))
            } else if phase == "success" {
                AccountBanner(tone: .success, text: C("资料已保存", "Info saved"))
            } else if phase == "failed" {
                AccountBanner(tone: .failure, text: C("资料没有保存：网络超时", "Info not saved: network timed out"), actionTitle: C("重试保存", "Retry saving")) {
                    phase = "submitting"
                }
            }
            AccountGroup {
                AccountRow(title: C("昵称", "Nickname"), value: nameValue, action: nameSheet)
                AccountRow(title: C("个人介绍", "Bio"), subtitle: introValue, showsChevron: true, action: intro)
            }
            AccountGroup {
                AccountRow(title: C("手机号", "Phone number"), value: phoneValue, action: phoneSheet)
            }
            AccountGroup {
                AccountRow(title: C("探索作品", "Showcase"), value: picsValue, action: picsSheet)
                AccountRow(title: C("联系二维码", "Contact QR code"), value: hub.profile.wechat ? C("已上传", "Uploaded") : C("未填写", "Not set"), action: wechatSheet)
                AccountRow(title: C("路线偏好", "Route preferences"), value: prefsValue, action: prefsSheet)
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var hero: some View {
        VStack(spacing: AccountMetrics.tight) {
            ZStack {
                CheinColor.surface
                CheinColor.accent.opacity(AccountMetrics.dim)
            }
            .frame(height: AccountMetrics.hero)
            .overlay(alignment: .bottom) {
                VStack(spacing: AccountMetrics.tight) {
                    Button(action: avatarSheet) {
                        ZStack(alignment: .bottom) {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.chein(.largeTitle))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: AccountMetrics.profilePhoto, height: AccountMetrics.profilePhoto)
                                .background(CheinColor.secondaryFill, in: Circle())
                            Image(systemName: "pencil")
                                .font(.chein(.footnote, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                .background(CheinColor.primaryFill, in: Circle())
                        }
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(hub.text(C("修改头像", "Change avatar"))))
                    Text(hub.text(displayName))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if hub.profile.avatarReview {
                        Text(hub.text(C("新头像审核中，通过前他人仍看到旧头像", "New avatar under review. Others still see the old one until it passes")))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.warning)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    Button(action: backgroundSheet) {
                        Label(hub.text(C("更换背景", "Change background")), systemImage: "photo")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CheinSpace.side)
                }
                .offset(y: CheinSpace.sectionTop)
            }
            Color.clear.frame(height: CheinSpace.sectionTop + CheinSpace.cta)
        }
    }

    private var displayName: CheinCopy {
        let name = hub.profile.name
        if name.isEmpty || name == "城瘾玩家" { return C("城瘾玩家", "Chein player") }
        return C(name, name)
    }

    private var nameValue: CheinCopy {
        hub.profile.name.isEmpty ? C("未填写", "Not set") : C(hub.profile.name, hub.profile.name)
    }

    private var introValue: CheinCopy? {
        hub.profile.intro.isEmpty ? C("未填写", "Not set") : C(hub.profile.intro, hub.profile.intro)
    }

    private var phoneValue: CheinCopy {
        hub.profile.phone.isEmpty ? C("未绑定", "Not linked") : C(hub.profile.maskedPhone, hub.profile.maskedPhone)
    }

    private var picsValue: CheinCopy {
        hub.profile.pics.isEmpty ? C("未填写", "Not set") : C("\(hub.profile.pics.count) 张", "\(hub.profile.pics.count)")
    }

    private var prefsValue: CheinCopy {
        if hub.profile.prefs.isEmpty { return C("未填写", "Not set") }
        let zh = hub.profile.prefs.joined(separator: " · ")
        let en = hub.profile.prefs.map { ProfilePrefs.english[$0] ?? $0 }.joined(separator: " · ")
        return C(zh, en)
    }

    private func more() {
        hub.choose(nil, [
            AccountAction(title: C("预览我的公开主页", "Preview my public profile")) { hub.go("user-profile", params: ["self": "1"]) },
            AccountAction(title: C("参与人信息", "Attendee info")) { hub.go("address-list") },
            AccountAction(title: C("复制我的城瘾号", "Copy my Chein ID")) {
                hub.say(C("已复制城瘾号 \(AccountSample.cheinID)", "Copied Chein ID \(AccountSample.cheinID)"))
            }
        ])
    }

    private func avatarSheet() {
        hub.choose(C("修改头像", "Change avatar"), [
            AccountAction(title: C("拍照", "Take photo")) { hub.go("crop", params: ["round": "1", "from": "avatar"]) },
            AccountAction(title: C("从相册选择", "Choose from Photos")) { hub.go("crop", params: ["round": "1", "from": "avatar"]) },
            AccountAction(title: C("使用微信头像", "Use WeChat avatar")) {
                hub.profile.avatarReview = true
                hub.say(C("头像已上传，审核中", "Avatar uploaded, under review"))
            }
        ])
    }

    private func backgroundSheet() {
        hub.choose(C("更换背景", "Change background"), [
            AccountAction(title: C("从相册选择", "Choose from Photos")) { hub.go("crop", params: ["from": "hero"]) },
            AccountAction(title: C("恢复默认背景", "Restore default background")) {
                hub.say(C("已恢复默认背景", "Background reset"))
            }
        ])
    }

    private func phoneSheet() {
        if hub.profile.phone.isEmpty {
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

    private func intro() { hub.present(IntroSheet()) }
    private func nameSheet() { hub.present(NameSheet()) }
    private func picsSheet() { hub.present(PicsSheet()) }
    private func wechatSheet() { hub.present(WeChatSheet()) }
    private func prefsSheet() { hub.present(PrefsSheet()) }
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

private struct IntroSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var text = ""
    @State private var seeded = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            AccountSheetHeader(title: C("个人介绍", "Bio"), isComplete: true, missing: "") {
                let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
                hub.profile.intro = value
                hub.sheet = nil
                hub.say(value.isEmpty ? C("已清空个人介绍", "Bio cleared") : C("个人介绍已更新", "Bio updated"))
            }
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
            Spacer(minLength: 0)
        }
        .padding(.top, CheinSpace.side)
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

private struct NameSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var text = ""
    @State private var seeded = false
    @State private var batch = 0

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var issue: CheinCopy? {
        guard !trimmed.isEmpty else { return nil }
        return AccountSample.nicknameIssue(text, current: hub.profile.name)
    }

    private var suggestions: [String] {
        guard issue != nil || batch > 0 else { return [] }
        let base = AccountSample.suggestions(for: text)
        return batch.isMultiple(of: 2) ? base : base.reversed()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            AccountSheetHeader(
                title: C("昵称", "Nickname"),
                isComplete: issue == nil && !trimmed.isEmpty,
                missing: hub.text(issue ?? C("昵称至少 2 个字", "Nickname must be at least 2 characters"))
            ) {
                let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
                hub.profile.name = value
                hub.sheet = nil
                hub.say(C("昵称已更新", "Nickname updated"))
            }
            TextField(hub.text(C("请输入昵称", "Enter a nickname")), text: $text)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background((issue == nil ? CheinColor.surface : CheinColor.destructive.opacity(AccountMetrics.dim)), in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
            Text(hub.text(issue ?? (trimmed.isEmpty ? C("2–24 个字，可用中英文、数字", "2–24 characters. Chinese, English, and numbers are fine.") : C("昵称可以使用", "Nickname is available"))))
                .font(.chein(.footnote))
                .foregroundStyle(issue != nil ? CheinColor.destructive : (trimmed.isEmpty ? CheinColor.textTertiary : CheinColor.success))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            if !suggestions.isEmpty {
                HStack {
                    Text(hub.text(C("可以用这些昵称", "You can use these nicknames")))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    Spacer()
                    Button {
                        batch += 1
                    } label: {
                        Text(hub.text(C("换一批", "Shuffle")))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, CheinSpace.side)
                FlowChips(titles: suggestions) { pick in
                    text = pick
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, CheinSpace.side)
        .onAppear {
            guard !seeded else { return }
            seeded = true
            text = hub.profile.name
        }
        .onChange(of: text) { _, newValue in
            if newValue.count > 24 { text = String(newValue.prefix(24)) }
        }
    }
}

private struct PicsSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @State private var pics: [String] = []
    @State private var seeded = false

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            AccountSheetHeader(title: C("探索作品", "Showcase"), isComplete: true, missing: "") {
                hub.profile.pics = pics
                hub.sheet = nil
                hub.say(C("探索作品已更新", "Exploration work updated"))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AccountMetrics.tight), count: 3), spacing: AccountMetrics.tight) {
                ForEach(pics.indices, id: \.self) { index in
                    ZStack(alignment: .topTrailing) {
                        RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                            .fill(CheinColor.secondaryFill)
                            .overlay {
                                Image(systemName: "photo")
                                    .font(.chein(.title3))
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                        Button {
                            pics.remove(at: index)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(hub.text(C("删除这张作品图", "Delete this work image"))))
                    }
                    .aspectRatio(1, contentMode: .fit)
                }
                if pics.count < 9 {
                    Button {
                        pics.append("\(pics.count + 1)")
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
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .aspectRatio(1, contentMode: .fit)
                        .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textTertiary, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            Text(hub.text(C("最多 9 张，点 × 删除", "Up to 9. Tap × to delete")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .padding(.top, CheinSpace.side)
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
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            AccountSheetHeader(title: C("联系二维码", "Contact QR code"), isComplete: true, missing: "") {
                hub.profile.wechat = on
                hub.sheet = nil
                hub.say(C("联系二维码已更新", "Contact QR code updated"))
            }
            if on {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "qrcode")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: AccountMetrics.profilePhoto)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    Button {
                        on = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(hub.text(C("清除联系二维码", "Remove contact QR code"))))
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                Button {
                    on = true
                    hub.say(C("已上传联系二维码", "Contact QR code updated"), haptic: .light)
                } label: {
                    VStack(spacing: AccountMetrics.tight) {
                        Image(systemName: "qrcode")
                            .font(.chein(.title2))
                        Text(hub.text(C("上传联系二维码", "Upload contact QR code")))
                            .font(.chein(.footnote))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: AccountMetrics.profilePhoto)
                    .overlay(CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textTertiary, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
            }
            Text(hub.text(C("仅互相关注的玩家可以看到", "Visible only to players who follow each other")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .padding(.top, CheinSpace.side)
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

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            AccountSheetHeader(title: C("路线偏好", "Route preferences"), isComplete: true, missing: "") {
                hub.profile.prefs = selected
                hub.sheet = nil
                hub.say(C("路线偏好已更新", "Route preferences updated"))
            }
            FlowChips(titles: AccountSample.prefOptions, selected: Set(selected)) { title in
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
            Spacer(minLength: 0)
        }
        .padding(.top, CheinSpace.side)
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
        LazyVGrid(columns: [GridItem(.adaptive(minimum: CheinSpace.rowHeight * 2), spacing: AccountMetrics.tight)], spacing: AccountMetrics.tight) {
            ForEach(titles, id: \.self) { title in
                let on = selected.contains(title)
                Button { tap(title) } label: {
                    Text(hub.text(C(title, ProfilePrefs.english[title] ?? title)))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinSpace.side)
                        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}
