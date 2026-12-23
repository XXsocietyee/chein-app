import SwiftUI
import CheinAssets
import CheinDesign

/// Server creation and channel settings share the v36 sticky footer.
/// Short forms end at the button, long ones scroll above it.
struct DiscordSetupForm<Content: View, Footer: View>: View {
    let title: String
    let showsBack: Bool
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer
    @State private var contentHeight: CGFloat?
    @State private var compact = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.xs)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityHidden(compact)
                        .onGeometryChange(for: Bool.self) { proxy in
                            proxy.frame(in: .named("discord-setup")).minY <= -52
                        } action: { compact = $0 }
                    content()
                }
                // Room for the kit fade the footer lays over the last points (measured, so the footer stays put).
                .padding(.bottom, CheinBottomFade.band(overlapping: 18))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .coordinateSpace(name: "discord-setup")
            .frame(maxHeight: contentHeight)
            .padding(.top, -CheinRadius.xs)
            .scrollDismissesKeyboard(.interactively)
            footer()
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 18)
                .cheinBottomFade(overlapping: 18, overlaysContent: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .discordChrome(title: compact ? title : "", large: false, showsBack: showsBack)
        .discordNavVisible(compact)
    }
}

struct DiscordServerCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @State private var showSetup = false
    @State private var sealed = false

    /// Prototype: each step is its own push (`data-pstate="step2"`, then `P.nav.push(…, 'step3')`),
    /// so swipe-back walks step3 → step2 → templates.
    private var phase: String {
        switch state {
        case "step3": return "step3"
        case "step2", "saving": return "step2"
        default: return "normal"
        }
    }
    private var saving: Bool { state == "saving" || session.isBusy("server") }
    private var ready: Bool { true }
    private var missing: CheinCopy { CheinCopy(zh: "请填写服务器名称", en: "Enter a server name") }

    var body: some View {
        DiscordSetupForm(
            title: CheinCopy(zh: "创建服务器", en: "Create server").text(lang),
            showsBack: showsBack
        ) {
            switch phase {
            case "step3": created
            case "step2": form
            default: templates
            }
        } footer: {
            if phase == "step2" {
                DiscordPrimaryBar(
                    title: CheinCopy(zh: "创建服务器", en: "Create server"),
                    isComplete: ready,
                    missing: missing,
                    saving: saving,
                    onIncomplete: { session.serverNameError = true }
                ) {
                    submitServer()
                }
            }
        }
        .overlay { DiscordSetupSheet(presented: $showSetup) }
        .onAppear {
            switch phase {
            case "step2":
                if session.serverName.isEmpty {
                    session.serverName = DiscordData.serverName(template: session.serverTemplateID).text(lang)
                }
            case "step3":
                openSetup()
            default:
                session.serverNameError = false
            }
        }
    }

    /// Reference: 选择模板 — one grouped card of template rows (white symbol on a coloured 40 pt tile, title,
    /// chevron, hairlines from the tile's leading edge); 已有邀请 — one row to join with an invite link.
    private var templates: some View {
        VStack(alignment: .leading, spacing: 0) {
            DiscordSectionTitle(copy: CheinCopy(zh: "选择模板", en: "Choose a template"), small: true)
                .padding(.top, -DiscordMeasure.formGap + CheinRadius.s)
            DiscordChoiceGroup {
                ForEach(DiscordData.templates) { template in
                    templateRow(
                        title: templateName(template.id),
                        symbol: templateSymbol(template.id),
                        fill: templateFill(template.id),
                        separator: template.id != DiscordData.templates.first?.id
                    ) {
                        session.pickTemplate(template.id)
                        session.serverName = DiscordData.serverName(template: template.id).text(lang)
                        session.open("dc-server-create", state: "step2", params: ["tpl": templateName(template.id).zh])
                    }
                }
            }
            .padding(.top, CheinRadius.xs)
            DiscordSectionTitle(copy: CheinCopy(zh: "已有邀请", en: "Have an invite"), small: true)
            DiscordChoiceGroup {
                templateRow(
                    title: CheinCopy(zh: "通过邀请链接加入", en: "Join with an invite link"),
                    symbol: "link",
                    fill: CheinColor.secondaryFill,
                    separator: false
                ) {
                    session.open(CheinLink.to("dc-join"))
                }
            }
            .padding(.top, CheinRadius.xs)
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private func templateRow(title: CheinCopy, symbol: String, fill: Color, separator: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: DiscordMeasure.avatar, height: DiscordMeasure.avatar)
                    .background(fill, in: CheinRadius.continuous(CheinRadius.xs + 2))
                DiscordText(copy: title, style: .body, weight: .medium)
                Spacer(minLength: CheinRadius.s)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .overlay(alignment: .top) {
                if separator {
                    Rectangle().fill(CheinColor.separator).frame(height: 0.5)
                        .padding(.leading, CheinSpace.side)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .accessibilityElement(children: .combine)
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
                    Image(systemName: "camera.fill")
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: 96, height: 96)
                        .overlay(
                            Circle().strokeBorder(
                                CheinColor.textTertiary,
                                style: StrokeStyle(lineWidth: CheinRadius.xs / 4, dash: [CheinRadius.xs, CheinRadius.xs / 2])
                            )
                        )
                    Image(systemName: "plus")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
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
                    .submitLabel(.done)
                    .onSubmit { submitServer() }
                    .discordInsetInput()
                    .onChange(of: session.serverName) { value in
                        if value.count > 30 { session.serverName = String(value.prefix(30)) }
                        if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            session.serverNameError = false
                        }
                    }
            }
            agreement
        }
        .padding(.bottom, 120 - agreementHitPadding)
    }

    // The HTML spacer follows the 18 pt line box. Borrow its top for the 44 pt tap target.
    private var agreementHitPadding: CGFloat { CheinHit.minimum - 18 }

    private var agreement: some View {
        Button {
            session.open(CheinLink.to("legal"))
        } label: {
            (Text(CheinCopy(zh: "创建即表示你同意城瘾的 ", en: "By creating, you agree to Chein's ").text(lang))
                .foregroundStyle(CheinColor.textSecondary)
            + Text(CheinCopy(zh: "社区准则", en: "Community\u{00A0}guidelines").text(lang))
                .foregroundStyle(CheinColor.accent)
                .fontWeight(.semibold)
            + Text(lang == .en ? "." : "。")
                .foregroundStyle(CheinColor.textSecondary))
            .font(.chein(.footnote))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .lineSpacing(2)
            .padding(.vertical, 1)
            .frame(maxWidth: .infinity, minHeight: 18, alignment: .leading)
            .padding(.bottom, agreementHitPadding)
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
        .padding(.horizontal, 32)
    }

    private func templateSymbol(_ id: Int) -> String {
        switch id {
        case 0: "plus"
        case 1: "moon.fill"
        case 2: "camera.fill"
        case 3: "bicycle"
        case 4: "sparkle"
        default: "person.2.fill"
        }
    }

    /// Prototype `TPL` swatches: indigo, then the club colours (green, navy, brown, maroon) and a warm grey.
    private func templateFill(_ id: Int) -> Color {
        switch id {
        case 0: DiscordPalette.indigo
        case 1: DiscordPalette.green
        case 2: DiscordPalette.navy
        case 3: DiscordPalette.brown
        case 4: DiscordPalette.maroon
        default: CheinColor.strong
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
            session.didAutoSetup = false
            session.open("dc-server-create", state: "step3")
        }
    }

    private var created: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark")
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: 56, height: 56)
                .background(CheinColor.success, in: Circle())
                .scaleEffect(sealed ? 1 : 0.6)
                .onAppear { withAnimation(CheinMotion.pop) { sealed = true } }
                .cheinHaptic(.heavy, trigger: sealed)
            DiscordText(copy: CheinCopy(zh: "服务器已创建", en: "Server created"), style: .title3, weight: .bold, alignment: .center)
                .frame(maxWidth: .infinity)
            DiscordText(
                copy: CheinCopy(zh: "完成几个小步骤，让朋友们更快加入。", en: "Finish a few small steps so friends can join faster."),
                style: .subhead,
                color: CheinColor.textSecondary,
                alignment: .center
            )
            .frame(maxWidth: .infinity)
            Button {
                session.sheet = nil
                showSetup = true
            } label: {
                DiscordText(copy: CheinCopy(zh: "继续设置", en: "Continue setup"), style: .body, weight: .semibold, color: CheinColor.primaryText, alignment: .center)
                    .padding(.horizontal, CheinRadius.card)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(DiscordPress())
            .padding(.top, 10)
        }
        .padding(.horizontal, CheinRadius.card)
        .padding(.vertical, 32)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.1), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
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
    }
}

