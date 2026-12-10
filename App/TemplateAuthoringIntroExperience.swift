import SwiftUI
import Combine

@MainActor final class TemplateAuthoringIntroController: ObservableObject {
    struct Scope: Equatable {
        let owner: TemplateAuthoringSession?
        let namespace: Data?
        let authorization: Data?
        let identity: TemplateAuthoringIdentity
        let metadata: UUID
        let media: UUID
        let revision: Int
        let draft: Data?
        let canRead: Bool
        let canEdit: Bool
        let busy: Bool
        let reviewing: Bool
        let reader: ObjectIdentifier?
        let readerScope: Data?
        let configured: Bool
    }
    struct Permit: Equatable { let generation: UUID; let scope: Scope }
    enum Phase: Equatable { case idle, loading, ready, empty, failed, unavailable }
    private let model: TemplateAuthoringModel
    private let reader: (any DiscoveryReading)?
    private var observation: AnyCancellable?
    private var generation = UUID()
    private var active = false
    private var originalScope: Scope?
    private var requestID: UUID?
    private var request: Task<Void,Never>?
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var examples: TemplateAuthoringIntroExamples?
    init(model: TemplateAuthoringModel, reader: (any DiscoveryReading)?) {
        self.model = model; self.reader = reader
        observation = model.objectWillChange.sink { [weak self] _ in self?.retire() }
    }
    func scope() -> Scope {
        let owner = model.coordinator.session, encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys,.withoutEscapingSlashes]
        return .init(owner:owner, namespace:owner.map { Data($0.namespace.utf8) }, authorization:owner.map { Data($0.authorizationRevision.utf8) },
                     identity:model.coordinator.identity, metadata:model.metadataGeneration, media:model.mediaReviewGeneration, revision:model.revision,
                     draft:try? encoder.encode(model.draft), canRead:model.canReadMetadataDraft, canEdit:model.canEdit, busy:model.busy,
                     reviewing:model.review != nil || model.coordinator.review != nil,
                     reader:reader.map { ObjectIdentifier($0) }, readerScope:reader.map { Data($0.discoveryPresentationIdentity.utf8) }, configured:reader?.isConfigured == true)
    }
    private var current: Bool { active && originalScope == scope() && originalScope?.canRead == true }
    var visibleExamples: TemplateAuthoringIntroExamples? { current ? examples : nil }
    var visiblePhase: Phase { current ? phase : .unavailable }
    var canContinue: Bool { current && model.canEdit && !model.busy && model.review == nil && model.coordinator.review == nil }
    func activate() {
        retire(); originalScope = scope(); active = true
        phase = current && reader?.isConfigured == true ? .idle : .unavailable
    }
    func retire() {
        active = false; generation = UUID(); requestID = nil; request?.cancel(); request = nil
        originalScope = nil; examples = nil; phase = .unavailable
    }
    func permit() -> Permit { .init(generation:generation,scope:scope()) }
    private func accepts(_ permit: Permit) -> Bool { current && permit.generation == generation && permit.scope == scope() }
    @discardableResult func load(_ permit: Permit) -> Task<Void,Never>? {
        guard accepts(permit), requestID == nil else { return nil }
        guard let reader, reader.isConfigured else { phase = .unavailable; return nil }
        let id = UUID(); requestID = id; phase = .loading
        let task = Task { @MainActor [weak self] in
            do {
                let home = try await reader.discoveryTemplateHome()
                guard let self, self.accepts(permit), self.requestID == id, !Task.isCancelled else { return }
                let result = TemplateAuthoringIntroExamples(home:home)
                self.examples = result; self.phase = result.rows.isEmpty ? .empty : .ready
            } catch {
                guard let self, self.accepts(permit), self.requestID == id, !Task.isCancelled else { return }
                // Mini keeps existing real examples when a refresh fails; no invented fallback cards.
                self.phase = self.examples?.rows.isEmpty == false ? .ready : error as? APIError == .notConfigured ? .unavailable : .failed
            }
            guard let self, self.accepts(permit), self.requestID == id else { return }
            self.requestID = nil; self.request = nil
        }
        request = task; return task
    }
    func continueAction(_ advance: @escaping () -> Void) -> () -> Void {
        let open = openCreate(advance)
        return { _ = open() }
    }
    /// MP `goCreate` → `wx.navigateTo` `/pages/publish/temp/index` (de13d8e3).
    /// False when this visit cannot open the create page; the intro then shows `navigationError`.
    func openCreate(_ advance: @escaping () -> Void) -> () -> Bool {
        let captured = permit()
        return { [weak self] in
            guard let self, self.accepts(captured), self.canContinue else { return false }
            self.retire(); advance()
            return true
        }
    }
}

