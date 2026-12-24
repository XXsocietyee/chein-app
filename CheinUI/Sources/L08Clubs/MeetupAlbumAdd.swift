import SwiftUI
import CheinDesign
import CheinRoute
#if canImport(PhotosUI)
import PhotosUI
#endif

// MARK: - meetup-album · add photos
//
// Owner decision (12-22): adding photos uses the system photo picker only, with no photo-library permission. 加照片
// opens `PhotosPicker` straight from the album (`.photosPicker`, images, ordered selection). The app reads only the
// photos the author picks, through `PhotosPickerItem`; it never reads the library.
//
// This screen shows only the chosen photos: title 加 N 张, tap a photo to leave it out, 再选几张 opens the picker again,
// one button 加 N 张. Every photo is re-encoded on the phone as a JPEG with no metadata (no EXIF, no GPS), checked
// against the size limits, and uploaded with its own progress and retry.

struct MeetupAlbumAdd: View {
    /// CheinHost review states (DEBUG sample only).
    struct Preset {
        var upload = false

        init(state: String) {
            // Review pictures only: a Release build never uploads before 加 N 张 is tapped.
            #if DEBUG
            upload = state == "uploading" || state == "upload-failed"
            #endif
        }
    }

    /// One chosen photo. In a real build it always comes from the system picker.
    struct Chosen: Identifiable {
        let id: String
        #if canImport(PhotosUI)
        var item: PhotosPickerItem?
        #endif
        /// DEBUG sample only: a bundled prototype picture.
        var samplePath: String?
    }

    let meetup: MeetupAlbumMeetup
    let source: MeetupAlbumSource
    /// Photos this person may still add (100 per person).
    let remaining: Int
    let initial: [Chosen]
    let preset: Preset
    let onAdded: @MainActor ([MeetupAlbumPhoto]) -> Void
    /// Closed while a photo was still on its way: it may have reached the server, so the album reloads.
    var onInterrupted: (@MainActor () -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var chosen: [Chosen] = []
    @State private var queue: MeetupAlbumUploadQueue?
    /// Small staged copies for the thumbnails; deleted when the screen closes.
    @State private var thumbs: [String: URL] = [:]
    @State private var uploadTask: Task<Void, Never>?
    @State private var didStart = false
    @State private var pickingMore = false
    @State private var resultTick = 0
    @State private var leaveTick = 0
    /// `.ma-up > i`: the 56 px photo of an upload row.
    @ScaledMetric(relativeTo: .subheadline) private var rowThumb: CGFloat = 56
    #if canImport(PhotosUI)
    @State private var moreItems: [PhotosPickerItem] = []
    #endif

    /// How many more may be picked with 再选几张.
    private var left: Int { max(0, remaining - chosen.count) }

    var body: some View {
        NavigationStack {
            Group {
                if let queue { uploading(queue) } else { choosing }
            }
            .background(CheinPaper.ground.ignoresSafeArea())
            .navigationTitle(CheinCopy(zh: "加照片", en: "Add photos").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang) { close() } }
            .safeAreaInset(edge: .bottom) { bottom.padding(.horizontal, CheinSpace.side).padding(.bottom, CheinSpace.side) }
        }
        .interactiveDismissDisabled(queue?.isRunning == true)
        .sensoryFeedback(.selection, trigger: leaveTick)
        .sensoryFeedback(.success, trigger: resultTick)
        .task { start() }
        .onDisappear { uploadTask?.cancel() }
        #if canImport(PhotosUI)
        .photosPicker(isPresented: $pickingMore, selection: $moreItems, maxSelectionCount: max(1, left),
                      selectionBehavior: .ordered, matching: .images)
        .onChange(of: moreItems) { _, items in
            guard !items.isEmpty else { return }
            chosen += items.prefix(left).map { MeetupAlbumAdd.chosen($0) }
            moreItems = []
        }
        #endif
    }

    #if canImport(PhotosUI)
    static func chosen(_ item: PhotosPickerItem) -> Chosen {
        Chosen(id: "pk-\(UUID().uuidString.prefix(8))", item: item, samplePath: nil)
    }
    #endif

    // MARK: choose

