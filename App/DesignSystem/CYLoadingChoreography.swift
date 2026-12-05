import SwiftUI

// Loading-to-content choreography (e4 motion system). Spec: docs/release/motion-spec-loading.md.
// Skeleton appears only after 120 ms, stays at least 350 ms once shown, then cross-fades into the content over 0.20 s
// while the first six rows stagger in. Every moving piece is gated on Reduce Motion through `@QuestifyReduceMotion`.

// MARK: - Skeleton timing (show-delay + minimum hold)

enum CYSkeletonTiming {
    static let showDelay: Duration = .milliseconds(120)
    static let minimumHold: Duration = .milliseconds(350)
}

/// Drives `visible` from `isLoading`: true only once the load has run longer than `showDelay`, and false again no
/// sooner than `minimumHold` after it became true, so a fast load never flashes a skeleton and a slow one never blinks.
private struct CYSkeletonTimingModifier: ViewModifier {
    let isLoading: Bool
    @Binding var visible: Bool
    @State private var shownAt: ContinuousClock.Instant?

    func body(content: Content) -> some View {
        content.task(id: isLoading) { await settle() }
    }

    private func settle() async {
        let clock = ContinuousClock()
        if isLoading {
            guard !visible else { return }
            try? await Task.sleep(for: CYSkeletonTiming.showDelay)
            guard !Task.isCancelled else { return }
            shownAt = clock.now
            visible = true
        } else if visible {
            if let shownAt {
                let remaining = CYSkeletonTiming.minimumHold - (clock.now - shownAt)
                if remaining > .zero { try? await Task.sleep(for: remaining) }
            }
            guard !Task.isCancelled else { return }
            visible = false
        }
    }
}

extension View {
    /// Maintains `visible` as the "skeleton is on screen" flag for a load (120 ms show-delay, 350 ms minimum hold).
    func cySkeletonTiming(isLoading: Bool, visible: Binding<Bool>) -> some View {
        modifier(CYSkeletonTimingModifier(isLoading: isLoading, visible: visible))
    }
}

// MARK: - List choreography

/// A list that loads the same way everywhere: `CYPhaseView` (timed skeleton, 0.20 s cross-fade) around a lazy stack whose
/// first six rows stagger in once per screen instance (`CYStaggerGate`). Rows diff with `cyRowTransition`.
struct CYListChoreography<Item: Identifiable, Failure, Row: View>: View {
    let phase: CYPhase<[Item], Failure>
    var skeletonRows = 6
    let loadingLabel: LocalizedStringKey
    var emptySystemImage = "tray"
    let emptyMessage: LocalizedStringKey
    var failureMessage: LocalizedStringKey = "Couldn't load this. Check your connection."
    var spacing: CGFloat = CYSpacing.md
    @ViewBuilder var row: (Item) -> Row

    @State private var gate = CYStaggerGate()

    var body: some View {
        CYPhaseView(
            phase: phase,
            skeletonRows: min(max(skeletonRows, 1), CYStaggerLimit.rows),
            loadingLabel: loadingLabel,
            emptySystemImage: emptySystemImage,
            emptyMessage: emptyMessage,
            failureMessage: failureMessage
        ) { items in
            LazyVStack(spacing: spacing) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    row(item)
                        .cyRowTransition()
                        .cyStaggeredAppear(index: index, gate: gate)
                }
            }
            .cyAnimation(CYMotion.smooth, value: items.map(\.id))
        }
    }
}

enum CYStaggerLimit {
    /// Rows that get a stagger delay and rows a skeleton ever shows. Rows from this index on appear with no delay.
    static let rows = 6
}

// MARK: - Load slot (flag-driven screens)

/// `CYPhaseView` for screens that keep their own empty / failure UI and only expose a loading flag:
/// `isLoading` shows the timed skeleton (120 ms delay, 350 ms hold, 0.20 s cross-fade); anything else is `content`.
/// Wrap the WHOLE branch chain, not just the placeholder, so the cross-fade has both sides to blend. While the load
/// has not shown its skeleton yet, `content` is rendered with its own loading branch (use `Color.clear` there).
struct CYLoadSlot<Content: View>: View {
    let isLoading: Bool
    var skeletonRows = 3
    let label: LocalizedStringKey
    var identifier: String? = nil
    /// Screens with several slots announce from only one of them.
    var announces = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        CYPhaseView<Void, Never, Content>(
            phase: isLoading ? .loading : .loaded(()),
            skeletonRows: skeletonRows,
            loadingLabel: label,
            emptyMessage: "",
            announcesChanges: announces,
            loadingIdentifier: identifier
        ) { _ in content() }
    }
}

