import SwiftUI

// Mini-program `subpackageMember/market/membership` (platform pass), `market/library` (playable theme library) and
// `subpackagePass/reveal` (key reveal intro). Opening / renewing the pass is a payment and stays OFF (`MPCommerceGate`):
// plans and prices are shown read-only. Merchant accounts have no pass: one sentence only.

// MARK: - Membership

struct PassPlanCard: Identifiable, Equatable {
    enum Line: Equatable {
        /// Year plan: "under ¥X a month".
        case year(monthlyText: String)
        case month
        case custom(title: String, days: Int?)
    }
    let code: String
    let priceText: String
    let line: Line
    let best: Bool
    var id: String { code }

    var lineText: Text {
        switch line {
        case .year(let monthly): Text("mp.member.plan.year \(monthly)")
        case .month: Text("mp.member.plan.month")
        case .custom(let title, let days):
            if let days { Text(verbatim: "\(title) · ") + Text("mp.member.plan.days \(days)") } else { Text(verbatim: title) }
        }
    }
}

enum PassBuyBlock: Equatable {
    /// No plans on sale.
    case notOnSale
    /// No usable channel on this device.
    case deviceUnavailable
}

struct PassMembershipContent: Equatable {
    var active: Bool
    var untilText: String?
    /// Library theme count (`libraryCount`); nil hides the count line, never 0.
    var themeCount: Int?
    var plans: [PassPlanCard]
    var selectedPlan: String?
    var buyBlock: PassBuyBlock?
    /// Plan code → server `validDays`, for the 有效期 fact of the selected plan.
    var validDays: [String: Int] = [:]
    /// MKT-4-6: month price for the footer label (platform-pass.js:138 `开通通行证 ¥X` / `续买30天 ¥X`).
    var buyPrice: String? = nil
    /// MKT-4-4: active-pass card facts. Nil / false leaves the fact off the card.
    var planLabel: String? = nil
    var teammate = false
    var expiring = false
    var daysLeft: Int? = nil
    var daysTotal: Int? = nil
    /// Server `overview.terms` (OR-024). Server text wins over the fixed renewal / refund lines.
    var terms: PlatformPassTermFacts = .empty
}

enum PassMembershipPhase: Equatable {
    case loading
    case failed
    case merchant
    case notEnabled
    case ready(PassMembershipContent)
}

/// Logic stub for Cursor: `GET /api/platform-pass` (+ merchant role). Purchase (`platform-pass-pay`) stays unbound.
@MainActor protocol PassMembershipBinding: AnyObject, Observable {
    var phase: PassMembershipPhase { get }
    func load()
    func selectPlan(_ code: String)
}

@MainActor struct PassMembershipHost: View {
    let binding: any PassMembershipBinding
    @State private var route: MPParityRoute?
    @Environment(\.mpParity) private var bindings
    var body: some View {
        if MPCommerceGate.passesSoldOnIOS {
            PassMembershipView(phase: binding.phase, onRetry: { binding.load() }, onSelectPlan: { binding.selectPlan($0) },
                               onOpenLibrary: bindings.passLibrary == nil ? nil : { route = .library(kind: .all) })
                .task { binding.load() }
                .mpParityRouteDestination($route)
        } else {
            // QA-218: never the plans, a price or 购买 on iOS; the platform-pass read is not sent.
            PassesNotOpenView(title: "mp.member.title")
        }
    }
}

/// QA-218 OWNER RULE (`MPCommerceGate.passesSoldOnIOS`): the pass pages on iOS. The membership page's existing
/// 通行证暂未开放 state (`PassMembershipView` `.notEnabled`), with the page's own title. No price, no buy button, no read.
struct PassesNotOpenView: View {
    let title: String.LocalizationValue

    var body: some View {
        ContentUnavailableView("mp.member.off", systemImage: "tray")
            .accessibilityIdentifier("passes.notOpen")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyPushedChrome(domain: .player)
            .cyPlainPlayer()
            .cyPageTitle(title)
    }
}

