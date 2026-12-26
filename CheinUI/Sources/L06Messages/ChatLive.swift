import CheinAssets
import CheinDesign
import CheinRoute
import MapKit
import SwiftUI

/// A real conversation in the approved chat pages: the bubbles of im-chat for one person, the rows of channel-chat for a
/// group or a team. `L06ChatView` draws both; `U3ChatLiveStore` reads and sends. What the server has no answer for
/// (presence, roles, members, reactions, replies, pinned notices, saving a picture) is not drawn here.
extension L06ChatView {
    static let unconfirmedLine = CheinCopy(zh: "还没确认是否发出，点此再查", en: "Not confirmed yet. Tap to check.")

    // MARK: - Reading

    func openLive() {
        live.attach(model)
        Task { @MainActor in await live.open() }
    }

    /// New messages are read while the page is on screen, the app is active and the chat is loaded.
    var livePollKey: String? {
        guard live.isOn, scenePhase == .active, live.phase == .ready else { return nil }
        return "\(live.conversationID)"
    }

    var liveReportKey: String? {
        guard live.isOn, isSystem, live.phase == .ready else { return nil }
        return "\(live.conversationID)-\(reportReads)"
    }

    func liveLayer(_ page: some View) -> some View {
        page
            .task(id: livePollKey) {
                guard livePollKey != nil else { return }
                await live.pollWhileVisible()
            }
            .sheet(item: $pollForm) { form in
                // Taken at the tap: a re-read while it is open never turns one form into the other.
                if let pending = form.pending {
                    L06ChatPollForm(draft: U3ChannelChatPollDraft(pending: pending), resend: true, close: { pollForm = nil },
                                    send: { _, _, _ in await resendLivePoll() })
                } else {
                    L06ChatPollForm(close: { pollForm = nil }, send: createLivePoll)
                }
            }
            // The chat settled the waiting create (its poll is on screen): the form for it goes.
            .onChange(of: live.pendingPoll) { _, waiting in
                if waiting == nil, pollForm?.pending != nil { pollForm = nil }
            }
            // The system chat's 我的举报 count, read again on every show (also back from report-list).
            .task(id: liveReportKey) {
                guard liveReportKey != nil else { return }
                await live.readReportUnread()
            }
            .onAppear {
                live.setOnScreen(true)
                reportReads += 1
            }
            .onDisappear { live.setOnScreen(false) }
    }

    /// Older messages go in front; the first one on screen stays where it was (`keepTop`).
    func loadLiveEarlier() {
        guard !live.loadingOlder, !live.catchingUp, model.keepTop == nil else { return }
        Task { @MainActor in
            // The newest page first: it changes the list too, and would use up the held row.
            if live.stale { guard await live.catchUp() else { return } }
            guard !live.loadingOlder, model.keepTop == nil else { return }
            let count = model.messages.count
            model.keepTop = model.messages.first?.id
            await live.loadOlder()
            // New rows: the page's own count change holds the row and clears this after it. Cleared here, it was gone
            // before the page drew the older rows (QA-471).
            if model.messages.count == count { model.keepTop = nil }
        }
    }

    // MARK: - People

    /// The member behind an author id (`u<member id>`), when a page can show them.
    func liveMember(_ id: String) -> Int? {
        guard id.hasPrefix("u"), let member = Int(id.dropFirst()), member > 0, CheinRoute.canOpen("member-profile") else { return nil }
        return member
    }

    /// The server marks no mentions: a message mentions me when its text holds @ and my name (from the account, or
    /// from my own messages here), or @所有人.
    var liveMentionMarks: [String] {
        Self.mentionMarks(name: live.data?.viewerName ?? U3ChatLiveNames.name("me"))
    }

    static func mentionMarks(name: String?) -> [String] {
        let mine = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return ["@所有人", "@Everyone"] + (mine.isEmpty ? [] : ["@" + mine])
    }

    // MARK: - Channel header

