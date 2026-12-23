import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - meetup-album · one photo
//
// Full-screen viewer (kit E) with its own NavigationStack: Close at `.cancellationAction`, the system More menu
// (`ellipsis`) trailing. The photo pages sideways with a paging scroll view; pulling down closes it, and so does Close.
// Who took it and at which stop sit under the photo; the thumbnail strip at the bottom is a pointer shortcut and is
// hidden from VoiceOver, which gets Next / Previous actions on the photo instead. Zoom transition on iOS 18 (set by the
// page); before that and under Reduce Motion the viewer fades in and out.

struct MeetupAlbumViewer: View {
    let album: MeetupAlbum
    let ids: [String]
    let start: String
    var asks: String?
    var fades: Bool
    let onRemove: @MainActor (MeetupAlbumPhoto, MeetupAlbumRemoval) async -> MeetupAlbumWrite

    @EnvironmentObject private var session: L08Session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var current: String?
    @State private var shown = false
    @State private var drag: CGFloat = 0
    @State private var removing: MeetupAlbumPhoto?
    @State private var saveTick = 0

    private var photos: [MeetupAlbumPhoto] { ids.compactMap { id in album.photos.first { $0.id == id } } }
    private var currentPhoto: MeetupAlbumPhoto? { photos.first { $0.id == (current ?? start) } ?? photos.first }

    /// 乔乔拍的，第 1 站 · 老商会 — what VoiceOver reads for every photo.
    static func label(_ photo: MeetupAlbumPhoto, album: MeetupAlbum, lang: CheinLang) -> String {
        let name = album.person(photo.takenBy)?.name ?? ""
        let stop = photo.stop.text(lang)
        return lang == .en ? "Taken by \(name), \(stop)" : "\(name)拍的，\(stop)"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                pager
                    .frame(maxHeight: .infinity)
                if let photo = currentPhoto { who(photo) }
                strip
            }
            .offset(y: drag)
            .background(CheinPaper.ground.opacity(1 - min(Double(drag) / 400, 0.6)).ignoresSafeArea())
            .simultaneousGesture(pullDown)
            .toolbar {
                L08MeetClose(lang: lang) { close() }
                ToolbarItem(placement: .l08Trail) { more }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            #endif
            .sheet(item: $removing) { photo in
                if let kind = MeetupAlbumPhotoActions.of(photo).removal {
                    MeetupAlbumRemoveSheet(photo: photo, kind: kind, photographer: album.person(photo.takenBy)?.name ?? "") {
                        await onRemove(photo, kind)
                    }
                    .environment(\.cheinLang, lang)
                }
            }
        }
        .opacity(fades && !shown ? 0 : 1)
        .sensoryFeedback(.success, trigger: saveTick)
        .onAppear {
            current = start
            if fades {
                withAnimation(.easeOut(duration: 0.22)) { shown = true }
            } else {
                shown = true
            }
        }
        .task {
            // Review states that open on the remove sheet: present it once the cover has settled.
            guard let asks, let photo = photos.first(where: { $0.id == asks }) else { return }
            try? await Task.sleep(nanoseconds: 450_000_000)
            removing = photo
        }
    }

    // MARK: pieces

    private var pager: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(photos) { photo in
                    MeetupAlbumImage(picture: photo.preview, points: 1200, mode: .fit, decorative: false)
                        .containerRelativeFrame(.horizontal)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(Self.label(photo, album: album, lang: lang)))
                        .accessibilityAddTraits(.isImage)
                        .accessibilityAction(named: Text(CheinCopy(zh: "下一张", en: "Next photo").text(lang))) { step(1) }
                        .accessibilityAction(named: Text(CheinCopy(zh: "上一张", en: "Previous photo").text(lang))) { step(-1) }
                        .accessibilityAction(.escape) { close() }
                        .id(photo.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $current)
        .scrollIndicators(.hidden)
    }

    private func who(_ photo: MeetupAlbumPhoto) -> some View {
        HStack(spacing: 11) {
            MeetupAlbumFace(person: album.person(photo.takenBy), side: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(album.person(photo.takenBy)?.name ?? "")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                Text(photo.stop.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, 14)
        .accessibilityHidden(true) // the photo element already reads who and where
    }

    private var strip: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 3) {
                    ForEach(photos) { photo in
                        let on = photo.id == (current ?? start)
                        Button {
                            if reduceMotion { current = photo.id } else { withAnimation(.smooth(duration: 0.3)) { current = photo.id } }
                        } label: {
                            MeetupAlbumImage(picture: photo.preview, points: 44)
                                .frame(width: on ? 44 : 26, height: 36)
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                .opacity(on ? 1 : 0.5)
                                .padding(.horizontal, on ? 5 : 0)
                                .frame(minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .id(photo.id)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: current)
            }
            .scrollIndicators(.hidden)
            .onChange(of: current) { _, id in
                guard let id else { return }
                if reduceMotion { reader.scrollTo(id, anchor: .center) } else { withAnimation { reader.scrollTo(id, anchor: .center) } }
            }
        }
        .padding(.bottom, CheinSpace.side)
        .accessibilityHidden(true)
    }

    /// ⋯: on your own photo 存到手机 (the original) and 删除; on someone else's only 撤下 (or 移除 for the host).
    /// Other people's photos can only be looked at, so they have no save.
    @ViewBuilder private var more: some View {
        if let photo = currentPhoto {
            let actions = MeetupAlbumPhotoActions.of(photo)
            if !actions.isEmpty {
                Menu {
                    if actions.save, let original = photo.original {
                        Button {
                            Task {
                                if await L08PhotoSave.save(await MeetupAlbumImages.data(original)) {
                                    saveTick += 1
                                    session.say(CheinCopy(zh: "已存到手机", en: "Saved to Photos"))
                                } else {
                                    session.say(CheinCopy(zh: "没存上，请在设置里允许添加照片", en: "Not saved. Allow adding photos in Settings"))
                                }
                            }
                        } label: {
                            Label(CheinCopy(zh: "存到手机", en: "Save to Photos").text(lang), systemImage: "arrow.down.to.line")
                        }
                    }
                    if let kind = actions.removal {
                        Section {
                            Button(role: .destructive) { removing = photo } label: {
                                Label(kind.menuTitle.text(lang), systemImage: kind == .takeDown ? "eye.slash" : "trash")
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "更多", en: "More").text(lang)))
            }
        }
    }

    private var pullDown: some Gesture {
        DragGesture(minimumDistance: 24)
            .onChanged { value in
                let dy = value.translation.height
                guard dy > 0, dy > abs(value.translation.width) else { return }
                drag = dy
            }
            .onEnded { _ in
                if drag > 110 {
                    close()
                } else if reduceMotion {
                    drag = 0
                } else {
                    withAnimation(.snappy) { drag = 0 }
                }
            }
    }

    private func step(_ k: Int) {
        guard let i = photos.firstIndex(where: { $0.id == (current ?? start) }) else { return }
        let j = i + k
        guard photos.indices.contains(j) else { return }
        current = photos[j].id
    }

    private func close() {
        guard fades else { dismiss(); return }
        withAnimation(.easeOut(duration: 0.18)) { shown = false }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { dismiss() }
        }
    }
}

