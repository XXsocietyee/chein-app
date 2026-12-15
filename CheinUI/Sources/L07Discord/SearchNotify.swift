import SwiftUI
import CheinAssets
import CheinDesign

struct DiscordSearchPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @Namespace private var zoom
    @State private var initializedState: String?
    @State private var loadingQuery = ""
    @State private var viewing: Int?
    @State private var viewerDrag: CGFloat = 0
    @State private var viewerTaps = 0

    private let tabs: [CheinCopy] = [
        CheinCopy(zh: "消息", en: "Messages"),
        CheinCopy(zh: "成员", en: "Members"),
        CheinCopy(zh: "媒体", en: "Media"),
        CheinCopy(zh: "链接", en: "Link"),
        CheinCopy(zh: "文件", en: "File"),
        CheinCopy(zh: "置顶", en: "Pin")
    ]

    private var hits: [DiscordSearchHit] {
        let query = session.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return catalog }
        return catalog.filter { hit in
            [hit.letter, hit.name.text(lang), channelLine(hit).text(lang), hit.body.text(lang)]
                .contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    private var catalog: [DiscordSearchHit] {
        let host = DiscordData.host
        let lin = CheinCopy(zh: "林野", en: "Lin Ye")
        let mo = CheinCopy(zh: "墨墨", en: "Mo Mo")
        let rules = CheinCopy(
            zh: "📌 俱乐部守则：集合不迟到、拍照先征得同意、离队前在频道里说一声。",
            en: "📌 Club rules: arrive on time, ask before taking photos, and say so in the channel before leaving the group."
        )
        let rows = [
            DiscordSearchHit(id: "m1", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "公告", en: "Announcements"), time: CheinCopy(zh: "12月9日 10:00", en: "Dec 9 10:00"), body: rules),
            DiscordSearchHit(id: "m2", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "公告", en: "Announcements"), time: nil, body: CheinCopy(zh: "本周活动：周五外滩夜行，周日苏州河骑行。报名请看 #活动通知", en: "This week's events: Bund Night Walk on Friday, Suzhou Creek ride on Sunday. Sign up in #event-notices")),
            DiscordSearchHit(id: "m3", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "闲聊", en: "Chat"), time: CheinCopy(zh: "今天 18:02", en: "Today 18:02"), body: CheinCopy(zh: "各位今晚的外滩夜行照常，天气不错 🌙", en: "Tonight's Bund Night Walk is on as usual. Nice weather 🌙")),
            DiscordSearchHit(id: "m4", name: lin, letter: "野", tint: 1, channel: CheinCopy(zh: "闲聊", en: "Chat"), time: nil, body: CheinCopy(zh: "收到，我带两位朋友", en: "Got it, I'm bringing two friends")),
            DiscordSearchHit(id: "m5", name: host, letter: "陈", tint: 2, channel: CheinCopy(zh: "闲聊", en: "Chat"), time: CheinCopy(zh: "21:04", en: "21:04"), body: CheinCopy(zh: "群主：今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Group owner: meet at the Old Dock at 19:30 tonight @Explorer remember to bring last time’s clear card")),
            DiscordSearchHit(id: "m6", name: lin, letter: "野", tint: 1, channel: CheinCopy(zh: "集合点", en: "Meeting point"), time: nil, body: CheinCopy(zh: "@探索者 你从哪个口进来？我在 2 号门等", en: "@Explorer Which gate are you coming in from? I'm waiting at Gate 2")),
            DiscordSearchHit(id: "m7", name: mo, letter: "墨", tint: 0, channel: CheinCopy(zh: "照片墙", en: "Photo wall"), time: nil, body: CheinCopy(zh: "这组好出片！", en: "This set is great for photos!"))
        ]
        // v36 appends the server after subConvs, which already includes its main chat.
        return rows + rows.filter { chatID($0) == "c1" }.map { hit in
            DiscordSearchHit(
                id: "server-" + hit.id, name: hit.name, letter: hit.letter, tint: hit.tint,
                channel: hit.channel, time: hit.time, body: hit.body
            )
        }
    }

    var body: some View {
        ScrollView {
            if state == "loading" {
                DiscordSearchField(
                    prompt: CheinCopy(zh: "在 \(DiscordData.server.zh) 中搜索", en: "Search \(DiscordData.server.en)"),
                    text: $loadingQuery
                )
                .padding(.top, CheinRadius.s)
                searchSkeleton
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    DiscordSearchField(
                        prompt: CheinCopy(zh: "在 \(DiscordData.server.zh) 中搜索", en: "Search \(DiscordData.server.en)"),
                        text: session.binding(\.searchQuery)
                    )
                    .padding(.top, CheinRadius.s)
                    DiscordSegments(titles: tabs, selection: session.binding(\.searchTab))
                        .padding(.top, CheinRadius.s)
                    pane
                        .padding(.top, CheinRadius.s)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .overlay { viewer }
        .cheinHaptic(.light, trigger: viewing != nil)
        .cheinHaptic(.selection, trigger: viewerTaps)
        .discordChrome(title: CheinCopy(zh: "搜索", en: "Search").text(lang), showsBack: showsBack)
        .animation(CheinMotion.push, value: session.searchTab)
        .onChange(of: state, initial: true) { _, state in
            guard initializedState != state else { return }
            initializedState = state
            session.searchTab = 0
            guard state != "loading" else { loadingQuery = ""; return }
            session.searchQuery = state == "no-results" ? CheinCopy(zh: "火星", en: "Mars").text(lang) : ""
        }
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordIconButton(systemName: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search"), plate: .glass) {
                    session.show(CheinCopy(zh: "输入关键词搜索", en: "Type a keyword to search"))
                }
            }
        }
    }

    @ViewBuilder
    private var pane: some View {
        switch session.searchTab {
        case 1:
            people
        case 2:
            media
        case 3:
            links
        case 4:
            files
        case 5:
            pins
        default:
            messages
        }
    }

    private var messages: some View {
        Group {
            if hits.isEmpty {
                DiscordEmpty(
                    symbol: "magnifyingglass",
                    title: CheinCopy(zh: "没有找到结果", en: "No results found"),
                    detail: CheinCopy(zh: "换个关键词，或者用上面的分类筛选", en: "Try another keyword, or use the categories above")
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(hits.enumerated()), id: \.element.id) { index, hit in
                        Button {
                            session.open("channel-chat", params: ["id": chatID(hit)])
                        } label: {
                            HStack(alignment: .top, spacing: CheinRadius.s) {
                                DiscordAvatar(letter: hit.letter, tint: hit.tint, size: DiscordMeasure.avatar)
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    (Text(hit.name.text(lang))
                                        .font(.chein(.body, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                    + Text("  ")
                                    + Text(channelLine(hit).text(lang))
                                        .font(.chein(.footnote))
                                        .foregroundStyle(CheinColor.textTertiary))
                                    .fixedSize(horizontal: false, vertical: true)
                                    DiscordText(copy: hit.body, style: .subhead, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.vertical, CheinRadius.s)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(DiscordPress())
                        .discordRise(index, token: session.searchTab)
                    }
                }
            }
        }
    }

    /// Prototype `data-push="channel-chat" data-params='{"id": s.id}'`: the sub-channel the message lives in.
    private func chatID(_ hit: DiscordSearchHit) -> String {
        switch hit.id {
        case "m1", "m2": return "c1~notice"
        case "m6": return "c1~meet"
        case "m7": return "c1~photo"
        default: return "c1"
        }
    }

    private func channelLine(_ hit: DiscordSearchHit) -> CheinCopy {
        if let time = hit.time {
            return CheinCopy(zh: "#\(hit.channel.zh) · \(time.zh)", en: "#\(hit.channel.en) · \(time.en)")
        }
        return CheinCopy(zh: "#\(hit.channel.zh)", en: "#\(hit.channel.en)")
    }

    private var people: some View {
        VStack(spacing: 0) {
            ForEach(Array(session.people.enumerated()), id: \.element.id) { index, person in
                Button {
                    // Prototype `CH.acts.profile(k)`: push friend-profile with the member's id.
                    if !person.isMe { session.open("friend-profile", params: ["id": person.id]) }
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        DiscordAvatar(letter: person.letter, tint: person.tint, size: DiscordMeasure.avatar, picture: person.picture)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            DiscordText(copy: person.name, style: .body, weight: .semibold, color: personInk(person))
                            DiscordText(copy: personLine(person), style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(DiscordPress())
                .disabled(person.isMe)
                .discordRise(index, token: session.searchTab)
            }
        }
    }

    private func personLine(_ person: DiscordPerson) -> CheinCopy {
        let role = person.role.zh == "成员" ? CheinCopy(zh: "成员", en: "Members") : person.role
        if person.online {
            return CheinCopy(zh: "\(role.zh) · 在线", en: "\(role.en) · online")
        }
        return role
    }

    /// Image messages across the server's channels, in channel order (#闲聊, #照片墙, then the server chat), as the prototype collects them.
    private static let mediaFills: [String] = ["fe-night.jpg", "shanghai-slice.jpg", "fe-night.jpg", "fe-night.jpg"]

    private var media: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
            ForEach(Self.mediaFills.indices, id: \.self) { index in
                Button {
                    withAnimation(CheinMotion.push) { viewing = index }
                } label: {
                    mediaTile(index)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        .matchedGeometryEffect(id: "media\(index)", in: zoom, isSource: viewing != index)
                        .opacity(viewing == index ? 0 : 1)
                }
                .buttonStyle(DiscordPress())
                .accessibilityLabel(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang))
                .discordRise(index, token: session.searchTab)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func mediaTile(_ index: Int) -> some View {
        CheinPicture(Self.mediaFills[index])
    }

    /// Prototype `viewImg`: the tapped thumbnail zooms to full screen; tap or drag down to put it back.
    @ViewBuilder
    private var viewer: some View {
        if let index = viewing {
            ZStack {
                CheinColor.settingsGround
                    .opacity(max(0, 1 - abs(viewerDrag) / (CheinSpace.rowHeight * 4)))
                    .ignoresSafeArea()
                    .transition(.opacity)
                mediaTile(index)
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .matchedGeometryEffect(id: "media\(index)", in: zoom, isSource: true)
                    .scaleEffect(1 - min(abs(viewerDrag), CheinSpace.rowHeight * 4) / (CheinSpace.rowHeight * 16))
                    .offset(y: viewerDrag)
                    .padding(.horizontal, CheinRadius.s)
            }
            .contentShape(Rectangle())
            .onTapGesture { closeViewer() }
            .gesture(
                DragGesture()
                    .onChanged { viewerDrag = $0.translation.height }
                    .onEnded { value in
                        if abs(value.predictedEndTranslation.height) > CheinSpace.rowHeight * 2 {
                            closeViewer()
                        } else {
                            withAnimation(CheinMotion.swipeBackCancel) { viewerDrag = 0 }
                        }
                    }
            )
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(CheinCopy(zh: "关闭大图", en: "Close image").text(lang))
            .zIndex(2)
        }
    }

    private func closeViewer() {
        viewerTaps += 1
        withAnimation(CheinMotion.push) {
            viewing = nil
            viewerDrag = 0
        }
    }

    private var searchSkeleton: some View {
        VStack(spacing: CheinRadius.s) {
            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: CheinRadius.s) {
                    Circle()
                        .fill(CheinColor.surface)
                        .frame(width: DiscordMeasure.avatar, height: DiscordMeasure.avatar)
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.side)
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(width: CheinSpace.rowHeight * 2, height: CheinRadius.s)
                    }
                }
            }
        }
        .padding(CheinSpace.side)
        .accessibilityLabel(CheinCopy(zh: "加载中", en: "Loading").text(lang))
    }

    private func personInk(_ person: DiscordPerson) -> Color {
        switch person.role.zh {
        case "群主": roleSwatch(0)
        case "管理员": roleSwatch(1)
        default: CheinColor.textPrimary
        }
    }

    private var links: some View {
        VStack(spacing: 0) {
            resource(
                symbol: "link",
                title: CheinCopy(zh: "chein.cn/route/bund-night", en: "chein.cn/route/bund-night"),
                detail: CheinCopy(zh: "外滩夜行路线 · #活动通知", en: "Bund Night Walk route · #event-notices")
            ) {
                session.show(CheinCopy(zh: "打开链接", en: "Open link"))
            }
            resource(
                symbol: "link",
                title: CheinCopy(zh: "chein.cn/t/t3", en: "chein.cn/t/t3"),
                detail: CheinCopy(zh: "高温末日逃生 · #公告", en: "Heat Apocalypse Escape · #announcements")
            ) {
                session.show(CheinCopy(zh: "打开链接", en: "Open link"))
            }
        }
    }

    private var files: some View {
        resource(
            symbol: "doc",
            title: CheinCopy(zh: "俱乐部守则.pdf", en: "Club rules.pdf"),
            detail: CheinCopy(zh: "128 KB · #公告", en: "128 KB · #announcements")
        ) {
            session.show(CheinCopy(zh: "已下载", en: "Downloaded"))
        }
    }

    private var pins: some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: "pin")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: DiscordMeasure.avatar, height: DiscordMeasure.avatar)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                DiscordText(copy: CheinCopy(zh: "俱乐部守则", en: "Club rules"), style: .body, weight: .semibold)
                DiscordText(
                    copy: CheinCopy(
                        zh: "集合不迟到、拍照先征得同意、离队前在频道里说一声。",
                        en: "Be on time, ask before taking photos, and say so in the channel before you leave the group."
                    ),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
    }

    private func resource(symbol: String, title: CheinCopy, detail: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: DiscordMeasure.avatar, height: DiscordMeasure.avatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    DiscordText(copy: title, style: .body, weight: .semibold)
                    DiscordText(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
    }
}

