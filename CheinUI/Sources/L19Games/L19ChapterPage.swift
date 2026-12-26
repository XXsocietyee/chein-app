import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// ui-1 play-chapter, phone A2 (design/ui1-1222 `ui1-play/index.html` · 这一章的旁白): the chapter page of a live run.
// Full-screen cover over play-session, Close leading (`.cancellationAction`), back to the play page. Picture on top
// (270 pt, the phone's gradient into the ground), the small chapter line, the title, the text, and the narration bar
// when the chapter has a recording. No picture: the page starts with the title. Nothing is drawn for a field the
// server did not send. Reading size follows Dynamic Type; lines stay within about 36 Chinese characters; the reading
// position (paragraph) is kept in `L19Session.chapterMarks` while the run is open. The narration never starts by
// itself and stops when the page closes (`L19NarrationBar.onDisappear`).

struct L19ChapterPage: View {
    let chapter: L19PlayChapter
    /// CheinHost / previews only: a picture already in CheinAssets in place of the server's (the sample has no URL).
    var samplePicture: String? = nil
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    /// The paragraph at the top of the page; `-1` is the heading. Restored from and saved to the run's marks.
    @State private var anchor: Int?
    @State private var restored = false
    /// Phone A2 `.chp`: 270 pt picture. Not text, so it does not grow with Dynamic Type.
    private let pictureHeight: CGFloat = 270
    /// Phone A2 `.ctx`: the text starts 34 pt into the bottom of the picture (inside the gradient).
    private let overlap: CGFloat = 34
    /// About 36 Chinese characters of the reading style; grows with Dynamic Type so the count stays the same.
    @ScaledMetric(relativeTo: .title3) private var measure: CGFloat = 36 * 20
    /// Phone A2 `.ctx p`: line height 1.72 at 18.5 px = 32 pt; the reading style brings 24 pt of its own.
    @ScaledMetric(relativeTo: .title3) private var leading: CGFloat = 8
    /// Phone A2 `.ctx`: 20 pt sides.
    private let sides: CGFloat = 20
    /// Phone A2 `.ctx p` margin 18.5 px plus the line box's leading above and below: the clear gap between two
    /// paragraphs (about twice the gap between two lines). Grows with Dynamic Type.
    @ScaledMetric(relativeTo: .title3) private var paragraphGap: CGFloat = 24
    /// Phone A2 `.ctx h4` to the first paragraph: 18.5 px margin and half a line of leading.
    @ScaledMetric(relativeTo: .title3) private var headingGap: CGFloat = 20