    /// The server's name for the group. No second line and no settings page behind it.
    /// At the largest text sizes it sits on its own line under the bar and wraps instead of being cut.
    var liveRoomTitle: some View {
        HStack(alignment: typeSize.isAccessibilitySize ? .firstTextBaseline : .center, spacing: CheinRadius.xs / 2) {
            Image(systemName: channelIcon(model.channelType))
                .dynamicTypeSize(typeSize.isAccessibilitySize ? .xLarge : typeSize)
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            Text(model.channelName.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.75)
                .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
        }
        .frame(minHeight: CheinHit.minimum, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    var liveRoomTrailing: some View {
        if live.phase == .ready {
            HStack(spacing: 6) {
                L06IconButton(systemName: "magnifyingglass", label: CheinCopy(zh: "搜索消息", en: "Search messages"), glass: true) { sheet = .search }
                if live.allowed.mute {
                    L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More"), glass: true) {
                        session.showMenu(nil, items: [liveMuteItem])
                    }
                    .cheinMenuSource()
                }
            }
        }
    }

    // MARK: - Menus

    var liveMuteItem: L06MenuItem {
        let muted = live.muted
        let title = kind == .room
            ? (muted ? CheinCopy(zh: "恢复通知", en: "Unmute channel") : CheinCopy(zh: "频道免打扰", en: "Mute channel"))
            : (muted ? CheinCopy(zh: "恢复提醒", en: "Unmute") : CheinCopy(zh: "消息免打扰", en: "Mute"))
        return L06MenuItem(title.zh, title.en) { setLiveMuted(!muted) }
    }

    var liveMoreItems: [L06MenuItem] {
        guard live.phase == .ready else { return [] }
        var items: [L06MenuItem] = []
        if !isSystem {
            if liveMember(model.peer) != nil {
                items.append(L06MenuItem("查看对方主页", "View their profile") { openProfile(model.peer) })
            }
            items.append(L06MenuItem("查找聊天记录", "Search chat history") { sheet = .search })
            if live.allowed.mute { items.append(liveMuteItem) }
            if Self.offersReportPeer(allowed: live.allowed.report, messages: model.messages) {
                items.append(L06MenuItem("举报对方", "Report them") { reportLive(messageID: nil) })
            }
            if live.allowed.block {
                let blocked = model.phase == "blocked"
                items.append(L06MenuItem(blocked ? "解除拉黑" : "拉黑", blocked ? "Unblock" : "Block", destructive: !blocked) {
                    if blocked { confirmUnblock() } else { confirmLiveBlock() }
                })
            }
        }
        if live.allowed.hide {
            items.append(L06MenuItem("隐藏会话", "Hide chat", destructive: true) { hideLive() })
        }
        return items
    }

    /// What ＋ can send in this conversation; a team's chat has no routes, only groups have polls.
    var livePlusItems: [L06MenuItem] {
        guard live.phase == .ready else { return [] }
        var items: [L06MenuItem] = []
        if live.attach.picture {
            items.append(L06MenuItem("图片", "Photo") { Task { @MainActor in reportPick(await live.sendPicture()) } })
        }
        // The mini-program's order: 图片, 位置, 路线.
        if live.attach.place {
            items.append(L06MenuItem("位置", "Location") {
                // The ＋ menu is still closing: a sheet presented now is dropped (QA-390, QA-575).
                Task { @MainActor in
                    await CheinSystemPopupGate.closed()
                    guard live.isOn, live.phase == .ready, live.attach.place, sheet == nil, pollForm == nil else { return }
                    sheet = .location
                }
            })
        }
        if live.attach.route {
            items.append(L06MenuItem("路线", "Route") { sheet = .routes })
        }
        if kind == .room, live.allowed.poll, live.votesHere {
            items.append(L06MenuItem("投票", "Poll") { pollForm = L06ChatPollSheet(pending: live.pendingPoll) })
        }
        return items
    }

    var livePlusLabel: CheinCopy {
        let names = livePlusItems.map(\.title)
        return CheinCopy(zh: "添加" + names.map(\.zh).joined(separator: "、"), en: "Add: " + names.map(\.en).joined(separator: ", "))
    }

    func liveLiftItems(_ bubble: L06Bubble) -> [L06ChatMenuItem] {
        return Self.liveMenu(bubble, poll: livePoll(bubble) != nil, canReport: live.allowed.report)
    }

    /// 举报对方 reports the latest message the other person sent (the adapter's `reportTarget`): without one on the
    /// server there is nothing to report, and the item would only answer 暂时不能这样操作.
    static func offersReportPeer(allowed: Bool, messages: [L06Bubble]) -> Bool {
        allowed && messages.contains { $0.author != "me" && U3ChatLive.serverID($0.id) != nil }
    }

    /// 复制 for a text and for a poll (its question); 举报 for someone else's message on the server, a poll included:
    /// its question and options are written by people.
    static func liveMenu(_ bubble: L06Bubble, poll: Bool, canReport: Bool) -> [L06ChatMenuItem] {
        var items: [L06ChatMenuItem] = []
        if bubble.kind == .text || poll {
            items.append(L06ChatMenuItem(id: "copy", title: CheinCopy(zh: "复制", en: "Copy"), icon: "doc.on.doc"))
        }
        if bubble.author != "me", canReport, U3ChatLive.serverID(bubble.id) != nil {
            items.append(L06ChatMenuItem(id: "report", title: CheinCopy(zh: "举报", en: "Report"), icon: "exclamationmark.triangle", destructive: true))
        }
        return items
    }

    // MARK: - Taps

    /// A card opens only what it names: a route or a sign-up its theme, a place the map.
    func tapLive(_ bubble: L06Bubble) {
        switch bubble.kind {
        case .location:
            let address = bubble.detail?.text(lang) ?? ""
            let place = [bubble.text.text(lang), address].filter { !$0.isEmpty }
            var items = [
                L06MenuItem("Apple 地图", "Apple Maps") { openPlace(bubble, words: place) }
            ]
            // 复制地址 only with a real address, written before the message says it was copied.
            if let copied = CheinMapApp.usable(address) {
                items.append(L06MenuItem("复制地址", "Copy address") {
                    CheinShareTargets.copy(copied)
                    session.toast("地址已复制", "Address copied")
                })
            }
            session.showMenu(CheinCopy(zh: place.joined(separator: " · "), en: place.joined(separator: " · ")), items: items)
        case .route, .card:
            // FN F-im row 49: opening an official notice's card counts its click, as the mini-program does.
            if let target = bubble.opens {
                if let notice = bubble.noticeID { live.noticeOpened(notice) }
                openTarget(target)
            } else if let topic = bubble.topicID {
                if let notice = bubble.noticeID { live.noticeOpened(notice) }
                session.go("topic-detail", context: ["topic": topic], zoom: true)
            }
        default:
            break
        }
    }

    /// A place with a point opens Maps at that spot. The point is GCJ-02, the system MapKit and Apple's map use in
    /// mainland China, so it goes in as it is. Without a point Maps searches for the name and address.
    func openPlace(_ bubble: L06Bubble, words: [String]) {
        if let point = bubble.point {
            let coordinate = CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude)
            let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
            let name: String = bubble.text.text(lang)
            if !name.isEmpty { item.name = name }
            _ = item.openInMaps(launchOptions: nil)
            return
        }
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [URLQueryItem(name: "q", value: words.joined(separator: " "))]
        if let url = parts?.url { openURL(url) }
    }

