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
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text("template.imageCrop.title").font(.headline).accessibilityAddTraits(.isHeader)
            if let rect, let preview = try? TemplateImageCropRenderer.preview(draft.source, rect: rect) {
                Image(uiImage: preview).resizable()
                    .aspectRatio(CGFloat(draft.source.width) / CGFloat(draft.source.height), contentMode: .fit)
                    .frame(maxHeight: 240)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("image.crop.preview")
                Text("image.crop.horizontal").font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
                Slider(value: $horizontal, in: 0...1).disabled(zoom == 1)
                    .accessibilityLabel("image.crop.horizontal")
                    .accessibilityIdentifier("template.imageCrop.horizontal")
                Text("image.crop.vertical").font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
                Slider(value: $vertical, in: 0...1).disabled(zoom == 1)
                    .accessibilityLabel("image.crop.vertical")
                    .accessibilityIdentifier("template.imageCrop.vertical")
                Text("image.crop.zoom").font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
                Slider(value: $zoom, in: 1...4).accessibilityLabel("image.crop.zoom")
                    .accessibilityValue(Text(verbatim: zoom.formatted(.percent.precision(.fractionLength(0)))))
                    .accessibilityIdentifier("template.imageCrop.zoom")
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
                    .accessibilityIdentifier("template.imageCrop.exportFailed")
                }
                if page.canConfirm {
                    Button {
                        exportFailed = false
                        if (try? TemplateImageCropRenderer.render(draft.source, rect: rect)) != nil {
                            confirm(draft.id, rect)
                        } else {
                            exportFailed = true
                        }
                    } label: { Text("template.imageCrop.confirm").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("template.imageCrop.confirm")
                }
                if page.canReset {
                    Button {
                        exportFailed = false
                        horizontal = 0.5; vertical = 0.5; zoom = 1
                    } label: { Label("template.imageCrop.reset", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(.cy(.link))
                        .accessibilityIdentifier("template.imageCrop.reset")
                }
            } else {
                // Unreadable source or unrenderable preview. Title is the live 图片没能打开.
                // 使用原图 only when the page allows it.
                let page = CropPageModel.facts(hasOpener: true, paths: [draft.id.uuidString],
                                               width: Double(draft.source.width), height: Double(draft.source.height),
                                               failed: true)
                Text("pages.crop.openFailed").foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("template.imageCrop.failed")
                if page.canUseOriginal,
                   let original = try? TemplateImageCropRect(sourceWidth: draft.source.width, sourceHeight: draft.source.height,
                                                             horizontal: 0.5, vertical: 0.5, zoom: 1) {
                    Button { confirm(draft.id, original) } label: { Text("publishParity.crop.useOriginal").frame(maxWidth: .infinity) }
                        .buttonStyle(.cy(.secondary))
                        .accessibilityIdentifier("template.imageCrop.useOriginal")
                }
            }
            Button("image.retained.cancel", role: .cancel) { cancel(draft.id) }
                .buttonStyle(.cy(.link))
                .accessibilityIdentifier("template.imageCrop.cancel")
        }
        .onDisappear { cancel(draft.id) }
    }

    /// MP `onUseOriginal`: the identity rect keeps the original bytes.
    private func useOriginal() {
        exportFailed = false
        guard let original = try? TemplateImageCropRect(sourceWidth: draft.source.width, sourceHeight: draft.source.height,
                                                        horizontal: 0.5, vertical: 0.5, zoom: 1) else { return }
        confirm(draft.id, original)
    }
}