struct PassMembershipView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @QuestifyReduceMotion private var reduceMotion
    /// a11y-dt r3: at accessibility sizes the 92 pt glass key goes under the status text (same order) and the
    /// plan "best" tag goes under the price, instead of squeezing the words to a few letters a line.
    private var cardTop: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center))
    }
    let phase: PassMembershipPhase
    let onRetry: () -> Void
    let onSelectPlan: (String) -> Void
    let onOpenLibrary: (() -> Void)?

    var body: some View {
        Group {
            switch phase {
            case .loading:
                CYSkeleton(variant: .card, label: "cy.state.loading")
                    .accessibilityIdentifier("membership.loading")
                    .padding(.horizontal, CYSpacing.lg)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .failed:
                ContentUnavailableView {
                    Label("mp.common.loadFailed", systemImage: "exclamationmark.triangle")
                } description: {
                    EmptyView()
                } actions: { CYStateActions {
                    Button("action.retry", action: onRetry)
                        .buttonStyle(.cy(.secondary))
                } }
                .accessibilityIdentifier("membership.error")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .merchant:
                ContentUnavailableView("mp.member.merchant", systemImage: "tray")
                    .accessibilityIdentifier("membership.merchant")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .notEnabled:
                ContentUnavailableView("mp.member.off", systemImage: "tray")
                    .accessibilityIdentifier("membership.off")
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            case .ready(let content):
                ready(content)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: phase)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .cyPageTitle("mp.member.title")
    }

    /// G11 mp-7: ScrollView + CYFullBleedHero (0pt edge-to-edge dark pass hero melting into CYDS.Tone.bg with CYFlipBadge)
    /// + CYGroupedSectionCard sections matching MP section order: pass card, library row, plans, 购买前须知 facts.
    private func ready(_ content: PassMembershipContent) -> some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                CYFullBleedHero(height: typeSize.isAccessibilitySize ? 390 : 320, blurStart: 0.34) {
                    membershipHeroBackdrop(active: content.active)
                } caption: {
                    card(content)
                }
                if let onOpenLibrary {
                    CYGroupedSectionCard {
                        Button(action: onOpenLibrary) {
                            HStack(spacing: CYDS.Space.x3) {
                                Label {
                                    Text("mp.member.library")
                                        .cyText(.cardTitle)
                                        .foregroundStyle(CYDS.Tone.text)
                                } icon: {
                                    Image(systemName: "seal.fill")
                                        .foregroundStyle(CYDS.Tone.text)
                                }
                                Spacer(minLength: CYDS.Space.x2)
                                if let count = content.themeCount {
                                    Text("mp.member.library.count \(count)")
                                        .cyText(.meta)
                                        .foregroundStyle(CYDS.Tone.text2)
                                        .cyNumericRoll(Double(count))
                                }
                                Image(systemName: "chevron.right")
                                    .cyText(.caption, weight: .semibold)
                                    .foregroundStyle(CYDS.Tone.text3)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: CYDS.Size.touch)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("membership.library")
                    }
                }
                // Owner 2026-12-01 (v1 without IAP): plans, purchase terms and the buy label are sales surfaces. With
                // purchases off the page is the player's own pass: status card and library only.
                if MPCommerceGate.purchasesEnabled, !content.plans.isEmpty {
                    CYGroupedSectionCard {
                        planButtons(content)
                    }
                }
                // mp-mine r3: MP membership wxml:51 shows the facts (续费, 退款规则 …) whether or not plans are on sale,
                // with no 购买须知 header and no repeated buy label under the plans.
                if MPCommerceGate.purchasesEnabled { termFacts(content) }
            }
            .padding(.bottom, CYDS.Space.x8)
        }
        .ignoresSafeArea(edges: .top)
        .background(CYDS.Tone.bg)
        .safeAreaInset(edge: .bottom) {
            if MPCommerceGate.purchasesEnabled { buyFooter(content) }
        }
    }

    private func membershipHeroBackdrop(active: Bool) -> some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: active ? CYNight.passGold2.opacity(0.65) : CYDS.Tone.raised, location: 0),
                    .init(color: active ? CYNight.passGold0.opacity(0.45) : CYDS.Tone.card, location: 0.55),
                    .init(color: CYDS.Tone.bg, location: 1)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            MPAsset.BannerCover.routeCityCover
                .resizable()
                .scaledToFill()
                .opacity(0.24)
        }
    }

    private func buyFooter(_ content: PassMembershipContent) -> some View {
            VStack(spacing: 8) {
                // MKT-4-6: membership/index.wxml:62-65 `pp__foot` is one pill for both states, labelled by
                // platform-pass.js:138 (开通通行证 ¥X, or 续买30天 ¥X when active). 去主题库 stays on the library row.
                // Paying is money, so the label stays inert (static text) with the gate note until "money on".
                // a11y-dt r3: `.tertiary` → `.secondary` so the price on the inert label reads at 4.5:1.
                buyLabel(content).font(.body.weight(.semibold)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier("membership.buy")
                Label { Text("mp.gate.purchase") } icon: { Image(systemName: "lock") }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("membership.purchaseOff")
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
    }

    /// `platform-pass.js` `factRows`: 购买前须知 from server facts; a missing fact is left out, never invented.
    /// 可玩主题 = library count, else `terms.coverage`; 适用范围 = `terms.seat`; 有效期 = `terms.period`, else plan days.
    /// 续费 / 退款规则 use the server text when `overview.terms` sent it, else the fixed OR-024 lines (`termRows`).
    private func termFacts(_ content: PassMembershipContent) -> some View {
        var rows: [(Text, Text)] = []
        let terms = content.terms
        func server(_ value: String?) -> String? {
            guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return text
        }
        if let count = content.themeCount { rows.append((Text("mp.member.fact.themes"), Text("mp.member.fact.themes.value \(count)"))) }
        else if let coverage = server(terms.coverage) { rows.append((Text("mp.member.fact.themes"), Text(verbatim: coverage))) }
        if let seat = server(terms.seat) { rows.append((Text("mp.member.fact.seat"), Text(verbatim: seat))) }
        if let period = server(terms.period) {
            rows.append((Text("mp.member.fact.period"), Text(verbatim: period)))
        } else if let code = content.selectedPlan, let days = content.validDays[code] {
            rows.append((Text("mp.member.fact.period"), Text("mp.member.plan.days \(days)")))
        }
        rows.append((Text("mp.member.fact.renewal"), server(terms.renewal).map { Text(verbatim: $0) } ?? Text("mp.member.fact.renewal.value")))
        rows.append((Text("mp.member.fact.refund"), server(terms.refund).map { Text(verbatim: $0) } ?? Text("mp.member.fact.refund.value")))
        return CYGroupedSectionCard {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                LabeledContent {
                    row.1.cyText(.meta).foregroundStyle(CYDS.Tone.text)
                } label: {
                    row.0.cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
            }
        }
        .accessibilityIdentifier("membership.terms")
    }

    private func buyLabel(_ content: PassMembershipContent) -> Text {
        switch content.buyBlock {
        case .notOnSale: return Text("mp.member.buy.notOnSale")
        case .deviceUnavailable: return Text("mp.member.buy.device")
        case nil:
            if let price = content.buyPrice {
                return content.active ? Text("mp.member.buy.renew.price \(price)") : Text("mp.member.buy.open.price \(price)")
            }
            return content.active ? Text("mp.member.buy.renew") : Text("mp.member.buy.open")
        }
    }

    private func card(_ content: PassMembershipContent) -> some View {
        CYFlipBadge(cornerRadius: CYDS.Radius.card) {
            cardFront(content)
        } back: {
            cardBack(content)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("membership.card")
    }

    private func cardFront(_ content: PassMembershipContent) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            cardTop {
                VStack(alignment: .leading, spacing: 4) {
                    Text("mp.member.eyebrow").font(.caption).foregroundStyle(.secondary)
                    (content.active ? Text("mp.member.active") : Text("mp.member.inactive")).font(.title2.bold())
                    if content.active, let until = content.untilText {
                        Text("mp.pass.member.until \(until)").font(.subheadline).foregroundStyle(.secondary)
                    }
                    // MKT-4-4: plan tag, 同行可用 and 即将到期 (membership/index.wxml:20-24).
                    if content.planLabel != nil || content.teammate || content.expiring {
                        HStack(spacing: 8) {
                            if let label = content.planLabel { Text(verbatim: label) }
                            if content.teammate { Label("mp.member.teammate", systemImage: "person.2") }
                            if content.expiring {
                                Label { Text("mp.member.expiring") } icon: {
                                    Image(systemName: "exclamationmark.circle").foregroundStyle(CYColor.warningText)
                                }
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                }
                if !typeSize.isAccessibilitySize { Spacer() }
                if NativeR2Flags.motion2, let index = content.plans.firstIndex(where: { $0.code == content.selectedPlan }) {
                    MotionR2PlanSymbol(index: index) // motion r2 R18: the plan symbol morphs with the selection
                }
                // MP membership/index.wxml:27 `cy-frames` glass key (184 rpx = 92 pt).
                PassGlassKeyFrames(size: 92)
            }
            // 剩余 N 天 / 共 M 天 (membership/index.wxml:30-33); hidden when either number is unknown.
            if let left = content.daysLeft, let total = content.daysTotal, total > 0 {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: Double(left), total: Double(total))
                    Text("mp.member.daysLeft \(left) \(total)").font(.subheadline).cyNumericRoll(Double(left)).foregroundStyle(.secondary)
                }
                .accessibilityIdentifier("membership.card.progress")
            }
        }
        .padding(CYDS.Space.x4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card.opacity(0.82), in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
        }
    }

    private func cardBack(_ content: PassMembershipContent) -> some View {
        HStack(spacing: CYSpacing.md) {
            PassKeyEmblem(size: 56, lit: content.active)
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text("mp.member.eyebrow").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                (content.active ? Text("mp.member.active") : Text("mp.member.inactive"))
                    .cyText(.cardTitle, weight: .bold).foregroundStyle(CYDS.Tone.text)
                if content.active, let until = content.untilText {
                    Text("mp.pass.member.until \(until)").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                }
                if let count = content.themeCount {
                    Text("mp.member.library.count \(count)").cyText(.meta).cyNumericRoll(Double(count)).foregroundStyle(CYDS.Tone.text3)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(CYSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
        }
    }

    /// Plans as a Revolut dark single-choice group: one row per plan, a checkmark on the selected one.
    @ViewBuilder private func planButtons(_ content: PassMembershipContent) -> some View {
        ForEach(Array(content.plans.enumerated()), id: \.element.id) { index, plan in
            let on = plan.code == content.selectedPlan
            if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
            Button { onSelectPlan(plan.code) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: LocaleDisplay.yuanAmounts(in: plan.priceText, locale: locale))
                            .cyText(.numericTitle)
                            .foregroundStyle(CYDS.Tone.text)
                        plan.lineText
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                            .fixedSize(horizontal: false, vertical: true)
                        if plan.best && typeSize.isAccessibilitySize {
                            Text("mp.member.best").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.link)
                        }
                    }
                    Spacer(minLength: 8)
                    if plan.best && !typeSize.isAccessibilitySize {
                        Text("mp.member.best").cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.link)
                    }
                    if on {
                        Image(systemName: "checkmark").foregroundStyle(CYDS.Tone.text).accessibilityHidden(true)
                    }
                }
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(on ? [.isSelected] : [])
            .accessibilityIdentifier("membership.plan.\(plan.code)")
            .sensoryFeedback(.selection, trigger: on)
        }
    }

}