    /// A system card opens the page its server id names; `session.go` says so instead of opening a page closed in 1.0.
    func openTarget(_ target: U3ChatLiveTarget) {
        switch target {
        case .activity(let id):
            session.go("activity-detail", context: ["id": String(id)], zoom: true)
        case .topic(let id):
            session.go("topic-detail", context: ["topic": String(id)], zoom: true)
        case .post(let id):
            session.go("post-detail", context: ["post": String(id)], zoom: true)
        case .ticketWallet:
            session.go("ticket-wallet", zoom: true)
        }
    }

    /// A picture at its place in the chat: a real one has its own proportions once it is read.
    @ViewBuilder
    func photo(_ bubble: L06Bubble, width: CGFloat, maxHeight: CGFloat) -> some View {
        if live.isOn {
            U3ChatLiveThumbnail(path: L06ChatPhoto.path(for: bubble), width: width, maxHeight: maxHeight)
        } else {
            L06ChatPhoto(bubble: bubble).thumbnail(width: width, maxHeight: maxHeight)
        }
    }

    // MARK: - Polls

    func livePoll(pollItemID: String) -> U3ChannelChatPoll? {
        guard let id = U3ChatLive.pollMessageID(pollItemID), let poll = live.polls[id] else { return nil }
        return U3ChatLiveStore.pollItem(poll)
    }

    func livePoll(_ bubble: L06Bubble) -> U3ChannelChatPoll? {
        guard live.isOn, let id = U3ChatLive.serverID(bubble.id), let poll = live.polls[id] else { return nil }
        return U3ChatLiveStore.pollItem(poll)
    }

    /// A real chat's system lines are about messages, not about people joining.
    func liveSystemIcon(_ bubble: L06Bubble) -> String? {
        guard live.isOn else { return nil }
        return live.isPoll(bubble.id) ? "chart.bar" : "info.circle"
    }

    func dcPoll(_ poll: U3ChannelChatPoll, bubble: L06Bubble, index: Int) -> some View {
        let canClose = U3ChatLive.serverID(bubble.id).flatMap { live.polls[$0]?.canClose } ?? false
        let items = liveLiftItems(bubble)
        return HStack(alignment: .top, spacing: 10) {
            profileFace(bubble, size: 40, label: dcName(bubble.author))
            VStack(alignment: .leading, spacing: 2) {
                dcHeader(bubble, index: index, role: model.role(bubble.author))
                L06ChatPollEmbed(poll: poll, busy: live.busy, interactive: live.votesHere, vote: { voteLive(poll, $0) },
                                 end: canClose ? { endLivePoll(poll.id) } : nil,
                                 expired: { live.refreshPoll(pollItemID: poll.id) },
                                 actions: items, act: { runAction($0, bubble: bubble) })
                    // The hold is the system context menu, with the card as its preview.
                    .contextMenu {
                        ForEach(items) { item in
                            Button(role: item.destructive ? .destructive : nil) { runAction(item.id, bubble: bubble) } label: {
                                Label(item.title.text(lang), systemImage: item.icon)
                            }
                        }
                    } preview: {
                        // The preview is drawn apart from the page: it gets the player's language, and nothing in it answers.
                        L06ChatPollEmbed(poll: poll, interactive: false, vote: { _ in }, actions: [])
                            .environment(\.cheinLang, lang)
                    }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, -2)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, 2)
    }

