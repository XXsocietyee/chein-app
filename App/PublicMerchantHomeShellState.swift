import SwiftUI

/// pp5 structure parity for the `pages/merchant/profile/index` compatibility shell (index.wxml:10-26):
/// one cy-empty / cy-error block (art, title, its one action) and, under it, the `pr-exits` text links
/// 回首页 (failed read only) and 返回上一页 (only while the page can pop).
struct PP5MerchantShellState: View {
    let title: LocalizedStringKey
    let titleID: String
    let primaryTitle: LocalizedStringKey
    /// Which UI-test identifier the primary action keeps (literal ids, applied by `PP5MerchantShellPrimaryID`).
    enum PrimaryID { case back, home, retry }
    let primaryID: PrimaryID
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
                .modifier(PP5MerchantShellPrimaryID(id: primaryID))
            if showsHomeExit || showsPreviousExit {
                HStack(spacing: CYSpacing.lg) {
                    if showsHomeExit { exitLink("merchant.publicHome.goHome", action: onHome).accessibilityIdentifier("merchant.publicHome.home") }
                    if showsPreviousExit { exitLink("merchant.gate.backToPrevious", action: onPrevious).accessibilityIdentifier("merchant.publicHome.previous") }
                }
            }
        }
        .padding(.vertical, CYSpacing.xxl)
        .frame(maxWidth: .infinity)
    }

    private func exitLink(_ key: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(key).cyText(.label).foregroundStyle(CYColor.textSecondary)
        }
        .buttonStyle(.cy(.text, fullWidth: false))
        .frame(minHeight: CYSpacing.minTouchTarget)
    }
}

/// Literal accessibility identifiers for the shell's primary action (kept for existing UI tests).
private struct PP5MerchantShellPrimaryID: ViewModifier {
    let id: PP5MerchantShellState.PrimaryID
    func body(content: Content) -> some View {
        switch id {
        case .back: content.accessibilityIdentifier("merchant.publicHome.back")
        case .home: content.accessibilityIdentifier("merchant.publicHome.home")
        case .retry: content.accessibilityIdentifier("merchant.publicHome.retry")
        }
    }
}
