import CheinRoute
import SwiftUI
import CheinDesign
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct L06Route: Identifiable {
    let id = UUID()
    let pageID: String
    let state: String
    /// Context the page was opened with (handed to another lane's page as its prototype `params`).
    var params: [String: String] = [:]

    /// Prototype pages read `params.id`; this lane names it by kind (`topic`, `post`, `person`, `channel`, `peer` …).
    var routedParams: [String: String] {
        var out = params
        if out["id"] == nil {
            for key in ["topic", "post", "person", "channel", "club", "clubId", "peer", "activity", "ticket"] {
                if let value = params[key] { out["id"] = value; break }
            }
        }
        return out
    }
}

struct L06Dialog: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let message: CheinCopy?
    let confirm: CheinCopy
    let action: () -> Void
}

struct L06Menu: Identifiable {
    let id = UUID()
    let title: CheinCopy?
    let items: [L06MenuItem]
}

struct L06MenuItem: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let destructive: Bool
    let action: () -> Void

    init(_ zh: String, _ en: String, destructive: Bool = false, action: @escaping () -> Void) {
        title = CheinCopy(zh: zh, en: en)
        self.destructive = destructive
        self.action = action
    }
}

struct L06Undo: Identifiable {
    let id = UUID()
    let message: CheinCopy
    let restore: () -> Void
}

enum L06Nav {
    static func opened(_ id: String) -> CheinCopy {
        switch id {
        case "report": CheinCopy(zh: "已打开举报", en: "Report opened")
        case "report-list": CheinCopy(zh: "已打开我的举报", en: "My reports opened")
        case "login": CheinCopy(zh: "前往登录", en: "Sign in to continue")
        case "notify-settings", "settings": CheinCopy(zh: "已打开消息通知设置", en: "Notification settings opened")
        case "clubs": CheinCopy(zh: "已打开俱乐部", en: "Clubs opened")
        case "channel": CheinCopy(zh: "已回到频道", en: "Back on Channels")
        case "post-feed", "posts": CheinCopy(zh: "已打开帖文", en: "Posts opened")
        case "scan-entry": CheinCopy(zh: "打开扫码", en: "Open scanner")
        case "follow-list": CheinCopy(zh: "已打开关注列表", en: "Follow list opened")
        case "badge-3d": CheinCopy(zh: "已打开徽章", en: "Badge opened")
        case "club-detail": CheinCopy(zh: "已打开俱乐部", en: "Club opened")
        case "club-join-requests": CheinCopy(zh: "已打开入群申请", en: "Join requests opened")
        case "topic-detail": CheinCopy(zh: "已打开主题", en: "Theme opened")
        case "ticket-wallet", "ticket-detail": CheinCopy(zh: "已打开票夹", en: "Tickets opened")
        case "order-list": CheinCopy(zh: "已打开订单", en: "Orders opened")
        case "activity-list": CheinCopy(zh: "已打开活动", en: "Events opened")
        case "merchant-intro": CheinCopy(zh: "已打开商家入驻", en: "Merchant application opened")
        case "roam-map": CheinCopy(zh: "已打开地图", en: "Map opened")
        case "xmas-intro": CheinCopy(zh: "已打开圣诞颂歌", en: "Christmas Carol opened")
        case "appeal": CheinCopy(zh: "已打开申诉", en: "Appeal opened")
        case "me": CheinCopy(zh: "已打开主页", en: "Profile opened")
        case "square": CheinCopy(zh: "已打开帖文", en: "Post opened")
        default: CheinCopy(zh: "已打开", en: "Opened")
        }
    }
}

@MainActor
final class L06Session: ObservableObject {
    @Published var stack: [L06Route]
    @Published var context: [String: String]
    @Published var toastText: String?
    @Published var dialog: L06Dialog?
    @Published var menu: L06Menu?
    @Published var share = false
    @Published var undo: L06Undo?
    @Published var haptic: CheinHaptic = .selection
    @Published var hapticTick = 0
    @Published var drafts: [L06Draft] = [
        L06Draft(id: "d1", text: CheinCopy(zh: "外滩夜行第三站的线索，我觉得在老码头附近……", en: "I think the clue for Bund Night Walk stop 3 is near Old Dock…"), when: CheinCopy(zh: "昨天 22:14", en: "Yesterday 22:14"), pics: 1),
        L06Draft(id: "d2", text: CheinCopy(zh: "胶片计划第二站，光线刚刚好。", en: "Film plan stop 2, the light is just right."), when: CheinCopy(zh: "12月6日", en: "Dec 6"), pics: 0)
    ]

