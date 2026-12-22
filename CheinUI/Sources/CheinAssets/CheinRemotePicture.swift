import SwiftUI

/// What a remote picture has to show.
public enum CheinPictureState: Equatable, Sendable {
    case loading, loaded, failed
    /// There is no address to load from.
    case noAddress

    public static func of(url: URL?, phase: AsyncImagePhase) -> CheinPictureState {
        guard url != nil else { return .noAddress }
        switch phase {
        case .empty: return .loading
        case .success: return .loaded
        case .failure: return .failed
        @unknown default: return .failed
        }
    }
}

/// The one look for a picture from the network in CheinUI, over `CheinImagePipeline`'s loader. The frame keeps its size in every state: `placeholder`
/// stands in while loading, when the load fails and when there is no address.
/// `label` is spoken for a picture that carries meaning; without it the picture is decoration and VoiceOver skips it.
/// `Tests/ContractChecks/check_plain_async_image.py` rejects a plain `AsyncImage` or `CheinAsyncImage` elsewhere.
public struct CheinRemotePicture<Placeholder: View>: View {
    private let url: URL?
    private let mode: ContentMode
    private let label: String?
    private let exactPixels: Bool
    private let hugs: Bool
    private let placeholder: (CheinPictureState) -> Placeholder
    /// `AsyncImage` reports a request cancelled by scrolling as a failure; it is asked for again.
    @State private var attempt = 0

    /// `exactPixels`: a code to scan. It is drawn from the original pixels, never resampled.
    /// `hugs`: the loaded picture takes its own aspect ratio instead of filling the offered box.
    public init(url: URL?, mode: ContentMode = .fill, label: String? = nil, exactPixels: Bool = false,
                hugs: Bool = false, @ViewBuilder placeholder: @escaping (CheinPictureState) -> Placeholder) {
        self.url = url
        self.mode = mode
        self.label = label
        self.exactPixels = exactPixels
        self.hugs = hugs
        self.placeholder = placeholder
    }

    public var body: some View {
        Group {
            if let url, exactPixels {
                AsyncImage(url: url) { phase in content(phase) }
                    .id(attempt)
            } else if let url {
                CheinAsyncImage(url: url) { phase in content(phase) }
            } else {
                placeholder(.noAddress)
            }
        }
        .modifier(CheinPictureSpeech(label: label))
    }

    @ViewBuilder private func content(_ phase: AsyncImagePhase) -> some View {
        if let image = phase.image {
            let picture = image.resizable().interpolation(exactPixels ? .none : .medium).aspectRatio(contentMode: mode)
            if hugs {
                picture
            } else {
                Color.clear.overlay { picture }.clipped()
            }
        } else {
            placeholder(CheinPictureState.of(url: url, phase: phase))
                .onAppear {
                    if attempt < 2, (phase.error as? URLError)?.code == .cancelled { attempt += 1 }
                }
        }
    }
}

extension CheinRemotePicture where Placeholder == CheinPicturePlaceholder {
    /// With the shared stand-in: a warm fill with the title and a symbol. Colours are the caller's design tokens.
    public init(url: URL?, mode: ContentMode = .fill, label: String? = nil, title: String = "", symbol: String = "photo",
                fill: Color, ink: Color) {
        self.init(url: url, mode: mode, label: label) { state in
            CheinPicturePlaceholder(state, title: title, symbol: symbol, fill: fill, ink: ink)
        }
    }
}

private struct CheinPictureSpeech: ViewModifier {
    let label: String?

    func body(content: Content) -> some View {
        if let label, !label.isEmpty {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: label))
                .accessibilityAddTraits(.isImage)
        } else {
            content.accessibilityHidden(true)
        }
    }
}

/// Stands in for a picture: fill, symbol and title. It shows what fits, so a small thumb keeps the symbol only.
public struct CheinPicturePlaceholder: View {
    private let state: CheinPictureState
    private let title: String
    private let symbol: String
    private let fill: Color
    private let ink: Color

    public init(_ state: CheinPictureState, title: String = "", symbol: String = "photo", fill: Color, ink: Color) {
        self.state = state
        self.title = title
        self.symbol = symbol
        self.fill = fill
        self.ink = ink
    }

    /// The title waits for the outcome, so a picture that loads quickly does not flash text.
    var shownTitle: String { state == .loading ? "" : title }

    public var body: some View {
        fill
            .overlay {
                ViewThatFits(in: .vertical) {
                    VStack(spacing: 8) {
                        icon
                        if !shownTitle.isEmpty {
                            Text(verbatim: shownTitle)
                                .font(.subheadline.weight(.semibold))
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(12)
                    icon
                    Color.clear
                }
                .foregroundStyle(ink)
                .opacity(state == .loading ? 0.5 : 1)
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private var icon: some View {
        Image(systemName: symbol).font(.title3)
    }
}

#Preview("Picture states") {
    HStack(spacing: 12) {
        ForEach([CheinPictureState.loading, .failed, .noAddress], id: \.self) { state in
            CheinPicturePlaceholder(state, title: "街头寻味猎人", fill: Color.brown.opacity(0.3), ink: .secondary)
                .frame(width: 110, height: 140)
        }
        CheinPicturePlaceholder(.failed, title: "街头寻味猎人", fill: Color.brown.opacity(0.3), ink: .secondary)
            .frame(width: 44, height: 44)
    }
}