// MARK: - Stat number

/// Header stat (balance, count, km, streak) whose changed digits roll (`contentTransition(.numericText)`).
/// Same pattern as `CYAnimatedPrice`. `rollsOnAppear` rolls up from zeros on first appearance when the value is at most
/// four digits; longer values just appear. Reduce Motion: a 0.20 s cross-fade, no roll from zero.
/// VoiceOver reads the final string only (the roll is visual).
struct CYStatNumber: View {
    let text: String
    var font: Font = CYTypography.data2XL
    var color: Color? = nil
    var rollsOnAppear = false
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.cyPalette) private var palette
    @State private var armed = false

    private var shown: String {
        guard rollsOnAppear, !armed, !reduceMotion, Self.digitCount(text) <= 4 else { return text }
        return String(text.map { $0.isNumber ? "0" : $0 })
    }

    var body: some View {
        Text(verbatim: shown)
            .font(font)
            .monospacedDigit()
            .foregroundStyle(color ?? palette.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .contentTransition(reduceMotion ? .opacity : .numericText())
            .animation(reduceMotion ? CYMotion.fade : CYMotion.smooth, value: shown)
            .accessibilityLabel(Text(verbatim: text))
            .onAppear { armed = true }
    }

    private static func digitCount(_ text: String) -> Int { text.filter(\.isNumber).count }
}

// MARK: - Segmented content

/// In-screen tab swap (segmented control or chip tabs): the outgoing content fades over 0.20 s, the incoming one fades in
/// and rises 8 pt. Reduce Motion: cross-fade only. Plays one `.selection` haptic unless the picker already does.
struct CYSegmentedContent<Selection: Hashable, Content: View>: View {
    let selection: Selection
    var haptic = true
    @ViewBuilder var content: () -> Content
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        ZStack {
            content()
                .id(selection)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .opacity))
        }
        .animation(CYMotion.fade, value: selection)
        .cyHaptic(.selection, trigger: selection, where: playsSelectionHaptic)
        .onChange(of: selection) { _, _ in UIAccessibility.post(notification: .layoutChanged, argument: nil) }
    }
}

private extension CYSegmentedContent {
    /// Typed haptic condition: the `.selection` tick plays unless the picker already plays one.
    func playsSelectionHaptic(_ old: Selection, _ new: Selection) -> Bool { haptic }
}

// MARK: - Page arrival (cloud-1205 page-motion)

// One arrival for every page. Rows and cards rise `CYMotion.Distance.medium` (12 pt) and fade in on `enter`,
// `CYMotion.Stagger.item` (35 ms) apart and never later than `Stagger.itemCap` (0.40 s). A page plays it on its first
// appearance in the session only; on a repeat visit, after pull-to-refresh, on pagination and for rows that enter by
// scrolling the content is simply there. Reduce Motion: no travel and no delay, a 0.20 s fade.
// Nothing waits for it: the content is in the tree from the first frame.

/// Pages that already played their arrival in this app session (hold the shared one; tests make their own).
@MainActor final class CYPageArrivalLedger {
    static let shared = CYPageArrivalLedger()
    private var arrived: Set<String> = []
    init() {}
    func hasArrived(_ page: String) -> Bool { arrived.contains(page) }
    func markArrived(_ page: String) { arrived.insert(page) }
}

enum CYPageArrival {
    /// A detail page arrives in at most this many ordered groups.
    static let maxGroups = 3
    /// Delay of row `index`; none under Reduce Motion.
    static func rowDelay(index: Int, reduceMotion: Bool) -> Double {
        reduceMotion ? 0 : CYMotion.Stagger.itemDelay(index)
    }
    /// Delay of detail group `order` (0, 1, 2; later ones share the last slot), `after` its cause. None under Reduce Motion.
    static func groupDelay(order: Int, after: Double, reduceMotion: Bool) -> Double {
        guard !reduceMotion else { return 0 }
        let slot = min(max(0, order), maxGroups - 1)
        return max(0, after) + CYMotion.Stagger.delay(slot)
    }
}