    /// Shown only after the server's read; nothing moves before. A tap that sent nothing (a second tap, a write still
    /// running) says nothing; a page that is no longer on screen says nothing either.
    func voteLive(_ poll: U3ChannelChatPoll, _ option: Int) {
        Task { @MainActor in
            guard let done = await live.vote(pollItemID: poll.id, index: option), live.onScreen else { return }
            if done {
                session.bump(.success)
                // The option the server has, which may be an earlier vote than the one tapped.
                let chosen = livePoll(pollItemID: poll.id)?.mine ?? option
                if let title = poll.options.first(where: { $0.id == chosen })?.title {
                    AccessibilityNotification.Announcement(CheinCopy(zh: "已投票：\(title.zh)", en: "Voted: \(title.en)").text(lang)).post()
                }
            } else if live.pollNotConfirmed {
                // No answer: the vote may still arrive, so it is not called failed.
                session.toast("还没收到答复，稍后再看", "No answer yet. Check again later.", haptic: .warning)
            } else {
                session.toast("投票没有成功，请重试", "Your vote didn't go through. Try again.", haptic: .error)
            }
        }
    }

    func endLivePoll(_ pollID: String) {
        session.ask(CheinCopy(zh: "结束投票？", en: "End this poll?"), message: CheinCopy(zh: "结束后不能再投票。", en: "No one can vote after it ends."), confirm: CheinCopy(zh: "结束投票", en: "End poll")) {
            Task { @MainActor in
                guard let done = await live.closePoll(pollItemID: pollID), live.onScreen else { return }
                if done {
                    session.bump(.success)
                } else if live.pollNotConfirmed {
                    session.toast("还没收到答复，稍后再看", "No answer yet. Check again later.", haptic: .warning)
                } else {
                    session.toast("投票没有结束，请重试", "The poll didn't end. Try again.", haptic: .error)
                }
            }
        }
    }

    /// The form goes when the poll is up or its answer is still open; then the chat is read, after the form closed,
    /// so a poll that arrived shows. No answer: 投票 in ＋ brings this same poll back to be sent again identical.
    func createLivePoll(question: String, options: [String], deadline: Date?) async -> L06ChatPollSent {
        return livePollSent(await live.createPoll(question: question, options: options, deadline: deadline))
    }

    func resendLivePoll() async -> L06ChatPollSent {
        return livePollSent(await live.resendPoll())
    }

    private func livePollSent(_ outcome: U3ChatLiveOutcome) -> L06ChatPollSent {
        switch outcome {
        case .done:
            if live.onScreen { session.bump(.success) }
        case .notConfirmed:
            if live.onScreen { session.toast("还没收到答复，稍后再看", "No answer yet. Check again later.", haptic: .warning) }
        case .notApplied, .failed, .unavailable:
            return .stays(live.pollRefusal)
        }
        pollForm = nil
        Task { @MainActor in await live.refreshLatest() }
        return .gone
    }

    // MARK: - Sending

    func sendLiveDraft() {
        let value = model.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        model.draft = ""
        sendLive(value)
    }

    /// On screen at once as sending; sent only with the server's answer.
    func sendLive(_ text: String) {
        Task { @MainActor in
            let result = await live.send(text)
            // Nothing started: the text goes back into the field.
            if result == nil || result == .busy, model.draft.isEmpty { model.draft = text }
            reportSend(result)
        }
    }

    /// One chosen place, one send; the same rules as a picture or a route (one open message, no second request).
    func sendLivePlace(_ place: U3ChatLivePlace) {
        Task { @MainActor in reportSend(await live.sendAttachment(.place(place))) }
    }

    func sendLiveRoute(_ route: U3ChatLiveRoute) {
        Task { @MainActor in reportSend(await live.sendAttachment(.route(route))) }
    }

    func loadLiveRoutes(_ keyword: String, _ page: Int) async -> U3ChatLiveRoutePage? {
        await live.data?.routes(keyword: keyword, page: page, conversationID: live.conversationID)
    }

    /// A picture send, and a line when the picker could not open at all.
    func reportPick(_ result: U3ChatLiveSendResult?) {
        if result == nil, live.pickUnavailable {
            session.toast("暂时不能选择图片", "Can't choose a photo right now", haptic: .warning)
            return
        }
        reportSend(result)
    }

