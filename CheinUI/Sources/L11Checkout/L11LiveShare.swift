import CheinDesign
import CheinRoute
import SwiftUI

// u3 · 12-22: the top right of a loaded live event, as approved. `official-detail` has the share button; `activity-detail`
// has ⋯ with 举报活动, 分享活动 and 复制活动链接. The sheet is the shared `CheinShareSheet`.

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

struct L11LiveToolButton: View {
    let official: Bool
    @Binding var tool: L11LiveTool?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if official {
            L11GlassIcon(systemImage: "square.and.arrow.up", label: L11TextPair.text(lang, zh: "分享", en: "Share")) { tool = .share }
        } else {
            L11GlassIcon(systemImage: "ellipsis", label: L11TextPair.text(lang, zh: "更多", en: "More")) { tool = .menu }
        }
    }
}

struct L11LiveTools: ViewModifier {
    let request: CheinSendToChatRequest?
    @Binding var tool: L11LiveTool?
    var canReport = CheinSafety.data != nil
    @Environment(\.cheinLang) private var lang
    @State private var toasts: [CheinToast] = []

    func body(content: Content) -> some View {
        content
            .cheinActions(isPresented: shown(.menu), actions: menu)
            .cheinActions(t("举报活动", "Report event"), isPresented: shown(.report), actions: reasons)
            .cheinShareSheet(isPresented: shown(.share)) { sheet }
            .overlay(alignment: .top) { CheinToastStack(toasts: $toasts) }
    }

    /// Closing one step never closes the step its own button just opened.
    private func shown(_ step: L11LiveTool) -> Binding<Bool> {
        Binding(get: { tool == step }, set: { if !$0, tool == step { tool = nil } })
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

    private var menu: [CheinPopupAction] {
        var items: [CheinPopupAction] = []
        if canReport {
            items.append(CheinPopupAction(t("举报活动", "Report event"), role: .destructive) { tool = .report })
        }
        items.append(CheinPopupAction(t("分享活动", "Share event")) { tool = .share })
        if let link = request?.link {
            items.append(CheinPopupAction(t("复制活动链接", "Copy event link")) {
                CheinShareTargets.copy(link)
                say(CheinShareTargets.copied.text(lang), .info)
            })
        }
        return items
    }

    /// The approved reasons of a theme report.
    private static let reportReasons: [CheinCopy] = [
        CheinCopy(zh: "内容不实或夸大", en: "Misleading or exaggerated"),
        CheinCopy(zh: "涉及违法违规", en: "Illegal"),
        CheinCopy(zh: "侵犯他人权益", en: "Harms someone else's rights")
    ]

    private var reasons: [CheinPopupAction] {
        Self.reportReasons.map { reason in
            CheinPopupAction(reason.text(lang)) { report(reason.zh) }
        }
    }

    private func report(_ reason: String) {
        guard let id = request.flatMap({ Int($0.id) }), let safety = CheinSafety.data else { return }
        Task { @MainActor in
            let result = await safety.report(.activity(id: id), reason: reason, note: "")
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
struct L11ShareSample: ViewModifier {
    static let states = ["share", "menu"]

    let official: Bool
    let state: String
    @State private var tool: L11LiveTool?

    func body(content: Content) -> some View {
        content
            .modifier(L11LiveTools(request: request, tool: $tool, canReport: true))
            .cheinOpensForPicture { tool = state == "menu" ? .menu : .share }
    }

    private var request: CheinSendToChatRequest {
        official ? .picture(.event, title: "外滩夜行档案", line: "12.01 — 12.31 · 上海")
            : .picture(.event, title: "外滩夜行", line: "12月12日 周六 19:30 · 外滩源")
    }
}
#endif
