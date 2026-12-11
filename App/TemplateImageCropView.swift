import SwiftUI

/// Local draft-ID-bound crop controls, reused by bounded template and story-image hosts.
@MainActor struct TemplateImageCropView: View {
    let draft: TemplateImageCropDraft
    let confirm: (UUID, TemplateImageCropRect) -> Void
    let cancel: (UUID) -> Void
    var body: some View {
        TemplateImageCropControls(draft: draft, confirm: confirm, cancel: cancel)
            .id(draft.id) // Replacement resets every control and retires the old view.
    }
}

@MainActor private struct TemplateImageCropControls: View {
    let draft: TemplateImageCropDraft
    let confirm: (UUID, TemplateImageCropRect) -> Void
    let cancel: (UUID) -> Void
    @State private var horizontal = 0.5
    @State private var vertical = 0.5
    @State private var zoom = 1.0
    /// pages/crop `exportError`: the preview is still up, but the crop file was not produced.
    @State private var exportFailed = false
    @Environment(\.locale) private var locale
    private var rect: TemplateImageCropRect? {
        try? .init(sourceWidth: draft.source.width, sourceHeight: draft.source.height,
                   horizontal: horizontal, vertical: vertical, zoom: zoom)
    }
    var body: some View {
        // MP pages/crop: title bar / stage / bottom bar 取消 · 还原 · 选取.
        // vf 12-11: centred card-title 600 title on a 44 pt bar; the stage is the page colour (black for players,
        // the light page for the creator/merchant host) with the frame (1px rgba(255,255,255,.72)) and thirds grid;
        // the bar is a top hairline + three 64rpx capsules spread edge to edge (label size, 600).
        VStack(spacing: 0) {
            Text(LocalizedStringKey(CropPageModel.Copy.title))
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                .accessibilityAddTraits(.isHeader)
            if let rect, let preview = try? TemplateImageCropRenderer.preview(draft.source, rect: rect) {
                Image(uiImage: preview).resizable()
                    .aspectRatio(CGFloat(draft.source.width) / CGFloat(draft.source.height), contentMode: .fit)
                    .overlay { cropFrame }
                    .frame(maxHeight: 240)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x6)
                    .background(CYDS.Tone.bg)
                    .accessibilityLabel("image.crop.preview")
                // A ready frame offers confirm and reset. Bar labels stay. A failed export adds 裁剪没有完成 and 使用原图.
                let page = CropPageModel.facts(hasOpener: true, paths: [draft.id.uuidString],
                                               width: Double(draft.source.width), height: Double(draft.source.height))
                if exportFailed {
                    CYInlineError(
                        text: Text(verbatim: locale.pick("裁剪没有完成", "The crop didn't finish")),
                        retryTitle: "publishParity.crop.useOriginal",
                        retryIdentifier: "template.imageCrop.useOriginal",
                        onRetry: useOriginal
                    )
                    .padding(.top, CYDS.Space.x4)
                    .accessibilityIdentifier("template.imageCrop.exportFailed")
                }
                // Native-only: the MP drags / pinches the photo; here the same pan and zoom are three sliders.
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Text("image.crop.horizontal").cyText(.label).foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                    Slider(value: $horizontal, in: 0...1).disabled(zoom == 1)
                        .accessibilityLabel("image.crop.horizontal")
                        .accessibilityIdentifier("template.imageCrop.horizontal")
                    Text("image.crop.vertical").cyText(.label).foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                    Slider(value: $vertical, in: 0...1).disabled(zoom == 1)
                        .accessibilityLabel("image.crop.vertical")
                        .accessibilityIdentifier("template.imageCrop.vertical")
                    Text("image.crop.zoom").cyText(.label).foregroundStyle(CYDS.Tone.text2).accessibilityHidden(true)
                    Slider(value: $zoom, in: 1...4).accessibilityLabel("image.crop.zoom")
                        .accessibilityValue(Text(verbatim: zoom.formatted(.percent.precision(.fractionLength(0)))))
                        .accessibilityIdentifier("template.imageCrop.zoom")
                }
                .padding(.vertical, CYDS.Space.x4)
                // MP bar: 取消 · 还原 · 选取 (space-between); 选取 reads 重试裁剪 after a failed export.
                bar {
                    cancelButton
                    if page.canReset {
                        Spacer(minLength: CYDS.Space.x2)
                        CYTextPill("fixr8.crop.reset") {
                            exportFailed = false
                            horizontal = 0.5; vertical = 0.5; zoom = 1
                        }
                        .accessibilityIdentifier("template.imageCrop.reset")
                    }
                    if page.canConfirm {
                        Spacer(minLength: CYDS.Space.x2)
                        solidPill(LocalizedStringKey(exportFailed ? CropPageModel.Copy.retry : CropPageModel.Copy.confirm),
                                  identifier: "template.imageCrop.confirm") {
                            exportFailed = false
                            if (try? TemplateImageCropRenderer.render(draft.source, rect: rect)) != nil {
                                confirm(draft.id, rect)
                            } else {
                                exportFailed = true
                            }
                        }
                    }
                }
            } else {
                // Unreadable source or unrenderable preview. Title is the live 图片没能打开.
                // 使用原图 only when the page allows it.
                let page = CropPageModel.facts(hasOpener: true, paths: [draft.id.uuidString],
                                               width: Double(draft.source.width), height: Double(draft.source.height),
                                               failed: true)
                // MP cy-error 图片没能打开 · sub on `.crop__stage--empty` (bg-elevated, space-6 / page-x padding);
                // the bar keeps 取消 · 使用原图.
                CYEmptyState(systemImage: "photo.badge.exclamationmark", "pages.crop.openFailed",
                             detail: LocalizedStringKey(CropPageModel.Copy.error),
                             messageIdentifier: "template.imageCrop.failed", kind: .failure)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CYDS.Space.x8)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .background(CYDS.Tone.card)
                bar {
                    cancelButton
                    if page.canUseOriginal,
                       let original = try? TemplateImageCropRect(sourceWidth: draft.source.width, sourceHeight: draft.source.height,
                                                                 horizontal: 0.5, vertical: 0.5, zoom: 1) {
                        Spacer(minLength: CYDS.Space.x2)
                        solidPill("publishParity.crop.useOriginal", identifier: "template.imageCrop.useOriginal") {
                            confirm(draft.id, original)
                        }
                    }
                }
            }
        }
        .onDisappear { cancel(draft.id) }
    }

    /// `.crop__mask` frame line (rgba(255,255,255,.72)) and the `.crop__grid` thirds (rgba(255,255,255,.5)).
    private var cropFrame: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                Path { path in
                    for f: CGFloat in [1.0 / 3.0, 2.0 / 3.0] {
                        path.move(to: CGPoint(x: w * f, y: 0)); path.addLine(to: CGPoint(x: w * f, y: h))
                        path.move(to: CGPoint(x: 0, y: h * f)); path.addLine(to: CGPoint(x: w, y: h * f))
                    }
                }
                .stroke(CYDS.Tone.onMedia.opacity(0.5), lineWidth: 1)
                Rectangle().strokeBorder(CYDS.Tone.onMedia.opacity(0.72), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// MP `.crop__action` 取消: the grey 64rpx capsule.
    private var cancelButton: some View {
        CYTextPill("publishParity.crop.cancel") { cancel(draft.id) }
            .accessibilityIdentifier("template.imageCrop.cancel")
    }

    /// MP `.crop__action--confirm text`: the white solid 64rpx capsule (--cy-btn-solid-bg / -fg). One call site
    /// serves 选取 / 重试裁剪 and 使用原图, so the screen still has one primary.
    private func solidPill(_ title: LocalizedStringKey, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(CYDS.Tone.onAccent)
                .padding(.horizontal, CYDS.Space.x4)
                .frame(minHeight: CYDS.Size.chip)
                .background(CYDS.Tone.accent, in: Capsule())
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    /// MP crop__bar: a top hairline, then one row of small capsules spread edge to edge (stacked at accessibility sizes).
    private func bar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) {
            Divider().overlay(CYDS.Tone.hairline)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { content() }.frame(maxWidth: .infinity)
                VStack(alignment: .trailing, spacing: CYSpacing.sm) { content() }.frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(minHeight: 56)
        }
    }

    /// MP `onUseOriginal`: the identity rect keeps the original bytes.
    private func useOriginal() {
        exportFailed = false
        guard let original = try? TemplateImageCropRect(sourceWidth: draft.source.width, sourceHeight: draft.source.height,
                                                        horizontal: 0.5, vertical: 0.5, zoom: 1) else { return }
        confirm(draft.id, original)
    }
}
