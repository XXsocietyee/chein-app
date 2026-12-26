import SwiftUI
import CheinDesign
import CheinAssets

/// channel-chat in the Discord style — proto/pages/channel/discord.js l.337–434 (nav title block, welcome header,
/// 5-minute author bursts, day dividers, role tags, embeds with an accent bar, reply hook, send status, typing line,
/// 跳到最新消息 pill, role-grouped member roster, announcement follow bar) and zz-fix.js (pinned notice in the flow).
extension L06ChatView {
    // MARK: - Nav

    func channelIcon(_ type: String) -> String {
        switch type {
        case "announce": return "megaphone"
        case "voice": return "speaker.wave.2"
        default: return "number"
        }
    }

    func dcName(_ id: String) -> CheinCopy { live.isOn || id == "you" ? name(id) : L06People.name(id) }

    func openChannelSettings() {
        session.go("dc-channel-settings", context: ["channel": model.roomID])
    }

    @ViewBuilder
    var roomTitle: some View {
        if live.isOn { liveRoomTitle } else { sampleRoomTitle }
    }

    var sampleRoomTitle: some View {
        Button { openChannelSettings() } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CheinRadius.xs / 2) {
                    Image(systemName: channelIcon(model.channelType))
                        .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(model.createdName ?? model.channelName, lang: lang)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                HStack(spacing: 2) {
                    Text(model.roomName, lang: lang)
                        .font(.chein(.caption))
                        .foregroundStyle(L06ChatInk.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Image(systemName: "chevron.right")
                        .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(L06ChatInk.muted)
                }
            }
            .frame(minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text("\(model.channelName.text(lang)), \(model.roomName.text(lang))"))
        .accessibilityHint(Text(CheinCopy(zh: "打开频道设置", en: "Opens channel settings").text(lang)))
    }

    @ViewBuilder
    var roomTrailing: some View {
        if live.isOn { liveRoomTrailing } else { sampleRoomTrailing }
    }

