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
    /// MP `navigationError`. False until `goCreate` fails; then the inline error shows 创建页面没有打开 + 重试.
    @State private var navigationFailed = false
    /// One successful open per visit, so a second tap cannot paint a false navigation failure.
    @State private var openedCreate = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// vf 12-11: cover circle at its largest — MP orbit.js `RMAX` 48 px on the 390 px board (92 rpx radius); each circle
    /// is scaled from here to its orbit level.
    private var circleSide: CGFloat { VFTP.rpx(184) }
    @QuestifyReduceMotion private var reduceMotion
    /// Start of the orbit clock (MP `tiField` animation); Reduce Motion keeps it at 0.
    @State private var orbitStart = Date()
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
        // vf 12-11: the covers ride the MP orbit (orbit.js) inside a 560 rpx stage (`.ti-stage`): a semicircle centred
        // left of the copy, entering from below and leaving top-left, slow drift plus one quick slot every 2.65 s.
        // Reduce Motion: the circles hold still at their first places.
        VStack(alignment:.leading,spacing:0) {
            if let examples = controller.visibleExamples, !examples.rows.isEmpty {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
                    let elapsed = reduceMotion ? 0 : context.date.timeIntervalSince(orbitStart)
                    GeometryReader { geo in
                        let orbit = TemplateIntroOrbit(width: geo.size.width, height: geo.size.height,
                                                       count: min(examples.rows.count, TemplateIntroOrbit.slots),
                                                       elapsed: CGFloat(elapsed), side: circleSide)
                        ZStack(alignment:.topLeading) {
                    ForEach(Array(examples.rows.enumerated()),id:\.offset) { index, item in
                        let spot = orbit.spot(index)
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
                        .background(CYColor.bgElevated) // MP FALLBACK_FILL (elevated grey) under a cover still loading
                        .clipShape(.circle)
                        .overlay { Circle().strokeBorder(CYColor.borderSubtle, lineWidth: 1) }
                        .scaleEffect(spot.scale)
                        .position(x: spot.x, y: spot.y)
                        .opacity(spot.opacity)
                        // MP canvas aria-label 精选玩法封面; VoiceOver still reads the play's name.
                        .accessibilityElement(children:.ignore)
                        .accessibilityLabel(item.title.isEmpty ? Text("creatorIntro.unnamed",tableName:"CreatorIntroExamples") : Text(verbatim:item.title))
                        .accessibilityAddTraits(.isImage)
                        .accessibilityHidden(spot.opacity == 0)
                        .accessibilityIdentifier("creatorIntro.example.\(index)")
                    }
                        }
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                    }
                }
                .frame(height: VFTP.rpx(560))
                .clipped()
                .allowsHitTesting(false)
            } else {
                // MP `.ti-stage--state` (560 rpx, margin-top `--cy-space-4`) holds the loading / failure state.
                switch controller.visiblePhase {
                case .idle,.loading:
                    // P10 + k60-states row 74: MP shows skeleton cards here; the kit skeleton says what is loading.
                    CYSkeleton(variant:.card,labelText:Text("creatorIntro.loading",tableName:"CreatorIntroExamples"))
                        .accessibilityIdentifier("creatorIntro.loading")
                        .frame(maxWidth: .infinity, minHeight: VFTP.rpx(560))
                        .padding(.top, VFTP.rpx(32))
                case .failed:
                    // MP template-intro wxml:25 / js:81-91: sub line 精选示例加载失败，请重试.
                    CYSectionFailure(detail: Text("creatorIntro.failedSub",tableName:"CreatorIntroExamples")) {
                        Text("creatorIntro.failed",tableName:"CreatorIntroExamples")
                    } actions: {
                        Button(action:{ controller.load(permit) }) { Text("creatorIntro.retry",tableName:"CreatorIntroExamples") }
                            .accessibilityIdentifier("creatorIntro.retry")
                    }
                    .frame(maxWidth: .infinity, minHeight: VFTP.rpx(560))
                    .padding(.top, VFTP.rpx(32))
                // C-I3 (MP x-fix4 A-4): no examples draws nothing, no 「暂无」 sentence.
                case .empty,.ready: EmptyView()
                case .unavailable: EmptyView()
                }
            }
            VStack(alignment:.leading,spacing:VFTP.rpx(8)) {
                // Mini-program weight order: the lead line is the bold claim, the tail is the lighter follow-on.
                // vf 12-11 (`.ti-copy-a` / `.ti-copy-b`): both 46 rpx (`sheetTitle`, the 44 rpx step); the lead 800 in
                // `--cy-color-text-primary`, the tail 400 in `--cy-color-text-secondary`, 8 rpx apart, left aligned.
                Text("publishParity.intro.lead").cyText(.sheetTitle, weight: .heavy).foregroundStyle(CYColor.textPrimary)
                Text("publishParity.intro.tail").cyText(.sheetTitle, weight: .regular).foregroundStyle(CYColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal:false,vertical:true)
            .padding(.vertical, VFTP.rpx(48))
            .accessibilityElement(children:.combine).accessibilityAddTraits(.isHeader).accessibilityIdentifier("publishParity.intro.value")
            // MP template-intro index.wxml (de13d8e3) `ti-cta`: cy-inline-error above 开始创建 when `navigationError` is set.
            // Title is exactly 创建页面没有打开; sub is the navigation error; 重试 calls goCreate again.
            // Featured-example failure stays the block above (精选示例暂未加载 / 精选示例加载失败，请重试).
            if navigationFailed {
                // MP `.ti-cta > cy-inline-error`: 16 rpx above the button.
                CYSectionFailure(detail: Text("pp6.templateIntro.navFailedDetail")) {
                    Text("pp6.templateIntro.navFailedTitle")
                } actions: {
                    Button(action: { goCreate() }) { Text("action.retry") }
                        .accessibilityIdentifier("templateIntro.navigationRetry")
                }
                .accessibilityIdentifier("templateIntro.navigationError")
                .padding(.bottom, VFTP.rpx(16))
            }
            Button(action: { goCreate() }) { Text("templateAuthor.begin").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary, .l))
                .sensoryFeedback(.impact(weight: .light), trigger: beginTaps)
                .disabled(!controller.canContinue || scenePhase != .active || openedCreate).accessibilityIdentifier("templateAuthor.begin")
        }
        .padding(.vertical,VFTP.rpx(16))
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
    /// the failure (index.js fail callback) and the inline error offers 重试.
    private func goCreate() {
        guard scenePhase == .active, !openedCreate else { return }
        beginTaps += 1
        navigationFailed = false
        if controller.openCreate(onContinue)() {
            openedCreate = true
            return
        }
        // MP index.js fail callback: 创建页面没有打开，请重试 (pp6.templateIntro.navFailedDetail).
        navigationFailed = true
    }
}

