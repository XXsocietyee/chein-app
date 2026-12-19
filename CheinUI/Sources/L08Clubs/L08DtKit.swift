import CheinRoute
import SwiftUI
import CheinDesign
import CheinAssets

// MARK: - club-detail cross-lane pushes with the prototype's params

/// A page pushed from 俱乐部详情 that another lane owns, with the params the prototype passes
/// (`data-push="friend-profile" data-params='{"name":"阿柚"}'` …). `L08Session.open` only carries a page id
/// and a state, so club-detail pushes these through its own `navigationDestination(item:)`.
struct L08DtPush: Hashable {
    let page: String
    let state: String
    let params: [String: String]
    let token: Int
}

enum L08DtLane {
    /// Pages this lane renders itself (`pages.txt`); they go through `L08Session.open` so they keep the session.
    static let pages: Set<String> = [
        "club-detail", "club-members", "club-mine", "club-badges", "club-apply", "club-create", "club-edit",
        "club-enroll", "club-join-requests", "club-roles", "club-group-code", "club-notify", "club-transfer", "club-ai-plan"
    ]

    /// zz-club3 `chanFor(clubId)`: the channel conversation bound to a club (`P.chan.convs`: c1 → 外滩夜行俱乐部,
    /// c2 → 苏州河摄影社), falling back to c1.
    static func channel(for clubID: String) -> String {
        ["c1", "c2"].contains(clubID) ? clubID : "c1"
    }
}

/// The pushed page: the owning lane's real screen via `CheinRoutedPage`, with an edge swipe-back that pops this
/// destination (`dismiss`), the same velocity rule as `L08SwipeBack`.
struct L08DtPushedPage: View {
    let push: L08DtPush
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var drag: CGFloat = 0
    @State private var width: CGFloat = 1
    @State private var armed = false
    @State private var childHandlesBack = false
    @State private var snapArmed = false
    @State private var snapTick = 0
    @State private var popToken = 0
    /// Pushed onto a real stack: the system edge swipe pops this page, so the drag below must not pop it again.
    @Environment(\.isPresented) private var systemPops

    var body: some View {
        page
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground)
        .offset(x: drag)
        .cheinHaptic(.selection, trigger: snapTick)
        .background {
            GeometryReader { geo in
                CheinColor.ground.opacity(0)
                    .onAppear { width = max(geo.size.width, 1) }
                    .onChange(of: geo.size.width) { _, new in width = max(new, 1) }
            }
        }
        .onPreferenceChange(CheinInnerNavigation.self) { childHandlesBack = $0 }
        .simultaneousGesture(edge, including: childHandlesBack || systemPops ? .subviews : .all)
        .preference(key: CheinInnerNavigation.self, value: true)
        .environment(\.l08Root, false)
        .environment(\.cheinSystemBack, sessionBacked)
    }

    @ViewBuilder private var page: some View {
        if push.page == "club-chat", let sessionPage, let id = push.params["id"] {
            sessionPage(CheinSessionPage.clubChat(id: id))
        } else if push.page == "member-profile", let sessionPage, let id = push.params["id"] {
            sessionPage(CheinSessionPage.memberProfile(id: id))
        } else {
            CheinRoutedPage(id: push.page, state: push.state, params: push.params) {
                fallback
            }
        }
    }

    /// Previews and unit tests run without the app resolver: a plain titled page with a working back.
    private var fallback: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            CheinBackButton { dismiss() }
            Image(systemName: "arrow.right.circle")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.surface, in: Circle())
                .padding(.horizontal, CheinSpace.side)
            Text(L08ExternalTitle.title(push.page).text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CheinColor.ground)
    }

    @Environment(\.cheinSessionPage) private var hostPage
    /// An App session page (e.g. the club group chat) sits under this stack's system bar, whose back pops it.
    private var sessionBacked: Bool {
        hostPage != nil && (push.page == "club-chat" || CheinSessionPage.pathUnlessNative(for: push.page) != nil)
    }

    private var edge: some Gesture {
        DragGesture(minimumDistance: CheinRadius.s, coordinateSpace: .local)
            .onChanged { value in
                let fromEdge = value.startLocation.x <= CheinSpace.side + CheinRadius.xs
                let horizontal = abs(value.translation.width) > abs(value.translation.height)
                if !armed {
                    guard fromEdge, horizontal, value.translation.width > 0 else { return }
                    armed = true
                    popToken += 1
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L08Feel.resist(value.translation.width, range: 0...CGFloat.greatestFiniteMagnitude)
                }
                let inZone = value.translation.width > width * 0.5
                if inZone, snapArmed == false {
                    snapArmed = true
                    snapTick += 1
                } else if inZone == false {
                    snapArmed = false
                }
            }
            .onEnded { value in
                let wasArmed = armed
                armed = false
                guard wasArmed else { return }
                let projected = value.predictedEndTranslation.width
                if projected > width * 0.5 {
                    if snapArmed == false { snapTick += 1 }
                    snapArmed = false
                    popToken += 1
                    let token = popToken
                    withAnimation(L08Feel.release(CheinMotion.swipeBackFinish, response: 0.32, dampingFraction: 1, velocity: value.velocity.width)) {
                        drag = width
                    } completion: {
                        guard token == popToken else { return }
                        drag = 0
                        guard !childHandlesBack else { return }
                        dismiss()
                    }
                } else {
                    snapArmed = false
                    withAnimation(L08Feel.release(CheinMotion.swipeBackCancel, response: 0.36, dampingFraction: 0.84, velocity: value.velocity.width)) {
                        drag = 0
                    }
                }
            }
    }
}

