import SwiftUI

// G11 design system v2 (DESIGN-SYSTEM.md §6.9, reference docs/design-ref/refs-1201/tabbar.jpg): the capsule tab bar.
//
// Player: two floating glass capsules. Left: 首页 · 漫游 · 俱乐部 (icon + label, selected tab highlighted).
// Right: the user's avatar (= 我的). Tapping the avatar springs it open into 频道 · 发布 · 我的, and the left
// capsule shrinks to icons while it is open.
// Merchant: its five tabs in one capsule of the same style, light.
//
// The system `TabView` stays underneath and keeps every tab's navigation and scroll state; its own bar is hidden
// by `cyCapsuleTabRoot()` on each tab root, and `CYCapsuleTabBarHost` draws this bar over it. A pushed page hides
// the bar the same way as before (`cyHideTabBar()` / `cyPushedChrome()`).

/// One entry of a capsule tab bar.
struct CYCapsuleTabItem<ID: Hashable>: Identifiable {
    let id: ID
    /// Catalog key of the label.
    let titleKey: String
    /// SF Symbol; ignored when `art` is set.
    let systemImage: String
    /// Mini-program tab art (idle / selected), where the role has its own icon set.
    var art: CYDomainTabIcon? = nil
    /// Accessibility identifier (the same ids the system tab items carried).
    let identifier: String
}

/// One glass capsule holding tab buttons. `compact` shows icons only.
struct CYCapsuleTabRow<ID: Hashable>: View {
    let items: [CYCapsuleTabItem<ID>]
    let selection: ID?
    var compact: Bool = false
    /// Set inside a `CYGlassMorphContainer` so the capsule morphs with its neighbour on iOS 26.
    var morph: Namespace.ID? = nil
    let onSelect: (ID) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    /// Labels drop at accessibility text sizes; the large content viewer shows them on a long press.
    private var iconsOnly: Bool { compact || typeSize.isAccessibilitySize }

    var body: some View {
        HStack(spacing: CYDS.Space.x1) {
            ForEach(items) { item in
                cell(item)
            }
        }
        .padding(.horizontal, CYDS.Space.x2)
        .frame(height: CYDS.Size.tabBar)
        .modifier(CYCapsuleGlass(id: "cy.tabbar.left", morph: morph))
    }

    private func cell(_ item: CYCapsuleTabItem<ID>) -> some View {
        let isOn = item.id == selection
        return Button {
            onSelect(item.id)
        } label: {
            CYCapsuleTabLabel(item: item, isOn: isOn, iconsOnly: iconsOnly)
        }
        // Publishes the pressed state to the label, where only the icon dips.
        .buttonStyle(CYPressButtonStyle())
        .accessibilityIdentifier(item.identifier)
        .accessibilityLabel(Text(LocalizedStringKey(item.titleKey)))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityShowsLargeContentViewer {
            Label(LocalizedStringKey(item.titleKey), systemImage: item.systemImage)
        }
    }
}

/// Icon over label; the selected entry sits on a soft capsule. Touching an entry dips its icon to 0.86 and lets it
/// spring back on the bouncy spring; the capsule grows in from 60 % width (motion-components prototype §3).
private struct CYCapsuleTabLabel<ID: Hashable>: View {
    let item: CYCapsuleTabItem<ID>
    let isOn: Bool
    let iconsOnly: Bool

    @Environment(\.cyIsPressed) private var pressed
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        VStack(spacing: 2) {
            icon
                .frame(height: 22)
                .scaleEffect(pressed && !reduceMotion ? 0.86 : 1)
                .animation(pressed ? CYMotion.pressIn : CYMotion.Strength.bouncy.animation, value: pressed)
            if !iconsOnly {
                Text(LocalizedStringKey(item.titleKey))
                    .cyText(.caption, weight: .medium)
                    .lineLimit(1)
            }
        }
        // MP tab bar (owner 12-11): idle entries at 60 % opacity, the selected one full on the soft
        // `--cy-comp-tabbar-pill` capsule.
        .foregroundStyle(CYDS.Tone.text)
        .opacity(isOn ? 1 : 0.6)
        .frame(minWidth: iconsOnly ? CYDS.Size.touch : 56, minHeight: CYDS.Size.touch)
        .padding(.horizontal, CYDS.Space.x1)
        .background {
            if isOn {
                Capsule().fill(CYMPSurface.tabPill)
                    .transition(.cyTabPill(reduceMotion: reduceMotion))
            }
        }
        .animation(CYMotion.Strength.standard.resolved(reduceMotion: reduceMotion), value: isOn)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var icon: some View {
        if let art = item.art {
            art.image(selected: isOn)
                .accessibilityHidden(true)
        } else {
            Image(systemName: item.systemImage)
                .symbolVariant(isOn ? .fill : .none)
                .cyText(.cardTitle)
                .accessibilityHidden(true)
        }
    }
}

