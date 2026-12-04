import SwiftUI

/// Unified white hero card (`cg-hero`) matching MP `pages/publish/temp/index.wxml`:
/// - Top half: 4:3 cover area with subtle diagonal-stripe placeholder, centered `+` circle & `上传玩法封面`
///   (or the uploaded / default cover image with optional clear button).
/// - Bottom half (same white card): red `*` + large bold `给这个玩法起个名字` title input (`maxlength=20`).
struct TemplateAuthoringCoverHeader: View {
    let imageURL: String?
    @Binding var title: String
    var editable: Bool = true
    /// Round 4 image parity (MP publish/temp wxml:1240 `formData.imgUrl || defaultCover`, utils/template-display.js
    /// `gameTemplateCover`): with no uploaded cover, a built-in interaction game shows its MP default art.
    var defaultCover: Image? = nil
    /// When the parent header already renders the canonical `templateAuthor.field.title` input, set false
    /// so the cover section renders cover artwork without duplicating the title TextField & identifier.
    var showsTitleField: Bool = true
    var onTapCover: (() -> Void)? = nil
    var onClearCover: (() -> Void)? = nil
    @FocusState private var editingTitle: Bool
    @Environment(\.locale) private var locale
    /// MP `cg-title-input` `maxlength="20"`.
    static let titleLimit = 20

    private var limitedTitle: Binding<String> {
        Binding(get: { title }, set: { title = EditorCounter.clamp($0, limit: Self.titleLimit) })
    }

    private var hasUploadedImage: Bool {
        if let imageURL, !imageURL.isEmpty { return true }
        return false
    }

    var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            coverArea
            if showsTitleField {
                titleArea
            }
        }
        .background(CYDS.Tone.card, in: cardShape)
        .clipShape(cardShape)
        .overlay(cardShape.strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline))
        .textCase(nil)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("editorKit.templateCoverHeader")
    }

    private var coverArea: some View {
        Color.clear
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay {
                GeometryReader { geometry in
                    if let imageURL, !imageURL.isEmpty {
                        CYCachedAsyncImage(imageURL, role: .cover)
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                    } else if let defaultCover {
                        defaultCover
                            .resizable()
                            .scaledToFill()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                            .accessibilityHidden(true)
                    } else {
                        placeholderSurface
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                guard editable else { return }
                onTapCover?()
            }
            .overlay(alignment: .topTrailing) {
                if hasUploadedImage, editable, let onClearCover {
                    Button(action: onClearCover) {
                        Image(systemName: "xmark")
                            .cyText(.caption, weight: .bold)
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .frame(width: 28, height: 28)
                            .background(CYDS.Tone.accent.opacity(0.65), in: Circle())
                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    }
                    .buttonStyle(.plain)
                    .padding(CYDS.Space.x1)
                    .accessibilityLabel(Text("templateBasicClear.cover"))
                }
            }
            .accessibilityAddTraits(onTapCover != nil && editable ? .isButton : [])
    }

    private var placeholderSurface: some View {
        ZStack {
            CYDS.Tone.bg
            Canvas { context, size in
                let stripeWidth: CGFloat = 18
                let step = stripeWidth * 2
                let span = size.width + size.height
                var x: CGFloat = -size.height
                while x < span {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + stripeWidth, y: size.height))
                    path.addLine(to: CGPoint(x: x + stripeWidth + size.height, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height, y: 0))
                    path.closeSubpath()
                    context.fill(path, with: .color(CYDS.Tone.raised.opacity(0.5)))
                    x += step
                }
            }
            .allowsHitTesting(false)

            VStack(spacing: CYDS.Space.x3) {
                Image(systemName: "plus")
                    .cyText(.sectionTitle, weight: .regular)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: 52, height: 52)
                    .background(CYDS.Tone.raised, in: Circle())
                    .accessibilityHidden(true)
                Text(verbatim: locale.pick("上传玩法封面", "Upload cover"))
                    .cyText(.bodyMedium, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            }
        }
    }

    private var titleArea: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
            Text(verbatim: "*")
                .cyText(.cardTitle, weight: .semibold)
                .foregroundStyle(CYDS.Tone.danger)
                .accessibilityHidden(true)
            // MP temp/index.wxml:72-73: placeholder 给这个玩法起个名字, maxlength 20.
            TextField(
                text: limitedTitle,
                prompt: Text("templateAuthor.prompt.title").foregroundStyle(CYDS.Tone.text3),
                axis: .vertical
            ) {
                Text("templateAuthor.field.title")
            }
            .lineLimit(1...2)
            .cyText(.pageTitle)
            .foregroundStyle(CYDS.Tone.text)
            .submitLabel(.done)
            .focused($editingTitle)
            .disabled(!editable)
            .accessibilityIdentifier("templateAuthor.field.title")
            .accessibilityHint(editable ? EditorKitText.text("editorKit.cover.editTitleHint") : Text(verbatim: ""))
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x4)
    }
}
