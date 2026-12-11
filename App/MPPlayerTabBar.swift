import SwiftUI
import UIKit

// vf-home-search 12-11 (owner: ≥ 98 % like the mini-program): the player root tab bar drawn as the MP in-page
// `components/tabBar` (the `custom-tab-bar` shim renders nothing; app.json `tabBar.custom` only hides WeChat's own bar).
//
// MP `components/tabBar` (dark + monochrome, player CONSUMER_LIST):
//   · five icon-only items 首页 · 漫游 · 发布 · 俱乐部 · 我的 (`icon_tab_*.svg`, filled `*_on` when selected), no labels;
//   · icon 64rpx; idle white at 60 %, selected in the reserved tab brand hue (UI-03), on a 112 × 64rpx pill `--cy-comp-tabbar-pill`
//     rgba(122,92,255,.22) that grows from 60 % width on the standard spring;
//   · press: the icon dips to .86 and springs back on the bouncy spring; Reduce Motion fades only;
//   · bar padding 16rpx 12rpx, bottom 16rpx + safe area, no border / blur, background
//     linear-gradient(to top, rgba(0,0,0,.78) 0 %, rgba(0,0,0,.35) 55 %, transparent 100 %);
//   · 首页 passes `raised=false` on its first screen: the bar slides down (translateY 140 %, opacity 0) until the page
//     scrolls past 120 px (`_navUp`).
// The system `TabView` stays underneath (`cyCapsuleTabRoot()` on every tab root), as before.

/// rpx → pt on the current screen (MP: 750 rpx = the window width).
enum MPMetrics {
    @MainActor static var screenWidth: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let width = scene?.windows.first(where: \.isKeyWindow)?.bounds.width ?? scene?.screen.bounds.width ?? 393
        return width > 0 ? width : 393
    }

    @MainActor static func rpx(_ value: CGFloat) -> CGFloat { value * screenWidth / 750 }

    /// `value` rpx inside a container `width` pt wide (pages that already know their width).
    static func rpx(_ value: CGFloat, width: CGFloat) -> CGFloat { value * width / 750 }
}

/// 首页 asks for the lowered bar (MP `raised=false` while `scrollTop <= 120`). Only the 首页 tab's value is used.
struct MPHomeTabBarLoweredKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// The MP player bar.
struct MPPlayerTabBar: View {
    @Binding var selection: RootTab
    var raised: Bool = true
    /// 频道 is not a tab in the MP bar; it stays reachable from the 俱乐部 item's context menu and a VoiceOver action.
    var onChannel: (() -> Void)? = nil

    @Environment(\.cyPalette) private var palette
    @QuestifyReduceMotion private var reduceMotion

    private static let gradientBottom = Color.black.opacity(0.78)
    private static let gradientMiddle = Color.black.opacity(0.35)
    private static let pillAlpha: Double = 0.22
    private static let idleAlpha: Double = Theme.MiniProgramChrome.tabUnselectedOpacity

    var body: some View {
        HStack(spacing: 0) {
            ForEach(RootTab.playerTabs, id: \.self) { tab in
                cell(tab)
            }
        }
        .padding(.horizontal, MPMetrics.rpx(12))
        .padding(.top, MPMetrics.rpx(16))
        .padding(.bottom, MPMetrics.rpx(16))
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(
                stops: [
                    .init(color: Self.gradientBottom, location: 0),
                    .init(color: Self.gradientMiddle, location: 0.55),
                    .init(color: Color.black.opacity(0), location: 1)
                ],
                startPoint: .bottom,
                endPoint: .top
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
        // MP `.is-down`: translateY(140 %) + opacity 0 over --cy-motion-slow; Reduce Motion only fades.
        .offset(y: raised || reduceMotion ? 0 : MPMetrics.rpx(104) * 1.4 + 34)
        .opacity(raised ? 1 : 0)
        .allowsHitTesting(raised)
        .accessibilityHidden(!raised)
        .animation(reduceMotion ? CYMotion.Token.exit.reduced : CYMotion.token(.smooth, reduceMotion: false), value: raised)
        .cyHaptic(.impactLight, trigger: selection)
    }

    private func cell(_ tab: RootTab) -> some View {
        let isOn = tab == selection
        return Button {
            selection = tab
        } label: {
            MPPlayerTabCell(tab: tab, isOn: isOn, selectedTint: palette.avatarRing, pillAlpha: Self.pillAlpha,
                            idleAlpha: Self.idleAlpha)
        }
        .buttonStyle(CYPressButtonStyle())
        .accessibilityLabel(Text(LocalizedStringKey(tab.playerTitleKey)))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("rootTabBar.tab.player.\(tab.rawValue)")
        .accessibilityShowsLargeContentViewer {
            Label(LocalizedStringKey(tab.playerTitleKey), systemImage: tab.nativeSystemImage)
        }
        .modifier(MPChannelEntry(isClub: tab == .club, onChannel: onChannel))
    }
}

/// 频道 on the 俱乐部 item: long press / VoiceOver action (the MP reaches 频道 from the 俱乐部 list, not the bar).
private struct MPChannelEntry: ViewModifier {
    let isClub: Bool
    let onChannel: (() -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if isClub, let onChannel {
            content
                .contextMenu {
                    Button(action: onChannel) {
                        Label("messaging.segment.channels", systemImage: "bubble.left.and.bubble.right")
                    }
                    .accessibilityIdentifier("rootTabBar.channel")
                }
                .accessibilityAction(named: Text("messaging.segment.channels"), onChannel)
        } else {
            content
        }
    }
}

/// One MP tab item: the pill behind the icon, the outline / filled icon, the press dip.
private struct MPPlayerTabCell: View {
    let tab: RootTab
    let isOn: Bool
    let selectedTint: Color
    let pillAlpha: Double
    let idleAlpha: Double