/// MP `pages/publish/template-intro/orbit.js` (owner 2026-10-22, prototype v10) for a fixed-height stage: equally spaced
/// covers ride a semicircle whose centre sits left of the copy (stage bottom), entering from below and leaving top-left;
/// they drift 38 px/s and take one quick extra slot every 2.65 s (decay τ 0.2 s), and on each spin their sizes step to
/// the next LEVELS entry two by two along the path. Design numbers are on the 390 px board, scaled to the stage width.
struct TemplateIntroOrbit {
    static let slots = 8
    private static let slot: CGFloat = 142
    private static let radius: CGFloat = 312
    private static let drift: CGFloat = 38 / 142
    private static let tau: CGFloat = 0.2
    private static let every: CGFloat = 2.65
    private static let rmax: CGFloat = 48
    private static let levels: [CGFloat] = [1, 0.7, 0.85, 1, 1, 0.6]
    private static let pairStagger: CGFloat = 0.17
    private static let pairSpan: CGFloat = 0.49

    struct Spot {
        let x: CGFloat
        let y: CGFloat
        let scale: CGFloat
        let opacity: Double
    }

    let width: CGFloat
    let height: CGFloat
    let count: Int
    let elapsed: CGFloat
    /// Drawn side of an unscaled circle; `scale` maps it to the orbit radius.
    let side: CGFloat

    func spot(_ index: Int) -> Spot {
        guard index < count, count > 0, width > 0, side > 0 else { return Spot(x: 0, y: 0, scale: 1, opacity: 0) }
        let board = width / 390
        let bigR = Self.radius * board
        let circleR = Self.rmax * board
        let cx = width + 4 * board - circleR - bigR
        let cy = height
        let n = CGFloat(count)
        let t = max(0, elapsed)
        let spins = floor(t / Self.every)
        let kick = 1 - exp(-(t - spins * Self.every) / Self.tau)
        let travel = t * Self.drift + spins + kick
        let u = (travel + CGFloat(index)).truncatingRemainder(dividingBy: n)
        let span = n * Self.slot / Self.radius
        let a1 = span / 2
        let a = a1 - span * (u / n) // from below, up the right side, out top-left
        let pair = floor(u / 2)
        let step = min(1, max(0, (kick - pair * Self.pairStagger) / Self.pairSpan))
        let spin = Int(spins)
        let level: CGFloat
        if spin == 0 {
            level = Self.levels[0]
        } else {
            let from = Self.levels[(spin - 1) % Self.levels.count]
            let to = Self.levels[spin % Self.levels.count]
            level = from + (to - from) * step
        }
        // Fewer covers than slots: fade at both ends of the path instead of jumping back to the start.
        let edge = min(u, n - u)
        let opacity = Double(min(1, max(0, edge * 2)))
        return Spot(x: cx + bigR * cos(a), y: cy + bigR * sin(a), scale: 2 * circleR * level / side, opacity: opacity)
    }
}
