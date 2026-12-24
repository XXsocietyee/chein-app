import CheinDesign
import CheinRoute
import SwiftUI

// u3 · 12-22: the top right of a loaded live event, as approved (proto ticketing-a/zzz-r2-1219f.js `ad.nav`).
// `official-detail` has the share button; `activity-detail` has ⋯ with 举报活动 (destructive, on top as the system and
// the approved picture show it), 分享活动, 复制活动链接 and 查看主题路线. The menu stands at ⋯; the report reasons, the share
// sheet and the toasts belong to the page.

enum L11SendToChat {
    /// The event's own public link, the form the app and the mini-program open; nil without a share base.
    static func link(id: String, official: Bool) -> String? {
        guard let id = L11LiveIDs.valid(id) else { return nil }
        return CheinShareLink.link((official ? "pages/activity/official-detail/index?id=" : "pages/activity/detail/index?id=") + id)
    }

    static func request(_ activity: L11LiveActivity) -> CheinSendToChatRequest? {
        make(id: activity.id, title: activity.name, line: [activity.dateText, activity.place], cover: activity.coverURL, official: false)
    }

    static func request(_ event: L11LiveOfficialEvent) -> CheinSendToChatRequest? {
        make(id: event.id, title: event.title, line: [event.dateText, event.city], cover: event.coverURL, official: true)
    }

    private static func make(id: String, title: String, line: [String?], cover: String?, official: Bool) -> CheinSendToChatRequest? {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let id = L11LiveIDs.valid(id), !name.isEmpty else { return nil }
        let text = line.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: " · ")
        return CheinSendToChatRequest(kind: .event, id: id, title: name, line: text,
                                      picture: L11LiveCover.remote(cover)?.absoluteString, link: link(id: id, official: official))
    }
}

/// What is open over the event page.
enum L11LiveTool: Equatable { case menu, share, report }

/// One row of the ⋯ menu.
enum L11LiveMenuRow: Equatable { case share, copyLink, topic, report }

enum L11LiveMenu {
    /// The rows as they stand on screen (`cheinActions` puts the destructive row on top, as the approved picture does);
    /// a row without what it needs is left out.
    static func rows(hasLink: Bool, hasTopic: Bool, canReport: Bool) -> [L11LiveMenuRow] {
        var rows: [L11LiveMenuRow] = canReport ? [.report] : []
        rows.append(.share)
        if hasLink { rows.append(.copyLink) }
        if hasTopic { rows.append(.topic) }
        return rows
    }

    /// Closing one step never closes the step its own button just opened.
    static func shown(_ step: L11LiveTool, in tool: Binding<L11LiveTool?>) -> Binding<Bool> {
        Binding(get: { tool.wrappedValue == step }, set: { if !$0, tool.wrappedValue == step { tool.wrappedValue = nil } })
    }

    /// The step a menu row opens once the menu has left the screen: only while the page is still there and nothing else
    /// was opened meanwhile; otherwise what is open stays.
    static func afterMenu(_ step: L11LiveTool, current: L11LiveTool?, mounted: Bool) -> L11LiveTool? {
        mounted && current == nil ? step : current
    }
}

/// 举报活动: a report needs an account, and the chosen reason is sent once, by the event's server id.
@MainActor
enum L11LiveReport {
    /// What 举报活动 opens: the reasons, or nil when the viewer has to sign in first.
    static func step(_ safety: (any CheinSafetyData)?) -> L11LiveTool? {
        if let safety, !safety.isSignedIn { return nil }
        return .report
    }

    /// Without a server id or a provider nothing can be sent: that is a failure the page says, never a silent stop.
    static func send(_ reason: CheinCopy, id: String?, safety: (any CheinSafetyData)?) async -> CheinSafetyResult {
        guard let number = id.flatMap({ Int($0) }), number > 0, let safety else { return .failed(message: nil) }
        return await safety.report(.activity(id: number), reason: reason.zh, note: "")
    }
}

/// The page's open step, handed from `L11LiveTools` down to the sample page's own ⋯ (`ActivityDetailView.tools`).
struct L11LiveMenuContext {
    let tool: Binding<L11LiveTool?>
}

