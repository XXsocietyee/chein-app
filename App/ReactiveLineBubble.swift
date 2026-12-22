import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// L13 renderer for a server-selected reactive line (NPC / companion / finale / share).
/// Mirrors the mini-program bubble: optional speaker, then the line. Plain text only.
struct ReactiveLineBubble: View {
    let line: ReactiveLine
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let speaker = line.speaker {
                Text(verbatim: speaker).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            Text(verbatim: line.text).font(.body)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: line.bubbleText))
    }
}
