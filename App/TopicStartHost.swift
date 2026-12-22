import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Starting a self-play route without a form (US) on the topic page of the app. Nil or `.unchanged`: the page as it was.
@MainActor struct TopicStartHost {
    let offer: @MainActor (TopicDetail) -> TopicSelfPlayOffer
    let passIncluded: @MainActor (TopicDetail) -> Bool
    let passHeld: @MainActor () -> Bool
    let start: @MainActor (Int) async -> TopicSelfPlayStartResult
    let startedPage: @MainActor (Int) -> AnyView?
    let signIn: @MainActor () -> Void
    /// Called with every finished route read.
    let read: @MainActor (TopicDetail) -> Void

    static func live(_ session: AppSession) -> TopicStartHost {
        let runtime = SelfPlayStartRuntime.shared(for: session)
        return TopicStartHost(offer: { runtime.offer($0) }, passIncluded: { runtime.showsPassIncluded($0) },
                              passHeld: { runtime.passHeld }, start: { await runtime.start(topicID: $0) },
                              startedPage: { runtime.startedPage(topicID: $0) },
                              signIn: { PlayerJourneySignInBridge.shared.request() },
                              read: { runtime.read($0) })
    }
}

enum TopicStartCopy {
    static func start(_ locale: Locale) -> String { PlayCloseCopy.text("开始", "Start", locale) }
    static func starting(_ locale: Locale) -> String { PlayCloseCopy.text("正在开始", "Starting", locale) }
    static func getPass(_ locale: Locale) -> String { PlayCloseCopy.text("购买通行证", "Get Chein Pass", locale) }
    static func included(_ locale: Locale) -> String { PlayCloseCopy.text("包含在通行证内", "Included in Chein Pass", locale) }
    static func failed(_ locale: Locale) -> String { PlayCloseCopy.text("路线未开始", "Route Not Started", locale) }
    static func retry(_ locale: Locale) -> String { PlayCloseCopy.text("重试", "Try again", locale) }
}

/// What the bottom bar draws instead of the self-play button and its price.
struct TopicBarStart {
    let offer: TopicSelfPlayOffer
    let included: Bool
    let running: Bool
    let failed: Bool
    let action: () -> Void

    var replacesButton: Bool { offer != .unchanged }
    var hasLine: Bool { included || failed }
}

struct TopicBarStartLine: View {
    @Environment(\.locale) private var locale
    let start: TopicBarStart

    var body: some View {
        Text(verbatim: start.failed ? TopicStartCopy.failed(locale) : TopicStartCopy.included(locale))
            .cyText(.meta, weight: .medium)
            .foregroundStyle(start.failed ? CYDS.Tone.text : CYDS.Tone.text2)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier(start.failed ? "topic.start.failed" : "topic.start.included")
    }
}

struct TopicBarStartButton: View {
    @Environment(\.locale) private var locale
    let start: TopicBarStart
    let fillsWidth: Bool

    private var title: String {
        if start.offer == .getPass { return TopicStartCopy.getPass(locale) }
        if start.running { return TopicStartCopy.starting(locale) }
        return start.failed ? TopicStartCopy.retry(locale) : TopicStartCopy.start(locale)
    }

    var body: some View {
        Button(action: start.action) {
            Group {
                if start.running { ProgressView() } else { Text(verbatim: title) }
            }
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .frame(minWidth: fillsWidth ? nil : 132)
        }
        .buttonStyle(.cy(.primary, fullWidth: fillsWidth))
        .disabled(start.running)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(start.offer == .getPass ? "topic.cta.getPass" : "topic.cta.start")
    }
}

/// One start on the page: the running and failed state, the pass page, and the opened route.
@MainActor @Observable final class TopicStartModel {
    struct Opened: Identifiable {
        let id: Int
        let page: AnyView
    }

    private(set) var running = false
    private(set) var failed = false
    private(set) var startedCount = 0
    var showsPass = false
    var opened: Opened?

    init() {}

    func bar(_ topic: TopicDetail, host: TopicStartHost?, reload: @escaping @MainActor () async -> TopicDetail?) -> TopicBarStart? {
        guard let host else { return nil }
        let offer = host.offer(topic), included = host.passIncluded(topic)
        guard offer != .unchanged || included else { return nil }
        return TopicBarStart(offer: offer, included: included, running: running, failed: failed && offer == .start) { [weak self] in
            guard let self else { return }
            if offer == .getPass { self.showsPass = true } else { Task { await self.start(topic.id, host: host, reload: reload) } }
        }
    }

    func start(_ id: Int, host: TopicStartHost, reload: @MainActor () async -> TopicDetail?) async {
        guard !running else { return }
        running = true
        failed = false
        defer { running = false }
        switch await host.start(id) {
        case .opened:
            startedCount += 1
            if let page = host.startedPage(id) { opened = Opened(id: id, page: page) } else { _ = await reload() }
        case .notFree, .disabled, .failed:
            // The route may have closed, filled up or changed its offer meanwhile: show what it is now.
            let topic = await reload()
            failed = topic.map { host.offer($0) == .start } ?? true
        case .signedOut: host.signIn()
        case .ignored: break
        }
    }
}

struct TopicStartPresentation: ViewModifier {
    @Environment(\.locale) private var locale
    @Bindable var model: TopicStartModel
    let host: TopicStartHost?
    let reload: @MainActor () -> Void

    func body(content: Content) -> some View {
        content
            .navigationDestination(isPresented: $model.showsPass) { CheinRoutedPage(id: "market-membership") }
            .sheet(item: $model.opened, onDismiss: { reload() }) { $0.page }
            .onChange(of: host?.passHeld() ?? false) { _, held in if held { model.showsPass = false } }
            .onChange(of: model.showsPass) { _, shown in if !shown { reload() } }
            .onChange(of: model.failed) { _, failed in
                if failed { AccessibilityNotification.Announcement(TopicStartCopy.failed(locale)).post() }
            }
            .cheinHaptic(.success, trigger: model.startedCount)
    }
}
