import SwiftUI

/// MP wave2 (pages/topic/index/index.wxml `rev-spoiler`, index.js `revealCommentSpoiler`): a review marked 剧透 stays
/// blurred behind 「含剧透 · 点击展开」 until the reader taps it. Local display state only: no request, route or write.
struct TopicReviewSpoilerVeil: View {
    let text: String
    let index: Int
    @State private var revealed = false

    var body: some View {
        if revealed {
            Text(verbatim: text)
                .textSelection(.enabled)
                .accessibilityIdentifier("topic.reviews.text.\(index)")
        } else {
            Button { revealed = true } label: {
                ZStack {
                    Text(verbatim: text).lineLimit(2).blur(radius: 6).accessibilityHidden(true)
                    Text("topic.reviews.spoiler.cta").font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("topic.reviews.spoiler.a11y"))
            .accessibilityIdentifier("topic.reviews.spoiler.\(index)")
        }
    }
}
