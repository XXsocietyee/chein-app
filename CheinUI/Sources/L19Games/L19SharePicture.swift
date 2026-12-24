import CheinAssets
import CheinDesign
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The card of a finished play: the same view in the play-session share sheet and in the picture that is saved or
/// shared (theme name, city, stops, kilometres; the theme's own cover when the bundle has it).
struct L19PlayShareCard: View {
    let theme: L19Theme
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L19Card {
            L19Text(text: L19Copy.clearedKicker.text(lang), style: .caption, weight: .semibold, color: CheinPaper.ink2, align: .center)
            L19Text(text: L19Copy.fortune.text(lang), style: .title3, weight: .bold, align: .center)
            // play-session.js share sheet: the theme cover (`th().cover`), read from the bundle at once so the
            // exported picture never has an empty box; left out when this theme has no cover.
            if let cover = L19SharePicture.cover(of: theme) {
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: CheinSpace.rowHeight * 3)
                    .overlay { cover.resizable().aspectRatio(contentMode: .fill) }
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .accessibilityHidden(true)
            }
            L19Text(text: theme.name.text(lang), style: .body, weight: .bold, align: .center)
            L19Text(
                text: lang == .en
                    ? "\(theme.city.en) · \(theme.orderedStops.count) stops · \(theme.kilometers) km"
                    : "\(theme.city.zh) · \(theme.orderedStops.count) 站 · \(theme.kilometers) 公里",
                style: .footnote,
                color: CheinPaper.ink2,
                align: .center
            )
        }
    }
}

/// A card turned into a picture with ImageRenderer: PNG bytes to save, an Image for the system share sheet.
enum L19SharePicture {
    /// The exported card's width in points (rendered at 3x).
    static let width: CGFloat = 360

    struct Made {
        let png: Data
        let image: Image
    }

    /// The theme's cover from the bundle, synchronously; nil when there is none.
    static func cover(of theme: L19Theme) -> Image? {
        #if os(iOS)
        guard let picture = CheinAssets.uiImage(L19Media.path("cover-\(theme.id)")) else { return nil }
        return Image(uiImage: picture)
        #else
        return nil
        #endif
    }

    /// ImageRenderer does not inherit the environment: language, palette and colour scheme are passed in, the text
    /// size is fixed, the width is fixed and the ground is solid. Nil when no picture could be made.
    @MainActor
    static func make<Card: View>(_ card: Card, ground: Color, lang: CheinLang, palette: CheinPalette, scheme: ColorScheme) -> Made? {
        #if os(iOS)
        let renderer = ImageRenderer(content: card
            .padding(CheinSpace.side)
            .frame(width: width)
            .background(ground)
            .dynamicTypeSize(.large)
            .environment(\.cheinLang, lang)
            .environment(\.cheinPalette, palette)
            .environment(\.colorScheme, scheme))
        renderer.scale = 3
        // PNG only: pixels, no metadata.
        guard let png = renderer.uiImage?.pngData(), let clean = UIImage(data: png) else { return nil }
        return Made(png: png, image: Image(uiImage: clean))
        #else
        return nil
        #endif
    }
}

/// Renders `card` as the player sees it and hands the picture (nil until made, or when it could not be made) to `content`.
struct L19CardPicture<Card: View, Content: View>: View {
    let key: String
    let ground: Color
    @ViewBuilder let card: () -> Card
    @ViewBuilder let content: (L19SharePicture.Made?) -> Content
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.colorScheme) private var scheme
    @State private var made: L19SharePicture.Made?

    private struct Key: Hashable {
        let key: String
        let lang: CheinLang
        let scheme: ColorScheme
    }

    var body: some View {
        content(made)
            .task(id: Key(key: key, lang: lang, scheme: scheme)) {
                made = L19SharePicture.make(card(), ground: ground, lang: lang, palette: palette, scheme: scheme)
            }
    }
}

/// CheinButton's capsule for a ShareLink (CheinButton itself only takes an action).
struct L19CapsuleStyle: ButtonStyle {
    var kind: CheinButton.Kind = .primary

    func makeBody(configuration: Configuration) -> some View {
        L19CapsuleBody(label: configuration.label, isPressed: configuration.isPressed, kind: kind)
    }
}

struct L19CapsuleBody: View {
    let label: ButtonStyleConfiguration.Label
    let isPressed: Bool
    let kind: CheinButton.Kind
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .font(.chein(.body, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .foregroundStyle(kind == .primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .background(kind == .primary ? CheinColor.primaryFill : CheinColor.raised)
            .clipShape(Capsule())
            .compositingGroup()
            .opacity(CheinButton.capsuleOpacity(isEnabled: isEnabled, isPressed: isPressed))
            .scaleEffect(isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: isPressed)
    }
}

/// The share button of a picture: the system share sheet with the picture, no link (a local trial's theme may not be
/// published). Without a picture it says so.
struct L19PictureShareButton: View {
    let title: String
    let preview: String
    let picture: L19SharePicture.Made?
    @EnvironmentObject private var model: L19Session

    var body: some View {
        if let picture {
            ShareLink(item: picture.image, preview: SharePreview(preview, image: picture.image)) {
                Text(title)
            }
            .buttonStyle(L19CapsuleStyle())
        } else {
            CheinButton(title, haptic: .light) { model.report(L19GamePicture.failed, haptic: .error) }
        }
    }
}

extension L19Session {
    /// Saves a rendered card to Photos and reports what really happened; a second tap while one save runs does nothing.
    func savePicture(_ picture: L19SharePicture.Made?) {
        guard !savingPicture else { return }
        guard let png = picture?.png else {
            report(L19GamePicture.failed, haptic: .error)
            return
        }
        #if os(iOS)
        savingPicture = true
        Task { @MainActor [weak self] in
            let saved = await L19GamePicture.save(png)
            guard let self else { return }
            self.savingPicture = false
            let note = L19GamePicture.note(for: saved)
            self.report(note.copy, haptic: note.haptic)
        }
        #else
        _ = png
        report(L19GamePicture.notSaved, haptic: .error)
        #endif
    }
}
