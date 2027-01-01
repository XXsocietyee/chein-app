import CheinDesign
import CheinRoute
import Network
import SwiftUI

/// Only the app target owns the player. A preview takes a value snapshot, never a live session.
@MainActor public protocol L18StoryPreviewProviding {
    func storyTemplateRequiresPlace(_ id: Int) async -> Bool?
    func storyStation(_ key: String, topicID: Int?) -> Int?
    func storyPreview(_ chapter: L18TopicChapter, members: [L18StoryMember], number: Int,
                      total: Int, style: String, palette: String) -> AnyView
}

struct L18StoryPreviewButton: View {
    let chapter: L18TopicChapter
    let members: [L18StoryMember]
    let index: Int
    let count: Int
    let style: Int
    let palette: Int
    @State private var showing = false

    var body: some View {
        let provider = CheinData.resolve(L18PublishData.self) as? any L18StoryPreviewProviding
        return L18TopicEdPill(title: CheinCopy(zh: "预览", en: "Preview"), icon: "eye", kind: .secondary, grow: true) {
            showing = true
        }
        .disabled(provider == nil)
        .fullScreenCover(isPresented: $showing) {
            if let provider {
                let styles = L18StoryEditing.styles
                let palettes = L18StoryEditing.palettes
                provider.storyPreview(chapter, members: members, number: chapter.opening ? 0 : index + 1,
                                      total: max(count, index + 1), style: styles.indices.contains(style) ? styles[style] : styles[0],
                                      palette: chapter.atmosphere ?? (palettes.indices.contains(palette) ? palettes[palette] : palettes[0]))
                    .safeAreaInset(edge: .top) {
                        HStack {
                            L18IconButton(system: "xmark", label: CheinCopy(zh: "关闭预览", en: "Close preview")) { showing = false }
                            Spacer()
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .privacySensitive()
            }
        }
    }
}

enum L18StoryConnection {
    static func reconnections() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in
                if path.status == .satisfied { continuation.yield(()) }
            }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: DispatchQueue(label: "chein.story.connection"))
        }
    }
}
