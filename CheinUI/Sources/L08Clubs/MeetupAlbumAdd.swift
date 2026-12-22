import SwiftUI
import CheinDesign
import CheinRoute
#if canImport(PhotosUI)
import PhotosUI
#endif
#if canImport(Photos)
import Photos
#endif
#if canImport(UIKit)
import UIKit
#endif

// MARK: - meetup-album · add photos
//
// Full-screen task with Close leading and 全部照片 trailing. 全部照片 is the system PhotosPicker: no permission, and
// the app only receives the photos the author picks. The list of photos from the meetup day is the one place that asks
// for library access, and only when the author taps it; the meetup window's photos come first. Selected photos shrink
// and get a check, and the button counts them. Every photo is re-encoded on the phone with no location data before it
// is sent, then each one shows its own progress, with retry for the ones that did not arrive.

struct MeetupAlbumAdd: View {
    struct Preset {
        var select: [Int] = []
        var upload = false

        init(state: String) {
            switch state {
            case "add-some": select = [1, 3]
            case "uploading", "upload-failed": select = [1, 3]; upload = true
            default: break
            }
        }
    }

    struct Candidate: Identifiable, Hashable {
        enum Kind: Hashable {
            /// A photo-library asset (local identifier), listed after the author allowed access.
            case library(String)
            /// A photo handed over by the system picker.
            case picked
            /// DEBUG sample: a bundled prototype picture.
            case sample(String)
        }

        let id: String
        var kind: Kind
        var takenAt: Date?
    }

    enum Access: Equatable {
        /// Not asked yet: the day list is one tap away.
        case notAsked
        case granted
        case denied
        /// The build has no photo-library usage string: only the system picker.
        case unavailable
    }

