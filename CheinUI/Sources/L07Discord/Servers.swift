import SwiftUI
import CheinDesign

struct DiscordServerCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @State private var showSetup = false
    @State private var sealed = false

    private var phase: String { session.phase(for: state) }
    private var saving: Bool { phase == "saving" || session.isBusy("server") }
    private var ready: Bool { true }
    private var missing: CheinCopy { CheinCopy(zh: "请填写服务器名称", en: "Enter a server name") }
    private var steppedBack: Bool { state == "normal" && session.serverPhase == "step2" }

    var body: some View {
        ScrollView {
            Group {
                switch phase {
                case "step3":
                    created
                case "step2", "saving":
                    form
                default:
                    templates
                }
            }
            .id(phase == "saving" ? "step2" : phase)
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
        }
        .safeAreaInset(edge: .bottom) {
            if phase == "step2" || phase == "saving" {
                DiscordPrimaryBar(
                    title: CheinCopy(zh: "创建服务器", en: "Create server"),
                    isComplete: ready,
                    missing: missing,
                    saving: saving,
                    onIncomplete: { session.serverNameError = true }
                ) {
                    submitServer()
                }
                .padding(CheinSpace.side)
                .background(CheinColor.ground)
            }
        }
        .discordChrome(
            title: CheinCopy(zh: "创建服务器", en: "Create server").text(lang),
            showsBack: showsBack && !steppedBack
        )
        .discordEdgeBack(enabled: showsBack && !steppedBack) { session.pop() }
        .animation(CheinMotion.push, value: phase)
        .overlay { DiscordSetupSheet(presented: $showSetup) }
        .toolbar { toolbar }
        .onAppear {
            switch state {
            case "normal":
                session.serverNameError = false
            case "step2", "saving":
                if session.serverName.isEmpty {
                    session.serverName = DiscordData.serverName(template: session.serverTemplateID).text(lang)
                }
            case "step3":
                openSetup()
            default:
                session.serverNameError = false
            }
            if phase == "step3" {
                openSetup()
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if steppedBack {
            ToolbarItem(placement: DiscordBar.leading) {
                CheinBackButton { session.serverPhase = "" }
            }
        }
        if phase == "step2" || phase == "saving" {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !saving, missing: missing) {
                    submitServer()
                }
            }
        }
    }

    private var templates: some View {
        VStack(alignment: .leading, spacing: 0) {
            DiscordSubtitle(copy: CheinCopy(
                zh: "每个俱乐部都是一个服务器。选一个模板开始，之后都能改。",
                en: "Every club is a server. Pick a template to start. You can change it later."
            ))
            ForEach(DiscordData.templates) { template in
                Button {
                    withAnimation(CheinMotion.push) {
                        session.pickTemplate(template.id)
                        session.serverName = DiscordData.serverName(template: template.id).text(lang)
                    }
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        Text(templateMark(template.id))
                            .font(.chein(.title3))
                            .frame(width: DiscordMeasure.tile, height: DiscordMeasure.tile)
                            .background(discordTint(template.tint), in: CheinRadius.continuous(CheinRadius.s))
                        DiscordText(copy: templateName(template.id), style: .body, weight: .semibold)
                        Spacer(minLength: CheinRadius.s)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    .contentShape(Rectangle())
                }
                .buttonStyle(DiscordPress())
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
            }
            DiscordText(
                copy: CheinCopy(zh: "已经有邀请了？", en: "Already have an invite?"),
                style: .footnote,
                weight: .semibold,
                color: CheinColor.textSecondary,
                alignment: .center
            )
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            DiscordWideButton(title: CheinCopy(zh: "通过邀请链接加入服务器", en: "Join a server with an invite link"), kind: .secondary) {
                session.open(CheinLink.to("dc-join"))
            }
            .padding(CheinSpace.side)
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            DiscordSubtitle(
                copy: CheinCopy(
                    zh: "你的服务器是你和朋友们一起玩的地方。创建一个，开始聊天吧。",
                    en: "Your server is where you and your friends play together. Create one and start chatting."
                ),
                alignment: .center
            )
            Button {
                session.show(CheinCopy(zh: "打开相册", en: "Open Photos"))
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "camera")
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: DiscordMeasure.upload, height: DiscordMeasure.upload)
                        .overlay(
                            Circle().strokeBorder(
                                CheinColor.textTertiary,
                                style: StrokeStyle(lineWidth: CheinRadius.xs / 4, dash: [CheinRadius.xs, CheinRadius.xs / 2])
                            )
                        )
                    Image(systemName: "plus")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinRadius.l, height: CheinRadius.l)
                        .background(CheinColor.accent, in: Circle())
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(DiscordPress())
            .accessibilityLabel(CheinCopy(zh: "上传图标", en: "Upload icon").text(lang))
            .padding(.top, CheinSpace.cardGap)

            DiscordField(label: CheinCopy(zh: "服务器名称", en: "Server name")) {
                TextField("", text: session.binding(\.serverName))
                    .discordInput()
                    .onChange(of: session.serverName) { value in
                        if value.count > 30 { session.serverName = String(value.prefix(30)) }
                        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            session.serverNameError = false
                        }
                    }
            }
            agreement
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var agreement: some View {
        Button {
            session.open(CheinLink.to("legal"))
        } label: {
            (Text(CheinCopy(zh: "创建即表示你同意城瘾的 ", en: "By creating, you agree to Chein's ").text(lang))
                .foregroundStyle(CheinColor.textSecondary)
            + Text(CheinCopy(zh: "社区准则", en: "Community guidelines").text(lang))
                .foregroundStyle(CheinColor.textPrimary)
                .fontWeight(.semibold)
            + Text(lang == .en ? "." : "。")
                .foregroundStyle(CheinColor.textSecondary))
            .font(.chein(.footnote))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(DiscordPress())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }

    private func templateMark(_ id: Int) -> String {
        switch id {
        case 0: "🎒"
        case 1: "🌃"
        case 2: "📷"
        case 3: "🚲"
        case 4: "🎲"
        default: "🏠"
        }
    }

    private func templateName(_ id: Int) -> CheinCopy {
        switch id {
        case 0: CheinCopy(zh: "从零开始创建", en: "Create from scratch")
        case 1: CheinCopy(zh: "城市夜行俱乐部", en: "City Night Walk Club")
        case 2: CheinCopy(zh: "摄影外拍社", en: "Photo outing club")
        case 3: CheinCopy(zh: "骑行队", en: "Cycling team")
        case 4: CheinCopy(zh: "剧本 · 解谜小组", en: "Script · Puzzle group")
        default: CheinCopy(zh: "朋友小圈子", en: "Friends circle")
        }
    }

    private func openSetup() {
        guard !session.didAutoSetup else { return }
        session.didAutoSetup = true
        session.sheet = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            showSetup = true
        }
    }

    private func submitServer() {
        session.createServer(lang: lang) {
            session.sheet = nil
            session.didAutoSetup = true
            sealed = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                showSetup = true
            }
        }
    }

    private var created: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "checkmark")
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.success, in: Circle())
                .scaleEffect(sealed ? 1 : 0.6)
                .onAppear { withAnimation(CheinMotion.pop) { sealed = true } }
                .cheinHaptic(.heavy, trigger: sealed)
            DiscordText(copy: CheinCopy(zh: "服务器已创建", en: "Server created"), style: .title3, weight: .bold, alignment: .center)
                .frame(maxWidth: .infinity)
            DiscordText(
                copy: CheinCopy(zh: "完成几个小步骤，让朋友们更快加入。", en: "Finish a few small steps so friends can join faster."),
                style: .body,
                color: CheinColor.textSecondary,
                alignment: .center
            )
            .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "继续设置", en: "Continue setup").text(lang)) {
                session.sheet = nil
                showSetup = true
            }
        }
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct DiscordSetupSheet: View {
    @EnvironmentObject private var session: DiscordSession
    @State private var busyID: String?
    @State private var ringSealed = false
    private var presented: Binding<Bool>

    init(presented: Binding<Bool> = .constant(true)) {
        self.presented = presented
    }

    private var done: Int { session.setupDone.count }
    private var total: Int { DiscordData.setupSteps.count }
    private var finished: Bool { done == total }
    private var pending: [DiscordSetupStep] {
        DiscordData.setupSteps.filter { !session.setupDone.contains($0.id) }
    }
    private var completed: [DiscordSetupStep] {
        DiscordData.setupSteps.filter { session.setupDone.contains($0.id) }
    }

    var body: some View {
        ChannelsDiscordFingerSheet(presented: presented, startsFull: false, onClose: close) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    HStack {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            DiscordText(
                                copy: finished
                                    ? CheinCopy(zh: "一切就绪", en: "All set")
                                    : CheinCopy(zh: "开始设置服务器", en: "Start setting up the server"),
                                style: .body,
                                weight: .bold
                            )
                            DiscordText(
                                copy: CheinCopy(zh: "已完成 \(done) / \(total)", en: "Completed \(done) / \(total)"),
                                style: .footnote,
                                color: CheinColor.textSecondary
                            )
                        }
                        Spacer(minLength: CheinRadius.s)
                        setupRing
                    }
                    .discordSheetHandle()
                    if finished {
                        DiscordSheetFinish(title: CheinCopy(zh: "进入服务器", en: "Enter server"), symbol: "chevron.right")
                    } else {
                        ForEach(Array(pending.enumerated()), id: \.element.id) { index, step in
                            setupRow(step, current: index == 0)
                                .transition(.asymmetric(
                                    insertion: .opacity,
                                    removal: .scale(scale: 0.9).combined(with: .opacity)
                                ))
                        }
                    }
                    if !completed.isEmpty {
                        HStack {
                            Button {
                                session.setupFold.toggle()
                            } label: {
                                HStack(spacing: CheinRadius.xs) {
                                    DiscordText(
                                        copy: CheinCopy(zh: "已完成 (\(completed.count))", en: "Completed (\(completed.count))"),
                                        style: .footnote,
                                        weight: .semibold,
                                        color: CheinColor.textSecondary
                                    )
                                    Image(systemName: "chevron.down")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .rotationEffect(.degrees(session.setupFold ? 0 : 180))
                                }
                                .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(DiscordPress())
                            Spacer(minLength: CheinRadius.s)
                            Button {
                                session.resetSetup()
                            } label: {
                                DiscordText(copy: CheinCopy(zh: "重置", en: "Reset"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                                    .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(DiscordPress())
                        }
                        if !session.setupFold {
                            ForEach(completed, id: \.id) { step in
                                HStack(spacing: CheinRadius.s) {
                                    DiscordSetupTick()
                                    DiscordText(copy: stepCopy(step.id).title, style: .body, color: CheinColor.textSecondary)
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: CheinHit.minimum)
                                .transition(.move(edge: .top).combined(with: .opacity))
                            }
                        }
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)

                DiscordSheetFinish(title: CheinCopy(zh: "稍后再说", en: "Maybe later"), kind: .secondary)
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.vertical, CheinSpace.side)
            .animation(CheinMotion.sheet, value: session.setupDone)
            .animation(CheinMotion.push, value: session.setupFold)
        }
    }

    private func close() {
        presented.wrappedValue = false
        if session.sheet == .setup { session.sheet = nil }
    }

    private var setupRing: some View {
        ZStack {
            Circle()
                .stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: CheinRadius.xs / 2, lineCap: .round))
            Circle()
                .trim(from: 0, to: total == 0 ? 0 : CGFloat(done) / CGFloat(total))
                .stroke(CheinColor.success, style: StrokeStyle(lineWidth: CheinRadius.xs / 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if finished {
                ZStack {
                    Circle().fill(CheinColor.success)
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                }
                .scaleEffect(ringSealed ? 1 : 0.6)
                .onAppear {
                    guard finished else { return }
                    withAnimation(CheinMotion.pop) { ringSealed = true }
                }
                .onChange(of: finished) { value in
                    guard value else { return }
                    withAnimation(CheinMotion.pop) { ringSealed = true }
                }
            }
        }
        .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinSpace.titleToContent + CheinRadius.s)
        .animation(CheinMotion.push, value: done)
        .animation(CheinMotion.pop, value: finished)
        .cheinHaptic(.heavy, trigger: finished)
        .accessibilityHidden(true)
    }

    private func setupRow(_ step: DiscordSetupStep, current: Bool) -> some View {
        let busy = busyID == step.id
        return HStack(spacing: CheinRadius.s) {
            Group {
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CheinColor.success)
                } else {
                    Circle()
                        .stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: CheinRadius.xs / 4, lineCap: .round))
                }
            }
            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                DiscordText(copy: stepCopy(step.id).title, style: .body, weight: .semibold)
                if current {
                    DiscordText(copy: stepCopy(step.id).detail, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            Spacer(minLength: CheinRadius.s)
            DiscordPill(
                title: busy ? stepCopy(step.id).busy : CheinCopy(zh: "开始", en: "Start"),
                kind: current && !busy ? .primary : .secondary
            ) {
                begin(step.id)
            }
            .disabled(busyID != nil)
        }
        .padding(CheinRadius.s)
        .background(current ? CheinColor.secondaryFill : Color.clear, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func stepCopy(_ id: String) -> (title: CheinCopy, detail: CheinCopy, busy: CheinCopy) {
        switch id {
        case "icon":
            (
                CheinCopy(zh: "上传服务器图标", en: "Upload server icon"),
                CheinCopy(zh: "让成员一眼认出你的俱乐部", en: "Help members recognize your club at a glance"),
                CheinCopy(zh: "上传中…", en: "Uploading…")
            )
        case "invite":
            (
                CheinCopy(zh: "邀请你的好友", en: "Invite your friends"),
                CheinCopy(zh: "分享邀请链接，7 天内有效", en: "Share invite link, valid for 7 days"),
                CheinCopy(zh: "发送中…", en: "Sending…")
            )
        case "chan":
            (
                CheinCopy(zh: "创建第一个频道", en: "Create your first channel"),
                CheinCopy(zh: "比如 #集合点、#照片墙", en: "e.g. #meetup, #photo-wall"),
                CheinCopy(zh: "处理中…", en: "Processing…")
            )
        case "msg":
            (
                CheinCopy(zh: "发送第一条消息", en: "Send the first message"),
                CheinCopy(zh: "在 #闲聊 打个招呼", en: "Say hi in #chat"),
                CheinCopy(zh: "处理中…", en: "Processing…")
            )
        default:
            (
                CheinCopy(zh: "创建第一个活动", en: "Create your first event"),
                CheinCopy(zh: "成员可以标记感兴趣", en: "Members can mark interest"),
                CheinCopy(zh: "处理中…", en: "Processing…")
            )
        }
    }

    private func begin(_ id: String) {
        guard busyID == nil, !session.setupDone.contains(id) else { return }
        busyID = id
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 850_000_000)
            session.startSetup(id)
            if session.setupDone.count == DiscordData.setupSteps.count {
                session.show(CheinCopy(zh: "服务器设置完成 🎉", en: "Server setup complete 🎉"))
            }
            busyID = nil
        }
    }
}