private enum L11LiveMenuKey: EnvironmentKey {
    static let defaultValue: L11LiveMenuContext? = nil
}

extension EnvironmentValues {
    var l11LiveMenu: L11LiveMenuContext? {
        get { self[L11LiveMenuKey.self] }
        set { self[L11LiveMenuKey.self] = newValue }
    }
}

struct L11LiveToolButton: View {
    let official: Bool
    @Binding var tool: L11LiveTool?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if official {
            L11GlassIcon(systemImage: "square.and.arrow.up", label: L11TextPair.text(lang, zh: "分享", en: "Share")) { tool = .share }
        } else {
            // The menu is the page's host (`L11LiveTools.menuHost`); the mark opens it at this ⋯.
            L11GlassIcon(systemImage: "ellipsis", label: L11TextPair.text(lang, zh: "更多", en: "More")) { tool = .menu }
                .cheinMenuSource()
        }
    }
}

struct L11LiveTools: ViewModifier {
    let request: CheinSendToChatRequest?
    @Binding var tool: L11LiveTool?
    var canReport = CheinSafety.data != nil
    /// Opens the event's theme (`topic-detail`); nil when the event has none.
    var topic: (() -> Void)?
    /// Opens sign-in: a guest reports after signing in, as on a post (`L01PostFeed.startReport`).
    var signIn: (() -> Void)?
    @Environment(\.cheinLang) private var lang
    @State private var toasts: [CheinToast] = []
    @State private var mounted = false

    func body(content: Content) -> some View {
        content
            .environment(\.l11LiveMenu, L11LiveMenuContext(tool: $tool))
            .overlay(alignment: .topTrailing) { menuHost }
            .overlay(alignment: .bottom) { reasonsHost }
            .cheinShareSheet(isPresented: shown(.share)) { sheet }
            .overlay(alignment: .top) { CheinToastStack(toasts: $toasts) }
            .onAppear { mounted = true }
            .onDisappear { mounted = false }
    }

    /// QA-390: the ⋯ menu is the kit host on the page, not a menu on the bar button: the bar's own hosting view and the
    /// page's share sheet were not lined up, and the sheet was dropped. Opened by a tap, it stands at the ⋯
    /// (`cheinMenuSource()`); closing it clears only the menu's step.
    @ViewBuilder private var menuHost: some View {
        if tool == .menu {
            CheinActionsHost(actions: menu, onClose: closeMenu)
        }
    }

    private func closeMenu() {
        if tool == .menu { tool = nil }
    }

    /// 分享活动: the menu's step is cleared now, and the share sheet opens once the menu has left the screen (the kit's
    /// gate: a sheet presented while it is still closing is dropped).
    private func shareAfterMenu() { openAfterMenu(.share) }

    /// Always waits, also when no closing menu is seen yet: a row can run in the moment between the tap and the
    /// system's closing, where the host's own check (`openWhenClear`) finds nothing to wait for (QA-390 on 28).
    private func openAfterMenu(_ step: L11LiveTool) {
        tool = nil
        Task { @MainActor in
            await CheinSystemPopupGate.closed()
            tool = L11LiveMenu.afterMenu(step, current: tool, mounted: mounted)
        }
    }

    /// Closing one step never closes the step its own button just opened.
    private func shown(_ step: L11LiveTool) -> Binding<Bool> {
        L11LiveMenu.shown(step, in: $tool)
    }

    /// QA-390: 举报活动 is chosen while the ⋯ menu is still closing, and the system drops a menu that is presented in that
    /// moment. The step is set once the menu has left the screen (`openAfterMenu`); the reasons open at the bottom of
    /// the page. Closing it without a reason clears the step; a chosen reason clears it itself.
    @ViewBuilder private var reasonsHost: some View {
        if tool == .report {
            CheinActionsHost(t("举报活动", "Report event"), actions: reasons, placement: .bottomEdge, onClose: closeReasons)
        }
    }

    private func closeReasons() {
        if tool == .report { tool = nil }
    }