/// MP `cy-frames` with `subpackageMember/images/frames/glass-key` (`MPAsset.Other.glassKey`): 24 frames on a
/// 6 × 4 sheet, 10 fps, loop, 500 ms start delay. Reduced motion holds frame 0 (cy-frames `still` for `loop`).
struct PassGlassKeyFrames: View {
    var size: CGFloat = 92
    @QuestifyReduceMotion private var reduceMotion
    @State private var start = Date().addingTimeInterval(0.5)
    private static let columns = 6
    private static let rows = 4
    private static let count = 24
    private static let fps = 10.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / Self.fps, paused: reduceMotion)) { context in
            cell(reduceMotion ? 0 : Self.frame(at: context.date.timeIntervalSince(start)))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    static func frame(at elapsed: TimeInterval) -> Int {
        guard elapsed > 0 else { return 0 }
        return Int(elapsed * fps) % count
    }

    private func cell(_ frame: Int) -> some View {
        MPAsset.Other.glassKey
            .resizable()
            .interpolation(.high)
            .frame(width: size * CGFloat(Self.columns), height: size * CGFloat(Self.rows))
            .offset(x: -size * CGFloat(frame % Self.columns), y: -size * CGFloat(frame / Self.columns))
            .frame(width: size, height: size, alignment: .topLeading)
            .clipped()
    }
}