    /// One line about a send that did not go through.
    func reportSend(_ result: U3ChatLiveSendResult?) {
        switch result {
        case .busy?: session.toast("上一条消息还没有发出", "Your last message hasn't been sent yet", haptic: .warning)
        case .failed?:
            session.toast(CheinCopy(zh: live.refusal(nil) ?? "发送失败，点红色图标重试",
                                    en: "Couldn't send. Tap the red icon to retry."), haptic: .error)
        case .notConfirmed?: session.toast(Self.unconfirmedLine, haptic: .warning)
        case .closed?: session.toast("聊天已结束，消息没有发出", "The chat has ended. The message wasn't sent", haptic: .error)
        case .sent?: session.bump(.light)
        case nil: break
        }
    }

    /// Failed: send again, or choose the picture again when its upload failed (the engine uploads only what its picker
    /// returned). Not confirmed: check only; it may already be on the server, so it cannot be deleted here.
    func resendLive(_ id: String) {
        guard let state = live.sendState(id), state != .sending else { return }
        if state == .notConfirmed {
            session.showMenu(CheinCopy(zh: "还没确认这条消息是否发出", en: "Not confirmed yet"), items: [
                L06MenuItem("再查一次", "Check again") { Task { @MainActor in await live.retry(id) } }
            ])
            return
        }
        let again = live.needsChoosingAgain(id)
            ? L06MenuItem("重新选择图片", "Choose again") { Task { @MainActor in reportPick(await live.chooseAgain(id)) } }
            : L06MenuItem("重新发送", "Resend") { Task { @MainActor in await live.retry(id) } }
        session.showMenu(CheinCopy(zh: live.refusal(id) ?? "这条消息没有发送成功", en: "This message wasn't sent"), items: [
            again,
            L06MenuItem("删除", "Delete", destructive: true) {
                if !live.discard(id) { session.toast("没有删除，请重试", "Couldn't delete it. Try again.", haptic: .error) }
            }
        ])
    }

    // MARK: - Mute, report, block, hide

    func setLiveMuted(_ value: Bool) {
        Task { @MainActor in
            let outcome = await live.setMuted(value)
            liveOutcome(outcome,
                        done: value ? CheinCopy(zh: "已开启免打扰", en: "Muted") : CheinCopy(zh: "已关闭免打扰", en: "Unmuted"),
                        failed: value ? CheinCopy(zh: "免打扰没有开启", en: "Couldn't mute") : CheinCopy(zh: "免打扰没有关闭", en: "Couldn't unmute"))
        }
    }

    func confirmLiveBlock() {
        let person = peerName
        session.ask(CheinCopy(zh: "拉黑\(person.zh)？", en: "Block \(person.en)?"), message: CheinCopy(zh: "拉黑后，对方将无法给你发消息。", en: "Once blocked, they can't message you."), confirm: CheinCopy(zh: "拉黑", en: "Block")) {
            setLiveBlocked(true)
        }
    }

    func setLiveBlocked(_ value: Bool) {
        Task { @MainActor in
            let outcome = await live.setBlocked(value)
            liveOutcome(outcome,
                        done: value ? CheinCopy(zh: "已拉黑", en: "Blocked") : CheinCopy(zh: "已解除拉黑", en: "Unblocked"),
                        failed: value ? CheinCopy(zh: "没有拉黑", en: "Couldn't block") : CheinCopy(zh: "没有解除拉黑", en: "Couldn't unblock"))
        }
    }

    /// The approved reasons; the chosen one is sent. `messageID` nil (from 更多): the latest message the other person sent.
    func reportLive(messageID: Int?) {
        Task { @MainActor in
            // Opened from a menu row: the reasons come once that menu has left the screen, in a menu of their own (QA-386).
            await CheinSystemPopupGate.closed()
            reportReasons { reason in
                Task { @MainActor in
                    let outcome = await live.report(messageID: messageID, reason: reason.zh)
                    liveOutcome(outcome, done: Self.reportDone, failed: CheinCopy(zh: "举报没有提交", en: "The report wasn't submitted"))
                }
            }
        }
    }

    func hideLive() {
        session.ask(CheinCopy(zh: "隐藏这个会话？", en: "Hide this chat?"), message: CheinCopy(zh: "有新消息时会重新出现在消息列表。", en: "It will reappear in your message list when there's a new message."), confirm: CheinCopy(zh: "隐藏", en: "Hide")) {
            Task { @MainActor in
                let outcome = await live.hide()
                // LATE L06-1: the answer can come after the player left this chat and opened another one; only the
                // chat that was hidden closes, never the one on screen now.
                if outcome == .done && live.onScreen { session.back() }
                liveOutcome(outcome, done: CheinCopy(zh: "已隐藏会话", en: "Chat hidden"), failed: CheinCopy(zh: "没有隐藏", en: "Couldn't hide"))
            }
        }
    }

