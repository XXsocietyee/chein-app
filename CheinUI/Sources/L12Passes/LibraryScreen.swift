import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct MarketLibraryScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab = 0
    @State private var filterTaps = 0
    /// Live themes for the current tab; nil keeps the sample themes (previews, CheinHost, tests).
    @State private var feed: [L12Theme]?

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var themes: [L12Theme] {
        guard live != "empty" else { return [] }
        if let feed { return feed }
        if tab == 0 { return L12Data.themes }
        return L12Data.themes.filter { $0.kind == tab }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12LargeTitle(text: L12Copy.themeLibrary.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side)
                    if lang == .en {
                        ViewThatFits(in: .horizontal) {
                            englishFilters
                            ScrollView(.horizontal, showsIndicators: false) { englishFilters }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .overlay(alignment: .bottom) { Divider() }
                        .cheinHaptic(.selection, trigger: filterTaps)
                    } else {
                        L12FillTabs(
                            titles: [L12Copy.all.text(lang), L12Copy.orienteering.text(lang), L12Copy.freeExplore.text(lang)],
                            selection: $tab
                        )
                    }
                    bodyContent
                        .id(tab)
                        .transition(.identity)
                        .padding(.top, L12PassMetric.tilePad)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
        .l12EdgeBack(enabled: showsBack) { session.back() }
        .task(id: tab) { await loadLive() }
    }

    private func loadLive() async {
        guard let data = L12Live.data else { return }
        let kind = tab == 1 ? "city" : tab == 2 ? "free" : "all"
        live = "loading"
        let result = await data.library(kind: kind)
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let values):
            feed = values.map(L12Live.theme)
            live = values.isEmpty ? "empty" : "normal"
        case .empty:
            feed = []
            live = "empty"
        case .failed:
            live = "error"
        case .loading:
            break
        }
    }

    // Keep the long English middle label on one line and scroll when it cannot fit.
    private var englishFilters: some View {
        let titles = [L12Copy.all, L12Copy.orienteering, L12Copy.freeExplore]
        return HStack(spacing: L12Metric.tight) {
            ForEach(titles.indices, id: \.self) { index in
                if index > 0 { Spacer(minLength: 0) }
                Button {
                    tab = index
                    filterTaps += 1
                } label: {
                    Text(titles[index].text(lang))
                        .font(.chein(.subhead, weight: tab == index ? .bold : .semibold))
                        .foregroundStyle(tab == index ? CheinColor.textPrimary : CheinColor.textSecondary)
                        .fixedSize()
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .overlay(alignment: .bottom) {
                            if tab == index {
                                Capsule().fill(CheinColor.textPrimary).frame(width: 36, height: 3)
                            }
                        }
                }
                .buttonStyle(L12TabDimStyle())
                .accessibilityAddTraits(tab == index ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if live == "loading" {
            L12CardSkeleton()
        } else if live == "error" {
            L12RetryStatus(
                symbol: "exclamationmark.triangle",
                title: L12Copy.libraryFailed.text(lang),
                detail: L12Copy.networkRetry.text(lang),
                retryTitle: L12Copy.retry.text(lang)
            ) {
                if L12Live.data != nil {
                    Task { @MainActor in await loadLive() }
                } else {
                    live = "normal"
                }
            }
        } else if live == "empty" || themes.isEmpty {
            L12Status(symbol: "flag", title: L12Copy.emptyKind.text(lang))
        } else if live == "normal" {
            VStack(spacing: L12PassMetric.tilePad) {
                ForEach(Array(themes.enumerated()), id: \.element.id) { index, theme in
                    Button {
                        session.open(CheinLink.to("topic-detail"), params: ["id": theme.topicID])
                    } label: {
                        card(theme)
                    }
                    .buttonStyle(L12LibraryPressStyle())
                    .modifier(L12Rise(index: index, reduceMotion: reduceMotion, distance: L12PassMetric.tilePad))
                    .accessibilityLabel(viewTheme(theme))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func viewTheme(_ theme: L12Theme) -> String {
        CheinCopy(zh: "查看主题：\(theme.title.zh)", en: "View theme: \(theme.title.en)").text(lang)
    }

    private func card(_ theme: L12Theme) -> some View {
        ZStack {
            CheinColor.surface
            L12Cover(path: theme.img)
            LinearGradient(
                colors: [CheinColor.ground.opacity(0.1), CheinColor.ground.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .overlay(alignment: .top) {
            topRow(theme)
                .padding(.horizontal, L12PassMetric.gap)
                .padding(.top, L12PassMetric.gap)
        }
        .overlay(alignment: .bottomLeading) {
            bottomBlock(theme)
                .padding(.horizontal, L12PassMetric.tilePad)
                .padding(.bottom, L12PassMetric.gap)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L12PassMetric.libraryCard)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .contentShape(CheinRadius.continuous(CheinRadius.m))
    }

    private func topRow(_ theme: L12Theme) -> some View {
        HStack(alignment: .center, spacing: L12PassMetric.chipGap) {
            Text(CheinCopy(zh: "城", en: "City").text(lang))
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, L12Metric.hair / 2)
                .frame(minWidth: L12PassMetric.mark, minHeight: L12PassMetric.mark)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                .accessibilityHidden(true)
            if theme.free {
                L12TintChip(
                    title: L12Copy.freePlay.text(lang),
                    tint: CheinColor.success,
                    weight: .medium,
                    height: L12PassMetric.mark
                )
            }
            Spacer(minLength: CheinSpace.side)
            HStack(spacing: L12Metric.hair) {
                Image(systemName: "mappin")
                    .font(.chein(.caption))
                    .accessibilityHidden(true)
                Text(theme.city.text(lang))
                    .font(.chein(.caption))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.textPrimary)
        }
    }

    private func bottomBlock(_ theme: L12Theme) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.none) {
            Text(theme.title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(theme.detail.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .center, spacing: L12Metric.tight) {
                tagRow(theme)
                Spacer(minLength: CheinSpace.side)
                chevron
            }
            .padding(.top, L12PassMetric.chipGap)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tagRow(_ theme: L12Theme) -> some View {
        HStack(spacing: L12Metric.tight) {
                ForEach(theme.tags, id: \.zh) { tag in
                L12TintChip(
                    title: tag.text(lang),
                    tint: CheinColor.textPrimary,
                    fill: CheinColor.textPrimary.opacity(0.12),
                    weight: .medium,
                    height: L12PassMetric.mark
                )
            }
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .accessibilityHidden(true)
    }
}

enum L12PassMetric {
    static let cover = CheinSpace.rowHeight * 3 + CheinSpace.side
    static let mark = CheinSpace.titleToContent + L12Metric.hair / 2
    static let gift = CheinSpace.rowHeight * 2 + L12Metric.hair
    static let thumb = CheinSpace.rowHeight * 2 - L12Metric.hair
    static let qr = CheinSpace.rowHeight * 3 + CheinSpace.titleToContent
    static let gap = CheinSpace.side - L12Metric.hair
    static let inset = L12Metric.tight + L12Metric.hair / 2
    static let avatar = CheinSpace.fieldHeight - L12Metric.hair / 2
    static let tilePad = CheinSpace.side - L12Metric.hair / 2
    static let libraryCard = CheinSpace.rowHeight * 3 + tilePad
    static let chipGap = L12Metric.tight - L12Metric.hair / 2
}

struct L12CardSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L12PassMetric.gap) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.rowHeight * 3 - L12Metric.tight)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(L12Copy.processing.text(lang))
    }
}

struct L12RowSkeleton: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L12PassMetric.gap) {
            ForEach(0..<5, id: \.self) { _ in
                HStack(alignment: .center, spacing: L12PassMetric.gap) {
                    RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                        .fill(CheinColor.surface)
                        .frame(
                            width: CheinSpace.rowHeight + CheinSpace.fieldHeight - L12Metric.tight,
                            height: CheinSpace.rowHeight + L12Metric.tight
                        )
                    VStack(alignment: .leading, spacing: L12Metric.tight) {
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(maxWidth: .infinity)
                            .frame(height: CheinSpace.side)
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(CheinColor.surface)
                            .frame(height: CheinSpace.side - L12Metric.hair)
                            .padding(.trailing, CheinSpace.rowHeight)
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(L12Copy.processing.text(lang))
    }
}

struct L12RetryStatus: View {
    let symbol: String
    let title: String
    let detail: String
    let retryTitle: String
    let retry: () -> Void
    @State private var busy = false
    @State private var finished = 0

    var body: some View {
        VStack(spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.title1))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if busy {
                L12BusyButton()
            } else {
                CheinButton(retryTitle, action: run)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .cheinHaptic(.success, trigger: finished)
    }

    private func run() {
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            finished += 1
            retry()
        }
    }
}

struct L12FillTabs: View {
    let titles: [String]
    @Binding var selection: Int
    @State private var taps = 0

    var body: some View {
        VStack(spacing: L12Metric.none) {
            HStack(alignment: .center, spacing: L12Metric.none) {
                ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                    Button {
                        selection = index
                        taps += 1
                    } label: {
                        Text(title)
                            .font(.chein(.subhead, weight: selection == index ? .bold : .semibold))
                            .foregroundStyle(selection == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .padding(.horizontal, L12Metric.hair)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L12TabDimStyle())
                    .accessibilityAddTraits(selection == index ? .isSelected : [])
                }
            }
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: L12Metric.hair / 4)
        }
        .overlay(alignment: .bottomLeading) {
            GeometryReader { geo in
                let count = CGFloat(max(titles.count, 1))
                let slot = geo.size.width / count
                let mark = min(CheinSpace.side * 2 + L12Metric.hair, slot)
                Capsule()
                    .fill(CheinColor.textPrimary)
                    .frame(width: mark, height: L12Metric.hair * 0.75)
                    .offset(x: slot * CGFloat(selection) + (slot - mark) / 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .animation(CheinMotion.pop, value: selection)
            }
            .allowsHitTesting(false)
        }
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: taps)
    }
}

struct L12TintChip: View {
    let title: String
    var tint: Color
    var fill: Color? = nil
    var weight: Font.Weight = .semibold
    var height: CGFloat = CheinSpace.titleToContent - L12Metric.hair / 2

    var body: some View {
        Text(title)
            .font(.chein(.caption, weight: weight))
            .foregroundStyle(tint)
            .fixedSize(horizontal: true, vertical: true)
            .padding(.horizontal, L12Metric.tight + L12Metric.hair / 4)
            .frame(minHeight: height)
            .background((fill ?? tint.opacity(0.16)), in: Capsule())
    }
}

struct L12LibraryPressStyle: ButtonStyle {
    var scale: CGFloat = 0.98

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L12TabDimStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.62 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L12SpokenLabel: ViewModifier {
    let text: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let text {
            content.accessibilityLabel(text)
        } else {
            content
        }
    }
}

struct L12Rise: ViewModifier {
    let index: Int
    let reduceMotion: Bool
    var distance: CGFloat = L12Metric.tight
    var step: Double = 0.06
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || shown ? 1 : 0)
            .offset(y: reduceMotion || shown ? 0 : distance)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.push.delay(Double(index) * step)) {
                    shown = true
                }
            }
    }
}

// Keep the back control inside the page so its modal scrim also covers navigation.
struct L12ParticipationNav<Content: View>: View {
    @EnvironmentObject private var session: L12Session
    let showsBack: Bool
    @ViewBuilder var content: () -> Content

    var body: some View {
        L12Nav(title: "", showsBack: false, hidesBar: true) {
            content()
                .safeAreaInset(edge: .top, spacing: 0) {
                    if showsBack || CheinRoute.hasExit {
                        CheinBackButton { session.back() }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, L12PassMetric.inset)
                    }
                }
        }
        .l12EdgeBack(enabled: showsBack) { session.back() }
    }
}