/// Real examples inform this existing introduction; both exits enter the original naming step.
@MainActor struct TemplateAuthoringIntroExperience: View {
    @ObservedObject var model: TemplateAuthoringModel
    let reader: (any DiscoveryReading)?
    let onContinue: () -> Void
    @StateObject private var controller: TemplateAuthoringIntroController
    @State private var readerRevision: UInt64 = 0
    @State private var beginTaps = 0
    /// MP `navigationError`. Empty until `goCreate` fails; the subtitle is this string.
    @State private var navigationError = ""
    /// One successful open per visit, so a second tap cannot paint a false navigation failure.
    @State private var openedCreate = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Cover circle size; grows a little with Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var circleSide: CGFloat = 64
    private struct LoadKey: Equatable { let scope: TemplateAuthoringIntroController.Scope; let readerRevision: UInt64; let active: Bool }
    init(model: TemplateAuthoringModel, reader: (any DiscoveryReading)?, onContinue: @escaping () -> Void) {
        self.model = model; self.reader = reader; self.onContinue = onContinue
        _controller = StateObject(wrappedValue:.init(model:model,reader:reader))
    }
    var body: some View {
        let key = LoadKey(scope:controller.scope(),readerRevision:readerRevision,active:scenePhase == .active)
        let permit = controller.permit()
        // Mini-program publish/template-intro: real featured covers as circles (the MP canvas `tiField`, up to 14 merged
        // from 精选 → 热门 → 最新), the two-line value proposition, then one primary action (开始创建). No captions.
        // Native form: a static grid of circular covers; it never moves, so Reduce Motion needs no fallback.
        VStack(alignment:.leading,spacing:20) {
            if let examples = controller.visibleExamples, !examples.rows.isEmpty {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:circleSide,maximum:circleSide+16),spacing:10)],alignment:.leading,spacing:10) {
                    ForEach(Array(examples.rows.enumerated()),id:\.offset) { index, item in
                        Group {
                            // MP: pages/publish/template-intro/index.js:117 `it.imgUrl || templateArt(it)`: no cover of its own →
                            // the play's interaction-templates art (utils/template-art.js), aspect-filled like the canvas circle.
                            if (item.imgUrl ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                               let art = TemplateShelfArt.interactionIcon(item.title) {
                                art.resizable().scaledToFill()
                                    .accessibilityHidden(true)
                            } else {
                                DiscoveryArtwork(source:item.imgUrl,height:circleSide)
                            }
                        }
                        .frame(width:circleSide,height:circleSide)
                        .clipShape(.circle)
                        .overlay { Circle().strokeBorder(CYColor.borderSubtle, lineWidth: 1) }
                        // MP canvas aria-label 精选玩法封面; VoiceOver still reads the play's name.
                        .accessibilityElement(children:.ignore)
                        .accessibilityLabel(item.title.isEmpty ? Text("creatorIntro.unnamed",tableName:"CreatorIntroExamples") : Text(verbatim:item.title))
                        .accessibilityAddTraits(.isImage)
                        .accessibilityIdentifier("creatorIntro.example.\(index)")
                    }
                }
            } else {
                switch controller.visiblePhase {
                case .idle,.loading:
                    // P10 + k60-states row 74: MP shows skeleton cards here; the kit skeleton says what is loading.
                    CYSkeleton(variant:.card,labelText:Text("creatorIntro.loading",tableName:"CreatorIntroExamples"))
                        .accessibilityIdentifier("creatorIntro.loading")
                case .failed:
                    // MP template-intro wxml:25 / js:81-91: sub line 精选示例加载失败，请重试.
                    CYSectionFailure(detail: Text("creatorIntro.failedSub",tableName:"CreatorIntroExamples")) {
                        Text("creatorIntro.failed",tableName:"CreatorIntroExamples")
                    } actions: {
                        Button(action:{ controller.load(permit) }) { Text("creatorIntro.retry",tableName:"CreatorIntroExamples") }
                            .accessibilityIdentifier("creatorIntro.retry")
                    }
                // C-I3 (MP x-fix4 A-4): no examples draws nothing, no 「暂无」 sentence.
                case .empty,.ready: EmptyView()
                case .unavailable: EmptyView()
                }
            }
            VStack(alignment:.leading,spacing:4) {
                // Mini-program weight order: the lead line is the bold claim, the tail is the lighter follow-on.
                // C-I4: MP 46 rpx for both lines (23 pt) → `sheetTitle` 22 bold, both in ink.
                Text("publishParity.intro.lead").font(.title3.bold())
                Text("publishParity.intro.tail").font(.title3.bold())
            }
            .fixedSize(horizontal:false,vertical:true)
            .accessibilityElement(children:.combine).accessibilityAddTraits(.isHeader).accessibilityIdentifier("publishParity.intro.value")
            // MP template-intro index.wxml (de13d8e3) `ti-cta`: cy-inline-error above 开始创建 when `navigationError` is set.
            // Title is exactly 创建页面没有打开; sub is the navigation error; 重试 calls goCreate again.
            // Featured-example failure stays the block above (精选示例暂未加载 / 精选示例加载失败，请重试).
            if !navigationError.isEmpty {
                CYSectionFailure(detail: Text(verbatim: navigationError)) {
                    Text(verbatim: navigationFailureTitle)
                } actions: {
                    Button(action: { goCreate() }) { Text("action.retry") }
                        .accessibilityIdentifier("templateIntro.navigationRetry")
                }
                .accessibilityIdentifier("templateIntro.navigationError")
            }
            Button(action: { goCreate() }) { Text("templateAuthor.begin").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary, .l))
                .sensoryFeedback(.impact(weight: .light), trigger: beginTaps)
                .disabled(!controller.canContinue || scenePhase != .active || openedCreate).accessibilityIdentifier("templateAuthor.begin")
        }
        .padding(.vertical,8)
        .task(id:key) {
            guard scenePhase == .active else { controller.retire(); return }
            openedCreate = false
            controller.activate(); let task = controller.load(controller.permit()); await task?.value
        }
        .onReceive(reader?.discoveryPresentationChanges ?? Empty<Void,Never>().eraseToAnyPublisher()) { _ in controller.retire(); readerRevision &+= 1 }
        .onChange(of:scenePhase) { _, phase in if phase != .active { controller.retire() } }
        .onDisappear { controller.retire() }
    }

    /// MP `goCreate`. Clears `navigationError`, then opens the create page. The fail path stores
    /// `创建页面没有打开，请重试` (index.js fail callback) and the inline error offers 重试.
    private func goCreate() {
        guard scenePhase == .active, !openedCreate else { return }
        beginTaps += 1
        navigationError = ""
        if controller.openCreate(onContinue)() {
            openedCreate = true
            return
        }
        navigationError = navigationFailureDetail
    }

    private var prefersChinese: Bool {
        locale.language.languageCode?.identifier == "zh" || locale.identifier.lowercased().hasPrefix("zh")
    }
    /// MP cy-inline-error `title`.
    private var navigationFailureTitle: String {
        prefersChinese ? "创建页面没有打开" : "Couldn’t open the create page"
    }
    /// MP `navigationError` after `wx.navigateTo` fail.
    private var navigationFailureDetail: String {
        prefersChinese ? "创建页面没有打开，请重试" : "The create page didn’t open. Please try again."
    }
}
