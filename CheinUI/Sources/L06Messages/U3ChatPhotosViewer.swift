import SwiftUI
import CheinDesign
import CheinAssets
#if canImport(Photos)
import Photos
#endif
#if canImport(UIKit)
import UIKit
#endif

// u3 · 12-22 chat-photos viewer — phone 2 of handoff/u3b/chat-photos.html. A full-screen cover (kit E, system-style ✕
// leading from `cheinCover`) that grows out of the tapped tile and shrinks back into the current picture's tile
// (`.navigationTransition(.zoom)`, iOS 18; a plain cover under Reduce Motion). Header: ✕ · name and time · ⋯
// (撤回 on my own pictures while the recall switch is on; 举报 stays in the chat for now). Swipe sideways, pinch, double tap, pull down to close.
// Strip of small pictures; three actions: 存到相册 · 发给朋友 · 在聊天里看.

struct U3ChatPhotosViewerActions {
    let send: (U3ChatPhotosItem) -> Void
    let showInChat: (U3ChatPhotosItem) -> Void
    let recall: (U3ChatPhotosItem) -> Void
}

@MainActor
struct U3ChatPhotosViewer: View {
    @ObservedObject var store: U3ChatPhotosStore
    let open: U3ChatPhotosOpen
    /// Nil under Reduce Motion: no zoom transition.
    let zoom: Namespace.ID?
    let actions: U3ChatPhotosViewerActions

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var current: String?
    @State private var scale: CGFloat = 1
    @State private var steadyScale: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var steadyPan: CGSize = .zero
    @State private var pull: CGFloat = 0
    @State private var saving: Set<String> = []
    @State private var saved: Set<String> = []
    @State private var failures = 0
    @State private var deniedAlert = false
    @State private var recallAsk = false
    @State private var stripWidth: CGFloat = 0
    @State private var appeared = false

    @ScaledMetric(relativeTo: .caption2) private var thumbOn: CGFloat = 40
    @ScaledMetric(relativeTo: .caption2) private var thumbOff: CGFloat = 22
    @ScaledMetric(relativeTo: .title3) private var iconBox: CGFloat = 28

    init(store: U3ChatPhotosStore, open: U3ChatPhotosOpen, zoom: Namespace.ID?, actions: U3ChatPhotosViewerActions) {
        self.store = store
        self.open = open
        self.zoom = zoom
        self.actions = actions
        _current = State(initialValue: open.id)
    }

    private var item: U3ChatPhotosItem? {
        store.items.first { $0.id == current } ?? store.items.first
    }

    private var zoomed: Bool { scale > 1.01 }
    /// Bars fade while the picture is pulled down.
    private var chrome: Double { pull > 12 ? 0 : 1 }

