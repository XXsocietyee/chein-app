import SwiftUI
import UIKit

/// Native counterpart of mini-program pages/crop: a centered frame of the requested ratio, pinch/pan
/// under it (clamped by `MiniCropGeometry`), and cancel / reset (use-original after a failure) / confirm for each image in turn.
/// Purely local: it returns source rectangles and never uploads or writes anything.
@MainActor struct MiniCropView: View {
    enum Result: Equatable { case original, crop(MiniCropGeometry.SourceRect) }

    let images: [UIImage]
    let ratio: String
    let onFinish: ([Result]) -> Void
    let onCancel: () -> Void
    /// A7-04: true when the cropper is its own pushed page (MP pages/crop); embedded hosts keep their title.
    var showsNavigationTitle = false
    /// r8 A7-05 (MP crop wxml:2 `shape`): `.circle` for avatars; the frame stays the ratio's frame.
    var shape: CropGapShape = .rect
    @State private var session: MiniCropSession
    @State private var gestureScale = 1.0
    @State private var gestureOffset = CGSize.zero
    /// pages/crop `exportError`: the frame stayed ready, but 选取 did not produce a crop.
    @State private var exportFailed = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    init(images: [UIImage], ratio: String, showsNavigationTitle: Bool = false, shape: CropGapShape = .rect, onFinish: @escaping ([Result]) -> Void, onCancel: @escaping () -> Void) {
        self.showsNavigationTitle = showsNavigationTitle
        self.shape = shape
        self.images = images
        self.ratio = ratio
        self.onFinish = onFinish
        self.onCancel = onCancel
        _session = State(initialValue: MiniCropSession(
            ratio: ratio,
            imageSizes: images.map { MiniCropSession.ImageSize(width: Double($0.size.width), height: Double($0.size.height)) }))
    }

    private var index: Int { session.index }
    private var scale: Double { session.scale }
    private var offset: CGSize { CGSize(width: session.offsetX, height: session.offsetY) }
    /// pages/crop page model: phase, batch position (`—` when unknown, never 0/0) and action gates.
    /// `exportFailed` turns 选取 into 重试裁剪, as the MP bar does after 裁剪没有完成.
    private var page: CropPageFacts { CropPageModel.facts(session: session, exportFailed: exportFailed) }

