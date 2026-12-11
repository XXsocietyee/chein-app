import SwiftUI
import UIKit

/// Lane vf-profile-settings (12-11): mini-program literals for 我的 / 设置 / 关于 / 营销 / 个人资料 / 公开主页 and the
/// 漫游工具 pages that no CYDS token covers. Colours, type and button styles come from CYDS (re-pointed to the MP
/// tokens by lane mp-tokens); only sizes the tokens do not carry live here, each with its wxss source.
/// Unit rule (mini-program): rpx → pt = rpx × screenWidth / 750; px → pt 1:1.
enum ProfileSettingsMP {
    /// The width the MP's rpx unit is relative to (the window scene's screen; 390 pt before a scene exists or off
    /// the main thread). Nonisolated so styles and views in any isolation can read it.
    static var screenWidth: CGFloat {
        guard Thread.isMainThread else { return 390 }
        return MainActor.assumeIsolated {
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            return scene?.screen.bounds.width ?? 390
        }
    }

    /// rpx → pt.
    static func rpx(_ value: CGFloat) -> CGFloat { value * screenWidth / 750 }

    // MARK: components/cy/cell + tokens.wxss --cy-comp-cell-*

    /// --cy-comp-cell-pad-x 32rpx.
    static var cellPadX: CGFloat { rpx(32) }
    /// --cy-comp-cell-min-h 96rpx.
    static var cellMinHeight: CGFloat { rpx(96) }
    /// .cell gap: --cy-space-3 (24rpx).
    static var cellGap: CGFloat { rpx(24) }
    /// .cell__icon 44rpx.
    static var cellIcon: CGFloat { rpx(44) }
    /// .cell__chevron cy-icon size 32rpx.
    static var chevron: CGFloat { rpx(32) }
    /// .cell__hairline: 1px --cy-color-border-subtle (rgba(255,255,255,.08)).
    static let hairline = Color.white.opacity(0.08)

    // MARK: pages/shezhi/shezhi.wxss

    /// .sz-menu: --cy-comp-cell-min-h 112rpx.
    static var settingsRowMinHeight: CGFloat { rpx(112) }
    /// .sz-menu gap: --cy-space-2 (16rpx).
    static var settingsRowGap: CGFloat { rpx(16) }
    /// .sz-logout margin-top: --cy-space-4 (32rpx).
    static var settingsLogoutTop: CGFloat { rpx(32) }

    // MARK: shared spacing scale (tokens.wxss --cy-space-*)

    static var space1: CGFloat { rpx(8) }
    static var space2: CGFloat { rpx(16) }
    static var space3: CGFloat { rpx(24) }
    static var space4: CGFloat { rpx(32) }
    static var space5: CGFloat { rpx(48) }
    static var space6: CGFloat { rpx(64) }
    /// --cy-page-x 32rpx.
    static var pageX: CGFloat { rpx(32) }
    /// --cy-radius-md 24rpx.
    static var radiusMD: CGFloat { rpx(24) }
    /// --cy-radius-lg / --cy-comp-card-radius 32rpx.
    static var radiusLG: CGFloat { rpx(32) }
    /// --cy-comp-card-pad 32rpx.
    static var cardPad: CGFloat { rpx(32) }
}

