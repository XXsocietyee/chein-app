import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// vf-merchant (owner 12-11, ≥98 % similar to the mini-program): the merchant pages of the mini-program are the
// light B2B workbench (`chengyinhub-xcx/style/merchant-light.wxss`, which mirrors the `.theme-light` /
// `.theme-merchant` block of `style/tokens.wxss`). This file carries those page-level values for the merchant
// screens of the vf-merchant lane so they can match the mini-program without touching App/DesignSystem/**
// (owned by the mp-tokens lane). Colours resolve through `Theme.Generated` (generated from tokens.wxss), so no
// value is retyped here; lengths are the MP rpx values converted with `MerchantMP.rpx` (rpx × screenWidth / 750).
//
// Type: the MP font sizes map onto the CY scale (no raw sizes outside the design system):
//   22 rpx → .caption · 24 rpx → .meta · 26 rpx → .label · 28 rpx → .bodyCompact · 30–32 rpx → .body
//   32–34 rpx 600 → .cardTitle · 36–40 rpx 700 → .sectionTitle · 44–48 rpx 700 → .sheetTitle / .pageTitle
//   numbers 40–56 rpx 700 → .numericTitle / .dataXL.

/// Mini-program merchant-light page values (`style/merchant-light.wxss`).
enum MerchantMP {
    /// The mini-program canvas is 750 rpx wide on every device.
    static let canvasWidth: CGFloat = 750
    /// The 375 pt design board, used before a window scene exists (previews, tests).
    static let fallbackScreenWidth: CGFloat = 375

    /// Screen width in points (the shorter side, so landscape keeps the phone scale).
    static var screenWidth: CGFloat {
        #if canImport(UIKit)
        if Thread.isMainThread {
            let width = MainActor.assumeIsolated { () -> CGFloat in
                let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return 0 }
                let bounds = scene.screen.bounds
                return min(bounds.width, bounds.height)
            }
            if width > 0 { return width }
        }
        #endif
        return fallbackScreenWidth
    }

    /// `N rpx` in points on this screen (0.5 pt per rpx on a 375 pt phone).
    static func rpx(_ value: CGFloat) -> CGFloat { value * screenWidth / canvasWidth }

    // MARK: Lengths (merchant pages + components/cy)

    enum Metric {
        /// Page side padding: `.page { padding: 0 32rpx }` (most merchant pages; `--cy-space-page-x`).
        static var pageX: CGFloat { MerchantMP.rpx(32) }
        /// Card radius: `--cy-comp-card-radius` 32 rpx.
        static var cardRadius: CGFloat { MerchantMP.rpx(32) }
        /// Card padding: `--cy-comp-card-pad` 32 rpx.
        static var cardPad: CGFloat { MerchantMP.rpx(32) }
        /// Gap between stacked cards / sections: 24 rpx.
        static var cardGap: CGFloat { MerchantMP.rpx(24) }
        /// Inner block radius (stat tile, field, sub-card): `--cy-radius-md` 24 rpx.
        static var innerRadius: CGFloat { MerchantMP.rpx(24) }
        /// Small radius (thumb, chip): `--cy-radius-sm` 16 rpx.
        static var smallRadius: CGFloat { MerchantMP.rpx(16) }
        /// Cell row min height: `--cy-comp-cell-min-h` 96 rpx.
        static var cellMinHeight: CGFloat { MerchantMP.rpx(96) }
        /// Button height: `--cy-btn-h` 88 rpx.
        static var buttonHeight: CGFloat { MerchantMP.rpx(88) }
        /// Small button height: `--cy-btn-h-sm` 64 rpx.
        static var smallButtonHeight: CGFloat { MerchantMP.rpx(64) }
        /// Hairline: `1rpx solid var(--cy-color-border-subtle)`, drawn at 0.5 pt.
        static let hairline: CGFloat = 0.5
    }

    // MARK: Colours (`.theme-merchant` values from tokens.wxss via Theme.Generated)

    enum Palette {
        private static func token(_ name: String, _ fallback: Color) -> Color {
            Theme.Generated.color(name, in: .merchant) ?? fallback
        }
        /// `--cy-color-bg-page` hex F3F4F4: the flat page canvas (no glow, no gradient).
        static var page: Color { token("--cy-color-bg-page", CYDS.Tone.bg) }
        /// `--cy-color-bg-surface` hex FFFFFF: cards.
        static var surface: Color { token("--cy-color-bg-surface", CYDS.Tone.card) }
        /// `--cy-color-bg-surface-subtle` hex EEEEEE: nested blocks, stat tiles, secondary buttons.
        static var subtle: Color { token("--cy-color-bg-surface-subtle", CYDS.Tone.raised) }
        /// `--cy-color-bg-surface-strong` hex E4E4E4: filled controls.
        static var strong: Color { token("--cy-color-bg-surface-strong", CYDS.Tone.raised) }
        /// `--cy-color-bg-raised` hex E6E6E6.
        static var raised: Color { token("--cy-color-bg-raised", CYDS.Tone.raised) }
        /// `--cy-comp-cell-fill-bg` hex EAEAEA: filled cell rows.
        static var cellFill: Color { token("--cy-comp-cell-fill-bg", CYDS.Tone.raised) }
        /// `--cy-color-text-primary` hex 000000.
        static var text: Color { token("--cy-color-text-primary", CYDS.Tone.text) }
        /// `--cy-color-text-secondary` hex 404040.
        static var text2: Color { token("--cy-color-text-secondary", CYDS.Tone.text2) }
        /// `--cy-color-text-tertiary` hex 6B6B6B.
        static var text3: Color { token("--cy-color-text-tertiary", CYDS.Tone.text3) }
        /// `--cy-color-text-placeholder` hex 6F6F6F.
        static var placeholder: Color { token("--cy-color-text-placeholder", CYDS.Tone.text3) }
        /// `--cy-color-border-subtle` hex E8E8E8: in-card dividers.
        static var border: Color { token("--cy-color-border-subtle", CYDS.Tone.hairline) }
        /// `--cy-color-border-strong` hex DBDBDB.
        static var borderStrong: Color { token("--cy-color-border-strong", CYDS.Tone.hairline) }
        /// `--cy-color-action-primary-bg` hex 000000: the black merchant CTA.
        static var primary: Color { token("--cy-color-action-primary-bg", CYDS.Tone.accent) }
        /// `--cy-color-action-primary-fg` hex FFFFFF.
        static var onPrimary: Color { token("--cy-color-action-primary-fg", CYDS.Tone.onAccent) }
        /// `--cy-color-action-secondary-bg` hex EEEEEE.
        static var secondary: Color { token("--cy-color-action-secondary-bg", CYDS.Tone.raised) }
        /// `--cy-color-brand-soft` hex EAEBEE: selected chip / soft brand fill.
        static var brandSoft: Color { token("--cy-color-brand-soft", CYDS.Tone.raised) }
        /// `--cy-color-status-success` / `-warning` / `-danger` / `-info` (merchant light values).
        static var success: Color { token("--cy-color-status-success", CYDS.Tone.success) }
        static var warning: Color { token("--cy-color-status-warning", CYDS.Tone.warning) }
        static var danger: Color { token("--cy-color-status-danger", CYDS.Tone.danger) }
        static var info: Color { token("--cy-color-status-info", CYDS.Tone.info) }
    }
}

