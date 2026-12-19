import CheinRoute
import SwiftUI

/// P07: chein:// and Universal Links in the native UI. Intake still records `pendingDeepLink` / `nativeEntry`; this
/// root reads them. A content link opens its native page (topic → topic-detail); every other entry opens the entry
/// landing sheet, which keeps its own sign-in and confirmation gating. A link grants nothing here.
@MainActor struct NativeSessionLinkIntake: ViewModifier {
    @ObservedObject var session: AppSession
    @Binding var open: CheinOpenRequest?
    @State private var landing: NativeEntryPresentation?

    func body(content: Content) -> some View {
        content
            .onOpenURL { url in
                // "Open in 城瘾" for a .usdz / .glb / .reality: held for the 显形 station's 3D model row.
                if TemplateScanIncomingModel.shared.receive(url) { return }
                takeShareLink(url, source: "url") {
                    session.receiveNativeURL(url)
                    takeEntry()
                }
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let url = activity.webpageURL else {
                    session.receiveUniversalLink(activity)
                    takeEntry()
                    return
                }
                takeShareLink(url, source: "universal_link") {
                    session.receiveUniversalLink(activity)
                    takeEntry()
                }
            }
            .task(id: session.account?.id) { await ShareLinkRuntime.shared.refresh(session) }
            .onChange(of: session.pendingDeepLink, initial: true) { _, link in
                if link != nil { takeDeepLink() }
            }
            .modifier(DebugOpenURLLaunchArgument(session: session, then: takeEntry, receive: { url in
                takeShareLink(url, source: "url") {
                    session.receiveNativeURL(url)
                    takeEntry()
                }
            }))
            .cySheet(item: Binding<NativeEntryPresentation?>(
                get: { landing },
                set: { next in
                    if next == nil, let owned = landing, session.nativeEntry?.id == owned.id { session.dismissNativeEntry() }
                    landing = next
                }
            )) { entry in
                NativeEntryLandingView(entry: entry, session: session, goHome: {
                    landing = nil
                    open = CheinOpenRequest(page: "home")
                })
                .onChange(of: session.nativeEntry?.id) { _, id in
                    if id != entry.id { landing = nil }
                }
                .cySheet(detents: [.large])
            }
    }

    /// A short share link (`/t/12`) on a configured share host opens its page; anything else, or a link whose flags
    /// are off, goes to `fallback` (the existing intake). A cold-launch link waits for the first flag read.
    private func takeShareLink(_ url: URL, source: String, fallback: @escaping @MainActor () -> Void) {
        let runtime = ShareLinkRuntime.shared
        guard runtime.isShareLinkShape(url) else { fallback(); return }
        Task { @MainActor in
            if !runtime.loaded { await runtime.refresh(session) }
            switch await runtime.intake(url, source: source) {
            case .open(let request)?:
                if session.nativeEntry != nil { session.dismissNativeEntry() }
                landing = nil
                open = request
            case .entry(let intent)?:
                session.receiveNativeIntent(intent)
                takeEntry()
            case nil:
                fallback()
            }
        }
    }

    private func takeDeepLink() {
        guard let link = session.consumeDeepLink() else { return }
        if let request = NativeSessionLinkPage.request(link) {
            open = request
        } else if let intake = link.journeyIntake {
            session.openJourneyLanding(intake)
            takeEntry()
        }
    }

    private func takeEntry() {
        guard let entry = session.nativeEntry else { return }
        if case .content(let target) = entry.intent, let request = NativeSessionLinkPage.request(target) {
            session.dismissNativeEntry()
            landing = nil
            open = request
        } else {
            landing = entry
        }
    }
}

enum NativeSessionLinkPage {
    static func request(_ link: CheinDeepLink) -> CheinOpenRequest? {
        switch link {
        case .roamGo: return CheinOpenRequest(page: "roam")
        case .ticket(let id): return CheinOpenRequest(page: "ticket-detail", params: ["id": String(id)])
        case .clubJoin(let id): return CheinOpenRequest(page: "club-detail", params: ["id": String(id)])
        case .referral, .gift, .seat: return nil
        }
    }

    /// Only pages whose root route hands the `id` param to the lane (`CheinLane.screen`); the rest keep the landing.
    static func request(_ target: NativeContentTarget) -> CheinOpenRequest? {
        let page: String
        switch target.kind {
        case .activity: page = "activity-detail"
        case .club: page = "club-detail"
        case .topic: page = "topic-detail"
        case .template, .poi, .post, .roamSession: return nil
        }
        return CheinOpenRequest(page: page, params: ["id": String(target.id)])
    }
}