struct L12SheetTitle: View {
    let title: String
    let dismiss: () -> Void
    var primary: (label: String, busy: Bool, action: () -> Void)? = nil

    var body: some View {
        HStack(spacing: L12Metric.tight) {
            CheinGlassClose(action: dismiss)
            Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            if let primary {
                CheinFormConfirm(isComplete: true, missing: "", action: primary.action)
                    .accessibilityLabel(Text(primary.label))
                    .disabled(primary.busy)
                    .opacity(primary.busy ? 0.35 : 1)
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, L12PassMetric.gap)
    }
}

struct L12FrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next.width > 0 { value = next }
    }
}

struct L12WidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct L12PanelKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    func l12EdgeBack(enabled: Bool, perform: @escaping () -> Void) -> some View {
        modifier(L12EdgeBack(enabled: enabled, perform: perform))
    }
}

struct L12EdgeBack: ViewModifier {
    var enabled: Bool
    let perform: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0
    @State private var armed = false
    @State private var width: CGFloat = 1
    @State private var origin: CGFloat = 0
    @State private var settle: Task<Void, Never>?

    @ViewBuilder
    func body(content: Content) -> some View {
        if !enabled {
            content
        } else {
            content
                .offset(x: drag)
                .background {
                    GeometryReader { geo in
                        Color.clear.preference(key: L12WidthKey.self, value: geo.size.width)
                    }
                }
                .onPreferenceChange(L12WidthKey.self) { width = max($0, 1) }
                .simultaneousGesture(edgeGesture)
        }
    }

