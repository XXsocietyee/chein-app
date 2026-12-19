import SwiftUI
import CheinDesign

struct L17TemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var reading = L17Reading.shared
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tab = 0
    @State private var descOpen = false
    @State private var rulesOpen = false
    @State private var capsOpen = false
    @State private var heartTick = 0
    @State private var gameID: String
    /// Live read (`L17TopicsData.l17Game`, `api/template/info` like the old template detail): loading / normal / error.
    @State private var livePhase = "loading"

    init(session: Binding<L17Session>) {
        _session = session
        let resolved = L17Live.gameID(params: session.wrappedValue.params, handoff: L17TplHandoff.gameID, samplesAllowed: L17Data.showsSamples)
        _gameID = State(initialValue: resolved ?? "")
    }

    /// Server id of the game on screen: a live id (`live-12`, `live-template-12`) or a curated shelf game the server listed.
    private var serverID: Int? { L17Live.serverID(gameID) ?? L17LiveCache.gameServerIDs[gameID] }

    private var liveMode: Bool {
        L17Live.isLive && serverID != nil && ["normal", "mine", "signed-out"].contains(session.pageState)
    }

    private var phase: String {
        if L17Live.isLive && gameID.isEmpty { return "missing-param" }
        guard liveMode else { return session.pageState }
        return livePhase == "normal" ? session.pageState : livePhase
    }

    /// The my-project template behind this page (owner writes), if it is one.
    private var ownRef: (kind: String, id: Int)? { L17LiveCache.projectRefs[gameID] }

    private func loadLive() async {
        guard liveMode, let id = serverID, let provider = L17Live.provider else { return }
        if L17LiveCache.games[gameID] == nil { livePhase = "loading" }
        switch await provider.l17Game(id: id) {
        case .loaded(let value):
            L17LiveCache.games[gameID] = L17Live.game(value, samples: L17Data.sampleShelfGames + L17Data.sampleGuideTemplates, id: gameID)
            livePhase = "normal"
        case .empty:
            livePhase = "missing-param"
        case .failed:
            livePhase = L17LiveCache.games[gameID] == nil ? "error" : "normal"
        case .loading:
            break
        }
    }

    private func ownWrite(_ action: L17LiveProjectAction, done: CheinCopy, then: @escaping () -> Void) {
        guard let provider = L17Live.provider else { return }
        Task {
            switch await provider.l17ProjectAction(action) {
            case .done:
                L17LiveCache.projects["template"] = nil
                session.report(done)
                then()
            case .failed(let message):
                session.report(L17Copy(message.isEmpty ? "操作失败，请重试" : message, message.isEmpty ? "Couldn't finish. Please try again" : message))
            case .unavailable:
                session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
            }
        }
    }

    private var effectiveSize: DynamicTypeSize { max(typeSize, reading.size) }
    private var game: L17Game { L17Data.game(gameID) }
    private var detail: L17GameDetail { L17Data.detail(of: game) }
    /// Live intro is the server summary. The sample generator invents player count and a stock paragraph.
    private var introText: CheinCopy { L17Live.isLive ? game.short : detail.description }
    private var detailStats: [(value: String, labelZH: String, labelEN: String)] {
        L17Live.stats(uses: game.uses, minutes: game.minutes, rating: L17Live.isLive ? game.rating : detail.rating, live: L17Live.isLive)
    }
    private var mine: Bool { ["mine", "off-shelf", "rejected"].contains(session.pageState) }
    /// The prototype's signed-out state, or a live read while the provider reports no account
    /// (the page stays readable; apply / save / report ask to log in, like template.js `signed-out`).
    private var signedOut: Bool {
        if session.pageState == "signed-out" { return true }
        guard liveMode, session.pageState == "normal", let provider = L17Live.provider else { return false }
        return !provider.l17SignedIn
    }
    private var saved: Bool { session.favorited.contains(game.id) }

    var body: some View {
        Group {
            switch phase {
            case "loading":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    L17TplSkeleton()
                        .opacity(0.5)
                    Spacer(minLength: 0)
                }
                .background(CheinColor.ground)
            case "error":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    Spacer(minLength: 0)
                    L17LoadBack(
                        title: L17Copy("玩法没能打开", "Couldn’t open gameplay"),
                        detail: L17Copy("网络异常，玩法详情加载失败。", "Network error. The gameplay details failed to load."),
                        retry: {
                            if liveMode { Task { await loadLive() } } else { session.pageState = "normal" }
                        },
                        back: { session.back() }
                    )
                    Spacer(minLength: 0)
                }
            case "missing-param":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    Spacer(minLength: 0)
                    L17BrokenLink { session.back() }
                    Spacer(minLength: 0)
                }
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in handleMenu() }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
        .task { await loadLive() }
        .cheinHaptic(.light, trigger: heartTick)
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, effectiveSize)
    }

    private var content: some View {
        L17TplHeroScroll(symbol: game.symbol, picture: game.cover, title: game.title, gameplay: true, trailing: { navRight }) {
            VStack(alignment: .leading, spacing: 0) {
                head
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, 10)
                    .padding(.bottom, L17Metric.block - 4)
                if signedOut {
                    Button { session.go("login") } label: {
                        HStack(spacing: L17Metric.tight) {
                            L17Icon(name: "person.fill", style: .footnote, color: CheinColor.accent)
                            L17Text(L17Copy("登录后可以应用和收藏玩法", "Sign in to apply and save gameplay"), style: .footnote, color: CheinColor.accent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            L17Text(L17Copy("登录", "Sign in"), style: .footnote, weight: .medium, color: CheinColor.accent)
                                .layoutPriority(1)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.accent.opacity(0.14), in: CheinRadius.continuous(CheinRadius.s))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, 10)
                }
                cta
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, L17Metric.block)
                ownBanner
                tabs
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, L17Metric.stack)
                Group {
                    if tab == 0 { details } else { capabilities }
                }
                .id(tab)
                .transition(.opacity.combined(with: .offset(y: CheinRadius.s)))
                notice
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, L17Metric.block)
                if !mine {
                    Button(action: report) {
                        Text(L17Copy("举报", "Report").text(lang))
                            .font(.chein(.footnote))
                            .underline()
                            .foregroundStyle(CheinColor.textTertiary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                }
                Color.clear.frame(height: CheinSpace.sectionTop + L17Metric.stack)
            }
            .animation(reduceMotion ? nil : CheinMotion.push, value: tab)
        }
    }

    private var tabs: some View {
        let titles = [L17Copy("详情", "Details"), L17Copy("能力", "Skills")]
        return HStack(spacing: 22) {
            ForEach(titles.indices, id: \.self) { index in
                Button { tab = index } label: {
                    L17Text(titles[index], style: .subhead, weight: .semibold,
                            color: tab == index ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if tab == index { Capsule().fill(CheinColor.textPrimary).frame(height: 2) }
                        }
                        .padding(.horizontal, 4)
                        .frame(minWidth: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(tab == index ? .isSelected : [])
            }
        }
        .cheinHaptic(.selection, trigger: tab)
    }

    private var publisher: CheinCopy {
        mine ? L17Copy("我的作品", "My work") : L17Copy("城瘾", "Chein")
    }

    // MARK: head + CTA

    private var head: some View {
        let layout = effectiveSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: L17Metric.stack))
            : AnyLayout(HStackLayout(spacing: L17Metric.inset))
        return layout {
            Button(action: {
                    L17TplHandoff.viewerPicture = game.cover
                    session.present(.viewer(L17TplCaption.pack(game.title)))
                }) {
                L17Mark(symbol: game.symbol, picture: game.cover)
                    .frame(width: 123, height: 123)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .shadow(color: CheinColor.ground.opacity(0.35), radius: CheinSpace.sectionTop / 2, y: L17Metric.stack - 2)
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("查看封面 \(game.title.zh) 的封面", "View cover. Cover of \(game.title.en)").text(lang)))
            VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
                L17Text(game.title, style: .title3, weight: .bold)
                    .lineLimit(effectiveSize.isAccessibilitySize ? nil : 2)
                Button(action: { session.go(mine ? "me" : "template-shelf") }) {
                    L17Text(publisher, style: .subhead, color: CheinColor.textPrimary.opacity(0.82))
                        .lineLimit(effectiveSize.isAccessibilitySize ? nil : 1)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .padding(.vertical, effectiveSize.isAccessibilitySize ? 0 : -8)
                if !mine {
                    L17Text(L17Copy("官方", "Official"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.tight - 2)
                        .padding(.vertical, 2)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs / 2))
                }
            }
            if !effectiveSize.isAccessibilitySize { Spacer(minLength: 0) }
        }
    }

    private var cta: some View {
        HStack(spacing: L17Metric.stack) {
            CheinButton(mine ? L17Copy("继续编辑", "Continue editing").text(lang) : L17Copy("应用", "Use").text(lang)) {
                if signedOut {
                    session.go("login")
                } else {
                    L17TplHandoff.gameID = game.id
                    // template.js: 继续编辑 → { id, scope: 'my' }; 应用 → { from: id }.
                    session.go("template-editor", params: mine ? ["id": game.id, "scope": "my"] : ["from": game.id])
                }
            }
            L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享玩法", "Share game"), haptic: .medium) {
                session.present(.share(shareLine(game.title)))
            }
            .frame(width: 50, height: 50)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    @ViewBuilder
    private var navRight: some View {
        if mine {
            L17IconButton(name: "ellipsis", label: L17Copy("管理", "Manage")) {
                session.present(.menu(L17Menu(id: "tpl-manage", title: game.title, items: [
                    L17MenuItem(id: "tpl-edit", title: L17Copy("继续编辑", "Continue editing")),
                    L17MenuItem(id: "tpl-copy", title: L17Copy("复制为新模板", "Copy as new template")),
                    L17MenuItem(id: session.pageState == "off-shelf" ? "tpl-relist" : "tpl-unlist", title: session.pageState == "off-shelf" ? L17Copy("重新上架", "Relist") : L17Copy("下架", "Unpublish")),
                    L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game")),
                    L17MenuItem(id: "tpl-delete", title: L17Copy("删除", "Delete"), destructive: true)
                ])))
            }
        } else {
            Button(action: toggleSave) {
                L17Icon(name: saved ? "heart.fill" : "heart", color: saved ? CheinColor.destructive : CheinColor.textPrimary)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: heartTick)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("收藏", "Save").text(lang)))
            .accessibilityAddTraits(saved ? .isSelected : [])
            L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                session.present(.menu(L17Menu(id: "tpl-more", title: nil, items: [
                    L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game")),
                    L17MenuItem(id: "tpl-link", title: L17Copy("复制链接", "Copy link")),
                    L17MenuItem(id: signedOut ? "tpl-login" : "tpl-report", title: L17Copy("举报", "Report"), destructive: !signedOut)
                ])))
            }
        }
    }

    private func toggleSave() {
        heartTick += 1
        if signedOut {
            session.go("login")
            return
        }
        if saved {
            session.favorited.remove(game.id)
            session.report(L17Copy("已取消收藏", "Removed from saved"))
        } else {
            session.favorited.insert(game.id)
            session.report(L17Copy("已收藏", "Saved"))
        }
    }

    // MARK: own status strip (mine / off-shelf / rejected)

    @ViewBuilder
    private var ownBanner: some View {
        if session.pageState == "off-shelf" {
            ownStrip(L17TplStatusPill(title: L17Copy("已下架", "Unlisted"), tone: CheinColor.warning), L17Copy("模板广场里看不到它", "It won't appear in the Template Plaza")) {
                smallPill(L17Copy("重新上架", "Relist"), primary: true, action: relist)
            }
        } else if session.pageState == "rejected" {
            ownStrip(L17TplStatusPill(title: L17Copy("未通过", "Didn't pass"), tone: CheinColor.destructive), L17Copy("修改后可重新提交", "Edit it, then submit again")) {
                smallPill(L17Copy("去修改", "Edit it"), primary: true) {
                    L17TplHandoff.gameID = game.id
                    session.go("template-editor", params: ["id": game.id, "scope": "my"])
                }
            }
        } else if mine {
            ownStrip(L17TplStatusPill(title: L17Copy("已上架", "Listed"), tone: CheinColor.success), L17Copy("\(game.uses) 次采用", "\(game.uses) adoptions")) {
                smallPill(L17Copy("我的模板", "My templates"), primary: false) { session.go("my-projects", params: ["tab": "template"], state: "templates") }
            }
        }
    }

    private func ownStrip<Trailing: View>(_ pill: L17TplStatusPill, _ text: CheinCopy, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: L17Metric.stack - 2) {
            pill
            L17Text(text, style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: L17Metric.tight)
            trailing()
        }
        .padding(.horizontal, L17Metric.stack + 2)
        .padding(.vertical, L17Metric.tight)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, -L17Metric.tight)
        .padding(.bottom, L17Metric.block - 4)
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }

    private func smallPill(_ title: CheinCopy, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L17Text(title, style: .caption, weight: .semibold, color: primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, L17Metric.stack)
                .frame(minHeight: CheinHit.minimum - L17Metric.tight)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
    }

    // MARK: 详情

    private var details: some View {
        VStack(alignment: .leading, spacing: L17Metric.block) {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("book.closed", L17Copy("简介", "Intro"))
                L17Text(introText, style: .subhead, color: CheinColor.textPrimary.opacity(0.8))
                    .lineSpacing(7)
                    .lineLimit(descOpen ? nil : 4)
                if descLong {
                    moreButton(open: descOpen, closed: L17Copy("更多", "More")) { descOpen.toggle() }
                }
            }
            .padding(.top, L17Metric.tight)
            if session.pageState == "rejected" {
                L17Banner(symbol: "exclamationmark.triangle", text: L17Copy("审核反馈：封面图包含第三方商标，请替换后重新提交", "Review note: the cover includes a third-party logo. Replace it and submit again"), tone: CheinColor.destructive)
            }
            let statsLayout = effectiveSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: L17Metric.tight))
                : AnyLayout(HStackLayout(spacing: L17Metric.tight))
            statsLayout {
                ForEach(Array(detailStats.enumerated()), id: \.offset) { _, row in
                    stat(L17Copy(row.value, row.value.replacingOccurrences(of: " 分钟", with: " min")), L17Copy(row.labelZH, row.labelEN))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("list.number", L17Copy("规则", "Rules"))
                VStack(alignment: .leading, spacing: L17Metric.stack - 2) {
                    ForEach(Array(detail.rules.enumerated()), id: \.offset) { index, rule in
                        HStack(alignment: .top, spacing: L17Metric.stack - 2) {
                            L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .caption, weight: .semibold, alignment: .center)
                                .frame(width: L17Metric.block - 2, height: L17Metric.block - 2)
                                .background(CheinColor.secondaryFill, in: Circle())
                            L17Text(rule, style: .subhead, color: CheinColor.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, L17Metric.stack + 2)
                .padding(.vertical, L17Metric.stack)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(maxHeight: rulesOpen ? nil : L17Metric.cover + CheinSpace.sectionTop + L17Metric.inset, alignment: .top)
                .clipped()
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .mask {
                    if rulesOpen {
                        Rectangle()
                    } else {
                        LinearGradient(stops: [.init(color: CheinColor.ground, location: 0.7), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)
                    }
                }
                .animation(reduceMotion ? nil : CheinMotion.push, value: rulesOpen)
                moreButton(open: rulesOpen, closed: L17Copy("更多", "More")) { rulesOpen.toggle() }
            }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("magnifyingglass", L17Copy("怎么验证", "How to verify"))
                VStack(spacing: 0) {
                    kv(L17Copy("核验方式", "Check"), detail.methodName)
                    if let question = detail.question {
                        CheinColor.secondaryFill.frame(height: 0.5)
                        kv(L17Copy("节点题面", "Prompt"), question)
                    }
                }
                .padding(.horizontal, L17Metric.stack + 2)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.tight) {
                    metaChip(L17Copy("难度 \(game.difficulty.zh)", "Difficulty \(game.difficulty.en)"))
                    metaChip(game.people)
                }
            }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("building.2", L17Copy("分类与适用场景", "Categories and use cases"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: L17Metric.stack + 2) {
                        ForEach(Array(detail.scenes.enumerated()), id: \.offset) { index, scene in
                            Button(action: {
                                L17TplHandoff.shelfTag = scene.zh
                                session.go("template-shelf")
                            }) {
                                VStack(spacing: L17Metric.tight - 2) {
                                    L17PicIcon(symbol: detail.sceneIcons[index], picture: L17Pic.scene(scene.zh))
                                        .frame(width: CheinSpace.titleToContent + 6, height: CheinSpace.titleToContent + 6)
                                        .frame(width: CheinSpace.fieldHeight - 11, height: CheinSpace.fieldHeight - 11)
                                        .background(CheinColor.surface, in: Circle())
                                    L17Text(scene, style: .caption, alignment: .center)
                                }
                                .frame(width: CheinSpace.fieldHeight, alignment: .top)
                                .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L17PressStyle())
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("flashlight.on", L17Copy("所需物料", "Supplies needed"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: L17Metric.tight) {
                        ForEach(Array(detail.materials.enumerated()), id: \.offset) { _, item in
                            metaChip(item)
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("shippingbox", L17Copy("包含内容", "What's included"))
                Button(action: {
                    L17TplHandoff.viewerPicture = game.cover
                    session.present(.viewer(L17TplCaption.pack(game.title)))
                }) {
                    VStack(alignment: .leading, spacing: 0) {
                        L17Mark(symbol: game.symbol, picture: game.cover)
                            .frame(maxWidth: .infinity)
                            .frame(height: L17Metric.hero + CheinSpace.titleToContent + 6)
                            .clipShape(Rectangle())
                        HStack {
                            L17Text(game.title, style: .subhead, weight: .semibold)
                            Spacer()
                            L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                        }
                        .padding(.horizontal, L17Metric.stack + 2)
                        .padding(.vertical, L17Metric.stack)
                    }
                    .background(CheinColor.surface)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("查看大图", "View image").text(lang)))
            }
            if !L17Live.isLive {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    section("lightbulb", L17Copy("创作者说", "Creator's note"))
                    HStack(alignment: .center, spacing: L17Metric.stack) {
                        L17Mark(symbol: game.symbol, picture: game.cover)
                            .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.fieldHeight - 2)
                        VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
                            L17Text(publisher, style: .footnote, weight: .semibold)
                            L17Text(detail.story, style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(L17Metric.stack + 2)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                }
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    section("star", L17Copy("评价", "Reviews"))
                    Button(action: { session.present(.reviews(game.id)) }) {
                        HStack(spacing: L17Metric.stack + 2) {
                            L17Text(L17Copy(detail.rating, detail.rating), style: .title1, weight: .bold)
                            VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
                                L17Stars(rating: Double(detail.rating) ?? 0, size: .footnote)
                                L17Text(L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) from players who went"), style: .caption, color: CheinColor.textTertiary)
                            }
                            Spacer()
                            L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                        }
                        .padding(L17Metric.stack + 2)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("评价 \(detail.rating) 分，\(detail.comments) 条", "Rated \(detail.rating), \(detail.comments) reviews").text(lang)))
                }
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.bottom, L17Metric.block)
    }

    // MARK: 能力

    private var versionChips: [CheinCopy] {
        [
            L17Copy("v1.3", "v1.3"),
            L17Copy("更新于 12月1日", "Updated Dec 1"),
            L17Copy("2 次修订", "2 revisions"),
            L17Copy("基于官方模板", "Based on an official template")
        ]
    }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: 0) {
            capRow(L17Copy("方式", "Method")) {
                metaChip(detail.methodName)
                Button(action: { session.present(.preview(game.id)) }) {
                    HStack(spacing: L17Metric.tight / 2) {
                        L17Text(L17Copy("节点预览", "Stop preview"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.primaryText)
                    }
                    .padding(.horizontal, L17Metric.stack)
                    .frame(minHeight: CheinSpace.sectionTop)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
            capRow(L17Copy("来源", "Source")) {
                metaChip(publisher)
            }
            if !L17Live.isLive {
                HStack(alignment: .top, spacing: L17Metric.stack + 2) {
                    L17Text(L17Copy("版本", "Version"), style: .footnote, color: CheinColor.textTertiary)
                        .frame(width: CheinHit.minimum, alignment: .leading)
                        .frame(minHeight: CheinHit.minimum)
                    L17Flow(spacing: L17Metric.tight) {
                        ForEach(Array(versionChips.enumerated()), id: \.offset) { _, chip in
                            metaChip(chip)
                        }
                    }
                    .frame(maxHeight: capsOpen ? nil : CheinHit.minimum, alignment: .top)
                    .clipped()
                    Button(action: { capsOpen.toggle() }) {
                        L17Text(capsOpen ? L17Copy("收起", "Collapse") : L17Copy("展开", "Expand"), style: .footnote, weight: .semibold)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                }
                .padding(.vertical, L17Metric.tight / 2)
                .overlay(alignment: .bottom) { CheinColor.secondaryFill.frame(height: 0.5) }
                .animation(reduceMotion ? nil : CheinMotion.push, value: capsOpen)
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, L17Metric.tight / 2)
        .padding(.bottom, L17Metric.block - 4)
    }

    private func capRow<Chips: View>(_ label: CheinCopy, @ViewBuilder chips: () -> Chips) -> some View {
        HStack(alignment: .top, spacing: L17Metric.stack + 2) {
            L17Text(label, style: .footnote, color: CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, alignment: .leading)
                .frame(minHeight: CheinHit.minimum)
            L17Flow(spacing: L17Metric.tight) { chips() }
        }
        .padding(.vertical, L17Metric.tight / 2)
        .overlay(alignment: .bottom) { CheinColor.secondaryFill.frame(height: 0.5) }
    }

    // MARK: pieces

    private var descLong: Bool {
        introText.zh.count > 70 || introText.en.count > 70
    }

    private func moreButton(open: Bool, closed: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: {
            withAnimation(reduceMotion ? nil : CheinMotion.push) { action() }
        }) {
            L17Text(open ? L17Copy("收起", "Collapse") : closed, style: .footnote, weight: .semibold)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .padding(.top, -L17Metric.tight)
    }

    private func metaChip(_ copy: CheinCopy) -> some View {
        L17Text(copy, style: .footnote, weight: .medium)
            .lineLimit(1)
            .padding(.horizontal, L17Metric.stack)
            .frame(minHeight: CheinSpace.sectionTop)
            .background(CheinColor.surface, in: Capsule())
            .overlay(Capsule().stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            .frame(minHeight: CheinHit.minimum)
    }

    private func shareLine(_ title: CheinCopy) -> String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(title.text(lang))"
    }

    private var notice: some View {
        VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
            L17Text(L17Copy("这是玩法模板，不能直接开团", "This is a game mode template and can't start a group directly"), style: .subhead, weight: .semibold)
            L17Text(mine
                    ? L17Copy("这是你的玩法模板，可以继续编辑；玩家要在活动发布后才能玩到。", "This is your game template. You can keep editing it. Players only reach it after an event is published.")
                    : L17Copy("「应用」会把这个玩法复制成你自己的玩法模板；玩家要在活动发布后才能玩到。", "Use copies this game into your own template. Players only reach it after an event is published."),
                    style: .footnote, color: CheinColor.textTertiary)
        }
        .padding(.horizontal, L17Metric.stack + 2)
        .padding(.vertical, L17Metric.stack)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .overlay(CheinRadius.continuous(CheinRadius.s).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
    }

    private func section(_ symbol: String, _ title: CheinCopy) -> some View {
        HStack(spacing: L17Metric.tight) {
            L17PicIcon(symbol: symbol, picture: L17Pic.section(symbol))
                .frame(width: L17Metric.block - 3, height: L17Metric.block - 3)
            L17Text(title, style: .body, weight: .bold)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func stat(_ value: CheinCopy, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            L17Text(value, style: .body, weight: .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            L17Text(label, style: .caption, color: CheinColor.textSecondary)
                .lineSpacing(6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, L17Metric.stack)
        .padding(.vertical, L17Metric.stack - 1)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func kv(_ key: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: L17Metric.inset) {
            L17Text(key, style: .subhead, color: CheinColor.textTertiary)
            Spacer(minLength: 0)
            L17Text(value, style: .subhead, weight: .semibold, alignment: .trailing)
        }
        .padding(.vertical, L17Metric.stack)
        .frame(minHeight: CheinHit.minimum)
    }

    // MARK: actions

    private func report() {
        if signedOut {
            session.go("login")
            return
        }
        session.ask(L17Dialog(
            title: L17Copy("举报内容", "Report this"),
            message: L17Copy("确认举报这条内容？举报后将提交平台审核。", "Report this? It goes to the platform for review."),
            confirmTitle: L17Copy("举报", "Report"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "tpl-report-go"
        ))
    }

    private func relist() {
        session.ask(L17Dialog(
            title: L17Copy("重新上架这个模板？", "Relist this template?"),
            message: L17Copy("上架后其他人可以在模板广场看到并应用它。", "Once listed, other people can see it on the template plaza and use it."),
            confirmTitle: L17Copy("上架", "List"),
            cancelTitle: L17Copy("取消", "Cancel"),
            confirmID: "tpl-relist-go"
        ))
    }

    private func handleMenu() {
        switch session.menuPick {
        case "tpl-edit":
            L17TplHandoff.gameID = game.id
            session.go("template-editor", params: ["id": game.id, "scope": "my"])
        case "tpl-copy":
            session.ask(L17Dialog(
                title: L17Copy("复制为新模板？", "Copy as a new template?"),
                message: L17Copy("会生成一份新的草稿，原模板保持不变。", "This makes a new draft. The original template stays as it is."),
                confirmTitle: L17Copy("复制", "Copy"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "tpl-copy-go"
            ))
        case "tpl-relist": relist()
        case "tpl-unlist":
            session.ask(L17Dialog(
                title: L17Copy("下架这个模板？", "Unlist this template?"),
                message: L17Copy("下架后模板广场里看不到它，已经应用的副本不受影响。", "Once unpublished, it won't appear in the template gallery. Copies already applied are not affected."),
                confirmTitle: L17Copy("下架", "Unpublish"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "tpl-unlist-go"
            ))
        case "tpl-share":
            session.present(.share(shareLine(game.title)))
        case "tpl-link":
            session.report(L17Copy("链接已复制", "Link copied"))
        case "tpl-report":
            report()
        case "tpl-login":
            session.go("login")
        case "tpl-delete":
            session.ask(L17Dialog(
                title: L17Copy("删除这个模板？", "Delete this template?"),
                message: L17Copy("删除后不能恢复，已经应用的副本不受影响。", "This cannot be undone. Copies already in use stay as they are."),
                confirmTitle: L17Copy("删除", "Delete"),
                cancelTitle: L17Copy("取消", "Cancel"),
                destructive: true,
                confirmID: "tpl-delete-go"
            ))
        default:
            break
        }
    }

    private func handleDialog() {
        switch session.dialogPick {
        case "tpl-report-go":
            session.present(.report)
        case "tpl-relist-go" where ownRef != nil:
            ownWrite(.setTemplateLibrary(id: ownRef?.id ?? 0, published: true), done: L17Copy("已重新上架", "Listed again")) {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "mine" }
            }
        case "tpl-unlist-go" where ownRef != nil:
            ownWrite(.setTemplateLibrary(id: ownRef?.id ?? 0, published: false), done: L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime")) {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "off-shelf" }
            }
        case "tpl-delete-go" where ownRef != nil:
            ownWrite(.deleteTemplate(id: ownRef?.id ?? 0), done: L17Copy("已删除", "Deleted")) {
                session.back()
            }
        case "tpl-relist-go":
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "mine" }
            session.report(L17Copy("已重新上架", "Listed again"))
        case "tpl-unlist-go":
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "off-shelf" }
            session.report(L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime"))
        case "tpl-copy-go":
            L17TplHandoff.gameID = game.id
            session.go("template-editor", params: ["from": game.id, "copy": "1"])
        case "tpl-delete-go":
            // template.js: 删除 confirms, then leaves the page (`then: { back: '' }`).
            session.report(L17Copy("已删除", "Deleted"))
            session.back()
        default:
            break
        }
    }
}

struct L17PreviewSheet: View {
    let gameID: String
    @Binding var session: L17Session
    @State private var answer = ""
    @State private var choice: String?
    @State private var pickTick = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var detail: L17GameDetail { L17Data.detail(of: L17Data.game(gameID)) }
    private var ready: Bool { choice != nil || !answer.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(
                title: L17Copy("节点交互预览", "Stop interaction preview"),
                isComplete: detail.method == 0 ? nil : ready,
                missing: detail.method == 0 ? nil : L17Copy("请先作答再完成预览", "Answer before finishing the preview"),
                onConfirm: detail.method == 0 ? nil : finish
            ) { session.dismissSheet() }
            if detail.method == 0 {
                L17Text(L17Copy("该玩法验证方式为「\(detail.methodName.zh)」，请报名参与活动后体验。", "This game checks by “\(detail.methodName.en)”. Join an event to try it."), style: .body, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, L17Metric.block)
                CheinButton(L17Copy("知道了", "Got it").text(lang), kind: .secondary) { session.dismissSheet() }
            } else if detail.method == 3, let question = detail.question {
                L17Text(question, style: .body, weight: .semibold)
                ForEach(Array(detail.options.enumerated()), id: \.offset) { index, option in
                    let key = ["A", "B", "C", "D"][index % 4]
                    let on = choice == key
                    Button(action: {
                        pickTick += 1
                        withAnimation(reduceMotion ? nil : CheinMotion.press) { choice = key }
                    }) {
                        L17Text(L17Copy("\(key).\(option.zh)", "\(key).\(option.en)"), style: .body, weight: .medium)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: CheinSpace.rowHeight - 10)
                            .padding(.horizontal, L17Metric.inset)
                            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                            .overlay(CheinRadius.continuous(CheinRadius.s).stroke(on ? CheinColor.primaryFill : CheinColor.secondaryFill, lineWidth: 1))
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
                commit
            } else {
                if let question = detail.question { L17Text(question, style: .body, weight: .semibold) }
                CheinField(L17Copy("输入预览答案", "Preview answer").text(lang), text: $answer)
                commit
            }
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.selection, trigger: pickTick)
    }

    private var commit: some View {
        L17Commit(title: L17Copy("完成预览", "Finish preview"), isComplete: ready, missing: L17Copy("请先作答再完成预览", "Answer before finishing the preview"), action: finish)
    }

    private func finish() {
        guard ready else {
            session.report(L17Copy("请先作答再完成预览", "Answer before finishing the preview"))
            return
        }
        session.dismissSheet()
        session.report(L17Copy("预览完成", "Preview complete"))
    }
}

struct L17ReportSheet: View {
    @Binding var session: L17Session
    @State private var reason: String?
    @State private var busy = false
    @State private var pickTick = 0
    @State private var sentTick = 0
    @Environment(\.cheinLang) private var lang

    private var reasons: [CheinCopy] {
        [
            L17Copy("色情低俗", "Sexual or vulgar"),
            L17Copy("违法违规", "Illegal"),
            L17Copy("侵犯版权或抄袭", "Copyright or copying"),
            L17Copy("虚假宣传", "Misleading claims"),
            L17Copy("引人不适", "Disturbing"),
            L17Copy("其他", "Something else")
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("选择举报原因", "Choose a report reason"), isComplete: reason != nil, missing: L17Copy("请选择举报原因", "Choose a report reason"), onConfirm: submit) {
                session.dismissSheet()
            }
            ForEach(reasons, id: \.zh) { item in
                let on = reason == item.zh
                Button(action: {
                    pickTick += 1
                    reason = item.zh
                }) {
                    L17Text(item, style: .body, weight: .medium)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: CheinSpace.rowHeight - 10)
                        .padding(.horizontal, L17Metric.inset)
                        .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                        .overlay(CheinRadius.continuous(CheinRadius.s).stroke(on ? CheinColor.primaryFill : CheinColor.secondaryFill, lineWidth: 1))
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            if busy {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
            } else {
                L17Commit(title: L17Copy("提交举报", "Submit report"), isComplete: reason != nil, missing: L17Copy("请选择举报原因", "Choose a report reason"), action: submit)
            }
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.selection, trigger: pickTick)
        .cheinHaptic(.success, trigger: sentTick)
    }

    private func submit() {
        guard reason != nil else {
            session.report(L17Copy("请选择举报原因", "Choose a report reason"))
            return
        }
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            sentTick += 1
            session.dismissSheet()
            session.report(L17Copy("已提交举报", "Report submitted"))
        }
    }
}

/// Full image viewer. Tap the image to close it; pinch to look closer, it springs back on release.
struct L17ViewerSheet: View {
    let caption: String
    @Binding var session: L17Session
    @State private var zoom: CGFloat = 1
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var copy: CheinCopy { L17TplCaption.unpack(caption) }

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy(" ", " "), onClose: { session.dismissSheet() })
            L17Mark(symbol: "photo", picture: L17TplHandoff.viewerPicture)
                .frame(height: L17Metric.poster * 0.8)
                .frame(maxWidth: .infinity)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .scaleEffect(zoom)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in zoom = max(1, min(3, value.magnification)) }
                        .onEnded { _ in
                            withAnimation(reduceMotion ? nil : CheinMotion.pop) { zoom = 1 }
                        }
                )
                .onTapGesture { session.dismissSheet() }
                .accessibilityLabel(Text(copy.text(lang)))
                .accessibilityHint(Text(L17Copy("点按关闭", "Tap to close").text(lang)))
                .zIndex(1)
            L17Text(copy, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
            CheinButton(L17Copy("保存图片", "Save image").text(lang), kind: .secondary, haptic: .success) {
                session.report(L17Copy("已保存到相册", "Saved to Photos"))
            }
            .padding(.top, L17Metric.tight)
        }
        .padding(L17Metric.inset)
    }
}

struct L17ReviewsSheet: View {
    let gameID: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var detail: L17GameDetail { L17Data.detail(of: L17Data.game(gameID)) }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("评价 · \(detail.rating)", "Reviews · \(detail.rating)"), onClose: { session.dismissSheet() })
            HStack {
                L17Stars(rating: Double(detail.rating) ?? 0, size: .subhead)
                Spacer()
                L17Text(L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) from players who went"), style: .footnote, color: CheinColor.textTertiary)
            }
            review(L17Copy("阿柚", "Ayou"), L17Copy("店员接暗号的时候自己先笑场了，整桌人都很放松。", "The staff laughed before they finished the code word, and the whole table relaxed."))
                .l17TplRise(0.05)
            review(L17Copy("城市漫步者", "City walker"), L17Copy("「\(L17Data.game(gameID).title.zh)」十几分钟就能玩完，适合等餐时来一局。", "“\(L17Data.game(gameID).title.en)” takes a few minutes, which is right while you wait for food."))
                .l17TplRise(0.1)
            review(L17Copy("小鹿", "Xiaolu"), L17Copy("规则一看就懂，下次带朋友再来。", "The rules are obvious. Next time I will bring friends."))
                .l17TplRise(0.15)
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.dismissSheet() }
                .padding(.top, L17Metric.tight / 2)
        }
        .padding(L17Metric.inset)
    }

    private func review(_ name: CheinCopy, _ text: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
            L17Text(name, style: .footnote, weight: .semibold)
            L17Text(text, style: .footnote, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L17Metric.stack + 2)
        .padding(.vertical, L17Metric.stack)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }
}