    private var choosing: some View {
        ScrollView {
            Text(CheinCopy(zh: "加 \(chosen.count) 张", en: "Add \(chosen.count)").text(lang))
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .contentTransition(.numericText())
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinSpace.side)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 4) {
                ForEach(chosen) { item in
                    Button { leaveOut(item.id) } label: {
                        thumb(item, points: 200)
                            .frame(height: 150)
                            .frame(maxWidth: .infinity)
                            .clipShape(CheinRadius.continuous(CheinRadius.card))
                            .scaleEffect(0.86)
                            .frame(height: 150)
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.chein(.title3, weight: .semibold))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(CheinPaper.onPrimary, CheinPaper.primary)
                                    .shadow(color: CheinPaper.ground.opacity(0.55), radius: 1.5)
                                    .padding(10)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "选中的照片", en: "Chosen photo").text(lang)))
                    .accessibilityAddTraits([.isSelected, .isImage])
                    .accessibilityHint(Text(CheinCopy(zh: "轻点不加这张", en: "Tap to leave it out").text(lang)))
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: chosen.map(\.id))
            #if canImport(PhotosUI)
            if left > 0 {
                Button(CheinCopy(zh: "再选几张", en: "Pick more").text(lang)) { pickingMore = true }
                    .buttonStyle(CheinButtonStyle(.text))
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .padding(.top, CheinSpace.side)
            }
            #endif
            Spacer(minLength: 100)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder private func thumb(_ item: Chosen, points: CGFloat) -> some View {
        if let path = item.samplePath {
            MeetupAlbumImage(picture: .asset(path), points: points)
        } else {
            MeetupAlbumImage(picture: thumbs[item.id].map { MeetupAlbumPicture.file($0) }, points: points)
                .task(id: item.id) { await makeThumb(item) }
        }
    }

    private func leaveOut(_ id: String) {
        chosen.removeAll { $0.id == id }
        if let url = thumbs.removeValue(forKey: id) { MeetupAlbumExport.discard(url) }
        leaveTick += 1
    }

    // MARK: upload

    private func uploading(_ queue: MeetupAlbumUploadQueue) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinFormMetrics.buttonGap) {
                let failed = queue.failedIDs.count
                Text(failed > 0 ? CheinCopy(zh: "有 \(failed) 张\n没传上", en: "\(failed) didn't\nupload").text(lang)
                                : CheinCopy(zh: "正在加\n\(queue.items.count) 张", en: "Adding\n\(queue.items.count)").text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(CheinCopy(zh: "\(queue.doneCount) / \(queue.items.count) 已添加", en: "\(queue.doneCount) of \(queue.items.count) added").text(lang))
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
                    .padding(.bottom, 6)
                ForEach(Array(queue.items.enumerated()), id: \.element.id) { index, item in row(item, index: index) }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, 100)
        }
    }

    private func rowLabel(_ index: Int) -> String {
        CheinCopy(zh: "第 \(index + 1) 张", en: "Photo \(index + 1)").text(lang)
    }

    private func row(_ upload: MeetupAlbumUpload, index: Int) -> some View {
        let item = chosen.first { $0.id == upload.id }
        return HStack(spacing: CheinFormMetrics.fieldGap) {
            Group {
                if let item { thumb(item, points: 56) } else { CheinPaper.raised }
            }
            .frame(width: rowThumb, height: rowThumb)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: 6) {
                Text(rowLabel(index))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                ProgressView(value: upload.progress)
                    .tint(CheinPaper.ink)
                    .accessibilityHidden(true)
                Text(status(upload).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(upload.phase == .failed ? CheinPaper.ink : CheinPaper.ink3)
            }
            Spacer(minLength: 0)
            switch upload.phase {
            case .failed:
                Button { retry([upload.id]) } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.chein(.body, weight: .semibold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(CheinCopy(zh: "重试这张", en: "Retry this photo").text(lang)))
            case .tooLarge:
                Image(systemName: "exclamationmark.circle")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityHidden(true)
            case .done:
                Image(systemName: "checkmark.circle.fill")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityHidden(true)
            case .sending, .waiting:
                Text("\(Int((upload.progress * 100).rounded()))%")
                    .font(.chein(.footnote))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityHidden(true)
            }
        }
        .padding(10)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(rowLabel(index)))
        .accessibilityValue(Text(status(upload).text(lang)))
    }

    private func status(_ upload: MeetupAlbumUpload) -> CheinCopy {
        switch upload.phase {
        case .waiting: CheinCopy(zh: "等待中", en: "Waiting")
        case .sending(let p): CheinCopy(zh: "上传中 \(Int((p * 100).rounded()))%", en: "Uploading \(Int((p * 100).rounded()))%")
        case .done: CheinCopy(zh: "已添加", en: "Added")
        case .failed: CheinCopy(zh: "上传失败", en: "Upload failed")
        case .tooLarge: CheinCopy(zh: "图片过大", en: "Image too large")
        }
    }

    @ViewBuilder private var bottom: some View {
        if let queue {
            if !queue.failedIDs.isEmpty, !queue.isRunning {
                Button(CheinCopy(zh: "重试", en: "Retry").text(lang)) { retry(nil) }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            } else if !queue.isRunning {
                Button(CheinCopy(zh: "完成", en: "Done").text(lang)) { close() }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            } else {
                Button {} label: {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text(CheinCopy(zh: "上传中…", en: "Uploading…").text(lang))
                    }
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(true)
            }
        } else {
            let n = chosen.count
            Button(CheinCopy(zh: "加 \(n) 张", en: "Add \(n)").text(lang)) { beginUpload(chosen.map(\.id)) }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(n == 0)
                .contentTransition(.numericText())
        }
    }

    // MARK: actions

    private func start() {
        guard !didStart else { return }
        didStart = true
        // Leftovers from a screen the system closed (app killed mid-upload).
        MeetupAlbumExport.clearStaged()
        chosen = Array(initial.prefix(remaining))
        if preset.upload { beginUpload(chosen.map(\.id)) }
    }

    private func beginUpload(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        queue = MeetupAlbumUploadQueue(ids: ids)
        run()
    }

    private func retry(_ ids: [String]?) {
        queue?.retry(ids)
        run()
    }

    private func run() {
        guard uploadTask == nil else { return }
        uploadTask = Task { @MainActor in
            while let next = queue?.items.first(where: { $0.phase == .waiting }) {
                if Task.isCancelled { break }
                let id = next.id
                queue?.set(id, .sending(0))
                let prepared = await prepare(id)
                guard case .ready(let outgoing) = prepared else {
                    queue?.set(id, prepared == .tooLarge ? .tooLarge : .failed)
                    continue
                }
                let result = await source.upload(outgoing, activityID: meetup.id) { p in
                    if case .sending = queue?.items.first(where: { $0.id == id })?.phase { queue?.set(id, .sending(p)) }
                }
                // The upload copy is not kept: delete it whatever the result (retry exports again).
                MeetupAlbumExport.discard(outgoing.file)
                switch result {
                case .done(let photo): queue?.set(id, .done(photo))
                case .tooLarge: queue?.set(id, .tooLarge)
                case .failed, .limitReached, .notOpen: queue?.set(id, .failed)
                }
            }
            uploadTask = nil
            guard let q = queue, !Task.isCancelled else { return }
            if q.isFinished, !q.items.contains(where: { $0.phase == .tooLarge }) {
                resultTick += 1
                onAdded(q.added)
                queue = nil
                MeetupAlbumExport.clearStaged()
                dismiss()
            }
        }
    }

    enum Prepared: Equatable {
        case ready(MeetupAlbumOutgoing)
        case unreadable
        case tooLarge
    }

    /// The chosen photo's bytes, through the picker item only.
    private func data(_ item: Chosen) async -> Data? {
        if let path = item.samplePath { return await MeetupAlbumImages.data(.asset(path)) }
        #if canImport(PhotosUI)
        return try? await item.item?.loadTransferable(type: Data.self)
        #else
        return nil
        #endif
    }

    /// A small staged copy for the thumbnail (no metadata), made once per chosen photo.
    private func makeThumb(_ item: Chosen) async {
        guard thumbs[item.id] == nil, let raw = await data(item) else { return }
        let small = await Task.detached(priority: .utility) { MeetupAlbumExport.cleanJPEG(raw, maxPixel: 400) }.value
        guard let small, chosen.contains(where: { $0.id == item.id }),
              let url = try? MeetupAlbumExport.stage(small, id: "\(meetup.id)-\(item.id)-row") else { return }
        thumbs[item.id] = url
    }

    /// Re-encodes the chosen photo as JPEG (HEIC included) without metadata, checks the server's size limits, and
    /// stages it for the upload.
    private func prepare(_ id: String) async -> Prepared {
        guard let item = chosen.first(where: { $0.id == id }), let index = queue?.items.firstIndex(where: { $0.id == id }),
              let raw = await data(item) else { return .unreadable }
        let cleaned = await Task.detached(priority: .userInitiated) { () -> (Data?, Date?) in
            (MeetupAlbumExport.cleanJPEG(raw), MeetupAlbumExport.takenAt(raw))
        }.value
        guard let jpeg = cleaned.0 else { return .unreadable }
        guard let size = MeetupAlbumExport.pixelSize(jpeg),
              MeetupAlbumLimits.accepts(bytes: jpeg.count, width: size.width, height: size.height) else { return .tooLarge }
        guard let url = try? MeetupAlbumExport.stage(jpeg, id: "\(meetup.id)-\(id)") else { return .unreadable }
        return .ready(MeetupAlbumOutgoing(id: "\(id)#\(index)", file: url, takenAt: cleaned.1))
    }

    private func close() {
        let interrupted = queue?.isRunning == true
        uploadTask?.cancel()
        if let added = queue?.added, !added.isEmpty { onAdded(added) }
        if interrupted { onInterrupted?() }
        MeetupAlbumExport.clearStaged()
        dismiss()
    }
}

#if DEBUG
extension MeetupAlbumAdd {
    /// CheinHost review states: the photos the author "chose" (no picker in CheinHost previews).
    static let sampleChosen: [Chosen] = ["home-bg.jpg", "city-camera.jpg"].enumerated().map { i, path in
        Chosen(id: "s\(i + 1)", samplePath: path)
    }
}
#endif