/// components/cy/cell rows as the mini-program lays them out: transparent rows on the page (no card), the MP row
/// height and padding, and the 1px hairline under each row from the icon column to the trailing edge.
/// Every child view of `content` is one row; empty children draw nothing.
struct ProfileSettingsMPCellList<Content: View>: View {
    var rowMinHeight: CGFloat? = nil
    var rowGap: CGFloat = 0
    var hairline: Bool = true
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: rowGap) {
            content
                .frame(maxWidth: .infinity, minHeight: rowMinHeight ?? ProfileSettingsMP.cellMinHeight, alignment: .leading)
                .padding(.horizontal, ProfileSettingsMP.cellPadX)
                .contentShape(Rectangle())
                .overlay(alignment: .bottom) {
                    if hairline {
                        ProfileSettingsMPHairline()
                            .padding(.leading, ProfileSettingsMP.cellPadX)
                    }
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The MP 1px row hairline (.cell__hairline, --cy-color-border-subtle), drawn as the system `Divider()` so it keeps the
/// display-scale thickness.
struct ProfileSettingsMPHairline: View {
    var body: some View {
        Divider()
            .overlay(ProfileSettingsMP.hairline)
            .accessibilityHidden(true)
    }
}

/// components/cy/cell leading icon + title: a 44rpx icon tinted white (`tint="mono"`), --cy-space-3 gap, body title.
/// No icon tile or circle: the MP row draws the bare glyph.
struct ProfileSettingsMPCellLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .center, spacing: ProfileSettingsMP.cellGap) {
            configuration.icon
                .font(.body.weight(.medium))
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: ProfileSettingsMP.cellIcon, height: ProfileSettingsMP.cellIcon)
                .accessibilityHidden(true)
            configuration.title
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// components/cy/cell trailing chevron: cy-icon arrow-right 32rpx, --cy-color-text-tertiary, 4rpx from the edge.
struct ProfileSettingsMPChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .cyText(.meta, weight: .semibold)
            .frame(width: ProfileSettingsMP.chevron, height: ProfileSettingsMP.chevron)
            .foregroundStyle(CYDS.Tone.text3)
            .padding(.trailing, ProfileSettingsMP.rpx(4))
            .accessibilityHidden(true)
    }
}

// MARK: - cy-profile header (subpackageMember/components/cy/profile/index.wxss), shared by 我的 and 公开主页