/// Glass key emblem (the reward object). Tinted only once the pass is active. Native r2: an SF Symbol, no glow or sway.
struct PassKeyEmblem: View {
    var size: CGFloat = 92
    var lit = true

    var body: some View {
        Image(systemName: "key.fill")
            .resizable().scaledToFit()
            .frame(width: size * 0.62)
            .foregroundStyle(lit ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Library

enum PassLibraryKind: String, CaseIterable, Identifiable, Hashable {
    case all, city, free
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .all: "mp.library.kind.all"
        case .city: "mp.library.kind.city"
        case .free: "mp.library.kind.free"
        }
    }
}

struct PassLibraryCard: Identifiable, Equatable {
    let id: String
    let title: String
    let coverURL: String?
    let city: String?
    /// 1 city orienteering, 2 free explore.
    let kind: PassLibraryKind?
    /// Minutes, already rounded; nil hides the duration.
    let minutes: Int?
    /// "¥0 with pass" only when the server stated coverage (`covered == true`).
    let freeWithPass: Bool
    /// MP `lb-card__tags` (server `tags`), shown under the data line.
    var tags: [String] = []
}

enum PassLibraryPhase: Equatable {
    case loading
    case failed(String?)
    case merchant
    case off
    case ready([PassLibraryCard])
}

/// Logic stub for Cursor: `GET /api/platform-pass/library?productType=`.
@MainActor protocol PassLibraryBinding: AnyObject, Observable {
    var phase: PassLibraryPhase { get }
    func load(kind: PassLibraryKind)
}

@MainActor struct PassLibraryHost: View {
    let binding: any PassLibraryBinding
    var initialKind: PassLibraryKind = .all
    var onOpenTopic: ((String) -> Void)? = nil
    @State private var route: MPParityRoute?
    var body: some View {
        PassLibraryView(phase: binding.phase, initialKind: initialKind, onLoad: { binding.load(kind: $0) },
                        onOpenTopic: onOpenTopic ?? openTopic)
            .mpParityRouteDestination($route)
    }

    /// `market/library` card → `pages/topic/index/index?id=` (the topic detail).
    private func openTopic(_ id: String) {
        guard let value = Int(id), value > 0, String(value) == id else { return }
        route = .screen(page: "pages/topic/index/index", query: ["id": id])
    }
}

struct PassLibraryView: View {
    let phase: PassLibraryPhase
    var initialKind: PassLibraryKind = .all
    let onLoad: (PassLibraryKind) -> Void
    let onOpenTopic: ((String) -> Void)?
    @State private var kind: PassLibraryKind = .all
    @State private var loadedKind: PassLibraryKind?
    @State private var started = false
    @QuestifyReduceMotion private var reduceMotion

    private var showsKinds: Bool {
        switch phase {
        case .merchant, .off: false
        default: true
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                if showsKinds {
                    // Native r2: a segmented Picker replaces the MP chip tabs (same kinds, same selection).
                    Picker(selection: $kind) {
                        ForEach(PassLibraryKind.allCases) { option in
                            Text(option.title).tag(option)
                                .accessibilityIdentifier("passLibrary.kind.\(option.rawValue)")
                        }
                    } label: {
                        Text("mp.library.title")
                    }
                    .cyAdaptiveSegmented()
                    .labelsHidden()
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("passLibrary.kinds")
                }
                libraryPhaseContent
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg)
        .cyMotion(.smooth, value: phase)
        .cyMotion(.smooth, value: kind)
        .cyHaptic(.selection, trigger: kind)
        .refreshable { onLoad(kind) }
        .cyPushedChrome(domain: .player)
        .cyPlainPlayer()
        .cyPageTitle("mp.library.title")
        .onAppear { if !started { kind = initialKind; loadedKind = initialKind; started = true; onLoad(initialKind) } }
        .onChange(of: kind) { _, new in if started && new != loadedKind { loadedKind = new; onLoad(new) } }
    }

