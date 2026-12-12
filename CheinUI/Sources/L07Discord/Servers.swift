import SwiftUI
import CheinDesign

struct DiscordServerCreatePage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var phase: String { session.phase(for: state) }
    private var saving: Bool { phase == "saving" }
    private var ready: Bool { true }
    private var missing: CheinCopy { CheinCopy(zh: "请填写服务器名称", en: "Enter a server name") }
    private var steppedBack: Bool { state == "normal" && session.serverPhase == "step2" }

    var body: some View {
        ScrollView {
            switch phase {
            case "step3":
                created
            case "step2", "saving":
                form
            default:
                templates
            }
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
        .toolbar { toolbar }
        .onAppear {
            if phase == "step2" || phase == "saving", session.serverName.isEmpty {
                session.serverName = DiscordData.serverName(template: session.serverTemplateID).text(lang)
            }
            if phase == "step3", !session.didAutoSetup {
                session.didAutoSetup = true
                session.sheet = .setup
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
                    session.pickTemplate(template.id)
                    session.serverName = DiscordData.serverName(template: template.id).text(lang)
                } label: {
                    let mark = templateMark(template.id)
                    HStack(spacing: CheinRadius.s) {
                        Text(mark.glyph)
                            .font(.system(size: 20))
                            .frame(width: DiscordMeasure.tile, height: DiscordMeasure.tile)
                            .background(mark.fill, in: CheinRadius.continuous(CheinRadius.s))
                        DiscordText(copy: template.name, style: .body, weight: .semibold)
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
                session.open("dc-join")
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
                                style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                            )
                        )
                    Image(systemName: "plus")
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Circle())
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
            session.open("legal")
        } label: {
            (Text(CheinCopy(zh: "创建即表示你同意城瘾的 ", en: "By creating, you agree to Chein's ").text(lang))
                .foregroundColor(CheinColor.textSecondary)
            + Text(CheinCopy(zh: "社区准则", en: "Community guidelines").text(lang))
                .foregroundColor(CheinColor.textPrimary)
                .fontWeight(.semibold)
            + Text(lang == .en ? "." : "。")
                .foregroundColor(CheinColor.textSecondary))
            .font(.chein(.footnote))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(DiscordPress())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }

    private func templateMark(_ id: Int) -> (glyph: String, fill: Color) {
        switch id {
        case 0: ("🎒", Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255))
        case 1: ("🌃", Color(red: 47 / 255, green: 94 / 255, blue: 58 / 255))
        case 2: ("📷", Color(red: 58 / 255, green: 76 / 255, blue: 122 / 255))
        case 3: ("🚲", Color(red: 122 / 255, green: 90 / 255, blue: 47 / 255))
        case 4: ("🎲", Color(red: 122 / 255, green: 58 / 255, blue: 58 / 255))
        default: ("🏠", Color(red: 85 / 255, green: 85 / 255, blue: 85 / 255))
        }
    }

    private func submitServer() {
        if session.serverName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            session.serverName = CheinCopy(zh: "我的服务器", en: "My servers").text(lang)
        }
        session.createServer(lang: lang)
    }

    private var created: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: "checkmark")
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .background(CheinColor.success, in: Circle())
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
                session.sheet = .setup
            }
        }
        .padding(CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }
}

struct DiscordSetupSheet: View {
    @EnvironmentObject private var session: DiscordSession
    @Environment(\.dismiss) private var dismiss
    @State private var busyID: String?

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
        DiscordSheetFrame(
            title: finished
                ? CheinCopy(zh: "一切就绪", en: "All set")
                : CheinCopy(zh: "开始设置服务器", en: "Start setting up the server"),
            full: true
        ) {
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
                        DiscordWideButton(title: CheinCopy(zh: "进入服务器", en: "Enter server"), symbol: "chevron.right") {
                            dismiss()
                        }
                    } else {
                        ForEach(pending.indices, id: \.self) { index in
                            let step = pending[index]
                            setupRow(step, current: index == 0)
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
                                    Image(systemName: "checkmark")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                        .background(CheinColor.success, in: Circle())
                                    DiscordText(copy: step.title, style: .body, color: CheinColor.textSecondary)
                                    Spacer(minLength: 0)
                                }
                                .frame(minHeight: CheinHit.minimum)
                            }
                        }
                    }
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)

                DiscordWideButton(title: CheinCopy(zh: "稍后再说", en: "Maybe later"), kind: .secondary) {
                    dismiss()
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.vertical, CheinSpace.side)
            .animation(CheinMotion.sheet, value: session.setupDone)
            .animation(CheinMotion.sheet, value: session.setupFold)
        }
    }

    private var setupRing: some View {
        ZStack {
            Circle()
                .stroke(CheinColor.textTertiary, lineWidth: 3.5)
            Circle()
                .trim(from: 0, to: total == 0 ? 0 : CGFloat(done) / CGFloat(total))
                .stroke(CheinColor.success, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if finished {
                Circle().fill(CheinColor.success)
                Image(systemName: "checkmark")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
            }
        }
        .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinSpace.titleToContent + CheinRadius.s)
        .accessibilityHidden(true)
    }

    private func setupRow(_ step: DiscordSetupStep, current: Bool) -> some View {
        let busy = busyID == step.id
        return HStack(spacing: CheinRadius.s) {
            Circle()
                .trim(from: busy ? 0.15 : 0, to: 1)
                .stroke(busy ? CheinColor.success : CheinColor.textTertiary, lineWidth: 1.5)
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                .rotationEffect(.degrees(busy ? 360 : 0))
                .animation(busy ? .linear(duration: 0.8).repeatForever(autoreverses: false) : .default, value: busy)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                DiscordText(copy: step.title, style: .body, weight: .semibold)
                if current {
                    DiscordText(copy: stepDetail(step), style: .footnote, color: CheinColor.textSecondary)
                }
            }
            Spacer(minLength: CheinRadius.s)
            DiscordPill(
                title: busy ? step.busy : CheinCopy(zh: "开始", en: "Start"),
                kind: current && !busy ? .primary : .secondary
            ) {
                begin(step.id)
            }
            .disabled(busyID != nil)
        }
        .padding(CheinRadius.s)
        .background(current ? CheinColor.secondaryFill : Color.clear, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func stepDetail(_ step: DiscordSetupStep) -> CheinCopy {
        switch step.id {
        case "invite":
            return CheinCopy(zh: "分享邀请链接，7 天内有效", en: "Share invite link, valid for 7 days")
        case "chan":
            return CheinCopy(zh: "比如 #集合点、#照片墙", en: "e.g. #meetup, #photo-wall")
        default:
            return step.detail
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

struct DiscordJoinPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private var joining: Bool { state == "joining" }
    private var ready: Bool { DiscordData.linkIsValid(session.joinLink) }
    private var showError: Bool { state == "invalid" || session.joinTried }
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
                        .discordInput()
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
                        session.open("clubs")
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
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordFormCheck(isComplete: ready && !joining, missing: missing) {
                    submitJoin()
                }
            }
        }
        .onAppear {
            if state != "normal", session.joinLink.isEmpty {
                session.joinLink = "chein.cn/i/xx"
            }
            if state == "invalid" { session.joinTried = true }
        }
    }

    private func submitJoin() {
        let text = session.joinLink.trimmingCharacters(in: .whitespacesAndNewlines)
        guard DiscordData.linkIsValid(text) else {
            session.joinTried = true
            return
        }
        session.joinServer()
        session.pop()
    }
}