struct L17TopicTemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var reading = L17Reading.shared
    @State private var tab: Int
    @State private var open = false
    @State private var flip: Int?
    @State private var theme: L17Theme
    /// Lane id of the theme on screen (a pushed server id `12` reads as `live-12`).
    @State private var themeKey: String
    /// Live read (`L17TopicsData.l17Theme`, the public topic template detail the old screen used).
    @State private var livePhase = "loading"

    init(session: Binding<L17Session>) {
        _session = session
        let params = session.wrappedValue.params
        let pushed: String? = params["id"].map { Int($0) != nil ? "live-\($0)" : $0 }
        let initial = L17TplHandoff.theme(pushed)
        _theme = State(initialValue: initial)
        _themeKey = State(initialValue: (pushed.flatMap { L17Live.serverID($0) } != nil ? pushed : nil) ?? initial.id)
        // proto `tt.tabs(['详情', '能力'], params.tab === 'capabilities' ? 1 : 0)`.
        _tab = State(initialValue: params["tab"] == "capabilities" ? 1 : 0)
    }

    private var chapters: [L17Chapter] { L17Data.slicedChapters(nodeBudget: min(theme.games, 6)) }
    private var stops: [L17Node] { chapters.flatMap(\.nodes) }
    private var free: Bool { theme.productType != 1 }

    private var liveMode: Bool {
        L17Live.isLive && L17Live.themeServerID(themeKey) != nil && session.pageState == "normal"
    }

    private var phase: String {
        guard liveMode else { return session.pageState }
        return livePhase
    }

    private func loadLive() async {
        guard liveMode else { return }
        if L17LiveCache.themeDetails[themeKey] == nil { livePhase = "loading" }
        let next = await L17Live.loadTheme(themeKey)
        if let live = L17LiveCache.themeDetails[themeKey] { theme = live }
        L17LiveCache.chaptersKey = themeKey
        livePhase = next
    }

    var body: some View {
        Group {
            switch phase {
            case "loading":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    loadingSkeleton
                }
                .background(CheinAmbientGround().ignoresSafeArea())
            case "error":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    Spacer(minLength: 0)
                    L17LoadBack(
                        title: L17Copy("主题模板没能打开", "Couldn't open the theme template"),
                        detail: L17Copy("网络异常，主题模板加载失败。", "Network error. The theme template failed to load."),
                        retry: {
                            if liveMode { Task { await loadLive() } } else { session.pageState = "normal" }
                        },
                        back: { session.back() }
                    )
                    Spacer(minLength: 0)
                }
            case "missing-param":
                VStack(spacing: 0) {
                    L17TplBareNav()
                    Spacer(minLength: 0)
                    L17BrokenLink { session.back() }
                    Spacer(minLength: 0)
                }
            default:
                ZStack {
                    content
                    if let flip {
                        L17TplFlipCard(
                            chapters: L17Data.chapters,
                            index: flip,
                            onClose: { self.flip = nil },
                            onStart: {
                                self.flip = nil
                                session.go("play-session")
                            }
                        )
                        .zIndex(10)
                        .transition(.identity)
                    }
                }
            }
        }
        .onAppear { L17LiveCache.chaptersKey = liveMode ? themeKey : nil }
        .task { await loadLive() }
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "td-share":
                session.present(.share(shareLine))
            case "td-link":
                session.report(L17Copy("链接已复制", "Link copied"))
            case "td-report":
                session.ask(L17Dialog(
                    title: L17Copy("举报内容", "Report this"),
                    message: L17Copy("确认举报这条内容？举报后将提交平台审核。", "Report this? It goes to the platform for review."),
                    confirmTitle: L17Copy("举报", "Report"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    destructive: true,
                    confirmID: "td-reported"
                ))
            default:
                break
            }
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "td-reported" { session.report(L17Copy("已提交举报", "Report submitted")) }
        }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, reading.size)
    }

    private var shareLine: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(theme.title.text(lang))"
    }

    // template.js skel(): line widths are percentages of the padded viewport.
    private var loadingSkeleton: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    RoundedRectangle(cornerRadius: 4)
                        .frame(height: 268)
                        .padding(.bottom, 6)
                    let widths: [CGFloat] = [0.70, 0.40, 1, 1, 0.85]
                    ForEach(widths.indices, id: \.self) { index in
                        Capsule()
                            .frame(width: geo.size.width * widths[index], height: 14)
                            .padding(.top, index == 2 ? L17Metric.block : 0)
                    }
                }
                .foregroundStyle(CheinColor.textPrimary)
                .phaseAnimator(reduceMotion ? [false] : [false, true]) { view, bright in
                    view.opacity(bright ? 0.10 : 0.05)
                } animation: { _ in .easeInOut(duration: 0.6) }
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private var content: some View {
        L17TplHeroScroll(symbol: theme.symbol, picture: theme.cover, title: theme.title, gameplay: true, trailing: {
            L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                session.present(.menu(L17Menu(id: "td-more", title: nil, items: [
                    L17MenuItem(id: "td-share", title: L17Copy("分享主题模板", "Share theme template")),
                    L17MenuItem(id: "td-link", title: L17Copy("复制链接", "Copy link")),
                    L17MenuItem(id: "td-report", title: L17Copy("举报", "Report"), destructive: true)
                ])))
            }
        }) {
            VStack(alignment: .leading, spacing: 0) {
                head
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, 10)
                    .padding(.bottom, L17Metric.block - 4)
                HStack(spacing: L17Metric.stack) {
                    L17TplBusyButton(title: L17Copy("用这个模板", "Use this template")) {
                        session.go("publish-topic", params: ["fromTemplate": theme.id])
                    }
                    L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享主题模板", "Share theme template"), haptic: .medium) {
                        session.present(.share(shareLine))
                    }
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                }
                .padding(.horizontal, L17Metric.inset)
                .padding(.bottom, L17Metric.block)
                tabs
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, L17Metric.stack)
                Group {
                    if tab == 0 { details } else { capabilities }
                }
                .id(tab)
                .transition(.opacity.combined(with: .offset(y: CheinRadius.s)))
                Color.clear.frame(height: CheinSpace.sectionTop + L17Metric.stack)
            }
            .animation(reduceMotion ? nil : CheinMotion.push, value: tab)
        }
    }

    private var tabs: some View {
        let titles = [L17Copy("详情", "Details"), L17Copy("能力", "Skills")]
        return HStack(spacing: 22) {
            ForEach(titles.indices, id: \.self) { index in
                Button { tab = index } label: {
                    L17Text(titles[index], style: .subhead, weight: .semibold,
                            color: tab == index ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .frame(minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if tab == index { Capsule().fill(CheinColor.textPrimary).frame(height: 2) }
                        }
                        .padding(.horizontal, 4)
                        .frame(minWidth: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityAddTraits(tab == index ? .isSelected : [])
            }
        }
        .cheinHaptic(.selection, trigger: tab)
    }

    private var head: some View {
        HStack(alignment: .center, spacing: L17Metric.inset) {
            Button(action: {
                L17TplHandoff.viewerPicture = theme.cover
                session.present(.viewer(L17TplCaption.pack(theme.title)))
            }) {
                L17Mark(symbol: theme.symbol, picture: theme.cover)
                    .frame(width: 123, height: 123)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .contentShape(CheinRadius.continuous(CheinRadius.m))
                    .shadow(color: CheinColor.ground.opacity(0.35), radius: CheinSpace.sectionTop / 2, y: L17Metric.stack - 2)
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("查看封面 \(theme.title.zh) 的封面", "View cover. Cover of \(theme.title.en)").text(lang)))
            VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
                L17Text(theme.title, style: .title3, weight: .bold)
                    .lineSpacing(2)
                    .lineLimit(2)
                Button(action: { session.go("template-shelf") }) {
                    L17Text(theme.author, style: .subhead, color: CheinColor.textSecondary)
                        .lineLimit(1)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                if theme.official {
                    L17Text(L17Copy("官方", "Official"), style: .caption, weight: .bold, color: CheinColor.primaryText)
                        .padding(.horizontal, L17Metric.tight - 2)
                        .padding(.vertical, 2)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs / 2))
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var opening: CheinCopy {
        if liveMode {
            return L17Copy(
                "\(theme.subtitle.zh)。这是一份可以整包复制的主题模板：\(chapters.count) 章剧情、\(stops.count) 个节点，每个节点挂一个现成的小玩法。复制后你可以换掉任何一站的地点和玩法，剧情会跟着你的路线重新串起来。",
                "A theme template you can copy whole: \(chapters.count) chapters of story and \(stops.count) stops, each with a ready-made mini game. After copying, swap any stop's place or game, and the story re-threads itself along your route."
            )
        }
        return L17Copy(
            "\(theme.subtitle.zh)。这是一份可以整包复制的主题模板：\(chapters.count) 章剧情、\(stops.count) 个节点，每个节点挂一个现成的小玩法。复制后你可以换掉任何一站的地点和玩法，剧情会跟着你的路线重新串起来。\n第一章从一扇老门开始——门牌上刻着建成的年份，那是整条线索的第一个数字。",
            "A theme template you can copy whole: \(chapters.count) chapters of story and \(stops.count) stops, each with a ready-made mini game. After copying, swap any stop's place or game, and the story re-threads itself along your route.\nChapter one starts at an old door — the year carved on its plaque is the first number of the whole trail."
        )
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: L17Metric.block) {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("book.closed", L17Copy("剧情", "Story"))
                L17Text(opening, style: .subhead, color: CheinColor.textPrimary.opacity(0.8))
                    .lineSpacing(6)
                    .lineLimit(open ? nil : 4)
                Button(action: {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) { open.toggle() }
                }) {
                    L17Text(open ? L17Copy("收起", "Collapse") : L17Copy("展开", "Expand"), style: .footnote, weight: .semibold)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .padding(.top, -L17Metric.tight)
                ForEach(Array(chapters.enumerated()), id: \.offset) { index, chapter in
                    Button(action: { flip = index }) {
                        HStack(alignment: .center, spacing: L17Metric.stack) {
                            L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .footnote, weight: .bold, alignment: .center)
                                .frame(width: L17Metric.block + 4, height: L17Metric.block + 4)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                            VStack(alignment: .leading, spacing: 2) {
                                L17Text(chapter.title, style: .subhead, weight: .bold)
                                    .lineLimit(1)
                                L17Text(chapter.story, style: .caption, color: CheinColor.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, L17Metric.stack + 2)
                        .padding(.vertical, L17Metric.stack)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityHint(Text(L17Copy("展开章节卡", "Opens the chapter card").text(lang)))
                }
            }
            .padding(.top, L17Metric.tight)
            if !free {
                HStack(spacing: L17Metric.tight) {
                    stat("\(chapters.count)", L17Copy("章节", "Chapters"))
                    stat("\(stops.count)", L17Copy("节点", "Stops"))
                    stat(fmt(theme.minutes), L17Copy("总时长", "Total time"))
                }
            }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                section("mappin.and.ellipse", L17Copy("节点", "Stops"))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: L17Metric.stack) {
                        ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                            Button(action: {
                                L17TplHandoff.viewerPicture = stop.cover
                                session.present(.viewer(L17TplCaption.pack(L17Copy("\(stop.name.zh) · \(stop.game.zh)", "\(stop.name.en) · \(stop.game.en)"))))
                            }) {
                                VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
                                    L17Mark(symbol: stop.symbol, picture: stop.cover)
                                        .frame(width: L17Metric.cover + CheinSpace.sectionTop + 8, height: L17Metric.cover + CheinSpace.sectionTop + 8)
                                        .padding(.bottom, L17Metric.tight / 2)
                                    L17Text(stop.name, style: .footnote, weight: .semibold)
                                        .lineLimit(1)
                                    L17Text(liveMode ? stop.game : teaser(index), style: .caption, color: CheinColor.textTertiary)
                                        .lineLimit(1)
                                }
                                .frame(width: L17Metric.cover + CheinSpace.sectionTop + 8, alignment: .leading)
                            }
                            .buttonStyle(L17PressStyle())
                            .accessibilityLabel(Text(L17Copy("查看大图 \(stop.name.zh)", "View image of \(stop.name.en)").text(lang)))
                        }
                    }
                    .padding(.horizontal, L17Metric.inset)
                }
                .padding(.horizontal, -L17Metric.inset)
            }
            // The badge name is the sample theme's; live themes carry no badge.
            if !liveMode {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    HStack(spacing: L17Metric.tight) {
                        L17Icon(name: "star.fill", color: CheinColor.warning)
                            .frame(width: L17Metric.block - 3)
                        L17Text(L17Copy("通关勋章", "Finish badge"), style: .body, weight: .bold)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                    Button(action: { session.go("badges") }) {
                        HStack(alignment: .center, spacing: L17Metric.stack) {
                            L17PicIcon(symbol: "star.fill", picture: L17Pic.icon("3d/star"), style: .title2, color: CheinColor.warning)
                                .frame(width: CheinSpace.fieldHeight - 2, height: CheinSpace.fieldHeight - 2)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                            VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
                                L17Text(L17Copy("年轮收藏家", "Tree Ring Collector"), style: .footnote, weight: .semibold)
                                L17Text(L17Copy("走完全部节点时点亮", "Lights up when you finish every stop"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: 0)
                            L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
                        }
                        .padding(L17Metric.stack + 2)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.bottom, L17Metric.block)
    }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: L17Metric.block - 4) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: L17Metric.tight), GridItem(.flexible(), spacing: L17Metric.tight), GridItem(.flexible(), spacing: L17Metric.tight)], spacing: L17Metric.tight) {
                stat(free ? L17Copy("自由探索", "Free explore").text(lang) : L17Copy("城市定向", "City orienteering").text(lang), L17Copy("模式", "Mode"))
                if free { stat(L17Copy("可以跨天", "Can span days").text(lang), L17Copy("时间", "Time")) }
                stat("\(chapters.count)", L17Copy("章节", "Chapters"))
                stat("\(stops.count)", L17Copy("站点", "Stops"))
                stat("\(Set(stops.map(\.game.zh)).count)", L17Copy("玩法", "Games"))
                stat(fmt(theme.minutes), L17Copy("总时长", "Total time"))
            }
            ForEach(Array(chapters.enumerated()), id: \.offset) { index, chapter in
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    HStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy("\(index + 1)", "\(index + 1)"), style: .caption, weight: .bold, alignment: .center)
                            .frame(width: L17Metric.block - 2, height: L17Metric.block - 2)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                        L17Text(chapter.title, style: .subhead, weight: .bold)
                    }
                    .padding(.bottom, L17Metric.tight / 2)
                    ForEach(chapter.nodes) { stop in
                        stopCard(stop)
                    }
                }
            }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17Text(L17Copy("采用条件", "Adoption criteria"), style: .body, weight: .bold)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    // Hosting time and edition are samples; the live theme detail carries neither.
                    let rows: [(CheinCopy, CheinCopy)] = [
                        (L17Copy("地点", "Place"), L17Copy("需要到现场 · \(stops.count) 个地点", "On site · \(stops.count) places"))
                    ] + (liveMode ? [] : [
                        (L17Copy("运营资料", "Running it"), L17Copy("需预约 · 主持约 20 分钟", "Booking required · about 20 minutes to host"))
                    ]) + [
                        (L17Copy("验证", "Check"), L17Copy("待补充", "Still to add")),
                        (L17Copy("端侧", "Device"), L17Copy("待核实", "Still to confirm")),
                        (L17Copy("语言", "Language"), L17Copy("简体中文", "Simplified Chinese")),
                        (L17Copy("许可", "License"), L17Copy("许可信息未提供", "License not provided"))
                    ] + (liveMode ? [] : [
                        (L17Copy("版本", "Version"), L17Copy("第 3 版", "Edition 3"))
                    ])
                    ForEach(Array(rows.enumerated()), id: \.offset) { offset, row in
                        if offset > 0 { CheinColor.secondaryFill.frame(height: 0.5) }
                        kv(row.0, row.1)
                    }
                }
                .padding(.horizontal, L17Metric.stack + 2)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.bottom, L17Metric.block)
    }

    private func stopCard(_ stop: L17Node) -> some View {
        let number = (stops.firstIndex { $0.id == stop.id } ?? 0) + 1
        return HStack(alignment: .top, spacing: L17Metric.stack) {
            L17Text(L17Copy("\(number)", "\(number)"), style: .footnote, weight: .bold, color: CheinColor.primaryText, alignment: .center)
                .frame(width: L17Metric.block + 2, height: L17Metric.block + 2)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            VStack(alignment: .leading, spacing: L17Metric.tight - 1) {
                L17Text(stop.name, style: .subhead, weight: .bold)
                Button(action: {
                    L17TplHandoff.gameID = stop.gameID
                    session.go("template-detail", params: ["id": stop.gameID])
                }) {
                    HStack(spacing: L17Metric.tight - 2) {
                        L17Mark(symbol: stop.symbol, picture: stop.cover)
                            .frame(width: L17Metric.block - 4, height: L17Metric.block - 4)
                            .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        L17Text(stop.game, style: .footnote, weight: .medium)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                    }
                    .padding(.leading, L17Metric.tight / 2)
                    .padding(.trailing, L17Metric.stack - 2)
                    .frame(minHeight: CheinSpace.sectionTop - 2)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("玩法 \(stop.game.zh)", "Game: \(stop.game.en)").text(lang)))
                L17Text(teaser(number - 1), style: .footnote, color: CheinColor.textTertiary)
                HStack(spacing: L17Metric.tight / 2) {
                    L17Icon(name: "clock", style: .caption, color: CheinColor.textTertiary)
                    L17Text(L17Copy("约 \(stop.minutes) 分钟", "About \(stop.minutes) min"), style: .caption, color: CheinColor.textTertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(L17Metric.stack + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func section(_ symbol: String, _ title: CheinCopy) -> some View {
        HStack(spacing: L17Metric.tight) {
            L17PicIcon(symbol: symbol, picture: L17Pic.section(symbol))
                .frame(width: L17Metric.block - 3, height: L17Metric.block - 3)
            L17Text(title, style: .body, weight: .bold)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            L17Text(L17Copy(value, value), style: .body, weight: .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            L17Text(label, style: .caption, color: CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L17Metric.stack)
        .padding(.vertical, L17Metric.stack - 1)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func kv(_ key: CheinCopy, _ value: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L17Text(key, style: .subhead, color: CheinColor.textTertiary)
            Spacer(minLength: L17Metric.inset)
            L17Text(value, style: .subhead, weight: .semibold, alignment: .trailing)
        }
        .padding(.vertical, L17Metric.stack)
        .frame(minHeight: CheinHit.minimum)
    }

    private func teaser(_ index: Int) -> CheinCopy {
        let teasers = [
            L17Copy("门牌上刻着建成的年份，先找到它", "The year is carved on the doorplate. Find it first"),
            L17Copy("向店员问出那句只说一次的话", "Ask the staff for the line they only say once"),
            L17Copy("钟声曾经传到这里，听一听", "The bell once reached here. Listen"),
            L17Copy("把散落的碎片拼成街区地图", "Piece the scraps into a block map"),
            L17Copy("对上暗号，换一张线索卡", "Match the code word and take a clue card"),
            L17Copy("在老机位复刻一张照片", "Recreate a photo from the old spot")
        ]
        return teasers[index % teasers.count]
    }

    private func fmt(_ minutes: Int) -> String {
        lang == .en ? L17Minutes.en(minutes) : L17Minutes.zh(minutes)
    }
}

struct L17ChapterDeck: View {
    let chapters: [L17Chapter]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            ZStack {
                ForEach(Array(chapters.enumerated()), id: \.element.id) { offset, chapter in
                    let depth = (offset - index + max(chapters.count, 1)) % max(chapters.count, 1)
                    if depth < 3 {
                        deckCard(chapter)
                            .scaleEffect(depth == 0 ? 1 : (depth == 1 ? 0.92 : 0.84))
                            .offset(y: CGFloat(depth) * -14)
                            .opacity(depth == 0 ? 1 : 0.72)
                            .zIndex(Double(4 - depth))
                    }
                }
            }
            .frame(height: L17Metric.hero)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !chapters.isEmpty else { return }
                index = (index + 1) % chapters.count
            }
            .accessibilityLabel(Text(L17Copy("章节卡，点按切换", "Chapter cards, tap to switch").text(lang)))
            .accessibilityAddTraits(.isButton)
            HStack(spacing: L17Metric.tight) {
                ForEach(chapters.indices, id: \.self) { dot in
                    Button(action: { index = dot }) {
                        Capsule()
                            .fill(dot == index ? CheinColor.textPrimary : CheinColor.secondaryFill)
                            .frame(width: dot == index ? 20 : 7, height: 7)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(split(chapters[dot].title).0.text(lang)))
                }
            }
        }
        .animation(CheinMotion.push, value: index)
    }

    private func deckCard(_ chapter: L17Chapter) -> some View {
        let parts = split(chapter.title)
        let mins = chapter.nodes.reduce(0) { $0 + $1.minutes }
        return VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(parts.0, style: .caption, weight: .semibold)
            L17Text(parts.1, style: .title3, weight: .bold)
            Spacer(minLength: L17Metric.stack)
            HStack {
                L17Text(L17Copy("约 \(mins) 分钟 · \(chapter.nodes.count) 个节点", "About \(mins) min · \(chapter.nodes.count) stops"), style: .caption, color: CheinColor.textSecondary)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .caption)
            }
        }
        .padding(L17Metric.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .allowsHitTesting(false)
    }

    private func split(_ title: CheinCopy) -> (CheinCopy, CheinCopy) {
        func pair(_ text: String) -> (String, String) {
            let bits = text.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count >= 2 { return (bits[0], bits[1]) }
            return (text, text)
        }
        let zh = pair(title.zh)
        let en = pair(title.en)
        return (L17Copy(zh.0, en.0), L17Copy(zh.1, en.1))
    }
}

enum L17Minutes {
    static func zh(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) 分钟" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) 小时" : "\(hours) 小时\(rest) 分"
    }

    static func en(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min"
    }
}

@MainActor
final class L17Reading: ObservableObject {
    static let shared = L17Reading()
    @Published var step = 0

    var size: DynamicTypeSize {
        switch step {
        case 1: return .xLarge
        case 2: return .xxxLarge
        default: return .large
        }
    }
}

struct L17Stars: View {
    var rating: Double
    var size: CheinTextStyle = .caption

    var body: some View {
        let filled = Int(rating.rounded())
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                L17Icon(
                    name: index < filled ? "star.fill" : "star",
                    style: size,
                    color: index < filled ? CheinColor.warning : CheinColor.textTertiary
                )
            }
        }
        .accessibilityHidden(true)
    }
}

