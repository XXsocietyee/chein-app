import SwiftUI

/// MP `pages/play/utils/lead-chapter-hold.js` `leadHoldsChapter`: in a led city run (mode 1, lead status 2) a chapter
/// after the one the captain has released stays held. Unknown order or no released chapter never holds.
enum PlayLeadChapterHold {
    static func holds(lead: PlayLeadProgress?, chapterID: Int, chapters: [PlayChapter], mode: Int?) -> Bool {
        guard mode == 1, let lead, lead.exists, lead.status == 2, let current = lead.currentChapterID else { return false }
        guard current != chapterID else { return false }
        let order = chapters.map(\.id)
        guard let mine = order.firstIndex(of: chapterID), let released = order.firstIndex(of: current) else { return false }
        return mine > released
    }

}

/// MP `index.wxml` `.chhold` (P-08): 等待放行 above the gather screen's three waiting dots (still under Reduce Motion),
/// and one bottom button 返回地图. No other action: the chapter opens by itself once the captain releases it.
@MainActor struct PlayChapterHoldView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = 0

    var body: some View {
        VStack(spacing: CYSpacing.xl) {
            Text("play.chapterHold.title")
                .cyText(.pageTitle)
                .foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: CYSpacing.sm) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(CYColor.brand)
                        .frame(width: 10, height: 10)
                        .opacity(reduceMotion ? 0.6 : (phase == index ? 1 : 0.3))
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom) {
            CYPillButton("playx.poi.backToMap", style: .secondary) { dismiss() }
                .padding(.horizontal, CYSpacing.lg)
                .padding(.bottom, CYSpacing.md)
                .accessibilityIdentifier("play.chapterHold.backToMap")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("play.chapterHold.title"))
        .accessibilityIdentifier("play.chapterHold")
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(420))
                phase = (phase + 1) % 3
            }
        }
    }
}