/// Prototype `.row1.done .cb`: the green tick pops (0.4 → 1.15 → 1) when a step lands.
private struct DiscordSetupTick: View {
    @State private var popped = false

    var body: some View {
        Image(systemName: "checkmark")
            .font(.chein(.caption, weight: .bold))
            .foregroundStyle(CheinColor.primaryText)
            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
            .background(CheinColor.success, in: Circle())
            .scaleEffect(popped ? 1 : 0.4)
            .onAppear { withAnimation(CheinMotion.pop) { popped = true } }
            .cheinHaptic(.success, trigger: popped)
    }
}

struct DiscordJoinPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var joining: Bool { state == "joining" || session.isBusy("join") }
    /// Prototype: the button is live as soon as something is typed; a bad link shows the error on tap.
    private var ready: Bool { !session.joinLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var showError: Bool { session.joinTried }
    private var missing: CheinCopy {
        if session.joinLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return CheinCopy(zh: "请填写邀请链接", en: "Enter an invite link")
        }
        return CheinCopy(zh: "邀请链接无效或已过期", en: "Invite link is invalid or expired")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DiscordSubtitle(copy: CheinCopy(
                    zh: "输入邀请链接，加入一个已有的服务器。",
                    en: "Enter an invite link to join an existing server."
                ))
                DiscordField(
                    label: CheinCopy(zh: "邀请链接", en: "Invite link"),
                    hint: showError ? nil : CheinCopy(
                        zh: "邀请链接看起来像这样：chein.cn/i/c1x7Kz、c1x7Kz",
                        en: "An invite link looks like this: chein.cn/i/c1x7Kz or c1x7Kz"
                    ),
                    error: showError ? CheinCopy(zh: "邀请链接无效或已过期", en: "Invite link is invalid or expired") : nil
                ) {
                    TextField("chein.cn/i/c1x7Kz", text: session.binding(\.joinLink))
                        .autocorrectionDisabled()
                        .submitLabel(.join)
                        .onSubmit { submitJoin() }
                        .discordInput(error: showError)
                        .onChange(of: session.joinLink) { _ in
                            if DiscordData.linkIsValid(session.joinLink) { session.joinTried = false }
                        }
                }
                DiscordSectionTitle(copy: CheinCopy(zh: "或者", en: "Or"))
                DiscordGroup {
                    DiscordRow(title: CheinCopy(zh: "扫一扫邀请码", en: "Scan invite code"), symbol: "qrcode.viewfinder", chevron: true) {
                        session.show(CheinCopy(zh: "打开扫码", en: "Open scanner"))
                    }
                    DiscordHairline()
                    DiscordRow(title: CheinCopy(zh: "去发现俱乐部", en: "Discover clubs"), symbol: "location.north.line", chevron: true) {
                        session.open(CheinLink.to("clubs"))
                    }
                }
                Color.clear.frame(height: CheinSpace.sectionTop)
            }
        }
        .safeAreaInset(edge: .bottom) {
            DiscordPrimaryBar(
                title: CheinCopy(zh: "通过邀请链接加入", en: "Join with invite link"),
                isComplete: ready,
                missing: missing,
                saving: joining,
                onIncomplete: { session.joinTried = true }
            ) {
                submitJoin()
            }
            .padding(CheinSpace.side)
            .background(CheinColor.ground)
        }
        .discordChrome(title: CheinCopy(zh: "加入服务器", en: "Join server").text(lang), showsBack: showsBack)
        .discordEdgeBack(enabled: showsBack) { session.pop() }
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !joining, missing: missing) {
                    submitJoin()
                }
            }
        }
        .onAppear {
            switch state {
            case "invalid":
                if session.joinLink.isEmpty { session.joinLink = "chein.cn/i/xx" }
                session.joinTried = true
            case "joining":
                if session.joinLink.isEmpty { session.joinLink = "chein.cn/i/xx" }
            case "normal":
                session.joinTried = false
            default:
                session.joinTried = false
            }
        }
    }

    private func submitJoin() {
        session.joinServer()
    }
}