    @Published var clearedRooms: Set<String> = []
    /// System lines channel-create / channel-info append to a room's message flow (prototype `c.msgs.push({ type: 'sysline' })`):
    /// 你创建了群聊，并邀请了… / 你发布了新的置顶公告 / 你把 X 移出了频道 / 你邀请 X 加入了频道.
    @Published var roomLog: [String: [CheinCopy]] = [:]
    /// People a freshly created group invited (CH.draft.picks, else 阿柚).
    var createdPicks: [String] = []
    /// zz-social.js P.report: every 举报… button opens ONE reason sheet ("举报" + what), never the report page.
    @Published var reportWhat: CheinCopy?
    /// Server target of the open report sheet; nil for sample content.
    var reportTarget: CheinReportTarget?
    var lang: CheinLang = .zh

    init(pageID: String, state: String, params: [String: String] = [:]) {
        stack = [L06Route(pageID: pageID, state: state, params: params)]
        context = params
    }

    func text(_ copy: CheinCopy) -> String { copy.text(lang) }

    func report(_ what: CheinCopy = CheinCopy(zh: "内容", en: "content"), target: CheinReportTarget? = nil) {
        menu = nil
        dialog = nil
        reportTarget = target
        bump(.light)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            withAnimation(CheinMotion.sheet) { reportWhat = what }
        }
    }

    func logRoom(_ roomID: String, _ line: CheinCopy) {
        roomLog[roomID, default: []].append(line)
    }

    func bump(_ kind: CheinHaptic) {
        haptic = kind
        hapticTick += 1
    }

    func toast(_ copy: CheinCopy, haptic: CheinHaptic = .success) {
        toastText = text(copy)
        bump(haptic)
    }

    func toast(_ zh: String, _ en: String, haptic: CheinHaptic = .success) {
        toast(CheinCopy(zh: zh, en: en), haptic: haptic)
    }

    func go(_ pageID: String, state: String = "normal", context: [String: String]? = nil, outcome: CheinCopy? = nil, zoom: Bool = false) {
        let id = CheinLink.to(pageID)
        bump(.selection)
        if L06Messages.pages.contains(where: { $0.id == id }) || CheinRoute.canOpen(id) {
            if let context { self.context = context }
            stack.append(L06Route(pageID: id, state: state, params: context ?? [:]))
        } else {
            toast(outcome ?? L06Nav.opened(id), haptic: .selection)
        }
    }

    /// A page under this one: this lane's own stack, or the lane that pushed this one.
    var canGoBack: Bool { stack.count > 1 || CheinRoute.hasExit }

    func back() {
        guard stack.count > 1 else { CheinRoute.exitRoute(); return }
        stack.removeLast()
    }

    func ask(_ title: CheinCopy, message: CheinCopy? = nil, confirm: CheinCopy, action: @escaping () -> Void) {
        dialog = L06Dialog(title: title, message: message, confirm: confirm, action: action)
        bump(.warning)
    }

    func showMenu(_ title: CheinCopy? = nil, items: [L06MenuItem]) {
        menu = L06Menu(title: title, items: items)
        bump(.medium)
    }

    func run(_ item: L06MenuItem) {
        menu = nil
        item.action()
    }

    func offerUndo(_ message: CheinCopy, restore: @escaping () -> Void) {
        undo = L06Undo(message: message, restore: restore)
        bump(.medium)
    }

    func performUndo() {
        let item = undo
        undo = nil
        item?.restore()
        toast("已撤销", "Revoked", haptic: .light)
    }

    func openShare() {
        share = true
        bump(.light)
    }

    func copyLink() {
        guard let link = CheinShareLink.link("share") else { return }
        L06Paste.copy(link)
        toast("已复制链接", "Link copied")
    }

    /// 复制链接 for a menu; nil when no share base is configured.
    var copyLinkItem: L06MenuItem? {
        guard CheinShareLink.isAvailable else { return nil }
        return L06MenuItem("复制链接", "Copy link") { [weak self] in self?.copyLink() }
    }
}

enum L06Paste {
    static func copy(_ value: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = value
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        #endif
    }
}

@MainActor
struct L06Push: Hashable {
    let id: UUID
}

/// A pushed page, read live from the session.
struct L06PushedRoute<Page: View>: View {
    let push: L06Push
    @ObservedObject var session: L06Session
    @ViewBuilder let page: (L06Route) -> Page

    var body: some View {
        if let route = session.stack.first(where: { $0.id == push.id }) { page(route) }
    }
}

/// The lane's back where there is no system back (a stack root that can leave the lane).
struct L06Back: View {
    let action: () -> Void
    @Environment(\.cheinPushedPage) private var pushed

    var body: some View {
        if !pushed { CheinBackButton(action: action) }
    }
}

/// The app's live chat: pushed, it keeps the system bar and back; at the lane root it draws its own back.
struct L06LiveChat: View {
    let chat: AnyView
    let back: () -> Void
    @Environment(\.cheinPushedPage) private var pushed

    var body: some View {
        CheinNavigationRoot { chat }
            .environment(\.cheinLocalBack, pushed ? nil : { @MainActor @Sendable in back() })
    }
}

struct L06Chrome: View {
    @EnvironmentObject private var session: L06Session
    @Environment(\.cheinLang) private var lang

