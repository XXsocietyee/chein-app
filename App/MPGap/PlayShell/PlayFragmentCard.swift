import SwiftUI

/// MP `pages/play/components/fragment`: after a free-exploration place is done, its story fragment flips in over the
/// page — 故事碎片 · {step}, the text, 轻触收下 — and one tap puts it away. Reduce Motion: no flip, it just appears.
@MainActor struct PlayFragmentCard: View {
    struct Content: Equatable {
        let step: String
        let text: String
    }
    let content: Content
    let onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flipped = false

    /// MP `index.js` 碎片翻卡: with story locks 第 N 个到访 (visited count), else 我的第 N 步 (done count), then · place name.
    static func step(node: PlayNode, snapshot: PlaySnapshot, locale: Locale) -> String {
        let gated = snapshot.visibleNodes.contains { $0.storyLocked != nil }
        let count = gated
            ? max(1, snapshot.visibleNodes.filter(snapshot.isVisited).count)
            : snapshot.visibleNodes.filter { snapshot.isDone($0) || $0.gameDone == true }.count
        let head = gated ? appLocalized("playFragment.visit \(count)", locale: locale)
                         : appLocalized("playFragment.step \(count)", locale: locale)
        return head + " · " + (node.name ?? "")
    }

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                Text("playFragment.title \(content.step)").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                Text(verbatim: content.text).cyText(.body).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("playFragment.tap").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(CYSpacing.xl)
            .frame(maxWidth: 360)
            .background(CYColor.bgElevated, in: .rect(cornerRadius: CYRadius.card))
            .padding(CYSpacing.lg)
            .rotation3DEffect(.degrees(flipped || reduceMotion ? 0 : 90), axis: (x: 0, y: 1, z: 0))
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onDone)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("playFragment.tap"))
        .accessibilityIdentifier("playFragment.card")
        .sensoryFeedback(.success, trigger: flipped)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(CYMotion.standard) { flipped = true }
        }
    }
}