    @ViewBuilder private var libraryPhaseContent: some View {
        switch phase {
        case .loading:
            // library/index.wxml: `cy-skeleton type="list" count="3"`.
            CYSkeleton(variant: .row, label: "passLibrary.loading")
                .padding(.horizontal, CYDS.Space.pageX)
                .accessibilityIdentifier("passLibrary.loading")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .failed(let message):
            ContentUnavailableView {
                Label {
                    if message == PassLibraryPhase.networkFailureKey { Text("passLibrary.network") }
                    else if let message { Text(verbatim: message) } else { Text("mp.library.error") }
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
            } description: {
                EmptyView()
            } actions: { CYStateActions {
                Button("action.retry") { onLoad(kind) }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("passLibrary.retry")
            } }
            .padding(.top, CYDS.Space.x6)
            .accessibilityIdentifier("passLibrary.error")
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .merchant:
            ContentUnavailableView("mp.member.merchant", systemImage: "key")
                .padding(.top, CYDS.Space.x6)
                .accessibilityIdentifier("passLibrary.merchant")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .off:
            ContentUnavailableView("mp.member.off", systemImage: "key")
                .padding(.top, CYDS.Space.x6)
                .accessibilityIdentifier("passLibrary.off")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .ready(let cards) where cards.isEmpty:
            ContentUnavailableView("mp.library.empty", systemImage: "tray")
                .padding(.top, CYDS.Space.x6)
                .accessibilityIdentifier("passLibrary.empty")
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        case .ready(let cards):
            // library/index.wxss: one photo card per row, 24rpx apart.
            VStack(spacing: CYDS.Space.x3) {
                ForEach(cards) { card in
                    Group {
                        if let onOpenTopic {
                            Button { onOpenTopic(card.id) } label: { PassLibraryCardView(card: card) }
                                .buttonStyle(.cyPressable)
                        } else {
                            PassLibraryCardView(card: card)
                        }
                    }
                    .accessibilityIdentifier("passLibrary.card.\(card.id)")
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
        }
    }
}

/// `library/index.wxml` photo card: cover, top row (城, ¥0 可玩, city), then title, data, tags and the chevron.
/// At accessibility sizes the same blocks sit under the cover so the text is not clipped on the artwork.
struct PassLibraryCardView: View {
    let card: PassLibraryCard
    @ScaledMetric(relativeTo: .caption) private var pinSize: CGFloat = 12
    /// `photo-card__logo` is 56rpx.
    @ScaledMetric(relativeTo: .caption) private var markSide: CGFloat = 28
    /// `photo-card__arrow` is 24rpx.
    @ScaledMetric(relativeTo: .caption) private var chevronSide: CGFloat = 12
    @Environment(\.dynamicTypeSize) private var typeSize
    /// style/photo-card.wxss: 343 × 214.
    private var aspect: CGFloat { 343.0 / 214.0 }
    private var stacked: Bool { typeSize.isAccessibilitySize }

    private var kindText: Text? {
        switch card.kind {
        case .city: Text("mp.library.kind.city")
        case .free: Text("mp.library.kind.free")
        default: nil
        }
    }

    var body: some View {
        Group {
            if stacked { stackedCard } else { photoCard }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("mp.library.open \(card.title)"))
        // a11y-dt r3: the label replaced every child, so ¥0 可玩 / city / kind / minutes / tags were never spoken.
        .accessibilityValue(spokenFacts)
    }

    private var photoCard: some View {
        CYPhotoCard(aspectRatio: aspect) {
            cover
        } caption: {
            caption(onPhoto: true)
        }
        .overlay(alignment: .top) {
            topChrome(onPhoto: true)
                .padding(CYDS.Space.x4)
        }
    }

    private var stackedCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            cover
                .frame(maxWidth: .infinity)
                .aspectRatio(aspect, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            topChrome(onPhoto: false)
            caption(onPhoto: false)
        }
    }

    /// wxml top row: 城 on every card, ¥0 可玩 only when the server said `passCovered`, city when it has one.
    /// The lemon price plate has no palette token, so the plate uses the accent fill and ink text.
    private func topChrome(onPhoto: Bool) -> some View {
        HStack(alignment: .center, spacing: CYDS.Space.x2) {
            Text("mp.library.cityMark")
                .cyText(.label, weight: .black)
                .foregroundStyle(CYDS.Tone.onAccent)
                .frame(width: markSide, height: markSide)
                .background(CYDS.Tone.accent, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                .accessibilityHidden(true)
            if card.freeWithPass {
                Text("mp.library.free")
                    .cyText(.caption, weight: .heavy)
                    .foregroundStyle(CYDS.Tone.onAccent)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .background(CYDS.Tone.accent, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            }
            Spacer(minLength: CYDS.Space.x2)
            if let city = card.city?.trimmingCharacters(in: .whitespacesAndNewlines), !city.isEmpty {
                Label {
                    Text(verbatim: city)
                } icon: {
                    MPAsset.FeatureIcon.pin.resizable().scaledToFit().frame(width: pinSize, height: pinSize)
                }
                .cyText(.label)
                .foregroundStyle(onPhoto ? AnyShapeStyle(CYDS.Tone.onMedia) : AnyShapeStyle(.secondary))
                // light-mode 12-10: the city sits on the raw photo top with nothing under it; a dark pill keeps AA.
                .padding(.horizontal, onPhoto ? CYDS.Space.x2 : 0)
                .padding(.vertical, onPhoto ? CYDS.Space.x1 : 0)
                .background(onPhoto ? CYDS.Tone.mediaScrim : Color.clear, in: Capsule())
            }
        }
    }

    private func caption(onPhoto: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: card.title)
                .cyText(.cardTitle)
                .foregroundStyle(onPhoto ? AnyShapeStyle(CYDS.Tone.onMedia) : AnyShapeStyle(.primary))
                .lineLimit(onPhoto ? 2 : nil)
                .fixedSize(horizontal: false, vertical: !onPhoto)
            if let dataLine {
                dataLine
                    .cyText(.meta)
                    .foregroundStyle(onPhoto ? AnyShapeStyle(CYDS.Tone.onMedia.opacity(0.85)) : AnyShapeStyle(.secondary))
                    .lineLimit(onPhoto ? 2 : nil)
                    .fixedSize(horizontal: false, vertical: !onPhoto)
            }
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                if !card.tags.isEmpty { tagRow(onPhoto: onPhoto) }
                Spacer(minLength: CYDS.Space.x2)
                MPAsset.FeatureIcon.chevron.resizable().scaledToFit()
                    .frame(width: chevronSide, height: chevronSide)
                    .foregroundStyle(onPhoto ? AnyShapeStyle(CYDS.Tone.onMedia) : AnyShapeStyle(.secondary))
                    .accessibilityHidden(true)
            }
        }
    }

    /// `pass-library.js` `data`: kind and minutes, joined when both exist. A missing duration is omitted.
    private var dataLine: Text? {
        var parts: [Text] = []
        if let kindText { parts.append(kindText) }
        if let minutes = card.minutes { parts.append(Text("mp.library.minutes \(minutes)")) }
        guard let first = parts.first else { return nil }
        return parts.dropFirst().reduce(first) { $0 + Text(verbatim: " · ") + $1 }
    }

    private func tagRow(onPhoto: Bool) -> some View {
        HStack(spacing: CYDS.Space.x2) {
            ForEach(Array(card.tags.enumerated()), id: \.offset) { _, tag in
                Text(verbatim: tag)
                    .cyText(.caption)
                    .foregroundStyle(onPhoto ? AnyShapeStyle(CYDS.Tone.onMedia) : AnyShapeStyle(.secondary))
                    .lineLimit(onPhoto ? 1 : nil)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, CYDS.Space.x1)
                    .cyGlass(in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
            }
        }
        .accessibilityIdentifier("passLibrary.card.tags")
    }

    /// The card's visible facts in MP order, read after the title.
    private var spokenFacts: Text {
        var parts: [Text] = []
        if card.freeWithPass { parts.append(Text("mp.library.free")) }
        if let city = card.city { parts.append(Text(verbatim: city)) }
        if let kindText { parts.append(kindText) }
        if let minutes = card.minutes { parts.append(Text("mp.library.minutes \(minutes)")) }
        if !card.tags.isEmpty { parts.append(Text(verbatim: card.tags.joined(separator: ", "))) }
        guard let first = parts.first else { return Text(verbatim: "") }
        var joined: Text = first
        for part in parts.dropFirst() { joined = joined + Text(verbatim: ", ") + part }
        return joined
    }

    /// MP library/index.wxml:15 `item.cover || '/images/route_city_cover.png'`.
    @ViewBuilder private var cover: some View {
        if let url = card.coverURL, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            CYCachedAsyncImage(url, role: .cover)
        } else {
            MPAsset.BannerCover.routeCityCover.resizable().scaledToFill()
        }
    }
}

// MARK: - Reveal

/// Facts the membership page passes after a PAID order (count and until only when the server gave them).
struct PassRevealPaidFacts: Hashable {
    let count: Int?
    let untilText: String?
}

/// Key reveal (l-icons ps-key): shards fly in and fuse into the key, a warm gradient rises, then eyebrow / title / line /
/// button follow. The full version plays the first time per account and after a paid order; later visits land on the
/// idle state. Reduce Motion: the end state at once. "Skip" appears shortly after the start, only in the full version.
/// MP `cy-frames` for the pass key (subpackagePass/reveal/frames.js): 3-column sprite sheets of 585×780 px frames.
/// Intro: 14 sheets, 83 frames, 18 fps, played once. Idle: 12 sheets, 72 frames, 12 fps, looped.
struct PassKeyFrames: View {
    let introStart: Date?
    let idleStart: Date
    let still: Bool