    private var reportShown: Binding<Bool> {
        Binding(get: { session.reportWhat != nil }, set: { if !$0 { session.reportWhat = nil } })
    }

    var body: some View {
        ZStack {
            L06DragSheet(isPresented: reportShown) {
                L06PeopleReportSheet(what: session.reportWhat ?? CheinCopy(zh: "内容", en: "content")) {
                    session.reportWhat = nil
                }
            }
            if session.dialog != nil || session.menu != nil {
                Color.black.opacity(0.72)
                    .ignoresSafeArea()
                    .onTapGesture {
                        session.dialog = nil
                        session.menu = nil
                    }
                    .transition(.opacity)
            }
            if let dialog = session.dialog {
                popCard {
                    L06Label(dialog.title, style: .title3, weight: .bold)
                        .frame(maxWidth: .infinity)
                    if let message = dialog.message {
                        L06Label(message, style: .footnote, color: CheinColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                    CheinButton(dialog.confirm.text(lang), haptic: .success) {
                        let action = dialog.action
                        session.dialog = nil
                        action()
                    }
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) {
                        session.dialog = nil
                    }
                }
                .padding(CheinSpace.side)
                .transition(AnyTransition.scale.combined(with: .opacity))
            }
            if let menu = session.menu {
                popCard {
                    if let title = menu.title {
                        L06Label(title, style: .title3, weight: .bold)
                            .frame(maxWidth: .infinity)
                    }
                    ForEach(menu.items) { item in
                        Button {
                            session.run(item)
                        } label: {
                            L06Label(item.title, style: .body, weight: .semibold, color: item.destructive ? CheinColor.destructive : CheinColor.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                                .background(item.destructive ? CheinColor.surface : CheinColor.secondaryFill, in: Capsule())
                        }
                        .buttonStyle(L06PressStyle())
                    }
                    CheinButton(CheinCopy(zh: "取消", en: "Cancel").text(lang), kind: .secondary, haptic: .selection) {
                        session.menu = nil
                    }
                }
                .padding(CheinSpace.side)
                .transition(AnyTransition.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.pop, value: session.dialog?.id)
        .animation(CheinMotion.pop, value: session.menu?.id)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .overlay(alignment: .bottom) {
            VStack(spacing: CheinSpace.cardGap) {
                if let undo = session.undo {
                    HStack(spacing: CheinSpace.side) {
                        L06Label(undo.message, style: .subhead)
                        Button(action: session.performUndo) {
                            Text(CheinCopy(zh: "撤销", en: "Undo").text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.leading, CheinSpace.side)
                    .padding(.trailing, CheinRadius.xs)
                    .background(CheinColor.surface, in: Capsule())
                }
                if let toast = session.toastText, session.undo == nil {
                    Text(toast)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: Capsule())
                        .onTapGesture { session.toastText = nil }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .overlay {
            if session.share {
                L06SheetSurface(title: CheinCopy(zh: "分享", en: "Share"), onClose: { session.share = false }) {
                    L06ShareSheet()
                }
            }
        }
        .task(id: session.undo?.id) {
            guard let id = session.undo?.id else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            if session.undo?.id == id { session.undo = nil }
        }
        .task(id: session.toastText) {
            guard session.toastText != nil else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            session.toastText = nil
        }
    }

    private func popCard<Inner: View>(@ViewBuilder _ inner: () -> Inner) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            inner()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
    }
}

@MainActor
struct L06ShareSheet: View {
    @EnvironmentObject private var session: L06Session

    private let targets: [(CheinCopy, CheinCopy, String)] = [
        (CheinCopy(zh: "微信好友", en: "WeChat friends"), CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"), "bubble.left"),
        (CheinCopy(zh: "朋友圈", en: "Moments"), CheinCopy(zh: "已分享到朋友圈", en: "Shared to Moments"), "sparkles"),
        (CheinCopy(zh: "复制链接", en: "Copy link"), CheinCopy(zh: "已复制链接", en: "Link copied"), "link"),
        (CheinCopy(zh: "生成海报", en: "Create poster"), CheinCopy(zh: "海报已生成，长按可保存", en: "Poster ready. Press and hold to save."), "photo"),
        (CheinCopy(zh: "保存图片", en: "Save image"), CheinCopy(zh: "已保存到相册", en: "Saved to Photos"), "square.and.arrow.down")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ForEach(Array(targets.enumerated()), id: \.offset) { _, target in
                Button {
                    if target.0.zh == "复制链接" { L06Paste.copy(session.text(CheinCopy(zh: "城瘾", en: "Chein"))) }
                    session.toast(target.1)
                    session.share = false
                } label: {
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: target.2)
                            .font(.chein(.body, weight: .semibold))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .foregroundStyle(CheinColor.textPrimary)
                        L06Label(target.0, style: .body, weight: .semibold)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L06PressStyle())
            }
        }
    }
}