    @ViewBuilder private var sheet: some View {
        if let request {
            CheinShareSheet(name: request.title, text: Self.shareText(request, lang: lang), link: request.link, friend: request,
                            onCopied: {
                                tool = nil
                                say(CheinShareTargets.copied.text(lang), .info)
                            },
                            close: { tool = nil })
        }
    }

    static func shareText(_ request: CheinSendToChatRequest, lang: CheinLang) -> String {
        let name = "\(lang == .en ? "Chein" : "城瘾") · \(request.title)"
        return request.line.isEmpty ? name : "\(name)\n\(request.line)"
    }

    /// In the order on screen (`L11LiveMenu.rows`): 举报活动, the destructive row, first.
    private var menu: [CheinPopupAction] {
        let link = request?.link
        let rows = L11LiveMenu.rows(hasLink: link != nil, hasTopic: topic != nil, canReport: canReport)
        return rows.map { row in
            switch row {
            case .share:
                return CheinPopupAction(t("分享活动", "Share event")) { shareAfterMenu() }
            case .copyLink:
                return CheinPopupAction(t("复制活动链接", "Copy event link")) {
                    tool = nil
                    if let link { CheinShareTargets.copy(link) }
                    say(CheinShareTargets.copied.text(lang), .info)
                }
            case .topic:
                return CheinPopupAction(t("查看主题路线", "View theme route")) {
                    tool = nil
                    topic?()
                }
            case .report:
                return CheinPopupAction(t("举报活动", "Report event"), role: .destructive) { askReport() }
            }
        }
    }

    private func askReport() {
        let step = L11LiveReport.step(CheinSafety.data)
        if step == nil, let signIn {
            tool = nil
            signIn()
        } else {
            openAfterMenu(.report)
        }
    }

    /// The approved reasons of a theme report.
    static let reportReasons: [CheinCopy] = [
        CheinCopy(zh: "内容不实或夸大", en: "Misleading or exaggerated"),
        CheinCopy(zh: "涉及违法违规", en: "Illegal"),
        CheinCopy(zh: "侵犯他人权益", en: "Harms someone else's rights")
    ]

    private var reasons: [CheinPopupAction] {
        Self.reportReasons.map { reason in
            CheinPopupAction(reason.text(lang)) {
                tool = nil
                report(reason)
            }
        }
    }

    private func report(_ reason: CheinCopy) {
        let id = request?.id
        Task { @MainActor in
            let result = await L11LiveReport.send(reason, id: id, safety: CheinSafety.data)
            if result == .done { return say(t("举报已提交", "Report submitted"), .success) }
            let text = CheinSafety.failureText(result)
            say(t(text.zh, text.en), .error)
        }
    }

    private func say(_ text: String, _ kind: CheinToast.Kind) {
        toasts.append(CheinToast(title: text, kind: kind))
    }

    private func t(_ zh: String, _ en: String) -> String { L11TextPair.text(lang, zh: zh, en: en) }
}

#if DEBUG
/// CheinHost pictures only: `share` and `menu` open over the approved event page, with what a live event would hand on.
/// The menu stands at the sample page's own ⋯ (`ActivityDetailView.tools`), which reads `l11LiveMenu`.
struct L11ShareSample: ViewModifier {
    static let states = ["share", "menu", "report"]

    let official: Bool
    let state: String
    @State private var tool: L11LiveTool?

    func body(content: Content) -> some View {
        content
            .modifier(L11LiveTools(request: request, tool: $tool, canReport: true, topic: {}))
            .cheinOpensForPicture { tool = Self.tool(state) }
    }

    /// `menu` opens ⋯ at the sample page's button, `report` the report reasons, anything else the share sheet.
    static func tool(_ state: String) -> L11LiveTool {
        switch state {
        case "menu": return .menu
        case "report": return .report
        default: return .share
        }
    }

    private var request: CheinSendToChatRequest {
        official ? .picture(.event, title: "外滩夜行档案", line: "12.01 — 12.31 · 上海")
            : .picture(.event, title: "外滩夜行", line: "12月12日 周六 19:30 · 外滩源")
    }
}
#endif