/// Take down / delete / host remove (kit C sheet). The confirm button only reports success after the server did it.
struct MeetupAlbumRemoveSheet: View {
    let photo: MeetupAlbumPhoto
    let kind: MeetupAlbumRemoval
    let photographer: String
    let confirm: @MainActor () async -> MeetupAlbumWrite

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var busy = false
    @State private var failure: MeetupAlbumWrite?
    @State private var shownTick = 0

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(alignment: .center, spacing: 12) {
                    MeetupAlbumImage(picture: photo.preview, points: 64)
                        .frame(width: 64, height: 64)
                        .clipShape(CheinRadius.continuous(14))
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(kind.sheetLines(photographer: photographer).enumerated()), id: \.offset) { _, line in
                            Text(line.text(lang))
                        }
                    }
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
                if let failure {
                    Label(failure == .notOpen ? CheinCopy(zh: "这个功能还没开放", en: "This isn't open yet").text(lang)
                                              : CheinCopy(zh: "未成功，请重试", en: "Didn't go through. Try again.").text(lang),
                          systemImage: "exclamationmark.triangle")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                }
                Button(role: .destructive) {
                    Task {
                        busy = true
                        failure = nil
                        let result = await confirm()
                        busy = false
                        if result == .done { dismiss() } else { failure = result }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView() }
                        Text(busy ? CheinCopy(zh: "处理中…", en: "Working…").text(lang) : kind.confirmTitle.text(lang))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(busy)
                Spacer(minLength: 0)
            }
            .padding(CheinSpace.side)
            .navigationTitle(kind.sheetTitle.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang) { dismiss() } }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(busy)
        .sensoryFeedback(.warning, trigger: shownTick)
        .sensoryFeedback(trigger: failure) { _, new in new == nil ? nil : .error }
        .onAppear { shownTick += 1 }
    }
}