struct DiscordJoinPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var joining: Bool { state == "joining" || session.isBusy("join") }
    /// Prototype: the white primary is always live (no nav-bar check); an empty or bad link
    /// shows 邀请链接无效或已过期 under the field on tap (`dcxJoin`).
    private var ready: Bool { true }
    private var showError: Bool { session.joinTried }
    private var missing: CheinCopy {
        if session.joinLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return CheinCopy(zh: "请填写邀请链接", en: "Enter an invite link")
        }
        return CheinCopy(zh: "邀请链接无效或已过期", en: "Invite link is invalid or expired")
    }

    var body: some View {
        // Reference: no subtitle; the label sits under the large title and the primary button follows the
        // content 120 pt below it.
        DiscordSetupForm(
            title: CheinCopy(zh: "加入服务器", en: "Join server").text(lang),
            showsBack: showsBack
        ) {
            VStack(alignment: .leading, spacing: 0) {
                DiscordField(
                    label: CheinCopy(zh: "邀请链接", en: "Invite link"),
                    hint: showError ? nil : CheinCopy(zh: "例如 c1x7Kz", en: "e.g. c1x7Kz"),
                    error: showError ? CheinCopy(zh: "邀请链接无效或已过期", en: "Invite link is invalid or expired") : nil
                ) {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: "link")
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .accessibilityHidden(true)
                        TextField("chein.cn/i/c1x7Kz", text: session.binding(\.joinLink), prompt: Text(verbatim: "chein.cn/i/c1x7Kz").foregroundStyle(CheinColor.placeholder))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .textFieldStyle(.plain)
                            .autocorrectionDisabled()
                            .submitLabel(.join)
                            .onSubmit { submitJoin() }
                    }
                    .discordPrefixInput(error: showError)
                    .onChange(of: session.joinLink) { _ in
                        if DiscordData.linkIsValid(session.joinLink) { session.joinTried = false }
                    }
                }
                DiscordSectionTitle(copy: CheinCopy(zh: "或者", en: "Or"))
                DiscordGroup {
                    DiscordRow(title: CheinCopy(zh: "扫一扫邀请码", en: "Scan invite code"), symbol: "qrcode", chevron: true) {
                        session.show(CheinCopy(zh: "打开扫码", en: "Open scanner"))
                    }
                    DiscordRow(title: CheinCopy(zh: "去发现俱乐部", en: "Discover clubs"), symbol: "safari", chevron: true) {
                        session.open(CheinLink.to("clubs"))
                    }
                }
                Color.clear.frame(height: 120)
            }
        } footer: {
            DiscordPrimaryBar(
                title: CheinCopy(zh: "通过邀请链接加入", en: "Join with invite link"),
                isComplete: ready,
                missing: missing,
                saving: joining,
                onIncomplete: { session.joinTried = true }
            ) {
                submitJoin()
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