struct L17FeatOffset: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct L17BrokenLink: View {
    let back: () -> Void

    var body: some View {
        L17EmptyState(
            symbol: "exclamationmark.triangle",
            title: L17Copy("链接已失效", "Link has expired"),
            detail: L17Copy("这条链接里没有模板编号，可能是转发时被截断了", "This link has no template number. It may have been cut off when it was forwarded."),
            actionTitle: L17Copy("返回", "Back"),
            primary: false,
            action: back
        )
    }
}

struct L17LoadBack: View {
    let title: CheinCopy
    let detail: CheinCopy
    let retry: () -> Void
    let back: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17Icon(name: "exclamationmark.triangle", style: .title2, color: CheinColor.warning)
            L17Text(title, style: .body, weight: .semibold, alignment: .center)
            L17Text(detail, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            L17TplBusyButton(title: L17Copy("重新加载", "Reload"), kind: .secondary, action: retry)
            Button(action: back) {
                L17Text(L17Copy("返回", "Back"), style: .footnote, color: CheinColor.textTertiary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
        }
        .padding(L17Metric.block)
        .frame(maxWidth: .infinity)
    }
}

struct L17Flow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let rows = rows(width: width, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(width: bounds.width, subviews: subviews)
        var y = bounds.minY
        var cursor = 0
        for row in rows {
            var x = bounds.minX
            for _ in 0..<row.count {
                let subview = subviews[cursor]
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
                cursor += 1
            }
            y += row.height + spacing
        }
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [(count: Int, height: CGFloat)] {
        var rows: [(count: Int, height: CGFloat)] = []
        var count = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let next = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if count > 0, next > width {
                rows.append((count, rowHeight))
                count = 1
                rowWidth = size.width
                rowHeight = size.height
            } else {
                count += 1
                rowWidth = next
                rowHeight = max(rowHeight, size.height)
            }
        }
        if count > 0 { rows.append((count, rowHeight)) }
        return rows
    }
}
