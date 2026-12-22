import CheinRoute
import Foundation
import L19Games

/// W3-6 chein:// intake. Kept out of `AppSession.swift` (size ratchet). A link grants nothing: a valid one only records
/// the owning tab request in `pendingDeepLink`; destination gating (sign-in, capability, confirmation) stays with the screen.
extension AppSession {
    /// True when `url` is a chein:// URL and was handled here (valid -> pending link, invalid -> unsupported route error).
    func receiveCheinURL(_ url: URL) -> Bool {
        guard CheinDeepLink.isPlayerScheme(url.scheme) else { return false }
        let url = CheinDeepLink.canonicalURL(url)
        if receiveMiniProgramPageURL(url) { return true }
        if let link = CheinDeepLink(url: url) { pendingDeepLink = link; return true }
        // P1-1: `chein://activity/12`, `chein://topic/7`, `chein://club/3` open the content page like the https form.
        if let content = AppUniversalLinkRouter.cheinContent(url) { receiveAppLink(content) } else { receiveNativeIntent(.routeError(.unsupported)) }
        return true
    }

    func consumeDeepLink() -> CheinDeepLink? { defer { pendingDeepLink = nil }; return pendingDeepLink }
}

import SwiftUI

/// DEBUG verification hook: `--debug-open-url <url>` hands one URL to the same `receiveNativeURL` intake as
/// `onOpenURL`, once, after the session has restored, then runs `then` like the root intake does. The app registers
/// `chein` in CFBundleURLTypes (P1-1); this hook stays for simulator checks without Safari. Release builds compile it to nothing.
struct DebugOpenURLLaunchArgument: ViewModifier {
    #if DEBUG
    @MainActor static var consumed = false
    #endif
    let session: AppSession
    var then: @MainActor () -> Void = {}
    /// QA-290: a DEBUG `chein://page/…` URL opens its page here instead of the player intake.
    var openPage: @MainActor (CheinOpenRequest) -> Void = { _ in }
    func body(content: Content) -> some View {
        #if DEBUG
        content.task {
            let arguments = ProcessInfo.processInfo.arguments
            // QA-195: `.task` runs again whenever the shell remounts (sign-out, account switch), which re-opened a stale
            // 活动详情 over 登录城瘾. The launch argument is consumed once per process.
            guard !DebugOpenURLLaunchArgument.consumed,
                  let index = arguments.firstIndex(of: "--debug-open-url"), arguments.indices.contains(index + 1),
                  let url = URL(string: arguments[index + 1]) else { return }
            DebugOpenURLLaunchArgument.consumed = true
            for _ in 0..<60 where !session.restorationFinished { try? await Task.sleep(nanoseconds: 100_000_000) }
            let delay = arguments.firstIndex(of: "--debug-open-url-delay").flatMap { arguments.indices.contains($0 + 1) ? Double(arguments[$0 + 1]) : nil } ?? 0.8
            try? await Task.sleep(nanoseconds: UInt64(max(0, delay) * 1_000_000_000))
            // iOS delivers an https Universal Link as a browsing-web activity, not through onOpenURL.
            if let request = DebugPageEntry.request(url) ?? CheinGameLink.request(for: CheinDeepLink.canonicalURL(url)) {
                openPage(request)
                return
            } else if url.scheme?.lowercased() == "https" {
                let activity = NSUserActivity(activityType: NSUserActivityTypeBrowsingWeb)
                activity.webpageURL = url
                session.receiveUniversalLink(activity)
            } else {
                session.receiveNativeURL(url)
            }
            then()
        }
        #else
        content
        #endif
    }
}

/// QA-290 / QA-270: DEBUG `--open-page <pageId>[?state=..&key=value]` opens any native page id once at launch, after
/// the session has restored (same timing as `--debug-open-url`; `--open-page-delay <seconds>` overrides the 0.8 s wait).
/// Release builds compile it to nothing. See handoff/QA-DEBUG-ENTRIES.md.
struct DebugOpenPageLaunchArgument: ViewModifier {
    #if DEBUG
    @MainActor static var consumed = false
    #endif
    let session: AppSession
    var openPage: @MainActor (CheinOpenRequest) -> Void
    func body(content: Content) -> some View {
        #if DEBUG
        content.task {
            let arguments = ProcessInfo.processInfo.arguments
            guard !DebugOpenPageLaunchArgument.consumed, let link = CheinDebugPageLink.fromLaunchArguments(arguments) else { return }
            DebugOpenPageLaunchArgument.consumed = true
            for _ in 0..<60 where !session.restorationFinished { try? await Task.sleep(nanoseconds: 100_000_000) }
            let delay = arguments.firstIndex(of: "--open-page-delay").flatMap { arguments.indices.contains($0 + 1) ? Double(arguments[$0 + 1]) : nil } ?? 0.8
            try? await Task.sleep(nanoseconds: UInt64(max(0, delay) * 1_000_000_000))
            openPage(DebugPageEntry.request(link))
        }
        #else
        content
        #endif
    }
}

#if DEBUG
/// DEBUG page entries (QA-290): `chein://page/<pageId>` and, in the fixture world, `chein://ticket/<fixture id>`.
@MainActor enum DebugPageEntry {
    static func request(_ link: CheinDebugPageLink) -> CheinOpenRequest {
        CheinOpenRequest(page: link.page, params: link.params)
    }

    static func request(_ url: URL) -> CheinOpenRequest? {
        if let link = CheinDebugPageLink(url: url) { return request(link) }
        if L19FixtureWorld.active, let link = CheinDebugPageLink(fixtureTicketURL: url) { return request(link) }
        return nil
    }
}
#endif
