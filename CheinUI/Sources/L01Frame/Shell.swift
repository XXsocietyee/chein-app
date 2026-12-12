import CheinDesign
import SwiftUI

struct L01ShellBody: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack(alignment: .bottom) {
            ground
            VStack(spacing: 0) {
                if showsInlineTitle {
                    L01Text(L01Copy.title(session.currentID))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial)
                }
                L01Screen(id: session.currentID, state: session.state(for: session.currentID))
                    .id(session.currentID + session.state(for: session.currentID))
            }
            if let outcome = session.outcome {
                L01Text(outcome)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .padding(.bottom, session.hidesDock ? CheinSpace.side : CheinSpace.rowHeight * 2)
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !session.hidesDock { dock }
            else if session.plusVisible && session.stack.isEmpty { plusButton }
        }
        .overlay { if let ask = session.ask { askOverlay(ask) } }
        .overlay { if let menu = session.menu { menuOverlay(menu) } }
        .overlay { if let undo = session.undo { undoBar(undo) } }
        .sheet(item: $session.sheet) { sheet in
            sheetBody(sheet)
                .presentationDragIndicator(.visible)
        }
        .animation(CheinMotion.pop, value: session.dockCollapsed)
        .animation(CheinMotion.glass, value: session.menuExpanded)
        .animation(CheinMotion.sheet, value: session.outcome?.zh)
    }

    private var showsInlineTitle: Bool {
        session.contentScrolled && session.stack.isEmpty && session.rootID != "home" && !session.rootID.hasPrefix("onb-")
    }

    @ViewBuilder
    private var ground: some View {
        let id = session.currentID
        if id == "privacy-nearby" || id == "safety-share" || (id == "roam" && session.roamTab == 1) {
            CheinColor.settingsGround.ignoresSafeArea()
        } else if id == "widgets-gallery" {
            widgetWash.ignoresSafeArea()
        } else if id == "me" || id == "post-feed" {
            ZStack {
                CheinColor.ground
                CheinColor.accent.opacity(0.22)
            }
            .ignoresSafeArea()
        } else if id == "clubs" {
            ZStack {
                CheinColor.ground
                CheinColor.success.opacity(0.2)
            }
            .ignoresSafeArea()
        } else if id == "roam" || id.hasPrefix("onb-") || id == "impact-memory" {
            ZStack {
                CheinColor.ground
                CheinColor.accent.opacity(0.18)
            }
            .ignoresSafeArea()
        } else {
            CheinColor.ground.ignoresSafeArea()
        }
    }

    private var widgetWash: some View {
        let tint: Color
        switch session.widgetSky {
        case "dawn": tint = CheinColor.warning
        case "dusk": tint = CheinColor.sealInk
        case "night": tint = CheinColor.accent
        default: tint = CheinColor.accent
        }
        return ZStack {
            CheinColor.ground
            tint.opacity(session.widgetLook == "tinted" ? 0.45 : 0.22)
        }
    }

    private var dock: some View {
        VStack(spacing: CheinSpace.cardGap) {
            if session.showsMiniPlayer { miniPlayer }
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                if session.dockCollapsed {
                    collapsedTab
                } else {
                    CheinDock(selection: Binding(
                        get: { session.tab },
                        set: { session.select(tab: $0) }
                    ), lang: lang)
                }
                if session.menuExpanded && !session.dockCollapsed {
                    menuButtons
                }
                avatar
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    private var miniPlayer: some View {
        HStack(spacing: CheinSpace.cardGap) {
            Button { session.open("play-hub") } label: {
                CheinMiniPlayer(
                    title: L01Fixtures.continueTitle.text(lang),
                    chapter: L01Fixtures.continueChapter.text(lang)
                )
            }
            .buttonStyle(.plain)
            L01IconButton(
                system: session.playing ? "pause.fill" : "play.fill",
                label: session.playing ? CheinCopy(zh: "暂停", en: "Pause") : CheinCopy(zh: "继续", en: "Continue"),
                haptic: .medium
            ) {
                session.playing.toggle()
                if session.playing {
                    session.open("play-hub")
                } else {
                    session.toast(CheinCopy(zh: "已暂停计时", en: "Timer paused"))
                }
            }
        }
    }

    private var collapsedTab: some View {
        Button {
            session.dockCollapsed = false
        } label: {
            Image(systemName: icon(for: session.rootID))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L01Copy.title(session.rootID).text(lang)))
    }

    private var menuButtons: some View {
        HStack(spacing: 0) {
            menuLink("channel", CheinCopy(zh: "频道", en: "Channels"), "bubble.left.and.bubble.right")
            menuLink("template", CheinCopy(zh: "发布", en: "Publish"), "paperplane")
        }
        .background(.ultraThinMaterial, in: Capsule())
    }

    private func menuLink(_ id: String, _ title: CheinCopy, _ symbol: String) -> some View {
        Button {
            let stay = session.menuExpanded
            session.open(id)
            session.menuExpanded = stay
        } label: {
            VStack(spacing: 0) {
                Image(systemName: symbol)
                    .font(.chein(.caption, weight: .semibold))
                Text(title.text(lang))
                    .font(.chein(.caption, weight: session.rootID == id ? .bold : .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(session.rootID == id ? CheinColor.textPrimary : CheinColor.textSecondary)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(.plain)
    }

    private var avatar: some View {
        Button {
            session.tapAvatar()
        } label: {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "person.fill")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.surface, in: Circle())
                Circle()
                    .fill(presenceColor)
                    .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                    .overlay(Circle().stroke(CheinColor.ground, lineWidth: 1))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(CheinCopy(zh: "我的", en: "Profile").text(lang)))
        .simultaneousGesture(LongPressGesture(minimumDuration: L01Time.statusHold).onEnded { _ in
            session.statusOpen = true
        })
        .overlay(alignment: .topTrailing) {
            if session.statusOpen { statusMenu.offset(y: -CheinSpace.rowHeight * 4) }
        }
    }

    private var presenceColor: Color {
        switch session.presence {
        case .online: CheinColor.success
        case .idle: CheinColor.warning
        case .dnd: CheinColor.destructive
        case .invisible: CheinColor.textTertiary
        }
    }

    private var statusMenu: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(L01Presence.allCases) { item in
                Button {
                    session.presence = item
                    session.statusOpen = false
                    session.toast(CheinCopy(zh: "状态：\(item.title.zh)", en: "Status: \(item.title.en)"))
                } label: {
                    HStack {
                        Circle().fill(color(item)).frame(width: CheinRadius.s, height: CheinRadius.s)
                        Text(item.title.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        if session.presence == item {
                            Image(systemName: "checkmark")
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(.plain)
            }
            Button {
                session.statusOpen = false
                session.menuExpanded = false
                session.open("me")
            } label: {
                Text(CheinCopy(zh: "查看我的主页", en: "View my profile").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(.plain)
        }
        .frame(width: CheinSpace.rowHeight * 4)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func color(_ item: L01Presence) -> Color {
        switch item {
        case .online: CheinColor.success
        case .idle: CheinColor.warning
        case .dnd: CheinColor.destructive
        case .invisible: CheinColor.textTertiary
        }
    }

    private var plusButton: some View {
        HStack {
            Spacer()
            Button {
                if session.rootID == "template" {
                    session.menu = L01Menu(
                        title: CheinCopy(zh: "发布模板", en: "Publish"),
                        message: CheinCopy(zh: "选择你要发布的内容", en: "What would you like to publish?"),
                        items: [
                            L01MenuItem(title: CheinCopy(zh: "发布主题", en: "Publish theme")) { session.open("publish-topic") },
                            L01MenuItem(title: CheinCopy(zh: "发布玩法模板", en: "Publish game")) { session.open("publish-template") }
                        ]
                    )
                } else {
                    session.open("post-compose")
                }
            } label: {
                Image(systemName: "plus")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(session.rootID == "template"
                ? CheinCopy(zh: "发布模板", en: "Publish").text(lang)
                : CheinCopy(zh: "发帖", en: "Post").text(lang)))
            .padding(CheinSpace.side)
        }
    }

    private func icon(for id: String) -> String {
        switch id {
        case "home": "house.fill"
        case "roam": "location.north.line"
        case "clubs": "person.2.fill"
        case "post-feed": "text.bubble"
        case "template": "paperplane.fill"
        case "me": "person.fill"
        case "channel": "bubble.left.and.bubble.right.fill"
        default: "house.fill"
        }
    }

    private func undoBar(_ undo: L01Undo) -> some View {
        VStack {
            Spacer()
            HStack(spacing: CheinSpace.side) {
                L01Text(undo.message)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                Button {
                    session.performUndo()
                } label: {
                    Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.rowHeight * 2)
        }
        .transition(.move(edge: .bottom))
    }

    private func askOverlay(_ ask: L01Ask) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
                .onTapGesture { session.ask = nil }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01Text(ask.title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(ask.message)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                L01Button(
                    title: ask.confirm,
                    kind: ask.destructive ? .secondary : .primary,
                    haptic: ask.destructive ? .warning : .success
                ) {
                    session.ask = nil
                    ask.action()
                }
                L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) {
                    session.ask = nil
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
        }
    }

    private func menuOverlay(_ menu: L01Menu) -> some View {
        ZStack(alignment: .bottom) {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
                .onTapGesture { session.menu = nil }
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Capsule().fill(CheinColor.textTertiary).frame(width: CheinSpace.cta, height: CheinRadius.xs)
                    .frame(maxWidth: .infinity)
                if let title = menu.title {
                    L01Text(title)
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                if let message = menu.message {
                    L01Text(message)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                ForEach(menu.items) { item in
                    Button {
                        session.menu = nil
                        item.action()
                    } label: {
                        L01Text(item.title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                L01Button(title: CheinCopy(zh: "取消", en: "Cancel"), kind: .secondary, haptic: .light) {
                    session.menu = nil
                }
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
        }
    }

    @ViewBuilder
    private func sheetBody(_ sheet: L01Sheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    Spacer()
                    CheinGlassClose { session.sheet = nil }
                }
                switch sheet {
                case .qr: qrSheet
                case .share: shareSheet
                case .impactCard: ImpactCardSheet()
                case .account(let key): AccountSheet(trigger: key)
                case .playerCode: playerCodeSheet
                case .shareProfile: shareProfileSheet
                case .widgetEdit: WidgetEditSheet()
                case .standby: StandbySheet()
                }
            }
            .padding(CheinSpace.side)
        }
        .cheinGround(.content)
    }

    private var qrSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "我的城瘾码", en: "My Chein code"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Image(systemName: "qrcode")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityLabel(Text(CheinCopy(zh: "城瘾二维码", en: "Chein QR code").text(lang)))
            L01Text(CheinCopy(zh: "让朋友扫一扫，加你为好友", en: "Let a friend scan to add you"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            L01Button(title: CheinCopy(zh: "保存图片", en: "Save image"), haptic: .success) {
                session.toast(CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var shareSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "分享", en: "Share"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            let items: [(CheinCopy, String)] = [
                (CheinCopy(zh: "微信好友", en: "WeChat friends"), "bubble.left"),
                (CheinCopy(zh: "朋友圈", en: "Moments"), "sparkles"),
                (CheinCopy(zh: "复制链接", en: "Copy link"), "link"),
                (CheinCopy(zh: "生成海报", en: "Create poster"), "photo"),
                (CheinCopy(zh: "保存图片", en: "Save image"), "square.and.arrow.down")
            ]
            ForEach(items.indices, id: \.self) { i in
                Button {
                    session.shareOutcome(i)
                } label: {
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: items[i].1)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                        Text(items[i].0.text(lang))
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var playerCodeSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "我的玩家码", en: "My player code"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Image(systemName: "qrcode")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: CheinSpace.rowHeight * 3, height: CheinSpace.rowHeight * 3)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
            Text(L01Fixtures.playerCode)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "好友扫码或输入玩家码注册，你们各得 200 积分。已邀请 3 人。", en: "Friends who sign up by scanning your code or entering your player code each earn 200 points. 3 invited."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
            L01Button(title: CheinCopy(zh: "复制玩家码", en: "Copy player code"), kind: .secondary, haptic: .success) {
                session.toast(CheinCopy(zh: "玩家码已复制", en: "Player code copied"))
            }
            L01Button(title: CheinCopy(zh: "发给好友", en: "Send to a friend")) {
                session.sheet = .share
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var shareProfileSheet: some View {
        VStack(spacing: CheinSpace.side) {
            L01Text(CheinCopy(zh: "分享我的主页", en: "Share my profile"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01Text(L01Fixtures.meName).font(.chein(.title3, weight: .bold))
                L01Text(CheinCopy(zh: "Lv.6 城市探索者 · 上海", en: "Lv.6 City Explorer · Shanghai"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                HStack(spacing: CheinSpace.side) {
                    stat("18", CheinCopy(zh: "印章", en: "Stamps"))
                    stat("12.9%", CheinCopy(zh: "城市点亮", en: "City lit"))
                    stat("42.6", CheinCopy(zh: "公里", en: "km"))
                }
                Text(L01Fixtures.playerCode + " · CHEIN")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            L01Button(title: CheinCopy(zh: "保存图片", en: "Save image"), kind: .secondary, haptic: .success) {
                session.toast(CheinCopy(zh: "已保存到相册", en: "Saved to Photos"))
            }
            L01Button(title: CheinCopy(zh: "分享", en: "Share")) { session.sheet = .share }
        }
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(label).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