    static let frameAspect: CGFloat = 585.0 / 780.0
    static let columns = 3, rows = 2, perSheet = 6
    static let introCount = 83, introFPS = 18.0
    static let idleCount = 72, idleFPS = 12.0
    static var introDuration: TimeInterval { Double(introCount) / introFPS }
    static let introSheets: [Image] = [
        MPAsset.Other.keyIntro0,
        MPAsset.Other.keyIntro1,
        MPAsset.Other.keyIntro2,
        MPAsset.Other.keyIntro3,
        MPAsset.Other.keyIntro4,
        MPAsset.Other.keyIntro5,
        MPAsset.Other.keyIntro6,
        MPAsset.Other.keyIntro7,
        MPAsset.Other.keyIntro8,
        MPAsset.Other.keyIntro9,
        MPAsset.Other.keyIntro10,
        MPAsset.Other.keyIntro11,
        MPAsset.Other.keyIntro12,
        MPAsset.Other.keyIntro13
    ]
    static let idleSheets: [Image] = [
        MPAsset.Other.keyIdle0,
        MPAsset.Other.keyIdle1,
        MPAsset.Other.keyIdle2,
        MPAsset.Other.keyIdle3,
        MPAsset.Other.keyIdle4,
        MPAsset.Other.keyIdle5,
        MPAsset.Other.keyIdle6,
        MPAsset.Other.keyIdle7,
        MPAsset.Other.keyIdle8,
        MPAsset.Other.keyIdle9,
        MPAsset.Other.keyIdle10,
        MPAsset.Other.keyIdle11
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / Self.introFPS, paused: still)) { context in
            let (sheets, index) = frame(at: context.date)
            GeometryReader { proxy in
                let w = proxy.size.width, h = proxy.size.height
                let sheet = min(index / Self.perSheet, sheets.count - 1)
                let cell = index % Self.perSheet
                sheets[sheet]
                    .resizable()
                    .interpolation(.high)
                    .frame(width: w * CGFloat(Self.columns), height: h * CGFloat(Self.rows))
                    .offset(x: -w * CGFloat(cell % Self.columns), y: -h * CGFloat(cell / Self.columns))
                    .frame(width: w, height: h, alignment: .topLeading)
                    .clipped()
            }
            .aspectRatio(Self.frameAspect, contentMode: .fit)
        }
        .accessibilityHidden(true)
    }

    private func frame(at date: Date) -> ([Image], Int) {
        if still { return (Self.idleSheets, 0) }
        if let introStart {
            let elapsed = max(0, date.timeIntervalSince(introStart))
            if elapsed < Self.introDuration { return (Self.introSheets, min(Int(elapsed * Self.introFPS), Self.introCount - 1)) }
            let idle = elapsed - Self.introDuration
            return (Self.idleSheets, Int(idle * Self.idleFPS) % Self.idleCount)
        }
        let idle = max(0, date.timeIntervalSince(idleStart))
        return (Self.idleSheets, Int(idle * Self.idleFPS) % Self.idleCount)
    }
}