    @Environment(\.cyIsPressed) private var pressed
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        ZStack {
            if isOn {
                Capsule()
                    .fill(selectedTint.opacity(pillAlpha))
                    .frame(width: MPMetrics.rpx(112), height: MPMetrics.rpx(64))
                    .transition(.mpTabPill(reduceMotion: reduceMotion))
            }
            Image(decorative: iconName)
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: MPMetrics.rpx(64), height: MPMetrics.rpx(64))
                .foregroundStyle(isOn ? selectedTint : Color.white)
                .opacity(isOn ? 1 : idleAlpha)
                .scaleEffect(pressed && !reduceMotion ? 0.86 : 1)
                .animation(pressed ? CYMotion.pressIn : CYMotion.Strength.bouncy.animation, value: pressed)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: max(MPMetrics.rpx(88), Theme.MiniProgramChrome.minHit))
        .animation(CYMotion.Strength.standard.resolved(reduceMotion: reduceMotion), value: isOn)
        .contentShape(Rectangle())
    }

    /// MP CONSUMER_LIST art: `icon_tab_<name>.svg`, filled `icon_tab_<name>_on.svg` when selected.
    /// The same catalog art as `MPAsset.TabIcon.iconTab*` (decorative: the button carries the tab name).
    private var iconName: String {
        let name: String
        switch tab {
        case .home: name = "images_icon_tab_home"
        case .roam: name = "images_icon_tab_roam"
        case .publish: name = "images_icon_tab_template"
        case .club: name = "images_icon_tab_club"
        case .mine: name = "images_icon_tab_mine"
        }
        return isOn ? name + "_on" : name
    }
}

private struct MPTabPillGrow: ViewModifier {
    let width: CGFloat
    let opacity: Double
    func body(content: Content) -> some View {
        content.scaleEffect(x: width, y: 1).opacity(opacity)
    }
}

private extension AnyTransition {
    /// MP `.tabbar__pill`: in from scaleX .6 on the standard spring, out as a plain fade; fade only under Reduce Motion.
    static func mpTabPill(reduceMotion: Bool) -> AnyTransition {
        let fadeOut = AnyTransition.opacity.animation(CYMotion.Token.exit.reduced)
        if reduceMotion { return .asymmetric(insertion: fadeOut, removal: fadeOut) }
        let grow = AnyTransition.modifier(active: MPTabPillGrow(width: 0.6, opacity: 0), identity: MPTabPillGrow(width: 1, opacity: 1))
        return .asymmetric(insertion: grow.animation(CYMotion.Strength.standard.animation), removal: fadeOut)
    }
}

/// The MP bar over the player `TabView`, with the 频道 destination (tier-3 full-screen glass cover; its page has its own close).
struct MPPlayerTabBarHost<Channel: View>: ViewModifier {
    @Binding var selection: RootTab
    let channel: (@escaping () -> Void) -> Channel

    @State private var showsChannel = false
    @State private var homeLowered = false

    init(selection: Binding<RootTab>, @ViewBuilder channel: @escaping (@escaping () -> Void) -> Channel) {
        self._selection = selection
        self.channel = channel
    }

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(MPHomeTabBarLoweredKey.self) { value in
                homeLowered = value
            }
            .cyCapsuleTabBar {
                MPPlayerTabBar(selection: $selection, raised: !(selection == .home && homeLowered), onChannel: openChannel)
            }
            .cyFullScreenGlassCover(isPresented: $showsChannel) {
                channel(closeChannel)
            }
    }

    private func openChannel() { showsChannel = true }

    private func closeChannel() { showsChannel = false }
}