struct DiscordNotifyPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var readIDs: Set<String> = []
    @State private var pinnedIDs: Set<String> = []
    @State private var readTaps = 0
    @State private var pinTaps = 0
    @State private var muteTaps = 0

    private var rows: [DiscordNotice] {
        let source = state == "mentions" ? session.notices.filter(\.mention) : session.notices
        return source
            .filter { session.notifyTab == 0 || $0.mention }
            .sorted { left, right in
                let leftPinned = pinnedIDs.contains(left.id)
                let rightPinned = pinnedIDs.contains(right.id)
                if leftPinned != rightPinned { return leftPinned && !rightPinned }
                return left.order < right.order
            }
    }

    var body: some View {
        Group {
            if state == "empty" {
                DiscordEmpty(
                    symbol: "bell",
                    title: CheinCopy(zh: "没有新通知", en: "No new notifications"),
                    detail: CheinCopy(zh: "有人 @ 你或俱乐部有新活动时会出现在这里", en: "Appears here when someone @-mentions you or your club has a new event")
                )
            } else {
                List {
                    Section {
                        DiscordSegments(
                            titles: [CheinCopy(zh: "全部", en: "All"), CheinCopy(zh: "提及", en: "Mentions")],
                            selection: session.binding(\.notifyTab)
                        )
                        .padding(.vertical, 2)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                    if rows.isEmpty {
                        DiscordEmpty(
                            symbol: "bell",
                            title: CheinCopy(zh: "没有新通知", en: "No new notifications"),
                            detail: CheinCopy(zh: "有人 @ 你或俱乐部有新活动时会出现在这里", en: "Appears here when someone @-mentions you or your club has a new event")
                        )
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    } else {
                        ForEach(rows) { notice in
                            noticeRow(notice)
                                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                                .listRowBackground(Color.clear)
                                // Prototype `.dcx-nt` rows sit flat with no hairlines between them.
                                .listRowSeparator(.hidden)
                                .noticeSwipe(
                                    readTitle: CheinCopy(zh: "已读", en: "Read").text(lang),
                                    pinTitle: CheinCopy(zh: "置顶", en: "Pin").text(lang),
                                    muteTitle: CheinCopy(zh: "静音", en: "Mute").text(lang),
                                    deleteTitle: CheinCopy(zh: "删除", en: "Delete").text(lang),
                                    read: {
                                        readIDs.insert(notice.id)
                                        readTaps += 1
                                        session.show(CheinCopy(zh: "已标为已读", en: "Marked as read"))
                                    },
                                    pin: {
                                        withAnimation(CheinMotion.push) { _ = pinnedIDs.insert(notice.id) }
                                        pinTaps += 1
                                        session.show(CheinCopy(zh: "已置顶", en: "Pinned"))
                                    },
                                    mute: {
                                        muteTaps += 1
                                        session.show(CheinCopy(zh: "已静音，@提及仍会提醒", en: "Muted. @mentions still notify you"))
                                    },
                                    delete: { deleteLocal(notice) }
                                )
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .animation(CheinMotion.push, value: session.notices)
                .animation(CheinMotion.push, value: readIDs)
                .cheinHaptic(.medium, trigger: session.deleteHaptic)
                .cheinHaptic(.selection, trigger: readTaps)
                .cheinHaptic(.light, trigger: pinTaps)
                .cheinHaptic(.selection, trigger: muteTaps)
            }
        }
        .discordChrome(title: CheinCopy(zh: "通知", en: "Notifications").text(lang), showsBack: showsBack)
        .animation(CheinMotion.push, value: session.notifyTab)
        .onAppear {
            switch state {
            case "mentions":
                session.notifyTab = 1
            case "empty":
                session.notifyTab = 0
            case "normal":
                session.notifyTab = 0
            default:
                session.notifyTab = 0
            }
        }
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordIconButton(systemName: "gearshape", label: CheinCopy(zh: "通知设置", en: "Notification settings"), plate: .glass) {
                    session.open(CheinLink.to("notify-settings"))
                }
            }
        }
    }

    /// Prototype `DC.look(server).icon`: 外滩夜行 (c1) and 苏州河摄影社 (c2) have picture icons, 圣诞颂歌 (c3) keeps its letter.
    private func serverIcon(_ id: String) -> String? {
        switch id {
        case "n1", "n2", "n3": return "fe-night.jpg"
        case "n4": return "shanghai-slice.jpg"
        default: return nil
        }
    }

    /// Prototype: mentions open the channel they were made in (`c1~meet` for #集合点), the rest open the server.
    private func chatID(_ id: String) -> String {
        switch id {
        case "n1": return "c1~meet"
        case "n4": return "c2"
        case "n5": return "c3"
        default: return "c1"
        }
    }

    private func noticeRow(_ notice: DiscordNotice) -> some View {
        Button {
            session.open("channel-chat", params: ["id": chatID(notice.id)])
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                if let icon = serverIcon(notice.id) {
                    CheinPicture(icon)
                        .frame(width: 40, height: 40)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                } else {
                    Text(notice.letter)
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(serverFill(notice.id), in: CheinRadius.continuous(CheinRadius.s))
                }
                VStack(alignment: .leading, spacing: 4) {
                    DiscordText(copy: titleCopy(notice), style: typeSize.isAccessibilitySize ? .body : .subhead, weight: .bold)
                    DiscordText(copy: bodyCopy(notice), style: typeSize.isAccessibilitySize ? .subhead : .footnote, color: CheinColor.textPrimary.opacity(0.8))
                        .lineSpacing(2)
                    DiscordText(copy: whenCopy(notice), style: typeSize.isAccessibilitySize ? .footnote : .caption, color: CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, CheinSpace.side)
                .overlay(alignment: .topTrailing) {
                    if notice.unread && !readIDs.contains(notice.id) {
                        Circle()
                            .fill(CheinColor.accent)
                            .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                            .padding(.top, CheinRadius.xs)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
    }

    private func titleCopy(_ notice: DiscordNotice) -> CheinCopy {
        switch notice.id {
        case "n1":
            CheinCopy(zh: "林野 在 #集合点 提到了你", en: "Lin Ye mentioned you in #meetup")
        case "n2":
            CheinCopy(zh: "群主·老陈 在 #闲聊 提到了你", en: "Group owner · Lao Chen mentioned you in #chat")
        case "n3":
            CheinCopy(zh: "外滩夜行俱乐部 有新活动", en: "Bund Night Walk Club has a new event")
        case "n4":
            CheinCopy(zh: "苏州河摄影社 · #器材交流", en: "Suzhou Creek Photo Club · #gear-talk")
        default:
            CheinCopy(zh: "圣诞颂歌 · 城市夜游", en: "Christmas Carol · City night walk")
        }
    }

    private func bodyCopy(_ notice: DiscordNotice) -> CheinCopy {
        switch notice.id {
        case "n1":
            CheinCopy(zh: "@探索者 你从哪个口进来？我在 2 号门等", en: "@Explorer Which gate are you coming in from? I'm waiting at Gate 2")
        case "n2":
            CheinCopy(zh: "今晚 19:30 老码头集合 @探索者 记得带上次的通关卡", en: "Meet at Old Dock at 19:30 tonight @Explorer remember to bring last time's clear card")
        case "n3":
            CheinCopy(zh: "圣诞夜 · 城市寻树 · 12月24日 18:00", en: "Christmas Eve · City Tree Hunt · Dec 24 18:00")
        case "n4":
            CheinCopy(zh: "阿柚：别买过期卷就行 😂", en: "A-You: Just don't buy expired coupons 😂")
        default:
            CheinCopy(zh: "第 3 条线索已解锁", en: "Clue 3 unlocked")
        }
    }

    private func whenCopy(_ notice: DiscordNotice) -> CheinCopy {
        switch notice.id {
        case "n1":
            CheinCopy(zh: "2 分钟前", en: "2 min ago")
        case "n2":
            CheinCopy(zh: "21:04", en: "21:04")
        case "n3":
            CheinCopy(zh: "1 小时前", en: "1h ago")
        case "n4":
            CheinCopy(zh: "昨天", en: "Yesterday")
        default:
            CheinCopy(zh: "周一", en: "Monday")
        }
    }

    private func serverFill(_ id: String) -> Color {
        switch id {
        case "n1", "n2", "n3":
            CheinColor.success
        case "n4":
            CheinColor.accent
        default:
            // 圣诞颂歌 (c3) is a muted brick red (#7A3A3A), not the bright seal red.
            CheinColor.destructive.opacity(0.4)
        }
    }

    private func deleteLocal(_ notice: DiscordNotice) {
        guard let index = session.notices.firstIndex(where: { $0.id == notice.id }) else { return }
        let removed = session.notices.remove(at: index)
        session.undoToken += 1
        session.deleteHaptic += 1
        session.undo = DiscordUndo(
            token: session.undoToken,
            message: CheinCopy(zh: "已删除", en: "Deleted"),
            notice: removed
        )
    }
}

private extension View {
    @ViewBuilder
    func noticeSwipe(
        readTitle: String,
        pinTitle: String,
        muteTitle: String,
        deleteTitle: String,
        read: @escaping () -> Void,
        pin: @escaping () -> Void,
        mute: @escaping () -> Void,
        delete: @escaping () -> Void
    ) -> some View {
        #if os(iOS)
        self
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button(action: read) { Label(readTitle, systemImage: "checkmark") }
                    .tint(CheinColor.accent)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive, action: delete) { Label(deleteTitle, systemImage: "trash") }
                    .tint(CheinColor.swipeDelete)
                Button(action: mute) { Label(muteTitle, systemImage: "bell.slash") }
                    .tint(CheinColor.swipeMute)
                Button(action: pin) { Label(pinTitle, systemImage: "pin") }
                    .tint(CheinColor.swipePin)
            }
        #else
        self.modifier(DiscordNoticeDrag(
            readTitle: readTitle,
            pinTitle: pinTitle,
            muteTitle: muteTitle,
            deleteTitle: deleteTitle,
            read: read,
            pin: pin,
            mute: mute,
            delete: delete
        ))
        #endif
    }
}

private struct DiscordNoticeDrag: ViewModifier {
    let readTitle: String
    let pinTitle: String
    let muteTitle: String
    let deleteTitle: String
    let read: () -> Void
    let pin: () -> Void
    let mute: () -> Void
    let delete: () -> Void

    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var width: CGFloat = 1

    func body(content: Content) -> some View {
        ZStack {
            HStack(spacing: 0) {
                if drag > 0 {
                    swipeButton(readTitle, action: read)
                }
                Spacer(minLength: 0)
                if drag < 0 {
                    swipeButton(pinTitle, action: pin)
                    swipeButton(muteTitle, action: mute)
                    swipeButton(deleteTitle, action: delete)
                }
            }
            content
                .offset(x: drag)
        }
        .animation(dragging ? nil : CheinMotion.push, value: drag)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { width = max(geo.size.width, 1) }
                    .onChange(of: geo.size.width) { width = max($0, 1) }
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: CheinRadius.s, coordinateSpace: .local)
                .onChanged { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    dragging = true
                    drag = value.translation.width
                }
                .onEnded { value in
                    dragging = false
                    let projected = value.predictedEndTranslation.width
                    if projected < -width * 0.5 {
                        withAnimation(CheinMotion.push) { drag = -width }
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 320_000_000)
                            delete()
                            drag = 0
                        }
                    } else if projected > width * 0.5 {
                        withAnimation(CheinMotion.push) { drag = 0 }
                        read()
                    } else if projected < -CheinSpace.rowHeight {
                        withAnimation(CheinMotion.push) { drag = -CheinSpace.rowHeight * 3 }
                    } else if projected > CheinSpace.rowHeight {
                        withAnimation(CheinMotion.push) { drag = CheinSpace.rowHeight }
                    } else {
                        withAnimation(CheinMotion.push) { drag = 0 }
                    }
                }
        )
    }

    private func swipeButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinSpace.rowHeight)
                .padding(.horizontal, CheinRadius.s)
        }
        .buttonStyle(DiscordPress())
    }
}
