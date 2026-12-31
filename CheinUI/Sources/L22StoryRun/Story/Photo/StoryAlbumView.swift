import CheinAssets
import CheinDesign
import SRStory
import SwiftUI

/// Both layouts keep their original scroll view mounted while the album is open.
public struct StoryAlbumView: View {
    private let album: StoryAlbum
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @State private var selection: Selection?
    @State private var origin: Int?
    @AccessibilityFocusState private var focus: Int?
    private struct Selection: Identifiable { let id: Int }

    public init(_ album: StoryAlbum) { self.album = album }

    public var body: some View {
        Group {
            if album.isGrid {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    thumbnails
                }
            } else {
                VStack(alignment: .leading) {
                    Text(verbatim: title).font(.headline).foregroundStyle(skin.ink)
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 8) { thumbnails }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .preference(key: StoryNoticeCoverKey.self, value: selection != nil)
        .fullScreenCover(item: $selection, onDismiss: { focus = origin }) { start in
            StoryAlbumPages(album: album, title: title, start: start.id)
                .environment(\.storySkin, skin)
        }
    }

    private var title: String { album.title.isEmpty ? (lang == .en ? "Album" : "相册") : album.title }

    private var thumbnails: some View {
        ForEach(album.slots, id: \.self) { slot in
            if let index = album.page(for: slot) {
                Button {
                    origin = slot
                    selection = Selection(id: index)
                } label: {
                    Color.clear.aspectRatio(1, contentMode: .fit)
                        .frame(width: album.isGrid ? nil : 104)
                        .overlay { StoryToolsPicture(url: album.images[index].url) }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: "\(album.altText.isEmpty ? title : album.altText) \(index + 1) / \(album.images.count)"))
                .accessibilityFocused($focus, equals: slot)
                .accessibilityIdentifier("story.album.slot.\(slot)")
            }
        }
    }
}

private struct StoryAlbumPages: View {
    let album: StoryAlbum, title: String
    @State private var page: Int
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    init(album: StoryAlbum, title: String, start: Int) {
        self.album = album; self.title = title
        _page = State(initialValue: start)
    }

    var body: some View {
        VStack(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack { heading.fixedSize(); Spacer(); close }
                VStack { close; heading }
            }
            TabView(selection: $page) {
                ForEach(album.images.indices, id: \.self) { index in
                    let photo = album.images[index]
                    CheinAsyncImage(url: photo.url) { phase in
                        if let image = phase.image { image.resizable().scaledToFit() }
                        else if phase.error != nil { Image(systemName: "photo") }
                        else { ProgressView() }
                    }
                    .accessibilityLabel(Text(verbatim: album.altText.isEmpty ? title : album.altText))
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            Text(verbatim: "\(page + 1) / \(album.images.count)").font(.body.monospacedDigit())
                .accessibilityAdjustableAction { direction in
                    if direction == .increment { page = min(page + 1, album.images.count - 1) }
                    if direction == .decrement { page = max(page - 1, 0) }
                }
            if !album.images[page].line.isEmpty {
                ScrollView { Text(verbatim: album.images[page].line).font(.body) }
                    .scrollBounceBehavior(.basedOnSize).frame(maxHeight: 140)
            }
        }
        .padding()
        .foregroundStyle(skin.ink)
        .background(skin.ground.ignoresSafeArea())
        .accessibilityAction(.escape) { dismiss() }
    }

    private var heading: some View { Text(verbatim: title).font(.headline).accessibilityAddTraits(.isHeader) }
    private var close: some View {
        Button(lang == .en ? "Close" : "合上") { dismiss() }
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityIdentifier("story.album.close")
    }
}