private struct CYPageArrivalRow: ViewModifier {
    let page: String
    let index: Int
    let distance: CGFloat
    @State private var arrived: Bool
    @QuestifyReduceMotion private var reduceMotion

    init(page: String, index: Int, distance: CGFloat) {
        self.page = page
        self.index = index
        self.distance = distance
        // Read once, when the row is first built: every row of the first screen is built before any of them appears,
        // so they all see "not arrived"; rows built later (scrolling, pagination, refresh, a repeat visit) see "arrived".
        _arrived = State(initialValue: CYPageArrivalLedger.shared.hasArrived(page))
    }

    func body(content: Content) -> some View {
        content
            .opacity(arrived ? 1 : 0)
            .offset(y: arrived || reduceMotion ? 0 : distance)
            .onAppear {
                guard !arrived else { return }
                CYPageArrivalLedger.shared.markArrived(page)
                let delay = CYPageArrival.rowDelay(index: index, reduceMotion: reduceMotion)
                CYMotion.animate(.enter, delay: delay, reduceMotion: reduceMotion) { arrived = true }
            }
    }
}

/// Remembers that a detail page already played its group arrival, so a reload that rebuilds the content (pull to
/// refresh, a retry) does not play it again. Hold one per page instance in `@State`.
@MainActor final class CYArrivalGate {
    fileprivate(set) var played = false
    init() {}
}

private struct CYArrivalGroup: ViewModifier {
    let order: Int
    let gate: CYArrivalGate
    let after: Double
    let distance: CGFloat
    @State private var arrived: Bool
    @QuestifyReduceMotion private var reduceMotion

    init(order: Int, gate: CYArrivalGate, after: Double, distance: CGFloat) {
        self.order = order
        self.gate = gate
        self.after = after
        self.distance = distance
        // The groups of one page are built together, before any of them appears: all of them see "not played".
        _arrived = State(initialValue: gate.played)
    }

    func body(content: Content) -> some View {
        content
            .opacity(arrived ? 1 : 0)
            .offset(y: arrived || reduceMotion ? 0 : distance)
            .onAppear {
                guard !arrived else { return }
                gate.played = true
                let delay = CYPageArrival.groupDelay(order: order, after: after, reduceMotion: reduceMotion)
                CYMotion.animate(.enter, delay: delay, reduceMotion: reduceMotion) { arrived = true }
            }
    }
}

private struct CYLoadSwapContainer<V: Equatable>: ViewModifier {
    let value: V
    func body(content: Content) -> some View {
        // Opacity only, so the same 0.20 s fade is also the Reduce Motion behaviour.
        content.animation(CYMotion.fade, value: value)
    }
}

extension View {
    /// A row or card of a page's first screen: rises and fades in, staggered by `index`, the first time `page` shows
    /// in this session. `page` is a stable name per screen ("home", "activity.list"). Do not put it on rows whose
    /// identity is recreated by a refresh if they should replay; they will not (by design).
    func cyPageArrival(_ page: String, index: Int, distance: CGFloat = CYMotion.Distance.medium) -> some View {
        modifier(CYPageArrivalRow(page: page, index: index, distance: distance))
    }

    /// One of up to three ordered groups of a detail page (title block, facts, pinned action). Plays once per `gate`
    /// (one page instance), `after` the content shows; the three groups are done about 0.4 s to 0.5 s after that.
    func cyArrivalGroup(_ order: Int, gate: CYArrivalGate, after: Double = CYMotion.Delay.beat,
                        distance: CGFloat = CYMotion.Distance.medium) -> some View {
        modifier(CYArrivalGroup(order: order, gate: gate, after: after, distance: distance))
    }

    /// Skeleton to content without a pop. Put it on the `ZStack` that holds the page's loading / content branches and
    /// pass what picks the branch; mark each branch with `cyLoadSwapBranch()`. The branches cross-fade over 0.20 s.
    func cyLoadSwap<V: Equatable>(value: V) -> some View { modifier(CYLoadSwapContainer(value: value)) }

    /// A branch (skeleton or content) inside a `cyLoadSwap` container.
    func cyLoadSwapBranch() -> some View { transition(.opacity) }
}