    var body: some View {
        VStack(spacing: 0) {
            header
                .opacity(chrome)
            pager
                .offset(y: pull)
                .scaleEffect(1 - min(pull, 400) / 1600)
                .frame(maxHeight: .infinity)
                .padding(.top, CheinSpace.side)
            strip
                .opacity(chrome)
                .padding(.top, CheinSpace.cardGap)
            actionRow
                .opacity(chrome)
                .padding(.top, CheinSpace.side)
                .padding(.bottom, CheinRadius.xs)
        }
        .background {
            Color.black
                .opacity(1 - Double(min(pull, 360)) / 360)
                .ignoresSafeArea()
        }
        .presentationBackground(.clear)
        .modifier(U3ChatPhotosZoomDestination(id: current ?? open.id, namespace: zoom))
        .alert(Text(CheinCopy(zh: "无法保存到相册", en: "Can't save to Photos").text(lang)), isPresented: $deniedAlert) {
            Button(CheinCopy(zh: "打开设置", en: "Open Settings").text(lang)) { openSettings() }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "请在“设置”中允许添加照片。", en: "Allow adding photos in Settings.").text(lang))
        }
        // QA-564: the kit's list, a full-width sheet at the accessibility text sizes.
        .cheinActions(
            CheinCopy(zh: "撤回这张照片？", en: "Unsend this photo?").text(lang),
            message: CheinCopy(zh: "所有成员将无法查看。", en: "No one in the chat will see it.").text(lang),
            isPresented: $recallAsk,
            actions: recallActions
        )
        .cheinHaptic(.light, trigger: current)
        .cheinHaptic(.success, trigger: saved.count)
        .cheinHaptic(.error, trigger: failures)
        .onChange(of: current) { _, _ in resetZoom(animated: false) }
        .onChange(of: store.items) { _, items in
            if items.isEmpty { dismiss() } else if !items.contains(where: { $0.id == current }) { current = items.first?.id }
        }
        .onAppear {
            guard !appeared else { return }
            appeared = true
            switch open.preset {
            case .saving: saving.insert(open.id)
            case .saved: saved.insert(open.id)
            case .denied: deniedAlert = true
            case .none: break
            }
        }
        .accessibilityAction(.escape) { dismiss() }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: CheinRadius.xs) {
            // The cover's own ✕ sits here (cheinCover, leading); this keeps the title centred.
            Color.clear
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .accessibilityHidden(true)
            VStack(spacing: 1) {
                Text(item?.senderName ?? "")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(item.map { U3ChatPhotosFormat.time($0.sentAt, lang: lang) } ?? "")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            if showsMore {
                more
            } else {
                Color.clear
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// ⋯ holds 撤回 only. 举报 stays in the chat until a report can name the message (no `CheinReportTarget` for
    /// a chat message yet), so ⋯ shows only on my own pictures while the recall switch is on.
    private var showsMore: Bool {
        guard let item else { return false }
        return item.isMine && U3ChatPhotosCapability.recall
    }

    private var more: some View {
        Menu {
            Button(role: .destructive) { recallAsk = true } label: {
                Label(CheinCopy(zh: "撤回", en: "Unsend").text(lang), systemImage: "arrow.uturn.backward")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
        }
        .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
    }

    // MARK: Pictures

    private var pager: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(store.items) { item in
                    page(item)
                        .containerRelativeFrame(.horizontal)
                        .id(item.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $current)
        .scrollIndicators(.hidden)
        .scrollDisabled(zoomed)
        .simultaneousGesture(magnify)
        .simultaneousGesture(drag)
        .onTapGesture(count: 2) { toggleZoom() }
        .accessibilityAction(named: Text(zoomed ? CheinCopy(zh: "缩小", en: "Zoom out").text(lang) : CheinCopy(zh: "放大", en: "Zoom in").text(lang))) { toggleZoom() }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
    }

    private func page(_ item: U3ChatPhotosItem) -> some View {
        let on = item.id == current
        // The whole picture, fitted (owner 12-22); pinch or double tap to fill.
        return U3ChatPhotosThumb(picture: item.picture, full: true, mode: .fit)
            .scaleEffect(on ? scale : 1)
            .offset(on ? pan : .zero)
            .clipped()
            .accessibilityElement()
            .accessibilityLabel(U3ChatPhotosFormat.photoLabel(item, lang: lang))
            .accessibilityAddTraits(.isImage)
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(4, max(1, steadyScale * value.magnification))
            }
            .onEnded { _ in
                steadyScale = scale
                if scale <= 1.01 { resetZoom(animated: true) }
            }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                if zoomed {
                    pan = CGSize(width: steadyPan.width + value.translation.width, height: steadyPan.height + value.translation.height)
                } else if value.translation.height > abs(value.translation.width) {
                    pull = value.translation.height
                }
            }
            .onEnded { value in
                if zoomed {
                    steadyPan = pan
                    return
                }
                if pull > 120 || (pull > 0 && value.predictedEndTranslation.height > 320) {
                    dismiss()
                } else {
                    withAnimation(reduceMotion ? nil : CheinMotion.sheet) { pull = 0 }
                }
            }
    }

    private func toggleZoom() {
        if zoomed {
            resetZoom(animated: true)
        } else {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) {
                scale = 2.5
                steadyScale = 2.5
            }
        }
    }

    private func resetZoom(animated: Bool) {
        withAnimation(animated && !reduceMotion ? CheinMotion.sheet : nil) {
            scale = 1
            steadyScale = 1
            pan = .zero
            steadyPan = .zero
        }
    }

    private func step(_ delta: Int) {
        let items = store.items
        guard let index = items.firstIndex(where: { $0.id == current }) else { return }
        let next = min(items.count - 1, max(0, index + delta))
        withAnimation(reduceMotion ? nil : CheinMotion.glass) { current = items[next].id }
    }

    // MARK: Strip

    private var strip: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 3) {
                ForEach(Array(store.items.enumerated()), id: \.element.id) { index, item in
                    let on = item.id == current
                    Button {
                        withAnimation(reduceMotion ? nil : CheinMotion.glass) { current = item.id }
                    } label: {
                        U3ChatPhotosThumb(picture: item.picture)
                            .frame(width: on ? thumbOn : thumbOff, height: thumbOn)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .opacity(on ? 1 : 0.55)
                            .padding(.horizontal, on ? 6 : 0)
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "第 \(index + 1) 张", en: "Photo \(index + 1)").text(lang)))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.horizontal, max(0, stripWidth / 2 - thumbOn / 2 - 6), for: .scrollContent)
        .scrollPosition(id: $current, anchor: .center)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            stripWidth = width
        }
    }

    // MARK: Actions

    private var actionRow: some View {
        HStack(spacing: 0) {
            actionButton(CheinCopy(zh: "保存到相册", en: "Save to Photos"), spoken: saveSpoken) {
                saveIcon
            } action: {
                if let item { save(item) }
            }
            if U3ChatPhotosCapability.sendToChat {
                actionButton(CheinCopy(zh: "发给朋友", en: "Send to a friend"), spoken: nil) {
                    Image(systemName: "paperplane")
                } action: {
                    if let item { actions.send(item) }
                }
            }
            actionButton(CheinCopy(zh: "查看原消息", en: "Show in chat"), spoken: nil) {
                Image(systemName: "bubble.left")
            } action: {
                if let item { actions.showInChat(item) }
            }
        }
        .padding(.horizontal, CheinRadius.fieldArea)
    }

    private func actionButton<Icon: View>(_ title: CheinCopy, spoken: String?, @ViewBuilder icon: () -> Icon, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                icon()
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: iconBox, minHeight: iconBox)
                Text(title.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(spoken ?? title.text(lang)))
    }

    private var isSaving: Bool { item.map { saving.contains($0.id) } ?? false }
    private var isSaved: Bool { item.map { saved.contains($0.id) } ?? false }

    /// Saving = a spinner in place of the icon; saved = a tick in place of the icon.
    @ViewBuilder
    private var saveIcon: some View {
        if isSaving {
            ProgressView()
        } else {
            Image(systemName: isSaved ? "checkmark" : "square.and.arrow.down")
                .contentTransition(.symbolEffect(.replace))
        }
    }

    private var saveSpoken: String {
        if isSaving { return CheinCopy(zh: "正在保存", en: "Saving").text(lang) }
        if isSaved { return CheinCopy(zh: "已保存", en: "Saved").text(lang) }
        return CheinCopy(zh: "保存到相册", en: "Save to Photos").text(lang)
    }

    /// Add-only Photos access, asked by the system on the first tap (R13); denied → 去设置打开.
    private func save(_ item: U3ChatPhotosItem) {
        guard !saving.contains(item.id), !saved.contains(item.id) else { return }
        if U3ChatPhotosSaver.isDenied {
            deniedAlert = true
            return
        }
        saving.insert(item.id)
        Task { @MainActor in
            let result = await U3ChatPhotosSaver.save(item.picture)
            saving.remove(item.id)
            switch result {
            case .saved:
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { _ = saved.insert(item.id) }
            case .denied:
                deniedAlert = true
            case .failed:
                failures += 1
            }
        }
    }

    /// The photo is taken when the list opens: the one on screen then is the one unsent.
    private var recallActions: [CheinPopupAction] {
        guard let target = item else { return [] }
        return [CheinPopupAction(CheinCopy(zh: "撤回", en: "Unsend").text(lang), role: .destructive) { recall(target) }]
    }

    private func recall(_ item: U3ChatPhotosItem) {
        let items = store.items
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            let neighbour = index + 1 < items.count ? items[index + 1] : (index > 0 ? items[index - 1] : nil)
            current = neighbour?.id
        }
        actions.recall(item)
    }

    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
    }
}

// MARK: - Saving

enum U3ChatPhotosSaveResult: Equatable {
    case saved, denied, failed
}

@MainActor
enum U3ChatPhotosSaver {
    /// The person said no before: show 去设置打开 without asking again.
    static var isDenied: Bool {
        #if canImport(Photos) && canImport(UIKit)
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        return status == .denied || status == .restricted
        #else
        return false
        #endif
    }

    static func save(_ picture: U3ChatPhotosPicture) async -> U3ChatPhotosSaveResult {
        #if canImport(Photos) && canImport(UIKit)
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        guard let data = await data(for: picture), !data.isEmpty else { return .failed }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
        #else
        return .failed
        #endif
    }

    private static func data(for picture: U3ChatPhotosPicture) async -> Data? {
        switch picture {
        case .asset(let path):
            #if canImport(UIKit)
            return CheinAssets.uiImage(path)?.jpegData(compressionQuality: 0.95)
            #else
            return nil
            #endif
        case .remote(let url, _):
            guard let result = try? await URLSession.shared.data(from: url) else { return nil }
            let (data, response) = result
            // Never write an error page to Photos.
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { return nil }
            return data
        }
    }
}