    // MARK: - Review log (12-26)

    /// _shared.js `reviewLog`: what the card said when it was sent, then 当前审核记录 as the server reads it now.
    @ViewBuilder
    var liveReviewSheet: some View {
        if let review = live.review {
            L06Label(review.title, style: .body, weight: .semibold)
            ForEach(Array(review.lines.enumerated()), id: \.offset) { _, line in
                L06Label(line, style: .footnote, color: CheinColor.textSecondary)
            }
            L06Label(CheinCopy(zh: "当前审核记录", en: "Current review record"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.top, CheinRadius.s)
                .accessibilityAddTraits(.isHeader)
            liveReviewDetail(review.phase)
        }
    }

    @ViewBuilder
    func liveReviewDetail(_ phase: U3ChatLiveStore.Review.Phase) -> some View {
        switch phase {
        case .loading:
            HStack(spacing: CheinRadius.xs) {
                ProgressView().tint(CheinColor.textSecondary)
                L06Label(CheinCopy(zh: "正在读取当前审核记录…", en: "Reading the current review record…"), style: .footnote, color: CheinColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
        case .failed(let reason, let retry):
            L06Banner(text: CheinCopy(zh: "审核记录没有加载", en: "Couldn't load the review record"))
            L06Label(Self.reviewFailureLine(reason, retry: retry), style: .footnote, color: CheinColor.destructive)
            if retry {
                CheinButton(CheinCopy(zh: "重试", en: "Retry").text(lang)) { live.retryReview(chinese: lang == .zh) }
            }
        case .ready(let log):
            if let status = log.status {
                L06Label(CheinCopy(zh: "当前审核状态：\(status)", en: "Current status: \(status)"), style: .footnote)
            }
            ForEach(Array(log.steps.enumerated()), id: \.offset) { _, step in
                L06Label(Self.reviewStepLine(step), style: .footnote, color: CheinColor.textSecondary)
            }
            if log.status == nil && log.steps.isEmpty {
                L06Label(CheinCopy(zh: "暂无审核记录", en: "No review record yet"), style: .footnote, color: CheinColor.textSecondary)
            }
        }
    }

    /// The server's sentence on the Chinese page when a player may read it; else our own line.
    nonisolated static func reviewFailureLine(_ reason: String?, retry: Bool) -> CheinCopy {
        let own: CheinCopy = retry
            ? CheinCopy(zh: "网络异常，审核记录没有加载", en: "Check your connection and try again.")
            : CheinCopy(zh: "审核记录暂时无法读取", en: "This record can't be read.")
        guard let sentence = CheinSafety.serverSentence(reason) else { return own }
        return CheinCopy(zh: sentence, en: own.en)
    }

    nonisolated static func reviewStepLine(_ step: U3ChatLiveReviewLog.Step) -> CheinCopy {
        let reason: String = step.reason.map { (text: String) -> String in "：" + text } ?? ""
        let reasonEn: String = step.reason.map { (text: String) -> String in ": " + text } ?? ""
        return CheinCopy(zh: step.time + " " + step.label + reason, en: step.time + " " + step.label + reasonEn)
    }

    // MARK: - Message requests (12-26)

    /// 接受 or 删除 (拒绝) the message request of this chat. Only the server's code 200 says done; a refusal keeps its
    /// sentence on the Chinese page; no answer is not confirmed and the bar stays as the re-read shows it.
    func decideLiveRequest(accept: Bool) {
        live.decideRequest(accept: accept) { answer in
            switch answer {
            case .done:
                if accept {
                    session.toast("已接受，现在可以聊天了", "Accepted. You can chat now", haptic: .success)
                } else {
                    // The server hides a declined request from this person's list (MP: back to the list).
                    if live.onScreen { session.back() }
                    session.toast("已删除请求", "Request deleted")
                }
            case .refused(let reason, _):
                let own: CheinCopy = accept ? CheinCopy(zh: "没有接受，请重试", en: "Couldn't accept. Try again.")
                    : CheinCopy(zh: "没有删除，请重试", en: "Couldn't delete it. Try again.")
                let line: CheinCopy = CheinSafety.serverSentence(reason).map { CheinCopy(zh: $0, en: own.en) } ?? own
                session.toast(line, haptic: .error)
            case .notConfirmed:
                session.toast("还没收到答复，稍后再看", "No answer yet. Check again later.", haptic: .warning)
            case .signedOut:
                session.toast("请先登录", "Sign in first", haptic: .warning)
            case .unavailable:
                break
            }
        }
    }

    /// A success line only after the server answered.
    func liveOutcome(_ outcome: U3ChatLiveOutcome, done: CheinCopy, failed: CheinCopy) {
        switch outcome {
        case .done: session.toast(done, haptic: .success)
        case .notConfirmed: session.toast("还没收到答复，稍后再看", "No answer yet. Check again later.", haptic: .warning)
        case .notApplied, .failed: session.toast(CheinCopy(zh: failed.zh + "，请重试", en: failed.en + ". Try again."), haptic: .error)
        case .unavailable: session.toast("暂时不能这样操作", "This isn't available right now", haptic: .warning)
        }
    }
}

/// Opens a real conversation. The list says what kind it is; from elsewhere the conversation is read first.
@MainActor
struct U3ChatLiveEntry: View {
    @EnvironmentObject private var session: L06Session
    let conversationID: Int
    let route: L06Route
    @State private var kind: U3ChatLiveKind?
    @State private var failed = false

    init(conversationID: Int, route: L06Route) {
        self.conversationID = conversationID
        self.route = route
        _kind = State(initialValue: U3ChatLiveKind(param: route.params["kind"]))
    }

    var body: some View {
        if let kind {
            L06ChatView(kind: kind == .group || kind == .team ? .room : .direct, route: route, liveKind: kind)
        } else {
            VStack(spacing: 0) {
                HStack {
                    L06Back { session.back() }
                    Spacer()
                }
                .frame(minHeight: CheinHit.minimum)
                if failed {
                    // Without its kind the chat has no look yet: a group must not open as bubbles.
                    L06ChatView.loadError { Task { await readKind() } }
                        .frame(maxHeight: .infinity)
                } else {
                    L06ChatSkeleton()
                        .frame(maxHeight: .infinity)
                }
            }
            .background(CheinAmbientGround().ignoresSafeArea())
            .cheinHidesDockWhileVisible()
            .task { await readKind() }
        }
    }

    private func readKind() async {
        failed = false
        kind = await U3ChatLive.data?.conversation(id: conversationID)?.kind
        failed = kind == nil
    }
}

/// 选择路线 with real themes: the approved sheet's search and rows. A tap sends.
struct L06ChatLiveRoutes: View {
    @Environment(\.cheinLang) private var lang
    let load: @MainActor (_ keyword: String, _ page: Int) async -> U3ChatLiveRoutePage?
    let choose: (U3ChatLiveRoute) -> Void

    @State private var query = ""
    @State private var rows: [U3ChatLiveRoute] = []
    @State private var nextPage = 1
    @State private var hasMore = false
    @State private var loading = true
    @State private var failed = false

    private var keyword: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L06Search(prompt: CheinCopy(zh: "搜索路线", en: "Search routes"), text: $query)
            if failed {
                L06ChatStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "路线加载失败", en: "Couldn't load routes"), detail: L06StateCopy.network,
                                actionTitle: CheinCopy(zh: "重试", en: "Retry")) { Task { await read(reset: true) } }
            } else if rows.isEmpty, loading {
                ProgressView().tint(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载路线", en: "Loading routes").text(lang)))
            } else if rows.isEmpty {
                L06ChatStateBox(icon: "magnifyingglass", title: CheinCopy(zh: "没有找到路线", en: "No routes found"), detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
            } else {
                list
            }
        }
        .task(id: keyword) {
            // A short pause while typing, then one read from the first page.
            if !keyword.isEmpty { try? await Task.sleep(for: .milliseconds(350)) }
            guard !Task.isCancelled else { return }
            await read(reset: true)
        }
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                Button { choose(row) } label: {
                    HStack(spacing: CheinRadius.s) {
                        CheinRemotePicture(url: row.cover, fill: CheinPaper.card, ink: CheinPaper.ink2)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            L06Label(CheinCopy(zh: row.title, en: row.title), style: .subhead, weight: .semibold)
                            if !row.detail.isEmpty {
                                L06Label(CheinCopy(zh: row.detail, en: row.detail), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L06PressStyle())
            }
            if hasMore {
                Button { Task { await read(reset: false) } } label: {
                    HStack(spacing: CheinRadius.xs) {
                        if loading { ProgressView().controlSize(.small) }
                        L06Label(CheinCopy(zh: "加载更多", en: "Load more"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(loading)
            }
        }
    }

    private func read(reset: Bool) async {
        let asked = keyword
        let page = reset ? 1 : nextPage
        loading = true
        failed = false
        if reset { rows = [] }
        let answer = await load(asked, page)
        // A newer search replaced this one.
        guard !Task.isCancelled, asked == keyword else { return }
        loading = false
        guard let answer else {
            // The rows already on screen stay; 加载更多 can be tapped again.
            failed = rows.isEmpty
            return
        }
        let known = Set(rows.map(\.topicID))
        rows += answer.routes.filter { $0.topicID > 0 && !known.contains($0.topicID) }
        hasMore = answer.hasMore
        nextPage = page + 1
    }
}

/// 发送位置 with the system's place search (MapKit `MKLocalSearch`): the approved sheet's search field and rows. No
/// location permission is asked for and no position is read; a tap chooses one place, the sheet closes and that one
/// place is sent. The points are what MapKit answers: GCJ-02 in mainland China, the same as WGS-84 elsewhere.
struct L06ChatLivePlaces: View {
    @Environment(\.cheinLang) private var lang
    let choose: (U3ChatLivePlace) -> Void

    @State private var query = ""
    @State private var rows: [U3ChatLivePlace] = []
    @State private var searching = false
    @State private var failed = false
    @State private var attempt = 0
    @State private var chosen = false

    private var keyword: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L06Search(prompt: CheinCopy(zh: "搜索地点", en: "Search places"), text: $query)
            if keyword.isEmpty {
                L06ChatStateBox(icon: "mappin.and.ellipse", title: CheinCopy(zh: "搜索地点", en: "Search for a place"),
                                detail: CheinCopy(zh: "输入地点名称或地址", en: "Enter a place name or address"))
            } else if failed {
                L06ChatStateBox(icon: "exclamationmark.triangle", title: CheinCopy(zh: "地点搜索失败", en: "Couldn't search places"),
                                detail: L06StateCopy.network, actionTitle: CheinCopy(zh: "重试", en: "Retry")) { attempt += 1 }
            } else if rows.isEmpty, searching {
                ProgressView().tint(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在搜索地点", en: "Searching places").text(lang)))
            } else if rows.isEmpty {
                L06ChatStateBox(icon: "magnifyingglass", title: CheinCopy(zh: "没有找到地点", en: "No places found"),
                                detail: CheinCopy(zh: "换个关键词试试", en: "Try another keyword"))
            } else {
                list
            }
        }
        .task(id: "\(attempt)|\(keyword)") {
            let asked: String = keyword
            guard !asked.isEmpty else {
                rows = []
                searching = false
                failed = false
                return
            }
            // A short pause while typing, then one search.
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            await search(asked)
        }
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Button { pick(row) } label: {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.accent)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.accent.opacity(0.18), in: CheinRadius.continuous(CheinRadius.s))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            L06Label(CheinCopy(zh: row.name, en: row.name), style: .subhead, weight: .semibold)
                            if !row.address.isEmpty {
                                L06Label(CheinCopy(zh: row.address, en: row.address), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L06PressStyle())
                .disabled(chosen)
            }
        }
    }

    /// One place per sheet: a second tap while it closes sends nothing.
    private func pick(_ row: U3ChatLivePlace) {
        guard !chosen else { return }
        chosen = true
        choose(row)
    }

    private func search(_ asked: String) async {
        searching = true
        failed = false
        rows = []
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = asked
        request.resultTypes = [.pointOfInterest, .address]
        var found: [U3ChatLivePlace]? = nil
        do {
            let response: MKLocalSearch.Response = try await MKLocalSearch(request: request).start()
            found = response.mapItems.compactMap { (item: MKMapItem) -> U3ChatLivePlace? in Self.place(item) }
        } catch let error as MKError where error.code == .placemarkNotFound {
            found = []
        } catch {
            found = nil
        }
        // A newer search replaced this one.
        guard !Task.isCancelled, asked == keyword else { return }
        searching = false
        if let found { rows = found } else { failed = true }
    }

    /// A result as the chat sends it: the place's name (else its address), its one-line address and its point.
    static func place(_ item: MKMapItem) -> U3ChatLivePlace? {
        let coordinate: CLLocationCoordinate2D = item.placemark.coordinate
        guard let point = U3ChatLivePoint(latitude: coordinate.latitude, longitude: coordinate.longitude) else { return nil }
        let address: String = oneLine(item.placemark.title ?? "", limit: 150)
        let named: String = oneLine(item.name ?? "", limit: 60)
        let name: String = named.isEmpty ? String(address.prefix(60)) : named
        guard !name.isEmpty else { return nil }
        return U3ChatLivePlace(name: name, address: address == name ? "" : address, point: point)
    }

    /// No line breaks or control characters (the server and the engine refuse them), at most `limit` characters.
    static func oneLine(_ text: String, limit: Int) -> String {
        let scalars = text.unicodeScalars.map { (scalar: Unicode.Scalar) -> Character in scalar.value < 32 ? " " : Character(scalar) }
        let joined: String = String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
        return String(joined.prefix(limit))
    }
}
