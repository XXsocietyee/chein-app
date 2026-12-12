import SwiftUI
import CheinDesign

struct DiscordSearchPage: View {
    let state: String
    let showsBack: Bool

    @EnvironmentObject private var session: DiscordSession
    @Environment(\.cheinLang) private var lang

    private let tabs: [CheinCopy] = [
        CheinCopy(zh: "消息", en: "Messages"),
        CheinCopy(zh: "成员", en: "Members"),
        CheinCopy(zh: "媒体", en: "Media"),
        CheinCopy(zh: "链接", en: "Links"),
        CheinCopy(zh: "文件", en: "Files"),
        CheinCopy(zh: "置顶", en: "Pins")
    ]

    private var hits: [DiscordSearchHit] {
        let query = session.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return DiscordData.messages }
        return DiscordData.messages.filter { hit in
            let blob = [hit.name.zh, hit.name.en, hit.body.zh, hit.body.en, hit.channel.zh, hit.channel.en].joined(separator: " ")
            return blob.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ScrollView {
            if state == "loading" {
                DiscordSearchField(
                    prompt: CheinCopy(zh: "在 \(DiscordData.server.zh) 中搜索", en: "Search \(DiscordData.server.en)"),
                    text: session.binding(\.searchQuery)
                )
                .padding(.top, CheinRadius.s)
                DiscordSkeleton(rows: 6)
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
        .discordChrome(title: CheinCopy(zh: "搜索", en: "Search").text(lang), showsBack: showsBack)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordIconButton(systemName: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) {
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
                    ForEach(hits) { hit in
                        Button {
                            session.open("channel-chat")
                        } label: {
                            HStack(alignment: .top, spacing: CheinRadius.s) {
                                DiscordAvatar(letter: hit.letter, tint: hit.tint, size: DiscordMeasure.avatar)
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
                                        DiscordText(copy: hit.name, style: .body, weight: .semibold)
                                        DiscordText(copy: channelLine(hit), style: .footnote, color: CheinColor.textTertiary)
                                    }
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
                    }
                }
            }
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
            ForEach(DiscordData.people) { person in
                Button {
                    if !person.isMe { session.open("friend-profile") }
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        DiscordAvatar(letter: person.letter, tint: person.tint, size: DiscordMeasure.avatar)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            DiscordText(copy: person.name, style: .body, weight: .semibold, color: discordTint(person.tint))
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
            }
        }
    }

    private func personLine(_ person: DiscordPerson) -> CheinCopy {
        if person.online {
            return CheinCopy(zh: "\(person.role.zh) · 在线", en: "\(person.role.en) · online")
        }
        return person.role
    }

    private var media: some View {
        let tiles = [
            (0, CheinCopy(zh: "夜色", en: "Night")),
            (1, CheinCopy(zh: "河岸", en: "River")),
            (0, CheinCopy(zh: "夜色", en: "Night"))
        ]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
            ForEach(tiles.indices, id: \.self) { index in
                Button {
                    session.show(CheinCopy(zh: "查看大图", en: "View full-size image"))
                } label: {
                    ZStack {
                        LinearGradient(colors: [discordTint(tiles[index].0), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                        DiscordText(copy: tiles[index].1, style: .caption, weight: .semibold)
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                }
                .buttonStyle(DiscordPress())
                .accessibilityLabel(CheinCopy(zh: "查看大图", en: "View full-size image").text(lang))
            }
        }
        .padding(.horizontal, CheinSpace.side)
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
        resource(
            symbol: "pin",
            title: CheinCopy(zh: "俱乐部守则", en: "Club rules"),
            detail: CheinCopy(
                zh: "集合不迟到、拍照先征得同意、离队前在频道里说一声。",
                en: "Be on time, ask before taking photos, and say so in the channel before you leave the group."
            )
        ) {}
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

    private var rows: [DiscordNotice] {
        session.notices
            .filter { session.notifyTab == 0 || $0.mention }
            .sorted { $0.order < $1.order }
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
                        .padding(.vertical, CheinRadius.s)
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
                                .listRowSeparatorTint(CheinColor.textTertiary)
                                .discordDeleteSwipe(title: CheinCopy(zh: "删除", en: "Delete").text(lang)) {
                                    session.deleteNotice(notice.id)
                                }
                                .contextMenu {
                                    Button(role: .destructive) {
                                        session.dialog = DiscordDialog(
                                            title: CheinCopy(zh: "删除这条通知？", en: "Delete this notification?"),
                                            message: CheinCopy(
                                            zh: "删除后可以在 \(Int(CheinUndo.window)) 秒内撤销。",
                                            en: "You can undo this for \(Int(CheinUndo.window)) seconds."
                                        ),
                                            confirm: CheinCopy(zh: "删除", en: "Delete"),
                                            destructive: true,
                                            action: .deleteNotice(notice.id)
                                        )
                                    } label: {
                                        Text(CheinCopy(zh: "删除", en: "Delete").text(lang))
                                    }
                                }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .cheinHaptic(.warning, trigger: session.deleteHaptic)
            }
        }
        .discordChrome(title: CheinCopy(zh: "通知", en: "Notifications").text(lang), showsBack: showsBack)
        .toolbar {
            ToolbarItem(placement: DiscordBar.trailing) {
                DiscordIconButton(systemName: "gearshape", label: CheinCopy(zh: "通知设置", en: "Notification settings")) {
                    session.open("notify-settings")
                }
            }
        }
    }

    private func noticeRow(_ notice: DiscordNotice) -> some View {
        Button {
            session.open("channel-chat")
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.s) {
                DiscordAvatar(letter: notice.letter, tint: notice.tint, size: DiscordMeasure.avatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    DiscordText(copy: notice.title, style: .body, weight: .semibold)
                    DiscordText(copy: notice.body, style: .subhead, color: CheinColor.textSecondary)
                    DiscordText(copy: notice.when, style: .footnote, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.s)
                if notice.unread {
                    Circle()
                        .fill(CheinColor.accent)
                        .frame(width: CheinRadius.xs, height: CheinRadius.xs)
                        .padding(.top, CheinRadius.s)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(DiscordPress())
    }
}