/// The selected-tab capsule: grows from 60 % width on the standard spring; leaves as a plain fade. Fade only under
/// Reduce Motion.
private struct CYTabPillGrow: ViewModifier {
    let width: CGFloat
    let opacity: Double
    func body(content: Content) -> some View {
        content.scaleEffect(x: width, y: 1).opacity(opacity)
    }
}

private extension AnyTransition {
    static func cyTabPill(reduceMotion: Bool) -> AnyTransition {
        let fadeOut = AnyTransition.opacity.animation(CYMotion.Token.exit.reduced)
        if reduceMotion { return .asymmetric(insertion: AnyTransition.opacity.animation(CYMotion.Token.exit.reduced), removal: fadeOut) }
        let grow = AnyTransition.modifier(active: CYTabPillGrow(width: 0.6, opacity: 0), identity: CYTabPillGrow(width: 1, opacity: 1))
        return .asymmetric(insertion: grow.animation(CYMotion.Strength.standard.animation), removal: fadeOut)
    }
}

/// The capsule's native glass, with a morph id when it sits in a `CYGlassMorphContainer`.
private struct CYCapsuleGlass: ViewModifier {
    let id: String
    let morph: Namespace.ID?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let morph {
            content.cyGlass(in: Capsule(), id: id, namespace: morph)
        } else {
            content.cyGlass(in: Capsule())
        }
    }
}

// MARK: - Player bar

/// The player tab bar: left capsule 首页 · 漫游 · 俱乐部, right capsule the avatar, which opens into
/// 频道 · 发布 · 我的. `onChannel` opens the channel destination (it is not a tab).
struct CYPlayerTabBar<Avatar: View>: View {
    @Binding private var selection: RootTab
    private let onChannel: () -> Void
    private let avatar: Avatar

    @State private var expanded = false
    @Namespace private var morph
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(selection: Binding<RootTab>, onChannel: @escaping () -> Void, @ViewBuilder avatar: () -> Avatar) {
        self._selection = selection
        self.onChannel = onChannel
        self.avatar = avatar()
    }

    static var leftItems: [CYCapsuleTabItem<RootTab>] {
        [
            CYCapsuleTabItem(id: .home, titleKey: RootTab.home.playerTitleKey, systemImage: RootTab.home.nativeSystemImage, identifier: "rootTabBar.tab.player.0"),
            CYCapsuleTabItem(id: .roam, titleKey: RootTab.roam.playerTitleKey, systemImage: RootTab.roam.nativeSystemImage, identifier: "rootTabBar.tab.player.1"),
            CYCapsuleTabItem(id: .club, titleKey: RootTab.club.playerTitleKey, systemImage: RootTab.club.nativeSystemImage, identifier: "rootTabBar.tab.player.3")
        ]
    }