    let meetup: MeetupAlbumMeetup
    let source: MeetupAlbumSource
    /// Photos this person may still add (100 per person).
    let remaining: Int
    let preset: Preset
    let onAdded: @MainActor ([MeetupAlbumPhoto]) -> Void
    /// Closed while a photo was still on its way: it may have reached the server, so the album reloads.
    var onInterrupted: (@MainActor () -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var access: Access = .notAsked
    @State private var candidates: [Candidate] = []
    @State private var inWindow = 0
    @State private var selected: [String] = []
    @State private var queue: MeetupAlbumUploadQueue?
    @State private var staged: [String: URL] = [:]
    @State private var uploadTask: Task<Void, Never>?
    @State private var didStart = false
    @State private var selectTick = 0
    @State private var limitHit = 0
    @State private var shownLimit = 0
    @State private var resultTick = 0
    #if canImport(PhotosUI)
    @State private var pickedItems: [PhotosPickerItem] = []
    @State private var handed: [String: PhotosPickerItem] = [:]
    #endif

    private var window: MeetupAlbumWindow? {
        guard let start = meetup.start, let end = meetup.end else { return nil }
        return MeetupAlbumWindow(start: start, end: end)
    }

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
            .toolbar {
                L08MeetClose(lang: lang) { close() }
                if queue == nil {
                    ToolbarItem(placement: .l08Trail) { systemPicker(label: CheinCopy(zh: "全部照片", en: "All photos")) }
                }
            }
            .safeAreaInset(edge: .bottom) { bottom.padding(.horizontal, CheinSpace.side).padding(.bottom, CheinSpace.side) }
        }
        .interactiveDismissDisabled(queue?.isRunning == true)
        .sensoryFeedback(.selection, trigger: selectTick)
        .sensoryFeedback(.warning, trigger: limitHit)
        .alert(CheinCopy(zh: "每人最多 \(MeetupAlbumLimits.perPerson) 张", en: "Up to \(MeetupAlbumLimits.perPerson) photos each").text(lang),
               isPresented: Binding(get: { limitHit > shownLimit }, set: { if !$0 { shownLimit = limitHit } })) {
            Button(CheinCopy(zh: "好", en: "OK").text(lang), role: .cancel) {}
        }
        .sensoryFeedback(.success, trigger: resultTick)
        .task { await start() }
        .onDisappear { uploadTask?.cancel() }
        #if canImport(PhotosUI)
        .onChange(of: pickedItems) { _, items in takePicked(items) }
        #endif
    }

    // MARK: choose

    private var choosing: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Text(headline)
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let line = windowLine {
                    Text(line)
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink3)
                }
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)

            switch access {
            case .granted:
                if candidates.isEmpty {
                    ContentUnavailableView {
                        Label(CheinCopy(zh: "那天没有照片", en: "No photos from that day").text(lang), systemImage: "photo")
                    } actions: {
                        systemPicker(label: CheinCopy(zh: "从相册选", en: "Choose from Photos"), prominent: true)
                    }
                } else {
                    grid
                }
            case .notAsked:
                VStack(spacing: 12) {
                    Button { Task { await askForDay() } } label: {
                        Label(CheinCopy(zh: "看那天拍的", en: "Show photos from that day").text(lang), systemImage: "calendar")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                }
                .padding(.horizontal, CheinSpace.side)
            case .denied, .unavailable:
                EmptyView()
            }
        }
        .scrollIndicators(.hidden)
    }

    private var headline: String {
        if access == .granted, inWindow > 0 {
            return CheinCopy(zh: "那天你拍了\n\(inWindow) 张", en: "You took\n\(inWindow) that day").text(lang)
        }
        return CheinCopy(zh: "加照片", en: "Add photos").text(lang)
    }

    private var windowLine: String? {
        guard let window else { return nil }
        let zh = MeetupAlbumAdd.format(window.start, "M月d日 HH:mm", .zh) + "–" + MeetupAlbumAdd.format(window.end, "HH:mm", .zh)
        let en = MeetupAlbumAdd.format(window.start, "MMM d, HH:mm", .en) + "–" + MeetupAlbumAdd.format(window.end, "HH:mm", .en)
        return CheinCopy(zh: zh, en: en).text(lang)
    }

    static func format(_ date: Date, _ pattern: String, _ lang: CheinLang) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: lang == .en ? "en_US" : "zh_CN")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = pattern
        return f.string(from: date)
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 4) {
            ForEach(candidates) { item in
                let on = selected.contains(item.id)
                Button { toggle(item.id) } label: {
                    thumb(item, points: 200)
                        .frame(height: 150)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: on ? 18 : 0, style: .continuous))
                        .scaleEffect(on ? 0.86 : 1)
                        .frame(height: 150)
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .font(.chein(.title3, weight: .semibold))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(on ? CheinPaper.onPrimary : CheinPaper.ink, on ? CheinPaper.primary : CheinPaper.ink)
                                // A soft dark edge so the empty circle still shows on a bright photo.
                                .shadow(color: CheinPaper.ground.opacity(0.55), radius: 1.5)
                                .padding(10)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                        .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: on)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(label(item)))
                .accessibilityAddTraits(on ? [.isSelected, .isImage] : .isImage)
            }
        }
        .padding(.bottom, 100)
    }

    private func label(_ item: Candidate) -> String {
        guard let date = item.takenAt else { return CheinCopy(zh: "照片", en: "Photo").text(lang) }
        let t = MeetupAlbumAdd.format(date, "HH:mm", lang)
        return CheinCopy(zh: "\(t) 拍的照片", en: "Photo taken at \(t)").text(lang)
    }

    @ViewBuilder private func thumb(_ item: Candidate, points: CGFloat) -> some View {
        switch item.kind {
        case .sample(let path):
            MeetupAlbumImage(picture: .asset(path), points: points)
        case .library(let localID):
            #if canImport(Photos) && canImport(UIKit)
            MeetupAlbumLibraryThumb(localID: localID, points: points)
            #else
            CheinPaper.card
            #endif
        case .picked:
            MeetupAlbumImage(picture: staged[item.id].map { MeetupAlbumPicture.file($0) }, points: points)
        }
    }

    @ViewBuilder private func systemPicker(label: CheinCopy, prominent: Bool = false) -> some View {
        #if canImport(PhotosUI)
        PhotosPicker(selection: $pickedItems, maxSelectionCount: max(1, min(MeetupAlbumLimits.pageSize, left)), matching: .images) {
            Text(label.text(lang)).font(.chein(.body, weight: .semibold))
        }
        .buttonStyle(CheinButtonStyle(prominent ? .primary : .text))
        #else
        EmptyView()
        #endif
    }

    // MARK: upload

    private func uploading(_ queue: MeetupAlbumUploadQueue) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                let failed = queue.failedIDs.count
                Text(failed > 0 ? CheinCopy(zh: "有 \(failed) 张\n没传上", en: "\(failed) didn't\nupload").text(lang)
                                : CheinCopy(zh: "正在加\n\(queue.items.count) 张", en: "Adding\n\(queue.items.count)").text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(CheinCopy(zh: "\(queue.doneCount) / \(queue.items.count) 已加好", en: "\(queue.doneCount) of \(queue.items.count) added").text(lang))
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
                    .padding(.bottom, 6)
                ForEach(queue.items) { item in row(item) }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, 100)
        }
    }

    private func row(_ upload: MeetupAlbumUpload) -> some View {
        let item = candidates.first { $0.id == upload.id }
        return HStack(spacing: 12) {
            Group {
                if let item { thumb(item, points: 56) } else { CheinPaper.card }
            }
            .frame(width: 56, height: 56)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: 6) {
                Text(item.map(label) ?? "")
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
        .accessibilityLabel(Text(item.map(label) ?? ""))
        .accessibilityValue(Text(status(upload).text(lang)))
    }

    private func status(_ upload: MeetupAlbumUpload) -> CheinCopy {
        switch upload.phase {
        case .waiting: CheinCopy(zh: "等待中", en: "Waiting")
        case .sending(let p): CheinCopy(zh: "上传中 \(Int((p * 100).rounded()))%", en: "Uploading \(Int((p * 100).rounded()))%")
        case .done: CheinCopy(zh: "已加好", en: "Added")
        case .failed: CheinCopy(zh: "没传上", en: "Didn't upload")
        case .tooLarge: CheinCopy(zh: "太大了，传不了", en: "Too large to upload")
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
        } else if access == .granted || !selected.isEmpty {
            let n = selected.count
            Button(n > 0 ? CheinCopy(zh: "加 \(n) 张", en: "Add \(n)").text(lang) : CheinCopy(zh: "选几张", en: "Pick a few").text(lang)) {
                beginUpload(selected)
            }
            .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
            .disabled(n == 0)
            .contentTransition(.numericText())
        } else {
            systemPicker(label: CheinCopy(zh: "从相册选", en: "Choose from Photos"), prominent: true)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: actions

    private func start() async {
        guard !didStart else { return }
        didStart = true
        // Leftovers from a sheet the system closed (app killed mid-upload).
        MeetupAlbumExport.clearStaged()
        #if DEBUG
        if source is MeetupAlbumSample {
            candidates = MeetupAlbumSample.day.enumerated().map { i, d in
                Candidate(id: "d\(i + 1)", kind: .sample(d.path), takenAt: MeetupAlbumSample.date(d.time))
            }
            inWindow = candidates.count
            access = .granted
            let ids = preset.select.compactMap { candidates.indices.contains($0) ? candidates[$0].id : nil }
            selected = ids
            if preset.upload { beginUpload(ids) }
            return
        }
        #endif
        access = MeetupAlbumLibrary.currentAccess()
        if access == .granted { loadDay() }
    }

    private func askForDay() async {
        access = await MeetupAlbumLibrary.requestAccess()
        if access == .granted { loadDay() }
    }

    private func loadDay() {
        guard let window else { candidates = []; return }
        let all = MeetupAlbumLibrary.dayPhotos(around: window)
        let ordered = window.ordered(all) { $0.takenAt }
        candidates = ordered.inWindow + ordered.other
        inWindow = ordered.inWindow.count
    }

    /// Photos that may still be picked: the per-person limit minus what is already picked or on its way.
    private var left: Int { max(0, remaining - selected.count - (queue?.items.count ?? 0)) }

    private func toggle(_ id: String) {
        if let i = selected.firstIndex(of: id) {
            selected.remove(at: i)
        } else if left > 0 {
            selected.append(id)
        } else {
            limitHit += 1
            return
        }
        selectTick += 1
    }

    #if canImport(PhotosUI)
    private func takePicked(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        var ids: [String] = []
        for item in items.prefix(max(0, remaining - (queue?.items.count ?? 0))) {
            let id = "pk-\(UUID().uuidString.prefix(8))"
            handed[id] = item
            candidates.append(Candidate(id: id, kind: .picked, takenAt: nil))
            ids.append(id)
        }
        pickedItems = []
        // The system picker's 添加 is the author's confirmation: send them now.
        beginUpload((queue == nil ? selected : []) + ids)
    }
    #endif

    private func beginUpload(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        if var q = queue {
            q.items.append(contentsOf: ids.filter { id in !q.items.contains { $0.id == id } }.map { MeetupAlbumUpload(id: $0) })
            queue = q
        } else {
            queue = MeetupAlbumUploadQueue(ids: ids)
        }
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
                case .limitReached:
                    queue?.set(id, .failed)
                    limitHit += 1
                case .failed, .notOpen: queue?.set(id, .failed)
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

    /// Reads only the chosen photo, re-encodes it as JPEG (HEIC included) without location data, checks the server's
    /// size limits, and stages it for the upload.
    private func prepare(_ id: String) async -> Prepared {
        guard let item = candidates.first(where: { $0.id == id }), let index = queue?.items.firstIndex(where: { $0.id == id }) else { return .unreadable }
        let raw: Data?
        switch item.kind {
        case .sample(let path):
            raw = await MeetupAlbumImages.data(.asset(path))
        case .library(let localID):
            raw = await MeetupAlbumLibrary.data(localID)
        case .picked:
            #if canImport(PhotosUI)
            raw = try? await handed[id]?.loadTransferable(type: Data.self)
            #else
            raw = nil
            #endif
        }
        guard let raw else { return .unreadable }
        let cleaned = await Task.detached(priority: .userInitiated) { () -> (Data?, Date?) in
            (MeetupAlbumExport.cleanJPEG(raw), MeetupAlbumExport.takenAt(raw))
        }.value
        guard let jpeg = cleaned.0 else { return .unreadable }
        guard let size = MeetupAlbumExport.pixelSize(jpeg),
              MeetupAlbumLimits.accepts(bytes: jpeg.count, width: size.width, height: size.height) else { return .tooLarge }
        guard let url = try? MeetupAlbumExport.stage(jpeg, id: "\(meetup.id)-\(id)") else { return .unreadable }
        // A small copy for the row's thumbnail; it goes when the sheet closes.
        if staged[id] == nil, let small = MeetupAlbumExport.cleanJPEG(jpeg, maxPixel: 240),
           let thumbURL = try? MeetupAlbumExport.stage(small, id: "\(meetup.id)-\(id)-row") {
            staged[id] = thumbURL
        }
        return .ready(MeetupAlbumOutgoing(id: "\(id)#\(index)", file: url, takenAt: cleaned.1 ?? item.takenAt))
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

// MARK: - photo library (only after the author taps the day list)

@MainActor
enum MeetupAlbumLibrary {
    /// Asking without the usage string would crash; without it the page keeps to the system picker.
    static var canAsk: Bool {
        Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription") != nil
    }

    static func currentAccess() -> MeetupAlbumAdd.Access {
        guard canAsk else { return .unavailable }
        #if canImport(Photos)
        switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
        case .authorized, .limited: return .granted
        case .denied, .restricted: return .denied
        case .notDetermined: return .notAsked
        @unknown default: return .notAsked
        }
        #else
        return .unavailable
        #endif
    }

    static func requestAccess() async -> MeetupAlbumAdd.Access {
        guard canAsk else { return .unavailable }
        #if canImport(Photos)
        switch await PHPhotoLibrary.requestAuthorization(for: .readWrite) {
        case .authorized, .limited: return .granted
        default: return .denied
        }
        #else
        return .unavailable
        #endif
    }

    /// The meetup day's photos (metadata only; nothing is read until the author picks one).
    static func dayPhotos(around window: MeetupAlbumWindow) -> [MeetupAlbumAdd.Candidate] {
        #if canImport(Photos)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let from = calendar.startOfDay(for: window.start)
        let to = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: window.end)) ?? window.end
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "creationDate >= %@ AND creationDate < %@", from as NSDate, to as NSDate)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        options.fetchLimit = 500
        var out: [MeetupAlbumAdd.Candidate] = []
        PHAsset.fetchAssets(with: .image, options: options).enumerateObjects { asset, _, _ in
            out.append(MeetupAlbumAdd.Candidate(id: asset.localIdentifier, kind: .library(asset.localIdentifier), takenAt: asset.creationDate))
        }
        return out
        #else
        return []
        #endif
    }

    /// The original bytes of one chosen asset (downloaded from iCloud when needed).
    static func data(_ localID: String) async -> Data? {
        #if canImport(Photos)
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [localID], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        options.version = .current
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                continuation.resume(returning: data)
            }
        }
        #else
        return nil
        #endif
    }
}

#if canImport(Photos) && canImport(UIKit)
/// A day-list tile: the library's own thumbnail at the drawn size.
struct MeetupAlbumLibraryThumb: View {
    let localID: String
    var points: CGFloat
    @Environment(\.displayScale) private var scale
    @State private var image: UIImage?

    var body: some View {
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    CheinPaper.card
                }
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: localID) { image = await load() }
    }

    private func load() async -> UIImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [localID], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        let side = points * max(scale, 1)
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: side, height: side),
                                                  contentMode: .aspectFill, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}
#endif
