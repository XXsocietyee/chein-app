import CheinDesign
import SwiftUI

/// A build where the city games are closed (the App Store build): the title and 返回, nothing more. The kit's
/// `CheinUnavailable` adds a line about the feature being prepared, which the page standard does not allow (no
/// explanations). It scrolls, so nothing is cut at the largest text size.
struct L19GamesClosed: View {
    let back: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "clock")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
                Text(CheinUnavailable.notOpenTitle.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                CheinButton(L19Copy.back.text(lang), kind: .secondary, haptic: .light, action: back)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.sectionTop)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("games.closed")
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