extension ProfileSettingsMP {
    /// .pc-hero-bg height 880rpx.
    static var profileHeroHeight: CGFloat { rpx(880) }
    /// .pc-hero-bg-img filter: blur(10rpx).
    static var profileHeroBlur: CGFloat { rpx(10) }
    /// .pc-avatar-ring 132rpx, padding --cy-legacy-4 (4rpx); .pc-avatar border 3rpx --cy-color-bg-page.
    static var profileAvatarRing: CGFloat { rpx(132) }
    static var profileAvatarRingPad: CGFloat { rpx(4) }
    static var profileAvatarBorder: CGFloat { rpx(3) }
    /// .pc-avatar-edit 36rpx circle, --cy-color-bg-surface, 2rpx --cy-color-border-strong; icon 18rpx.
    static var profileAvatarEdit: CGFloat { rpx(36) }
    /// .pc-avatar-dot 22rpx, 6rpx from the bottom-right, 4rpx --cy-color-bg-page border.
    static var profileAvatarDot: CGFloat { rpx(22) }
    /// --cy-comp-profile-avatar-ring hex 7A5CFF (self ring).
    static let profileSelfRing = Color(.sRGB, red: 0x7A / 255.0, green: 0x5C / 255.0, blue: 0xFF / 255.0, opacity: 1)
    /// .pc-stat-div 52rpx × 1px --cy-color-text-tertiary.
    static var profileStatDivider: CGFloat { rpx(52) }
    /// --cy-btn-h 88rpx (.pc-primary / .pc-more / .pc-nav-btn height).
    static var buttonHeight: CGFloat { rpx(88) }
    /// .pc-hero-bg fade (.pc-page-fade): rgba(2,1,4,α) stops, ending on --cy-color-bg-page.
    static var profileHeroFade: LinearGradient {
        let ink = Color(.sRGB, red: 2 / 255.0, green: 1 / 255.0, blue: 4 / 255.0, opacity: 1)
        return LinearGradient(stops: [
            .init(color: ink.opacity(0), location: 0),
            .init(color: ink.opacity(0), location: 0.56),
            .init(color: ink.opacity(0.10), location: 0.66),
            .init(color: ink.opacity(0.26), location: 0.75),
            .init(color: ink.opacity(0.46), location: 0.82),
            .init(color: ink.opacity(0.66), location: 0.88),
            .init(color: ink.opacity(0.84), location: 0.93),
            .init(color: ink.opacity(0.95), location: 0.97),
            .init(color: CYDS.Tone.bg, location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }
}

/// The three `.pc-primary` fills on the profile page.
enum ProfileMPActionTone {
    /// .pc-page .pc-primary / .pc-more: rgba(255,255,255,.8) on #000.
    case light
    /// .pc-primary--follow: --cy-color-text-primary on --cy-color-bg-page.
    case follow
    /// .pc-primary--followed: --cy-color-bg-surface-subtle (hex 141416) on --cy-color-text-secondary.
    case followed
}

private struct ProfileMPActionPill: ViewModifier {
    let tone: ProfileMPActionTone
    let square: Bool

    private var fill: Color {
        switch tone {
        case .light: return Color.white.opacity(0.8)
        case .follow: return CYDS.Tone.text
        case .followed: return Color(.sRGB, red: 0x14 / 255.0, green: 0x14 / 255.0, blue: 0x16 / 255.0, opacity: 1)
        }
    }

    private var ink: Color {
        switch tone {
        case .light: return .black
        case .follow: return CYDS.Tone.bg
        case .followed: return CYDS.Tone.text2
        }
    }

    func body(content: Content) -> some View {
        content
            .cyText(.body, weight: .bold)
            .foregroundStyle(ink)
            .frame(maxWidth: square ? nil : CGFloat.infinity)
            .frame(width: square ? ProfileSettingsMP.buttonHeight : nil)
            .frame(minHeight: ProfileSettingsMP.buttonHeight)
            .background(fill, in: RoundedRectangle(cornerRadius: ProfileSettingsMP.radiusLG, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: ProfileSettingsMP.radiusLG, style: .continuous))
    }
}

extension View {
    /// MP `.pc-primary` (square: `.pc-more`): --cy-btn-h tall, --cy-radius-lg corners, 28rpx bold label. Pair with
    /// `.buttonStyle(.cyPressable)` for the 0.97 press.
    func profileMPActionPill(_ tone: ProfileMPActionTone = .light, square: Bool = false) -> some View {
        modifier(ProfileMPActionPill(tone: tone, square: square))
    }
}

// MARK: - 漫游工具 (subpackageTools/style/tool-ui.wxss)

extension ProfileSettingsMP {
    /// --cy-comp-sheet-player-elevated hex 3A3A3C (.tu-sbtn / .tu-btn--s fill).
    static let toolElevated = Color(.sRGB, red: 0x3A / 255.0, green: 0x3A / 255.0, blue: 0x3C / 255.0, opacity: 1)
    /// --cy-comp-sheet-player-text-secondary rgba(255,255,255,.80).
    static let toolTextSecondary = Color.white.opacity(0.8)
    /// .tu-msg--err / .gl-cancel ink hex F87171.
    static let toolDanger = Color(.sRGB, red: 0xF8 / 255.0, green: 0x71 / 255.0, blue: 0x71 / 255.0, opacity: 1)
    /// .tu-chip / .tu-card / .tu-group fill: --cy-comp-sheet-player-bg hex 1C1C1E.
    static let toolCard = Color(.sRGB, red: 0x1C / 255.0, green: 0x1C / 255.0, blue: 0x1E / 255.0, opacity: 1)
}

extension View {
    /// MP `.tu-sbtn`: a 66rpx hex 3A3A3C capsule, --cy-type-body 600, 27rpx sides, at least 108rpx wide.
    /// Pair with `.buttonStyle(.cyPressable)`.
    func roamToolMPSmallPill(foreground: Color = CYDS.Tone.text) -> some View {
        cyText(.body, weight: .semibold)
            .foregroundStyle(foreground)
            .padding(.horizontal, ProfileSettingsMP.rpx(27))
            .frame(minWidth: ProfileSettingsMP.rpx(108), minHeight: ProfileSettingsMP.rpx(66))
            .background(ProfileSettingsMP.toolElevated, in: Capsule())
            .contentShape(Capsule())
    }
}