    var body: some View {
        // Mini `pages/crop`: bar / near-black stage with a fixed frame / bottom bar (取消 · 还原 capsules, 选取 solid right).
        VStack(spacing: 0) {
            // A7-04: no hero header. Standalone, the inline nav title reads 裁剪 (i/n); embedded in a host form, one
            // compact 裁剪 i/n line stands in, so the host page keeps its own navigation title.
            if !showsNavigationTitle {
                HStack(spacing: CYSpacing.sm) {
                    // `publishParity.crop.progress` already reads 裁剪 i/n; one image reads 裁剪.
                    Group {
                        if images.count > 1 { progressLabel.monospacedDigit().accessibilityIdentifier("miniCrop.progress") }
                        else { Text("publishParity.crop.title") }
                    }
                    .cyText(.cardTitle).foregroundStyle(CYColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.vertical, CYSpacing.sm)
                .accessibilityElement(children: .combine)
            }
            Group {
                // The canvas measures the frame, so it stays mounted while the page model is still loading.
                if images.indices.contains(index), page.phase != .error, page.phase != .unknown { canvas(images[index]) }
                else if images.isEmpty {
                    // MP crop__missing: cy-empty 没有可裁剪的图片; the bar's one action is 返回上一页.
                    CYEmptyState(systemImage: "photo.on.rectangle", LocalizedStringKey(CropPageModel.Copy.empty),
                                 messageIdentifier: "miniCrop.empty")
                } else if page.phase == .unknown {
                    // MP layout(): an unreadable size is the same 图片没能打开 state with the size reason as its sub.
                    CYEmptyState(systemImage: "questionmark.square.dashed", "pages.crop.openFailed",
                                 detail: LocalizedStringKey(CropPageModel.Copy.unknown), messageIdentifier: "miniCrop.unknown")
                } else {
                    // pages/crop/index.wxml error: cy-error 图片没能打开 · sub · 重试 (re-opens this image).
                    // 使用原图 / 取消 stay in the bar.
                    CYEmptyState(systemImage: "photo.badge.exclamationmark", "pages.crop.openFailed",
                                 detail: LocalizedStringKey(CropPageModel.Copy.error), messageIdentifier: "miniCrop.failed",
                                 actionTitle: "common.retry", actionIdentifier: "miniCrop.retry", kind: .failure,
                                 action: retrySource)
                }
            }
            .overlay {
                // A7-08-r7: MP waiting state 正在准备图片 until the frame is measured.
                if page.phase == .loading, !images.isEmpty {
                    ProgressView { Text(LocalizedStringKey(CropPageModel.Copy.loading)) }
                        .accessibilityIdentifier("miniCrop.loading")
                }
            }
            .overlay(alignment: .bottom) {
                // pages/crop/index.wxml export error: title 裁剪没有完成, action 使用原图. The bar labels stay.
                if exportFailed, page.phase == .ready {
                    CYInlineError(
                        text: Text(verbatim: locale.pick("裁剪没有完成", "The crop didn't finish")),
                        retryTitle: "publishParity.crop.useOriginal",
                        retryIdentifier: "miniCrop.useOriginal",
                        onRetry: useOriginal
                    )
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.bottom, CYSpacing.md)
                    .accessibilityIdentifier("miniCrop.exportFailed")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .frame(minHeight: typeSize.isAccessibilitySize ? 180 : 240)
            controls
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.vertical, CYSpacing.sm)
                .background(.bar) // native-r3-b: system bar material + hairline instead of page colour + drawn line
                .overlay(alignment: .top) { Divider().accessibilityHidden(true) }
        }
        .background(CYColor.bgPage.ignoresSafeArea())
        .modifier(MiniCropNavigationTitle(enabled: showsNavigationTitle, count: images.count, index: index))
        .transaction { transaction in
            if reduceMotion { transaction.disablesAnimations = true }
        }
    }

    /// MP `onReset` (还原): the frame returns to the initial scale and offset.
    private func resetFrame() {
        exportFailed = false
        gestureScale = 1
        gestureOffset = .zero
        session.reset()
    }

    /// MP `onUseOriginal` after an export failure: keep this image and move on.
    private func useOriginal() {
        exportFailed = false
        if session.useOriginal() { afterAdvance() }
    }

    /// r9 A7-08b: MP `onRetrySource` re-starts the current image without advancing.
    private func retrySource() {
        exportFailed = false
        gestureScale = 1
        gestureOffset = .zero
        session.retryCurrent()
    }

    /// Localized `1/2` when the model knows the position; the em dash otherwise. One image shows nothing.
    @ViewBuilder private var progressLabel: some View {
        let text = page.progressText
        Group {
            if text.isEmpty { EmptyView() }
            else if text == CropPageModel.unknownDisplay { Text(verbatim: text) }
            else { Text("publishParity.crop.progress \(index + 1) \(images.count)").accessibilityLabel(Text("publishParity.crop.progress.a11y \(index + 1) \(images.count)")) }
        }
    }

    @ViewBuilder private var controls: some View {
        if images.isEmpty {
            // Mini-program missing-source state: one full-width 返回上一页, no crop actions.
            // Liquid Dark: the empty state's single way back is the stroked secondary capsule (std-refs 1685).
            Button(action: onCancel) { Text("pages.crop.back").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.secondary))
                .accessibilityIdentifier("miniCrop.cancel")
        } else if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: CYSpacing.sm) { controlButtons }
        } else {
            HStack(spacing: CYSpacing.md) { controlButtons }
        }
    }

    @ViewBuilder private var controlButtons: some View {
        // MP bar (M-09 final): three small capsules 取消 · 还原 · 选取.
        Button("publishParity.crop.cancel", role: .cancel, action: onCancel)
            .buttonStyle(.cy(.secondary, fullWidth: false))
            .accessibilityIdentifier("miniCrop.cancel")
        // pages/crop/index.wxml bar: waiting is 取消 only; ready is 取消 · 还原 · 选取;
        // a source error replaces 还原 and 选取 with 使用原图.
        if page.phase == .ready {
            if !typeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.sm) }
            Button { resetFrame() } label: { Label("fixr8.crop.reset", systemImage: "arrow.counterclockwise") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(!page.canReset)
                .accessibilityIdentifier("miniCrop.reset")
            Button(LocalizedStringKey(page.confirmKey)) { confirm() }
                .buttonStyle(.cy(.primary, fullWidth: false))
                .disabled(!page.canConfirm)
                .accessibilityIdentifier("miniCrop.confirm")
        } else if page.canUseOriginal {
            if !typeSize.isAccessibilitySize { Spacer(minLength: CYSpacing.sm) }
            Button("publishParity.crop.useOriginal") { if session.useOriginal() { afterAdvance() } }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .accessibilityIdentifier("miniCrop.useOriginal")
        }
    }

    private func canvas(_ image: UIImage) -> some View {
        GeometryReader { proxy in
            let size = image.size
            if let frame = MiniCropGeometry.frame(ratio: ratio, imageWidth: size.width, imageHeight: size.height,
                                                  availableWidth: proxy.size.width, availableHeight: proxy.size.height) {
                // The reader stays mounted while waiting so the frame can be measured. The gesture
                // stage (image, mask, pinch/pan) mounts only once sourceState is ready.
                ZStack {
                    if page.phase == .ready {
                        let live = clamped(scale: scale * gestureScale, x: offset.width + gestureOffset.width,
                                           y: offset.height + gestureOffset.height, image: size, frame: frame)
                        let base = max(frame.width / size.width, frame.height / size.height)
                        // The whole image stays visible under a dimmed mask; only the frame cut-out is clear.
                        // The canvas clips at its edges only.
                        Image(uiImage: image).resizable()
                            .frame(width: size.width * base * live.scale, height: size.height * base * live.scale)
                            .offset(x: live.x, y: live.y)
                            .frame(width: frame.width, height: frame.height)
                            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                            .overlay {
                                MiniCropGapOverlay(shape: shape, cropSize: CGSize(width: frame.width, height: frame.height))
                                    .accessibilityIdentifier("miniCrop.overlay")
                            }
                            .contentShape(Rectangle())
                            .gesture(SimultaneousGesture(
                                MagnifyGesture().onChanged { gestureScale = $0.magnification }.onEnded { _ in commit(image: size, frame: frame) },
                                DragGesture().onChanged { gestureOffset = $0.translation }.onEnded { _ in commit(image: size, frame: frame) }))
                            .accessibilityLabel(Text("image.crop.preview"))
                            .accessibilityValue(Text(verbatim: "\(Int((live.scale * 100).rounded()))%"))
                            // VoiceOver swipe up / down zooms in 25% steps (pinch has no accessible equivalent).
                            .accessibilityAdjustableAction { direction in
                                let step = direction == .increment ? 1.25 : 0.8
                                session.applyGesture(scale: scale * step, x: offset.width, y: offset.height)
                            }
                            .accessibilityIdentifier("miniCrop.canvas")
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .task(id: frame.width * 10_000 + frame.height) { session.setFrame(width: frame.width, height: frame.height) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private func clamped(scale: Double, x: Double, y: Double, image: CGSize, frame: (width: Double, height: Double)) -> MiniCropGeometry.Transform {
        MiniCropGeometry.clamp(scale: scale, x: x, y: y, imageWidth: image.width, imageHeight: image.height,
                               frameWidth: frame.width, frameHeight: frame.height)
    }

    private func commit(image: CGSize, frame: (width: Double, height: Double)) {
        session.applyGesture(scale: scale * gestureScale, x: offset.width + gestureOffset.width, y: offset.height + gestureOffset.height)
        gestureScale = 1; gestureOffset = .zero
    }

    private func confirm() {
        exportFailed = false
        if session.confirm() {
            afterAdvance()
        } else if session.currentSize != nil, session.frameWidth > 0, session.frameHeight > 0 {
            exportFailed = true
        }
    }

    private func afterAdvance() {
        gestureScale = 1; gestureOffset = .zero
        if session.isFinished {
            onFinish(session.outcomes.map { outcome -> Result in
                switch outcome {
                case .original: return .original
                case .crop(let rect): return .crop(rect)
                }
            })
        }
    }
}


/// A7-04: MP pages/crop nav bar title 裁剪, with i/n for a batch. Inline, system back.
private struct MiniCropNavigationTitle: ViewModifier {
    let enabled: Bool
    let count: Int
    let index: Int
    func body(content: Content) -> some View {
        if enabled {
            if count > 1 {
                content.navigationTitle(Text("publishParity.crop.progress \(index + 1) \(count)")).navigationBarTitleDisplayMode(.inline)
            } else {
                content.navigationTitle(Text("publishParity.crop.title")).navigationBarTitleDisplayMode(.inline)
            }
        } else {
            content
        }
    }
}
