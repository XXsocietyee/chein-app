import SwiftUI

/// pp5 structure parity for the `pages/merchant/profile/index` compatibility shell (index.wxml:10-26):
/// one cy-empty / cy-error block (art, title, its one action) and, under it, the `pr-exits` text links
/// 回首页 (failed read only) and 返回上一页 (only while the page can pop).
struct PP5MerchantShellState: View {
    let title: LocalizedStringKey
    let titleID: String
    let primaryTitle: LocalizedStringKey
    let primaryID: String
    var primaryIsRetry = false
    let primaryAction: () -> Void
    var showsHomeExit = false
    var onHome: () -> Void = {}
    var showsPreviousExit = false
    var onPrevious: () -> Void = {}

    var body: some View {
        VStack(spacing: CYSpacing.lg) {
            CYEmptyIllustration(kind: .generic, size: 96)
                .accessibilityHidden(true)
            Text(title)
                .cyText(.sectionTitle)
                .foregroundStyle(CYColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(titleID)
            CYPillButton(primaryTitle, style: primaryIsRetry ? .primary : .secondary, fullWidth: false, action: primaryAction)
                .accessibilityIdentifier(primaryID)
            if showsHomeExit || showsPreviousExit {
                HStack(spacing: CYSpacing.lg) {
                    if showsHomeExit { exitLink("merchant.publicHome.goHome", id: "merchant.publicHome.home", action: onHome) }
                    if showsPreviousExit { exitLink("merchant.gate.backToPrevious", id: "merchant.publicHome.previous", action: onPrevious) }
                }
            }
        }
        .padding(.vertical, CYSpacing.xxl)
        .frame(maxWidth: .infinity)
    }

    private func exitLink(_ key: LocalizedStringKey, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(key).cyText(.label).foregroundStyle(CYColor.textSecondary)
        }
        .buttonStyle(.cy(.text, fullWidth: false))
        .frame(minHeight: CYSpacing.minTouchTarget)
        .accessibilityIdentifier(id)
    }
}