    var sampleRoomTrailing: some View {
        HStack(spacing: 6) {
            L06IconButton(systemName: "magnifyingglass", label: CheinCopy(zh: "搜索消息", en: "Search messages"), glass: true) {
                session.go("dc-search", context: ["channel": model.serverID])
            }
            L06IconButton(systemName: "person.2", label: CheinCopy(zh: "成员", en: "Members"), glass: true) {
                sheet = .roster
            }
            L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), glass: true) { roomMore() }
        }
    }

    func roomMore() {
        var items: [L06MenuItem] = [
            L06MenuItem("频道设置", "Channel settings") { openChannelSettings() },
            L06MenuItem("活动与日历", "Events and calendar") {
                session.go("dc-events", context: ["channel": model.serverID])
            }
        ]
        if let club = model.club {
            items.append(L06MenuItem("查看俱乐部主页", "View club page") { session.go("club-detail", context: ["id": club]) })
        }
        items.append(L06MenuItem("在当前频道中搜索", "Search in this channel") { sheet = .search })
        items.append(L06MenuItem(model.muted ? "恢复通知" : "频道免打扰", model.muted ? "Unmute channel" : "Mute channel") { toggleRoomMute() })
        session.showMenu(nil, items: items)
    }

    func toggleRoomMute() {
        withAnimation(CheinMotion.sheet) { model.muted.toggle() }
        if model.muted {
            session.toast("已开启免打扰 · @提及仍会提醒", "Muted · @mentions still notify you", haptic: .selection)
        } else {
            session.toast("已恢复通知", "Notifications restored", haptic: .selection)
        }
    }

    func toggleFollow() {
        withAnimation(CheinMotion.glass) { model.followed.toggle() }
        if model.followed {
            session.toast("已关注 · 新公告会同步到你的私信", "Following · New announcements will sync to your DMs")
        } else {
            session.toast("已取消关注", "Unfollowed", haptic: .selection)
        }
    }

    // MARK: - Stream head

    var showsPinned: Bool {
        model.notice != nil && !model.isSub && !["loading", "error", "not-member", "empty"].contains(model.phase)
    }

    @ViewBuilder
    var roomHead: some View {
        if showsPinned { pinnedNotice }
        if model.muted || model.phase == "muted" { mutedBanner }
        if showsHistory { historyControl } else { welcomeBlock }
        if model.messages.isEmpty {
            L06ChatStateBox(
                icon: "bubble.left",
                title: CheinCopy(zh: "还没有消息", en: "No messages yet"),
                detail: CheinCopy(zh: "发第一条消息，和大家打个招呼吧", en: "Send the first message and say hi to everyone"),
                actionTitle: hasReadonly ? nil : CheinCopy(zh: "👋 打个招呼", en: "👋 Say hi")
            ) {
                let hello = CheinCopy(zh: "大家好 👋", en: "Hi everyone 👋")
                if live.isOn { sendLive(hello.text(lang)) } else { model.send(text: hello, session: session) }
            }
        }
    }

    var pinnedNotice: some View {
        Button { sheet = .notice } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: "megaphone.fill")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.warning)
                VStack(alignment: .leading, spacing: 2) {
                    L06Label(CheinCopy(zh: "置顶公告", en: "Pinned announcement"), style: .caption, weight: .semibold, color: CheinColor.warning)
                    L06Label(model.notice ?? CheinCopy(zh: "", en: ""), style: .footnote, color: CheinColor.textSecondary, lines: 2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L06ChatInk.muted)
            }
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.s)
            .background(CheinColor.secondaryFill.opacity(0.5), in: CheinRadius.continuous(CheinRadius.s))
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, 2)
        .padding(.bottom, CheinRadius.s)
        .accessibilityLabel(Text(CheinCopy(zh: "置顶公告", en: "Pinned announcement").text(lang)))
    }

    var mutedBanner: some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "bell.slash")
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
            L06Label(live.isOn ? CheinCopy(zh: "已开启免打扰", en: "Muted") : CheinCopy(zh: "已开启免打扰，@提及仍会提醒", en: "Muted; @mentions still notify you"), style: .footnote, color: CheinColor.textSecondary)
            Spacer(minLength: CheinRadius.xs)
            Button {
                if live.isOn {
                    setLiveMuted(false)
                    return
                }
                withAnimation(CheinMotion.sheet) { model.muted = false }
                session.toast("已关闭免打扰", "Unmuted", haptic: .selection)
            } label: {
                L06Label(CheinCopy(zh: "恢复提醒", en: "Unmute"), style: .footnote, weight: .semibold, color: CheinColor.primaryText)
                    .padding(.horizontal, CheinRadius.s)
                    .padding(.vertical, CheinRadius.xs / 2 + 2)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
        }
        .padding(.leading, CheinRadius.s)
        .padding(.trailing, CheinRadius.xs)
        .background(CheinColor.accent.opacity(0.12), in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinRadius.s)
        .padding(.bottom, CheinRadius.xs)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    var welcomeBlock: some View {
        let channel = model.createdName ?? model.channelName
        let suffix = model.roomReadonly ? CheinCopy(zh: "只有群主和管理员可以在这里发言。", en: " Only the group owner and admins can post here.") : CheinCopy(zh: "", en: "")
        return VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            Image(systemName: channelIcon(model.channelType))
                .font(.chein(.title1, weight: .semibold))
                // The disc keeps its size, so its glyph stops growing before the edge.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 64, height: 64)
                .background(CheinColor.surface, in: Circle())
                .padding(.bottom, 6)
            L06Label(CheinCopy(zh: "欢迎来到 #\(channel.zh)！", en: "Welcome to #\(channel.en)!"), style: .title3, weight: .bold)
            L06Label(live.isOn ? CheinCopy(zh: "这是 #\(channel.zh) 的开始。", en: "This is the start of #\(channel.en).") : CheinCopy(zh: "这是「\(model.roomName.zh)」#\(channel.zh) 频道的开始。\(suffix.zh)", en: "This is the start of #\(channel.en) in “\(model.roomName.en)”.\(suffix.en)"), style: .footnote, color: CheinColor.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, 10)
    }

    // MARK: - Rows

    @ViewBuilder
    func dcRow(_ bubble: L06Bubble) -> some View {
        let index = model.messages.firstIndex(where: { $0.id == bubble.id }) ?? 0
        VStack(alignment: .leading, spacing: 0) {
            if let time = bubble.time {
                dcDivider(time)
            }
            switch bubble.kind {
            case .recalled:
                dcSys(icon: "arrow.uturn.backward", text: recallText(bubble), editable: bubble.author == "me" && !bubble.text.zh.isEmpty ? bubble : nil)
            case .system, .notice:
                if let poll = livePoll(bubble) {
                    dcPoll(poll, bubble: bubble, index: index)
                } else {
                    dcSys(icon: liveSystemIcon(bubble) ?? "person.badge.plus", text: bubble.text, editable: nil)
                }
            default:
                dcMessage(bubble, index: index)
            }
        }
        // Adjacent .channel-row margins collapse. A divider supplies its own margins.
        .padding(.top, bubble.time == nil ? CheinRadius.s : 0)
    }

    func dcDivider(_ time: CheinCopy) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
            L06Label(time, style: .caption, weight: .semibold, color: CheinColor.textTertiary)
                .fixedSize()
            Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    func dcSys(icon: String, text: CheinCopy, editable: L06Bubble?) -> some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: icon)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.success)
                .frame(width: 40)
            L06Label(text, style: .footnote, color: CheinColor.textTertiary)
            if let editable {
                Button { reeditBubble(editable) } label: {
                    L06Label(CheinCopy(zh: "重新编辑", en: "Edit again"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs - 2)
    }

    func dcGrouped(_ index: Int) -> Bool {
        guard index > 0, index < model.messages.count else { return false }
        let current = model.messages[index]
        let previous = model.messages[index - 1]
        let groupable: [L06Bubble.Kind] = [.text, .image, .voice, .location, .route, .card]
        return previous.author == current.author
            && current.time == nil
            && current.replyTo == nil
            && groupable.contains(previous.kind)
            && groupable.contains(current.kind)
    }

    func dcTimeLabel(_ index: Int) -> CheinCopy {
        guard !model.messages.isEmpty else { return CheinCopy(zh: "", en: "") }
        var cursor = min(index, model.messages.count - 1)
        while cursor >= 0 {
            if let time = model.messages[cursor].time { return time }
            cursor -= 1
        }
        return CheinCopy(zh: "", en: "")
    }

    func dcMentionsMe(_ bubble: L06Bubble) -> Bool {
        let marks = live.isOn ? liveMentionMarks : ["@探索者", "@所有人", "@Explorer", "@Everyone"]
        return marks.contains { bubble.text.zh.contains($0) || bubble.text.en.contains($0) }
    }

    func roleTag(_ role: String) -> CheinCopy? {
        switch role {
        case "owner": return CheinCopy(zh: "群主", en: "Owner")
        case "admin": return CheinCopy(zh: "管理员", en: "Admin")
        case "bot": return CheinCopy(zh: "官方", en: "Official")
        default: return nil
        }
    }

    func roleColor(_ role: String) -> Color {
        switch role {
        case "owner": return CheinColor.exploreQueue
        case "admin": return CheinColor.textPrimary
        default: return CheinColor.textPrimary
        }
    }

    func roleChip(_ tag: CheinCopy, role: String) -> some View {
        let fill: Color
        let ink: Color
        switch role {
        case "owner":
            fill = CheinColor.warning.opacity(0.18)
            ink = CheinColor.exploreQueue
        case "admin":
            // Neutral pass (owner 12-22): the 管理员 chip is a grey capsule, told apart by its word, not by hue.
            fill = CheinColor.secondaryFill
            ink = CheinColor.textSecondary
        default:
            fill = CheinColor.primaryFill
            ink = CheinColor.primaryText
        }
        return L06Label(tag, style: .caption, weight: .bold, color: ink)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(fill, in: CheinRadius.continuous(CheinRadius.xs / 2))
    }

    func dcMessage(_ bubble: L06Bubble, index: Int) -> some View {
        let grouped = dcGrouped(index)
        let mine = bubble.author == "me"
        let mentioned = !mine && bubble.kind == .text && dcMentionsMe(bubble)
        let role = model.role(bubble.author)
        return VStack(alignment: .leading, spacing: 3) {
            if let reply = bubble.replyTo {
                dcReply(reply)
            }
            HStack(alignment: .top, spacing: 10) {
                if grouped {
                    Color.clear.frame(width: CheinHit.minimum, height: 1)
                } else {
                    profileFace(bubble, size: 40, label: dcName(bubble.author))
                }
                VStack(alignment: .leading, spacing: 2) {
                    if !grouped && bubble.kind == .text && !typeSize.isAccessibilitySize {
                        // Extend short lines into the empty space beside the heading.
                        pressable(bubble) {
                            VStack(alignment: .leading, spacing: 2) {
                                dcHeader(bubble, index: index, role: role)
                                    .anchorPreference(key: L06ChatTextBounds.self, value: .bounds) { [.heading: $0] }
                                    // Leave a full 44 × 44 square beside the excluded heading.
                                    .padding(.trailing, CheinHit.minimum)
                                dcBody(bubble)
                                    .opacity(bubble.sending ? 0.55 : 1)
                                    .anchorPreference(key: L06ChatTextBounds.self, value: .bounds) { [.body: $0] }
                            }
                        }
                        .accessibilityValue(Text([roleTag(role)?.text(lang), dcTimeLabel(index).text(lang)]
                            .compactMap { $0 }.joined(separator: ", ")))
                    } else {
                        if !grouped {
                            dcHeader(bubble, index: index, role: role)
                        }
                        pressable(bubble) { dcBody(bubble) }
                            .opacity(bubble.sending ? 0.55 : 1)
                    }
                    reactRow(bubble, room: true)
                    dcStatus(bubble)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // Reserve two points of the outer gutter for the wider avatar button.
            .padding(.leading, -2)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, grouped ? 1 : CheinRadius.xs)
        .padding(.bottom, 2)
        .background(mentioned ? CheinColor.textPrimary.opacity(0.07) : Color.clear)
        .overlay(alignment: .leading) {
            if mentioned {
                Rectangle().fill(CheinColor.textPrimary).frame(width: 3)
            }
        }
    }

    func dcHeader(_ bubble: L06Bubble, index: Int, role: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(dcName(bubble.author).text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(roleColor(role))
                .onTapGesture { openProfile(bubble.author) }
                .allowsHitTesting(bubble.author != "me")
                // The adjacent 44 pt avatar is the accessible control for this same action.
                .accessibilityHidden(true)
            if let tag = roleTag(role) {
                roleChip(tag, role: role)
            }
            L06Label(dcTimeLabel(index), style: .caption, color: L06ChatInk.muted)
        }
    }

    @ViewBuilder
    func dcBody(_ bubble: L06Bubble) -> some View {
        switch bubble.kind {
        case .text:
            Text(L06ChatText.mentions(bubble.text.text(lang), ink: CheinColor.textPrimary, mention: L06ChatInk.mention, fill: L06ChatInk.mention.opacity(0.24)))
                .font(.chein(.subhead))
                .lineSpacing(4)
                .padding(.vertical, 2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .image:
            photo(bubble, width: 220, maxHeight: 260)
                .overlay {
                    if let progress = bubble.progress, progress < 100 {
                        ZStack {
                            CheinColor.ground.opacity(0.45)
                            Text(verbatim: "\(progress)%")
                                .font(.chein(.footnote, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                    }
                }
                .clipShape(CheinRadius.continuous(CheinRadius.xs))
                .padding(.top, 4)
        case .voice:
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "mic.fill")
                    .font(.chein(.footnote))
                L06ChatBars(tint: CheinColor.textPrimary.opacity(0.8), playing: model.playingID == bubble.id)
                Text(verbatim: "\(bubble.duration)″")
                    .font(.chein(.footnote))
                    .monospacedDigit()
                if bubble.unplayed, bubble.author != "me" {
                    Circle()
                        .fill(CheinColor.destructive)
                        .frame(width: 7, height: 7)
                        .accessibilityLabel(Text(CheinCopy(zh: "未播放", en: "Not played").text(lang)))
                }
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.s)
            .padding(.vertical, CheinRadius.xs)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.xs))
            .padding(.top, 4)
        case .location, .route, .card:
            dcEmbed(bubble)
        default:
            L06Label(bubble.text, style: .subhead)
        }
    }

    func dcEmbedTitle(_ bubble: L06Bubble) -> CheinCopy {
        switch bubble.kind {
        case .location: return CheinCopy(zh: "位置", en: "Location")
        case .route: return CheinCopy(zh: "城瘾路线", en: "Chein routes")
        default: return CheinCopy(zh: "活动通知", en: "Event notice")
        }
    }

    func dcEmbedFooter(_ bubble: L06Bubble) -> CheinCopy? {
        switch bubble.kind {
        case .location: return CheinCopy(zh: "导航过去 ›", en: "Navigate there ›")
        case .card where live.isOn && bubble.topicID == nil: return nil
        case .card:
            return bubble.topicID == "activity-detail" ? CheinCopy(zh: "查看活动 ›", en: "View event ›") : CheinCopy(zh: "查看详情 ›", en: "View details ›")
        default: return nil
        }
    }

    func dcEmbed(_ bubble: L06Bubble) -> some View {
        let accent: Color
        switch bubble.kind {
        case .location: accent = CheinColor.warning
        case .route: accent = CheinColor.success
        default: accent = CheinColor.warning
        }
        let lines = splitDetail(bubble.detail)
        return VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            L06Label(dcEmbedTitle(bubble), style: .caption, color: L06ChatInk.muted)
            HStack(alignment: .center, spacing: CheinRadius.s) {
                if bubble.kind == .location {
                    CheinPin(style: .body)
                        .foregroundStyle(L06ChatInk.muted)
                        .frame(width: 36, height: 36)
                        .background(L06Lists.groupColors[1].opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
                }
                VStack(alignment: .leading, spacing: 2) {
                    L06Label(bubble.text, style: .subhead, weight: .semibold)
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        L06Label(line, style: .caption, color: L06ChatInk.muted)
                    }
                }
            }
            .padding(.vertical, 6)
            if bubble.kind == .route, !live.isOn {
                L06ChatPhoto(bubble: bubble)
                    .frame(height: 112)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    .padding(.top, CheinRadius.xs / 2)
            } else if bubble.kind == .route, let cover = bubble.cover {
                L06ChatRouteCover(url: cover)
                    .frame(height: 112)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    .padding(.top, CheinRadius.xs / 2)
            }
            if let footer = dcEmbedFooter(bubble) {
                Rectangle().fill(CheinColor.secondaryFill)
                    .frame(height: 0.5)
                    .padding(.horizontal, -CheinRadius.s)
                L06Label(footer, style: .footnote, color: L06ChatInk.secondary)
                    .padding(.top, 5)
            }
        }
        .padding(.leading, CheinRadius.s + 4)
        .padding(.trailing, CheinRadius.s)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: 280, alignment: .leading)
        .background(CheinColor.secondaryFill.opacity(0.5))
        .overlay(alignment: .leading) {
            Rectangle().fill(accent).frame(width: 4)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.xs))
        .padding(.top, 6)
    }

    func dcReply(_ id: String) -> some View {
        let quoted = model.messages.first(where: { $0.id == id })
        let author = quoted?.author ?? "host"
        let preview = quoted.map { previewBody($0) } ?? CheinCopy(zh: "原消息", en: "Original message")
        return Button { jumpTo(id) } label: {
            HStack(spacing: 5) {
                L06ChatReplyHook()
                    .stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 26, height: 9)
                    .offset(y: 5)
                    .padding(.leading, 19)
                    .padding(.trailing, 2)
                L06ChatFace(id: author, size: 16, live: live.isOn)
                // At the largest text sizes a fixed-width name ran past the edge: name and quote stack and wrap.
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(dcName(author).text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .lineLimit(2)
                        Text(preview.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textTertiary)
                            .lineLimit(2)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(dcName(author).text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize()
                    Text(preview.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(dcName(author).text(lang)): \(preview.text(lang))"))
    }

    @ViewBuilder
    func dcStatus(_ bubble: L06Bubble) -> some View {
        if bubble.author == "me", bubble.sending {
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                L06Label(CheinCopy(zh: "发送中…", en: "Sending…"), style: .caption, color: CheinColor.textTertiary)
            }
            .padding(.top, 3)
            .transition(.opacity)
        } else if bubble.author == "me", bubble.failed {
            let unconfirmed = live.unconfirmed.contains(bubble.id)
            let ink = unconfirmed ? CheinColor.textSecondary : CheinColor.destructive
            Button { resend(bubble) } label: {
                HStack(spacing: 4) {
                    Image(systemName: unconfirmed ? "questionmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.chein(.caption))
                    L06Label(unconfirmed ? L06ChatView.unconfirmedLine : CheinCopy(zh: "发送失败，点此重试", en: "Couldn't send. Tap to retry."), style: .caption, weight: .semibold, color: ink)
                }
                .foregroundStyle(ink)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
        }
    }

    var dcTyping: some View {
        let who = dcName(model.typingAuthor.isEmpty ? "host" : model.typingAuthor)
        return HStack(spacing: CheinRadius.xs) {
            L06ChatDots(tint: CheinColor.textSecondary, size: 6)
            (Text(who.text(lang)).bold() + Text(CheinCopy(zh: " 正在输入…", en: " is typing…").text(lang)))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs - 2)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    func jumpPill(_ go: @escaping () -> Void) -> some View {
        Button {
            session.bump(.selection)
            go()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.down")
                    .font(.chein(.caption, weight: .bold))
                L06Label(CheinCopy(zh: "跳到最新消息", en: "Jump to latest"), style: .footnote, weight: .semibold)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 14)
            .frame(minHeight: 34)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .padding(.bottom, CheinRadius.xs)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Follow bar (read-only announcement channel)

    var followBar: some View {
        VStack(spacing: CheinRadius.xs) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "megaphone")
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                L06Label(CheinCopy(zh: "关注此公告频道，在你的服务器里也能收到更新", en: "Follow this announcement channel to get updates in your own server too"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
            }
            Button { toggleFollow() } label: {
                L06Label(model.followed ? CheinCopy(zh: "已关注", en: "Following") : CheinCopy(zh: "关注", en: "Follow"), style: .subhead, weight: .semibold, color: model.followed ? CheinColor.textPrimary : CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background(model.followed ? CheinColor.secondaryFill : CheinColor.primaryFill, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(L06PressStyle())
            .animation(CheinMotion.glass, value: model.followed)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
    }

    // MARK: - Roster sheet

    var rosterSheet: some View {
        let members = L06ChatBox.room(model.serverID).members
        let groups: [(String, CheinCopy)] = [
            ("owner", CheinCopy(zh: "群主", en: "Owner")),
            ("admin", CheinCopy(zh: "管理员", en: "Admins")),
            ("bot", CheinCopy(zh: "官方", en: "Official")),
            ("member", CheinCopy(zh: "成员", en: "Members"))
        ]
        let query = sheetQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L06Search(prompt: CheinCopy(zh: "搜索成员", en: "Search members"), text: $sheetQuery)
            ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                let everyone = members.filter { model.role($0) == group.0 }
                let shown = everyone.filter { rosterMatches($0, query: query) }
                if !shown.isEmpty {
                    L06Label(CheinCopy(zh: "\(group.1.zh) — \(everyone.count)", en: "\(group.1.en) — \(everyone.count)"), style: .caption, weight: .bold, color: CheinColor.textTertiary)
                        .padding(.top, CheinRadius.s)
                        .padding(.horizontal, CheinRadius.xs / 2)
                    ForEach(shown, id: \.self) { id in
                        rosterRow(id, role: group.0)
                    }
                }
            }
            if members.allSatisfy({ !rosterMatches($0, query: query) }) {
                L06ChatStateBox(icon: "magnifyingglass", title: CheinCopy(zh: "没有找到成员", en: "No members found"), detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
            }
        }
    }

    func rosterTitle(_ id: String) -> CheinCopy {
        guard id == "me" else { return L06People.name(id) }
        let me = L06People.name("me")
        return CheinCopy(zh: "\(me.zh)（我）", en: "\(me.en) (Me)")
    }

    func rosterMatches(_ id: String, query: String) -> Bool {
        guard !query.isEmpty else { return true }
        return rosterTitle(id).text(lang).localizedCaseInsensitiveContains(query)
    }

    func rosterRow(_ id: String, role: String) -> some View {
        let online = ["host", "lin", "you", "me", "hub"].contains(id)
        let level = id == "me" ? CheinCopy(zh: "Lv.6 城市探索者", en: "Lv.6 City Explorer") : L06People.level(id)
        let status = online ? CheinCopy(zh: "在线", en: "Online") : CheinCopy(zh: "离线", en: "Offline")
        return Button {
            guard id != "me" else { return }
            sheet = nil
            openProfile(id)
        } label: {
            HStack(spacing: CheinRadius.s) {
                L06ChatFace(id: id, size: 38)
                    .overlay(alignment: .bottomTrailing) {
                        Circle()
                            .fill(online ? CheinColor.success : CheinColor.textTertiary)
                            .frame(width: 13, height: 13)
                            .overlay(Circle().stroke(CheinColor.ground, lineWidth: 3))
                            .offset(x: 2, y: 2)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    L06Label(rosterTitle(id), style: .subhead, weight: .semibold, color: roleColor(role))
                    L06Label(CheinCopy(zh: "\(status.zh) · \(level.zh)", en: "\(status.en) · \(level.en)"), style: .caption, color: CheinColor.textTertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinRadius.xs / 2)
            .frame(minHeight: CheinSpace.fieldHeight)
            .opacity(online ? 1 : 0.55)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text("\(rosterTitle(id).text(lang)), \(status.text(lang))"))
    }
}

private extension Text {
    init(_ copy: CheinCopy, lang: CheinLang) {
        self.init(copy.text(lang))
    }
}