// MARK: - Page and card surfaces

extension View {
    /// The MP merchant page canvas: flat `--cy-color-bg-page` behind everything, list/scroll backgrounds hidden.
    func merchantMPPage() -> some View {
        scrollContentBackground(.hidden)
            .background(MerchantMP.Palette.page.ignoresSafeArea())
    }

    /// The MP `cy-card` on the merchant page: white `--cy-comp-card-bg`, 32 rpx radius, 32 rpx padding, no stroke.
    func merchantMPCard(padding: CGFloat? = nil, radius: CGFloat? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius ?? MerchantMP.Metric.cardRadius, style: .continuous)
        return self
            .padding(padding ?? MerchantMP.Metric.cardPad)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MerchantMP.Palette.surface, in: shape)
    }

    /// A nested MP block (stat tile, sub-card): `--cy-color-bg-surface-subtle` with the 24 rpx inner radius.
    func merchantMPInset(padding: CGFloat? = nil, radius: CGFloat? = nil) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius ?? MerchantMP.Metric.innerRadius, style: .continuous)
        return self
            .padding(padding ?? MerchantMP.rpx(24))
            .background(MerchantMP.Palette.subtle, in: shape)
    }

    /// A `List` row drawn as part of an MP white card (row background = `--cy-color-bg-surface`).
    func merchantMPListRow() -> some View {
        listRowBackground(MerchantMP.Palette.surface)
    }
}

/// The MP section heading above a card (`.sec-title` / `.section-hd`: 30 rpx 600, text-primary).
struct MerchantMPSectionTitle: View {
    let title: Text
    var trailing: Text? = nil

    init(_ title: Text, trailing: Text? = nil) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: MerchantMP.rpx(16)) {
            title
                .cyText(.cardTitle)
                .foregroundStyle(MerchantMP.Palette.text)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let trailing {
                trailing
                    .cyText(.meta)
                    .foregroundStyle(MerchantMP.Palette.text3)
            }
        }
        .padding(.top, MerchantMP.rpx(8))
    }
}

/// A 1 rpx `--cy-color-border-subtle` divider inside an MP card.
struct MerchantMPDivider: View {
    var body: some View {
        Divider().overlay(MerchantMP.Palette.border)
    }
}