    var body: some View {
        // iOS 26: one GlassEffectContainer, so the avatar capsule grows into 频道 · 发布 · 我的 as Liquid Glass
        // (`glassEffectID`) while the left capsule shrinks to icons.
        CYGlassMorphContainer {
            HStack(spacing: CYDS.Space.x3) {
                CYCapsuleTabRow(items: CYPlayerTabBar.leftItems, selection: selection, compact: expanded, morph: morph, onSelect: selectLeft)
                Spacer(minLength: 0)
                rightCapsule
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.bottom, CYDS.Space.x1)
        .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.82), value: expanded)
        // One light tap on a tab change, through the in-app haptics switch.
        .cyHaptic(.impactLight, trigger: selection)
        .cyHaptic(.impactLight, trigger: expanded)
    }

    private var rightCapsule: some View {
        HStack(spacing: CYDS.Space.x1) {
            if expanded {
                extra(titleKey: "messaging.segment.channels", systemImage: "bubble.left.and.bubble.right",
                      identifier: "rootTabBar.channel", isOn: false, action: openChannel)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                extra(titleKey: RootTab.publish.playerTitleKey, systemImage: "plus",
                      identifier: "rootTabBar.tab.player.2", isOn: selection == .publish, action: openPublish)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            avatarButton
        }
        .padding(.horizontal, CYDS.Space.x2)
        .frame(height: CYDS.Size.tabBar)
        .modifier(CYCapsuleGlass(id: "cy.tabbar.right", morph: morph))
    }

    private func extra(titleKey: String, systemImage: String, identifier: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        let item = CYCapsuleTabItem(id: identifier, titleKey: titleKey, systemImage: systemImage, identifier: identifier)
        return Button(action: action) {
            CYCapsuleTabLabel(item: item, isOn: isOn, iconsOnly: false)
        }
        .buttonStyle(CYPressButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(Text(LocalizedStringKey(titleKey)))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Closed: the avatar alone; a tap opens the capsule. Open: the avatar is 我的.
    private var avatarButton: some View {
        let isMine = selection == .mine
        return Button(action: tapAvatar) {
            VStack(spacing: 2) {
                avatar
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
                    .overlay {
                        if isMine {
                            Circle().strokeBorder(CYDS.Tone.text, lineWidth: 2)
                        }
                    }
                if expanded {
                    Text(LocalizedStringKey(RootTab.mine.playerTitleKey))
                        .cyText(.caption, weight: .medium)
                        .lineLimit(1)
                        .foregroundStyle(isMine ? CYDS.Tone.text : CYDS.Tone.text2)
                }
            }
            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(expanded ? "rootTabBar.tab.player.4" : "rootTabBar.avatar")
        .accessibilityLabel(Text(LocalizedStringKey(RootTab.mine.playerTitleKey)))
        .accessibilityAddTraits(isMine ? .isSelected : [])
        // VoiceOver reaches 我的 in one step without opening the capsule first.
        .accessibilityAction(named: Text(LocalizedStringKey(RootTab.mine.playerTitleKey)), openMine)
    }

    private func selectLeft(_ tab: RootTab) {
        expanded = false
        selection = tab
    }

    private func tapAvatar() {
        if expanded {
            openMine()
        } else {
            expanded = true
        }
    }

    private func openMine() {
        expanded = false
        selection = .mine
    }

    private func openPublish() {
        expanded = false
        selection = .publish
    }

    private func openChannel() {
        expanded = false
        onChannel()
    }
}

// MARK: - Hosting

extension View {
    /// Apply to the root view of every tab of a `TabView` that shows a capsule tab bar: hides the system tab bar
    /// and keeps the bottom of the page clear of the floating capsules while they are visible.
    func cyCapsuleTabRoot() -> some View {
        modifier(CYCapsuleTabRootModifier())
    }

    /// Apply to the `TabView`: draws `bar` floating at the bottom while no pushed page hides the tab bar.
    func cyCapsuleTabBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        modifier(CYCapsuleTabBarHost(bar: bar()))
    }
}

private struct CYCapsuleTabRootModifier: ViewModifier {
    @Environment(\.cyTabBarHidden) private var hidden

    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .tabBar)
            .safeAreaPadding(.bottom, hidden ? 0 : CYDS.Size.tabBarClearance)
    }
}

private struct CYCapsuleTabBarHost<Bar: View>: ViewModifier {
    let bar: Bar
    @State private var hidden = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(bar: Bar) {
        self.bar = bar
    }

    func body(content: Content) -> some View {
        content
            .environment(\.cyTabBarHidden, hidden)
            .onPreferenceChange(CYTabBarHiddenPreferenceKey.self) { value in
                hidden = value
            }
            .overlay(alignment: .bottom) {
                if !hidden {
                    bar
                        .ignoresSafeArea(.keyboard, edges: .bottom)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: hidden)
    }
}

/// The player bar with its avatar and the channel destination, as one modifier for the player `TabView`.
struct CYPlayerTabBarHost<Channel: View>: ViewModifier {
    @Binding private var selection: RootTab
    private let avatarURL: URL?
    private let avatarName: String
    private let channel: (@escaping () -> Void) -> Channel

    @State private var showsChannel = false

    /// `channel` builds the 频道 destination; call its argument to close it.
    init(
        selection: Binding<RootTab>,
        avatarURL: URL?,
        avatarName: String,
        @ViewBuilder channel: @escaping (@escaping () -> Void) -> Channel
    ) {
        self._selection = selection
        self.avatarURL = avatarURL
        self.avatarName = avatarName
        self.channel = channel
    }

    func body(content: Content) -> some View {
        content
            .cyCapsuleTabBar {
                CYPlayerTabBar(selection: $selection, onChannel: openChannel) {
                    CYAvatarView(url: avatarURL, name: avatarName, size: .sm)
                }
            }
            .cyFullScreenCover(isPresented: $showsChannel) {
                channel(closeChannel)
            }
    }

    private func openChannel() {
        showsChannel = true
    }

    private func closeChannel() {
        showsChannel = false
    }
}
