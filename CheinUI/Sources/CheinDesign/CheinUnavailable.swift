import SwiftUI

/// The state a page shows in Release when it has no live data or write behind it (`CheinData.source` /
/// `CheinData.showsSample` said no). Never a success, never sample content.
public struct CheinUnavailable: View {
    public enum Reason {
        /// The feature is not open in this version.
        case notOpen
        /// The content needs a newer app (e.g. a play kit this build does not know).
        case updateApp
    }

    @Environment(\.cheinLang) private var lang
    private let reason: Reason
    private let actionTitle: CheinCopy?
    private let action: (() -> Void)?

    public init(_ reason: Reason = .notOpen, actionTitle: CheinCopy? = nil, action: (() -> Void)? = nil) {
        self.reason = reason
        self.actionTitle = actionTitle
        self.action = action
    }

    public static let notOpenTitle = CheinCopy(zh: "暂未开放", en: "Not available yet")
    public static let notOpenDetail = CheinCopy(zh: "这个功能还在准备中，开放后会在这里出现。", en: "This feature is still being prepared. It will appear here once it opens.")
    public static let updateTitle = CheinCopy(zh: "需要更新 App", en: "Update the app")
    public static let updateDetail = CheinCopy(zh: "这个玩法需要新版本，请到 App Store 更新后再试。", en: "This game needs a newer version. Update from the App Store and try again.")

    public var body: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: reason == .updateApp ? "arrow.down.app" : "clock")
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityHidden(true)
            Text((reason == .updateApp ? Self.updateTitle : Self.notOpenTitle).text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text((reason == .updateApp ? Self.updateDetail : Self.notOpenDetail).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                CheinButton(actionTitle.text(lang), kind: .secondary, haptic: .light, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.sectionTop)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(reason == .updateApp ? "chein.unavailable.update" : "chein.unavailable")
    }
}
