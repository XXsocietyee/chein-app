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
        "club-enroll", "club-join-requests", "club-roles", "club-group-code", "club-notify", "club-transfer", "club-ai-plan",
        "club-calendar", "meetup-checkin"
    ]

    /// zz-club3 `chanFor(clubId)`: the channel conversation bound to a club (`P.chan.convs`: c1 → 外滩夜行俱乐部,
    /// c2 → 苏州河摄影社), falling back to c1.
    static func channel(for clubID: String) -> String {
        ["c1", "c2"].contains(clubID) ? clubID : "c1"
    }
}

/// The pushed page: the owning lane's real screen via `CheinRoutedPage`; the system back and swipe pop it.
struct L08DtPushedPage: View {
    let push: L08DtPush
    @Environment(\.cheinSessionPage) private var sessionPage
    @Environment(\.cheinLang) private var lang

    var body: some View {
        page
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinPaper.ground)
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

    /// Previews and unit tests run without the app resolver: a plain titled page.
    private var fallback: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Image(systemName: "arrow.right.circle")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinPaper.card, in: Circle())
                .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(CheinPaper.ground)
        .navigationTitle(L08ExternalTitle.title(push.page).text(lang))
    }

    /// An App session page (e.g. the club group chat) sits under this stack's system bar, whose back pops it.
    private var sessionBacked: Bool {
        sessionPage != nil && (push.page == "club-chat" || CheinSessionPage.pathUnlessNative(for: push.page) != nil)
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
        return primary ? CheinPaper.onPrimary : CheinPaper.ink
    }

    private var fill: Color {
        if destructive { return CheinColor.destructive.opacity(0.16) }
        return primary ? CheinPaper.primary : CheinColor.secondaryFill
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
                        .foregroundStyle(selected == index ? CheinPaper.ink : CheinPaper.ink3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .overlay(alignment: .bottom) {
                            if selected == index {
                                Capsule()
                                    .fill(CheinPaper.ink)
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
                .fill(CheinPaper.ink.opacity(0.08))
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

// MARK: - centred state tile (c7 `.state-box`: icon tile on soft rings, title, one line, one action)

/// club-detail's empty / error / gone tile: a 64 pt card tile (20 pt corners, hairline, soft shadow) on two faint
/// rings (+20 / +42 pt), a 20 pt bold title, one 15 pt ink3 line and one intrinsic-width 44 pt primary capsule.
/// Lane-private until the kit has it (kit request: `CheinStateTile`).
struct L08DtStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var primary: CheinCopy? = nil
    var onPrimary: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(width: 64, height: 64)
                .background(CheinPaper.card, in: CheinRadius.continuous(20))
                .overlay(CheinRadius.continuous(20).strokeBorder(CheinPaper.line, lineWidth: 0.5))
                .shadow(color: CheinPaper.ink.opacity(0.08), radius: 12, y: 8)
                .background {
                    ZStack {
                        Circle().strokeBorder(CheinPaper.line, lineWidth: 1).frame(width: 104, height: 104)
                        Circle().strokeBorder(CheinPaper.line.opacity(0.5), lineWidth: 1).frame(width: 148, height: 148)
                    }
                }
                .padding(.vertical, 42)
                .padding(.bottom, -32)
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let primary, let onPrimary {
                Button(action: onPrimary) {
                    Text(primary.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .padding(.horizontal, 22)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinPaper.primary, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(L08PressStyle())
                .padding(.top, 14)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.vertical, 28)
        .padding(.horizontal, CheinSpace.side)
    }
}