    private var edgeGesture: some Gesture {
        DragGesture(minimumDistance: L12Metric.tight, coordinateSpace: .local)
            .onChanged { value in
                if !armed {
                    guard value.startLocation.x < CheinSpace.titleToContent else { return }
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    armed = true
                    settle?.cancel()
                    origin = drag
                }
                let next = max(0, origin + value.translation.width)
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { drag = next }
            }
            .onEnded { value in
                let wasArmed = armed
                armed = false
                guard wasArmed else { return }
                let projected = max(origin + value.translation.width, origin + value.predictedEndTranslation.width)
                let velocity = value.velocity.width
                if projected > width * 0.5 {
                    let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.swipeBackFinish : L12Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity))
                    withAnimation(motion) { drag = width }
                    settle = Task { @MainActor in
                        if !reduceMotion { try? await Task.sleep(nanoseconds: 320_000_000) }
                        guard !Task.isCancelled else { return }
                        perform()
                    }
                } else {
                    let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.swipeBackCancel : L12Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity))
                    withAnimation(motion) { drag = 0 }
                }
            }
    }
}

struct L12LibraryDragSheet<Content: View>: View {
    var covered: Bool = false
    let onDismiss: () -> Void
    @ViewBuilder var content: (@escaping () -> Void) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var shown = false
    @State private var glassOn = false
    @State private var drag: CGFloat = 0
    @State private var dragging = false
    @State private var contentHeight: CGFloat = 0
    @State private var dismissed = false
    @State private var dragOrigin: CGFloat = 0
    @State private var settle: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let travel = max(geo.size.height, 1)
            let pull = max(drag, 0)
            // proto.js openSheet fits short sheets to content and promotes overflow to full height.
            let medium = travel * 0.62
            let full = max(CheinHit.minimum, travel - CheinSpace.rowHeight)
            let handleHeight = CheinRadius.sheet
            let measured = contentHeight > 0 ? contentHeight + handleHeight : medium
            let limit = measured <= medium ? min(measured, full) : full
            let scrim = (shown ? 1 : 0) * max(0, 1 - pull / limit)
            ZStack(alignment: .bottom) {
                Color.clear
                    .contentShape(Rectangle())
                    .background(CheinColor.ground.opacity(0.45 * scrim).ignoresSafeArea())
                    .onTapGesture { dismiss(travel: travel) }
                    .accessibilityHidden(true)
                VStack(spacing: L12Metric.none) {
                    Capsule()
                        .fill(CheinColor.textPrimary.opacity(0.3))
                        .frame(width: CheinSpace.side * 2 + L12Metric.hair, height: L12Metric.hair)
                        .padding(.top, L12Metric.tight)
                        .frame(maxWidth: .infinity, minHeight: handleHeight, alignment: .top)
                        .accessibilityLabel(CheinCopy(zh: "调整高度", en: "Adjust height").text(lang))
                    ScrollView {
                        VStack(spacing: 0) {
                            content { dismiss(travel: travel) }
                        }
                        .frame(maxWidth: .infinity)
                        .background {
                            GeometryReader { body in
                                Color.clear.preference(key: L12PanelKey.self, value: body.size.height)
                            }
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: max(0, limit - handleHeight))
                }
                .background {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .opacity(glassOn ? 1 : 0)
                }
                .clipShape(CheinRadius.continuous(CheinRadius.sheet))
                .padding(.horizontal, L12Metric.tight)
                .padding(.bottom, L12Metric.tight)
                .offset(y: (shown ? 0 : travel) + drag)
                .scaleEffect(covered ? 0.92 : 1, anchor: .bottom)
                .offset(y: covered ? L12Metric.tight : 0)
                .coordinateSpace(name: "l12sheet")
                .simultaneousGesture(pullGesture(travel: travel, panelHeight: limit))
                .allowsHitTesting(!covered)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { dismiss(travel: travel) }
                .accessibilityHidden(covered)
            }
            .onPreferenceChange(L12PanelKey.self) { contentHeight = $0 }
            .animation(reduceMotion ? nil : CheinMotion.sheet, value: covered)
        }
        .ignoresSafeArea(.container)
        .preference(key: CheinInnerNavigation.self, value: true)
        .onAppear {
            withAnimation(reduceMotion ? nil : CheinMotion.sheet) { shown = true }
            withAnimation(reduceMotion ? nil : CheinMotion.glass) { glassOn = true }
        }
    }

    private func pullGesture(travel: CGFloat, panelHeight: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: L12Metric.tight, coordinateSpace: .named("l12sheet"))
            .onChanged { value in
                guard value.startLocation.y < CheinHit.minimum * 2 else { return }
                if dragging == false {
                    dragging = true
                    settle?.cancel()
                    settle = nil
                    dismissed = false
                    dragOrigin = drag
                    var reveal = Transaction()
                    reveal.disablesAnimations = true
                    withTransaction(reveal) {
                        shown = true
                        glassOn = true
                    }
                }
                let raw = dragOrigin + value.translation.height
                let next = raw < 0 ? raw / 3 : raw
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { drag = next }
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let projected = max(dragOrigin + value.translation.height, dragOrigin + value.predictedEndTranslation.height)
                let velocity = value.velocity.height
                if projected > max(panelHeight, 1) * 0.5 {
                    dismiss(travel: travel, velocity: velocity)
                } else {
                    let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.sheet : L12Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity))
                    withAnimation(motion) { drag = 0 }
                }
            }
    }

    private func dismiss(travel: CGFloat, velocity: CGFloat = 0) {
        guard !dismissed else { return }
        dismissed = true
        let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.sheet : L12Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity))
        withAnimation(motion) { drag = travel }
        withAnimation(reduceMotion ? nil : CheinMotion.glass) { glassOn = false }
        settle = Task { @MainActor in
            if !reduceMotion { try? await Task.sleep(nanoseconds: 340_000_000) }
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }
}
