import CheinDesign
import CheinRoute
import SwiftUI

/// `.sd1-mid` (登录的设备) and `.dc-mid2` (我的资料副本): a 20 pt bold line and one white 44 pt capsule in the middle of a
/// 420 pt block, without a symbol. The other settings pages use `AccountStatus`.
struct L15SettingsPlainStatus: View {
    static let height: CGFloat = 420
    static let gap: CGFloat = 12
    static let side: CGFloat = 28
    static let buttonSide: CGFloat = 26

    @EnvironmentObject private var hub: AccountHub
    let title: CheinCopy
    var actionTitle: CheinCopy?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Self.gap) {
            Text(hub.text(title))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(hub.text(actionTitle))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinPaper.onPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Self.buttonSide)
                        .padding(.vertical, AccountMetrics.hair)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinPaper.primary, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(AccountPressStyle())
            }
        }
        .frame(maxWidth: .infinity, minHeight: Self.height)
        .padding(.horizontal, Self.side)
    }
}
