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
            // MP pages/crop: title bar / stage / bottom bar 取消 · 还原 · 选取.
            Text("template.imageCrop.title").cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let rect, let preview = try? TemplateImageCropRenderer.preview(draft.source, rect: rect) {
                Image(uiImage: preview).resizable()
                    .aspectRatio(CGFloat(draft.source.width) / CGFloat(draft.source.height), contentMode: .fit)
                    .frame(maxHeight: 240)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("image.crop.preview")
                Text("image.crop.horizontal").cyText(.label).foregroundStyle(CYColor.textSecondary).accessibilityHidden(true)
                Slider(value: $horizontal, in: 0...1).disabled(zoom == 1)
                    .accessibilityLabel("image.crop.horizontal")
                    .accessibilityIdentifier("template.imageCrop.horizontal")
                Text("image.crop.vertical").cyText(.label).foregroundStyle(CYColor.textSecondary).accessibilityHidden(true)
                Slider(value: $vertical, in: 0...1).disabled(zoom == 1)
                    .accessibilityLabel("image.crop.vertical")
                    .accessibilityIdentifier("template.imageCrop.vertical")
                Text("image.crop.zoom").cyText(.label).foregroundStyle(CYColor.textSecondary).accessibilityHidden(true)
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
                // MP bar: 取消 · 还原 · 选取 in one row (stacked at accessibility sizes); 选取 reads 重试裁剪 after a failed export.
                bar {
                    cancelButton
                    if page.canReset {
                        Button {
                            exportFailed = false
                            horizontal = 0.5; vertical = 0.5; zoom = 1
                        } label: { Label("fixr8.crop.reset", systemImage: "arrow.counterclockwise") }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("template.imageCrop.reset")
                    }
                    if page.canConfirm {
                        Button {
                            exportFailed = false
                            if (try? TemplateImageCropRenderer.render(draft.source, rect: rect)) != nil {
                                confirm(draft.id, rect)
                            } else {
                                exportFailed = true
                            }
                        } label: { Text(LocalizedStringKey(exportFailed ? CropPageModel.Copy.retry : CropPageModel.Copy.confirm)) }
                            .buttonStyle(.cy(.primary, fullWidth: false))
                            .accessibilityIdentifier("template.imageCrop.confirm")
                    }
                }
            } else {
                // Unreadable source or unrenderable preview. Title is the live 图片没能打开.
                // 使用原图 only when the page allows it.
                let page = CropPageModel.facts(hasOpener: true, paths: [draft.id.uuidString],
                                               width: Double(draft.source.width), height: Double(draft.source.height),
                                               failed: true)
                // MP cy-error 图片没能打开 · sub; the bar keeps 取消 · 使用原图.
                CYEmptyState(systemImage: "photo.badge.exclamationmark", "pages.crop.openFailed",
                             detail: LocalizedStringKey(CropPageModel.Copy.error),
                             messageIdentifier: "template.imageCrop.failed", kind: .failure)
                bar {
                    cancelButton
                    if page.canUseOriginal,
                       let original = try? TemplateImageCropRect(sourceWidth: draft.source.width, sourceHeight: draft.source.height,
                                                                 horizontal: 0.5, vertical: 0.5, zoom: 1) {
                        Button { confirm(draft.id, original) } label: { Text("publishParity.crop.useOriginal") }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                            .accessibilityIdentifier("template.imageCrop.useOriginal")
                    }
                }
            }
        }
        .onDisappear { cancel(draft.id) }
    }

    private var cancelButton: some View {
        Button("image.retained.cancel", role: .cancel) { cancel(draft.id) }
            .buttonStyle(.cy(.secondary, fullWidth: false))
            .accessibilityIdentifier("template.imageCrop.cancel")
    }

    /// MP crop__bar: one row of small capsules, stacked when long labels or large type would clip them.
    private func bar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: CYSpacing.sm) { content() }.frame(maxWidth: .infinity, alignment: .trailing)
            VStack(alignment: .trailing, spacing: CYSpacing.sm) { content() }.frame(maxWidth: .infinity, alignment: .trailing)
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