// MARK: - busy pill (A.busy: the label gives way to a spinner for 700–900 ms, then the action runs)

struct L08DtBusyPill: View {
    let title: String
    var primary: Bool = true
    var destructive: Bool = false
    var busy: Bool = false
    var haptic: CheinHaptic = .light
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            action()
        } label: {
            ZStack {
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView()
                        .tint(ink)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L08PressStyle())
        .cheinHaptic(haptic, trigger: taps)
        .accessibilityAddTraits(busy ? .updatesFrequently : [])
    }

    private var ink: Color {
        if destructive { return CheinColor.destructive }
        return primary ? CheinColor.primaryText : CheinColor.textPrimary
    }

    private var fill: Color {
        if destructive { return CheinColor.destructive.opacity(0.16) }
        return primary ? CheinColor.primaryFill : CheinColor.secondaryFill
    }
}

/// `.cyt-fill` tab bar of the club page: equal-width 44 pt tabs, a 36 pt × 3 pt bar under the selected label that
/// springs across (left .42s cubic-bezier(.3,1.35,.5,1)), and a hairline under the whole bar.
struct L08DtFillTabs: View {
    let labels: [CheinCopy]
    let selected: Int
    let select: (Int) -> Void
    @Environment(\.cheinLang) private var lang
    @Namespace private var bar

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                Button {
                    select(index)
                } label: {
                    Text(label.text(lang))
                        .font(.chein(.subhead, weight: selected == index ? .bold : .semibold))
                        .foregroundStyle(selected == index ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if selected == index {
                                Capsule()
                                    .fill(CheinColor.textPrimary)
                                    .frame(width: 36, height: 3)
                                    .matchedGeometryEffect(id: "l08dt-tab-bar", in: bar)
                                    .offset(y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L08PressStyle())
                .accessibilityAddTraits(selected == index ? .isSelected : [])
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 1)
        }
        .animation(CheinMotion.pop, value: selected)
        .accessibilityElement(children: .contain)
    }
}

/// `.clubs-a-now .k i`: a 7 pt green dot that breathes (clubs-a-pulse 1.6 s, opacity 1 → .3).
struct L08DtPulseDot: View {
    @State private var dim = false

    var body: some View {
        Circle()
            .fill(CheinColor.success)
            .frame(width: 7, height: 7)
            .opacity(dim ? 0.3 : 1)
            .onAppear {
                withAnimation(CheinMotion.sheet.speed(0.25).repeatForever(autoreverses: true)) { dim = true }
            }
            .accessibilityHidden(true)
    }
}