@MainActor struct PassRevealView: View {
    let paid: PassRevealPaidFacts?
    let accountKey: String?
    var isMerchant = false
    @Environment(\.mpParity) private var bindings
    @Environment(\.dismiss) private var dismiss
    @AppStorage("pass_reveal_seen_v1") private var seenAccount = ""
    /// B-PR-03: set once 开始 / 跳过 has left for membership or the library (MP `wx.redirectTo`).
    @State private var redirected = false
    @QuestifyReduceMotion private var reduceMotion
    @State private var step = 0
    @State private var full = false
    @State private var route: MPParityRoute?
    @State private var timeline: Task<Void, Never>?
    @State private var skipVisible = false
    @State private var introStart: Date?
    @State private var idleStart = Date()

    /// Round 4: the MP DOM timeline (reveal/index.js `TL`): 4 gradient 3000, 5 eyebrow 3400, 6 title 3550,
    /// 7 line 3750, 8 button 4050 ms. "Skip" shows at 600 ms and goes away when the intro frames end (MP `idleOn`).
    private static let schedule: [(step: Int, ms: UInt64)] = [(4, 3000), (5, 3400), (6, 3550), (7, 3750), (8, 4050)]
    private static let skipAt: UInt64 = 600

    var body: some View {
        Group {
            if isMerchant {
                // Round 4 image parity: MP `cy-empty kind="empty"` draws the two-layer empty art (empty_state_bg + figure).
                ContentUnavailableView("mp.member.merchant", systemImage: "tray")
                    .accessibilityIdentifier("passReveal.merchant")
            } else {
                stage
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // MP `cy-nav-bar overlay` on the stage (transparent over the key); merchant keeps the plain bar.
        .toolbarBackground(isMerchant ? Visibility.automatic : Visibility.hidden, for: .navigationBar)
        .toolbarColorScheme(isMerchant ? nil : .dark, for: .navigationBar)
        .toolbar {
            if full && skipVisible {
                ToolbarItem(placement: .topBarTrailing) {
                    // Round 4 flow (reveal/index.js `onSkip` → `_go`): 跳过 leaves the reveal for the same page as the
                    // CTA (membership, or the library after a paid order). With no destination bound it ends the intro.
                    CYTextPill("mp.reveal.skip") { skip() }.accessibilityIdentifier("passReveal.skip")
                }
            }
        }
        .mpParityRouteDestination($route)
        // B-PR-03 (MP `_go` uses redirectTo): the reveal is an interstitial, so coming back from the page it opened
        // closes it too and lands on the page underneath, instead of replaying the reveal.
        .onChange(of: route) { _, next in
            if redirected && next == nil { dismiss() }
        }
        .onAppear(perform: start)
        .onDisappear { timeline?.cancel() }
    }

    /// MP `.ky` ground (reveal/index.wxss; near-black; the night ink token is the in-system match): the key frames are baked on near-black, so the stage keeps it in both
    /// appearances (MP `theme-dark`); a light page behind the frames would show a dark box.
    private static let stageGround = CYNight.ink0

    /// The MP key frames (MPAsset sheets) on the MP dark stage, system text styles and one `.borderedProminent` CTA.
    /// r3 (P7/P8, MP `.ky__grad` step 4): the gold wash rises behind the copy at 3000 ms; Reduce Motion shows it in place.
    /// The reveal timeline gates the CTA (`allowsHitTesting(step >= 8)`).
    private var stage: some View {
        VStack(spacing: 16) {
            Spacer()
            // MP assets (subpackagePass/reveal/frames.js): the key is the MP's baked frame sheets, not a drawn emblem.
            // Full reveal plays the 83-frame intro once at 18 fps, then the 72-frame idle loop at 12 fps; a repeat
            // visit, a skip or Reduce Motion lands on the idle loop (still frame 0 under Reduce Motion).
            CYFlipBadge(cornerRadius: CYDS.Radius.card) {
                PassKeyFrames(introStart: introStart, idleStart: idleStart, still: reduceMotion)
                    .frame(maxHeight: 420)
            } back: {
                revealKeyBack
            }
            Spacer()
            VStack(spacing: 12) {
                Group {
                    eyebrow.font(.footnote.weight(.semibold)).foregroundStyle(.secondary).revealIn(step >= 5, reduceMotion: reduceMotion)
                    title.font(.largeTitle.bold()).multilineTextAlignment(.center).revealIn(step >= 6, reduceMotion: reduceMotion)
                    if let line { line.font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center).revealIn(step >= 7, reduceMotion: reduceMotion) }
                }
                // MP `.ky__txt` text-shadow keeps white copy readable on the copper-gold band.
                .shadow(color: Self.stageGround.opacity(0.6), radius: 8, y: 1)
                Button(action: go) {
                    Text(LocalizedStringKey(paid == nil ? "mp.reveal.start" : "mp.reveal.toLibrary"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.cy(.primary))
                    // B-PR-01: no destination bound → the CTA says so by being disabled, never a silent no-op.
                    .disabled(paid == nil ? bindings.membership == nil : bindings.passLibrary == nil)
                    .accessibilityIdentifier("passReveal.start")
                    .revealIn(step >= 8, reduceMotion: reduceMotion)
                    .allowsHitTesting(step >= 8)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 32)
            .accessibilityElement(children: .contain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { goldWash }
        .cyPlainPlayer()
        .cyHaptic(.impactLight, trigger: step >= 8, where: CYHapticTransition.turnedOn)
        // B-PR-05: only the toolbar 跳过 skips; the stage has no tap/drag skip and no press dim.
    }

    /// MP `.ky__grad`: 62% high, parked below the screen, slides to 22% down at step 4 over 1.1 s (cubic .2,.7,.2,1).
    private var goldWash: some View {
        ZStack {
            Self.stageGround
            GeometryReader { proxy in
                let height = proxy.size.height * 0.62
                LinearGradient(stops: [
                    .init(color: Self.stageGround.opacity(0), location: 0),
                    .init(color: CYNight.passGold0, location: 0.3),
                    .init(color: CYNight.passGold1, location: 0.55),
                    .init(color: CYNight.passGold2, location: 0.8),
                    .init(color: CYNight.passGold3, location: 1)
                ], startPoint: .top, endPoint: .bottom)
                .frame(width: proxy.size.width, height: height)
                .offset(y: proxy.size.height - height + height * (step >= 4 ? 0.22 : 1.0))
                .animation(reduceMotion ? nil : CYMotion.reveal, value: step >= 4)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var revealKeyBack: some View {
        VStack(spacing: CYSpacing.md) {
            PassSealMark()
            eyebrow.cyText(.caption, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
            title.cyText(.sectionTitle, weight: .bold).foregroundStyle(CYDS.Tone.text).multilineTextAlignment(.center)
            if let line {
                line.cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2).multilineTextAlignment(.center)
            }
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: 260, minHeight: 280)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline, lineWidth: 1)
        }
    }

    private var eyebrow: Text { paid == nil ? Text("mp.reveal.eyebrow") : Text("mp.reveal.eyebrowPaid") }
    private var title: Text {
        guard let paid else { return Text("mp.reveal.title") }
        if let count = paid.count { return Text("mp.reveal.titlePaid \(count)") }
        return Text("mp.member.active")
    }
    private var line: Text? {
        guard let paid else { return Text("mp.reveal.line") }
        return paid.untilText.map { Text("mp.reveal.linePaid \($0)") }
    }

    private func start() {
        guard !isMerchant, step == 0 else { return }
        let key = accountKey.flatMap { $0.isEmpty ? nil : $0 } ?? "guest"
        let firstTime = seenAccount != key
        full = !reduceMotion && (paid != nil || firstTime)
        seenAccount = key
        guard full else { finish(); return }
        introStart = Date()
        timeline = Task { @MainActor in
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: Self.skipAt * 1_000_000)
                if Task.isCancelled || introStart == nil { return }
                skipVisible = true
                try? await Task.sleep(nanoseconds: UInt64(PassKeyFrames.introDuration * 1000 - Double(Self.skipAt)) * 1_000_000)
                if !Task.isCancelled { skipVisible = false }
            }
            var elapsed: UInt64 = 0
            for item in Self.schedule {
                try? await Task.sleep(nanoseconds: (item.ms - elapsed) * 1_000_000)
                elapsed = item.ms
                if Task.isCancelled { return }
                withAnimation(CYMotion.enter) { step = max(step, item.step) }
            }
        }
    }

    private func skip() {
        let bound = paid == nil ? bindings.membership != nil : bindings.passLibrary != nil
        if bound { go() } else { finish() }
    }

    private func finish() {
        timeline?.cancel()
        skipVisible = false
        if introStart != nil { introStart = nil; idleStart = Date() }
        withAnimation(CYMotion.token(.enter, reduceMotion: reduceMotion)) { step = 8 }
    }

    private func go() {
        if paid != nil {
            if bindings.passLibrary != nil { redirected = true; route = .library(kind: .all) }
        } else if bindings.membership != nil {
            redirected = true; route = .membership
        }
    }
}

private extension View {
    /// System cross-fade only (no slide); Reduce Motion shows the end state at once.
    func revealIn(_ on: Bool, reduceMotion: Bool) -> some View {
        opacity(on ? 1 : 0)
            .animation(reduceMotion ? nil : CYMotion.fade, value: on)
    }
}

extension PassLibraryPhase {
    /// Marker for the MP 网络异常，请重试 failure (market/library index.js:78); the view renders the catalog key.
    static let networkFailureKey = "passLibrary.network"
}
