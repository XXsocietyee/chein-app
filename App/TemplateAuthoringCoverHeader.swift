import SwiftUI

/// Design hand-off r1 CF-44: the gameplay editor opens on a 16:9 cover with the title over its bottom
/// edge (it was a 1:1 cover that filled the first screen). The cover uses the gated cached image loader;
/// with no cover it shows the neutral fallback, never a placeholder glyph block.
///
/// verify-r1 2.9 (`237:43689`): the title on the cover is the name field itself (white, with a pencil), so the page has
/// no separate 名称 row. The field keeps the `templateAuthor.field.title` identifier.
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
    @FocusState private var editingTitle: Bool
    /// MP `cg-title-input` `maxlength="20"`.
    static let titleLimit = 20

    private var limitedTitle: Binding<String> {
        Binding(get: { title }, set: { title = EditorCounter.clamp($0, limit: Self.titleLimit) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Color.clear
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .overlay {
                    GeometryReader { geometry in
                        if let imageURL, !imageURL.isEmpty {
                            // The shared loader draws 16:10; centre it and clip to 16:9.
                            CYCachedAsyncImage(imageURL, role: .cover)
                                .frame(width: geometry.size.width, height: geometry.size.width * 10.0 / 16.0)
                                .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                        } else if let defaultCover {
                            defaultCover
                                .resizable()
                                .scaledToFill()
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                                .accessibilityHidden(true)
                        } else {
                            CYDS.Tone.raised
                                .overlay(
                                    Image(systemName: "photo")
                                        .accessibilityHidden(true)
                                        .cyText(.sectionTitle)
                                        .foregroundStyle(CYDS.Tone.text2)
                                )
                        }
                    }
                }
                .clipShape(.rect(cornerRadius: CYDS.Radius.card, style: .continuous))
            if showsTitleField {
                // MP temp/index.wxml:1253-1254: placeholder 给这个玩法起个名字, maxlength 20.
                TextField(text: limitedTitle, prompt: Text("templateAuthor.prompt.title"), axis: .vertical) {
                    Text("templateAuthor.field.title")
                }
                .lineLimit(1...3)
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
                .submitLabel(.done)
                .focused($editingTitle)
                .disabled(!editable)
                .accessibilityIdentifier("templateAuthor.field.title")
                .accessibilityHint(editable ? EditorKitText.text("editorKit.cover.editTitleHint") : Text(verbatim: ""))
            }
        }
        .textCase(nil)
        .padding(.bottom, CYDS.Space.x2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("editorKit.templateCoverHeader")
    }
}