    private var hasPicture: Bool { chapter.pictureURL != nil || samplePicture != nil }

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let samplePicture {
                        pictureFrame(CheinPicture(samplePicture))
                    } else if let url = chapter.pictureURL {
                        picture(url)
                    }
                    LazyVStack(alignment: .leading, spacing: 0) {
                        heading.id(-1)
                        ForEach(Array(chapter.pieces.enumerated()), id: \.offset) { index, piece in
                            storyPiece(piece)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, index == 0 ? headingGap : paragraphGap)
                                .id(index)
                        }
                    }
                    .scrollTargetLayout()
                    .frame(maxWidth: measure, alignment: .leading)
                    .padding(.horizontal, sides)
                    .padding(.top, hasPicture ? -overlap : 8)
                    .padding(.bottom, CheinSpace.sectionTop)
                    .frame(maxWidth: .infinity, alignment: .center)
                    if model.livePlay?.finished(chapter) == true {
                        L19ChapterDoneActions(chapter: chapter)
                            .frame(maxWidth: measure)
                            .padding(.horizontal, sides)
                            .padding(.bottom, CheinSpace.sectionTop)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .scrollPosition(id: $anchor, anchor: .top)
            .modifier(L19ChapterPictureEdge(underBar: hasPicture))
            .background(CheinColor.ground)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let narration = chapter.narration {
                    // The kit fade behind the bar, as on the station sheet (L19LiveStopSheet).
                    L19NarrationBar(narration: narration)
                        .padding(.bottom, 8)
                        .cheinBottomFade(overlapping: 0)
                }
            }
            // What a save came to. The stage's own line (L19OutcomeBanner) is under this cover: it speaks and clears it.
            .overlay(alignment: .bottom) {
                if let outcome = model.outcome {
                    L19Text(text: outcome.text(lang), style: .footnote, weight: .semibold)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        .padding(CheinSpace.side)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { close }
            }
        }
        .onAppear {
            guard !restored else { return }
            restored = true
            anchor = model.chapterMarks[chapter.id]
        }
        .onChange(of: anchor) { _, value in
            guard restored else { return }
            model.chapterMarks[chapter.id] = value
        }
        .accessibilityIdentifier("play.chapter.page")
    }

    /// Phone A2: 第二章 (13 pt semibold grey) over the title (28 pt heavy). Without a server title the chapter line is the
    /// title, drawn once.
    private var heading: some View {
        VStack(alignment: .leading, spacing: 3) {
            if chapter.title != nil {
                Text(L19ChapterCopy.mark(chapter.number, lang: lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            Text(chapter.title ?? L19ChapterCopy.mark(chapter.number, lang: lang))
                .font(.chein(.title1, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func storyPiece(_ piece: L19ChapterPiece) -> some View {
        switch piece {
        case .text(let text, let speaker):
            VStack(alignment: .leading, spacing: 3) {
                if let speaker {
                    Text(speaker)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(text)
                    .font(.chein(.title3))
                    .lineSpacing(leading)
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        case .picture(let url, let label):
            CheinRemotePicture(url: url, label: label, fill: CheinColor.raised, ink: CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: pictureHeight)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
        case .divider:
            CheinColor.separator.frame(height: 1).accessibilityHidden(true)
        }
    }

    private func picture(_ url: URL) -> some View {
        pictureFrame(CheinRemotePicture(url: url, fill: CheinColor.raised, ink: CheinColor.textSecondary))
    }

    private func pictureFrame(_ image: some View) -> some View {
        image
            .frame(maxWidth: .infinity)
            .frame(height: pictureHeight)
            .clipped()
            .overlay {
                // Phone A2 `.chp:after`: darker under the bar, clear in the middle, the ground at the bottom.
                LinearGradient(stops: [
                    .init(color: CheinColor.ground.opacity(0.5), location: 0),
                    .init(color: CheinColor.ground.opacity(0), location: 0.35),
                    .init(color: CheinColor.ground.opacity(0), location: 0.5),
                    .init(color: CheinColor.ground, location: 1),
                ], startPoint: .top, endPoint: .bottom)
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder private var close: some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close) { model.closeLiveChapter() }
        } else {
            Button(L19ChapterCopy.close.text(lang)) { model.closeLiveChapter() }
        }
    }
}

/// The chapter page over a page of the run (the live run, or the finished page after the last stop), and the chapter
/// the server unlocked, opened only while that page is in front and free (`L19ChapterGate`, owner reviews #769 / #771).
struct L19ChapterCover: ViewModifier {
    @EnvironmentObject private var model: L19Session

    func body(content: Content) -> some View {
        content
            .cheinCover(item: $model.liveChapter, showsClose: false, onDismiss: { model.chapterCoverClosed() }) { ref in
                if let chapter = model.liveChapterRead(ref.id) {
                    L19ChapterPage(chapter: chapter)
                        .environmentObject(model)
                        // The cover is its own presentation; the page itself joins the stack around it (CheinHost pushes it).
                        .cheinOwnsNavigation()
                } else {
                    // The chapter went away while the cover was up (a new read): never an empty cover without Close.
                    Color.clear.task { model.closeLiveChapter() }
                }
            }
            .onAppear {
                model.livePagesInFront += 1
                model.openWaitingChapter()
            }
            .onDisappear { model.livePagesInFront = max(0, model.livePagesInFront - 1) }
            .onChange(of: model.chapterPageFree) { _, free in
                if free { model.openWaitingChapter() }
            }
    }
}

/// With a picture the page runs under the bar (phone A2: the picture starts at the top edge, Close floats over it).
private struct L19ChapterPictureEdge: ViewModifier {
    let underBar: Bool

    func body(content: Content) -> some View {
        if underBar {
            content
                .ignoresSafeArea(.container, edges: .top)
                #if os(iOS)
                .toolbarBackground(.hidden, for: .navigationBar)
                #endif
        } else {
            content
        }
    }
}

/// 章节 in the live play page: the chapters the player can open again, and the locked ones still ahead (dimmed, lock,
/// title only when the server sends it). Drawn only when the run has listed chapters.
struct L19ChapterSection: View {
    let chapters: [L19PlayChapter]
    /// The card of the chapter just finished. The finish page has its own picture and result, so it leaves it out.
    var showsDone = true
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var thumb: CGFloat = 44

    var body: some View {
        let rows = L19PlayChapter.listed(chapters)
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
                if showsDone, let finished = model.livePlay?.lastFinishedChapter {
                    doneCard(finished)
                        .padding(.bottom, CheinSpace.side / 2)
                }
                L19Text(text: L19ChapterCopy.chapters.text(lang), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, chapter in
                        if index > 0 {
                            CheinColor.separator.frame(height: 1).padding(.leading, CheinSpace.side + thumb + 12)
                        }
                        row(chapter)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .accessibilityIdentifier("play.chapter.list")
        }
    }

    /// 第一章 · 已完成: the chapter just finished, its picture to keep and the run so far.
    private func doneCard(_ chapter: L19PlayChapter) -> some View {
        L19Card {
            VStack(alignment: .leading, spacing: 2) {
                L19Text(text: L19ChapterCopy.done(chapter.number, lang: lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                if let title = chapter.title {
                    L19Text(text: title, style: .body, weight: .semibold)
                }
            }
            .accessibilityElement(children: .combine)
            L19ChapterDoneActions(chapter: chapter)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("play.chapter.done")
    }

    private func row(_ chapter: L19PlayChapter) -> some View {
        Button {
            model.openLiveChapter(chapter.id)
        } label: {
            HStack(spacing: 12) {
                thumbnail(chapter)
                VStack(alignment: .leading, spacing: 2) {
                    if chapter.title != nil {
                        L19Text(text: L19ChapterCopy.mark(chapter.number, lang: lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                    }
                    L19Text(text: chapter.title ?? L19ChapterCopy.mark(chapter.number, lang: lang), style: .body, weight: .semibold,
                            color: chapter.open ? CheinColor.textPrimary : CheinColor.textSecondary)
                    if let note = note(chapter) {
                        L19Text(text: note, style: .caption, color: CheinColor.textSecondary)
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
        .disabled(!chapter.open)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(chapter.open ? "play.chapter.row" : "play.chapter.row.locked")
    }

    private func note(_ chapter: L19PlayChapter) -> String? {
        if !chapter.open { return L19ChapterCopy.locked.text(lang) }
        return chapter.narration == nil ? nil : L19ChapterCopy.narrated.text(lang)
    }

    @ViewBuilder private func thumbnail(_ chapter: L19PlayChapter) -> some View {
        let shape = CheinRadius.continuous(CheinRadius.s)
        Group {
            if !chapter.open {
                Image(systemName: "lock.fill")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: thumb, height: thumb)
                    .background(CheinColor.raised, in: shape)
            } else if let url = chapter.pictureURL {
                CheinRemotePicture(url: url, symbol: "book.pages", fill: CheinColor.raised, ink: CheinColor.textSecondary)
                    .frame(width: thumb, height: thumb)
                    .clipShape(shape)
            } else {
                Image(systemName: "book.pages")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: thumb, height: thumb)
                    .background(CheinColor.raised, in: shape)
            }
        }
        .accessibilityHidden(true)
    }
}

/// 阅读本章 under the opening of the play page: the chapter's story on its own page. Draws nothing when the page already
/// shows everything the chapter has.
struct L19ChapterReadButton: View {
    let chapter: L19PlayChapter
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if chapter.hasMoreToRead {
            CheinButton(L19ChapterCopy.read.text(lang), kind: .secondary, haptic: .light, identifier: "play.chapter.read") {
                model.openLiveChapter(chapter.id)
            }
            .padding(.top, CheinSpace.side)
        }
    }
}

/// 保存图片 | 本局回顾 for a finished chapter. The picture is offered only when the chapter has one.
struct L19ChapterDoneActions: View {
    let chapter: L19PlayChapter
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var preparing = false

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinSpace.side))
            : AnyLayout(HStackLayout(spacing: CheinSpace.side))
        layout {
            if let url = chapter.pictureURL {
                CheinButton(L19Copy.saveImage.text(lang), kind: .secondary, enabled: !preparing && !model.savingPicture, haptic: .light,
                            identifier: "play.chapter.save") {
                    save(url)
                }
            }
            CheinButton(L19ChapterCopy.recap.text(lang), kind: .secondary, haptic: .light, identifier: "play.chapter.recap") {
                model.openRecap()
            }
        }
    }

    /// The picture the page already loaded, on a card with the chapter's name, through the page's picture export
    /// (`L19Session.savePicture`: add-only Photos access, asked on the first save; it says what happened).
    private func save(_ url: URL) {
        guard !preparing else { return }
        preparing = true
        Task { @MainActor in
            let size = CGSize(width: L19SharePicture.width, height: L19ChapterPictureCard.height)
            var made: L19SharePicture.Made?
            if let picture = await CheinImagePipeline.shared.image(.remote(url), points: size, scale: 3) {
                let card = L19ChapterPictureCard(picture: picture, mark: L19ChapterCopy.mark(chapter.number, lang: lang), title: chapter.title,
                                                 play: model.livePlay?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
                made = L19SharePicture.make(card, ground: CheinColor.ground, lang: lang, palette: palette, scheme: scheme)
            }
            preparing = false
            model.savePicture(made)
        }
    }
}

/// The saved chapter picture: the server's picture, then 第一章, its title and the play.
private struct L19ChapterPictureCard: View {
    static let height: CGFloat = 270
    let picture: CGImage
    let mark: String
    let title: String?
    let play: String

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Self.height)
                .overlay { Image(decorative: picture, scale: 1).resizable().aspectRatio(contentMode: .fill) }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
            if title != nil {
                L19Text(text: mark, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            }
            L19Text(text: title ?? mark, style: .title2, weight: .bold)
            if !play.isEmpty {
                L19Text(text: play, style: .footnote, color: CheinColor.textSecondary)
            }
        }
    }
}
