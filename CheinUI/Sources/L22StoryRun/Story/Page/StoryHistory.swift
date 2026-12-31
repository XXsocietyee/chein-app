import CheinDesign
import SRStory
import SwiftUI

struct StoryChaptersSheet: View {
    let trail: StoryTrail
    let select: (String?) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        NavigationStack {
            List(trail.entries) { entry in
                Button {
                    switch entry.selection {
                    case .close: select(nil)
                    case .review(let id): select(id)
                    case .locked: break
                    }
                } label: {
                    HStack(spacing: 12) {
                        Text(verbatim: "\(entry.number)").monospacedDigit()
                        Text(verbatim: entry.name).fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        switch entry.selection {
                        case .close: Image(systemName: "checkmark")
                        case .review: Image(systemName: "chevron.right")
                        case .locked: Image(systemName: "lock")
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.cheinRow)
                .disabled(entry.selection == .locked)
                .accessibilityAddTraits(entry.selection == .close ? .isSelected : [])
                .accessibilityIdentifier("story.chapter.\(entry.number)")
            }
            .navigationTitle(lang == .en ? "Chapters" : "章节")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang == .en ? "Close" : "关闭") { select(nil) }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// No arrival, submission, map or dice controls in the archive.
struct StoryPastChapter: View {
    let chapter: StoryChapter
    @Environment(\.storyPage) private var page
    @Environment(\.cheinLang) private var lang
    @Environment(\.storySkin) private var skin

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            StoryChapterName(kicker: StoryPageCopy.kicker(number: chapter.number, theme: page.theme).text(lang), name: chapter.name)
                .accessibilityAddTraits(.isHeader)
            ForEach(StoryPageFlow.rows(chapter.blocks)) { row in
                let events = chapter.blocks.first { $0.id == row.id }?.events ?? []
                if let album = events.first(where: { if case .album = $0 { return true }; return false }) {
                    StoryBagBlockView(album, visible: true, readOnly: true)
                } else {
                    history(row)
                }
            }
        }
        .environment(\.storyStill, true)
        .foregroundStyle(skin.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func history(_ row: StoryPageRow) -> some View {
        switch row.kind {
        case .text(let text):
            if !text.isEmpty { StoryTextView(text: text, revealed: true, tail: nil) }
            ForEach(row.tails) { tail in
                if case .rolled(let result) = tail.kind {
                    StoryDie(roll: result, size: 34)
                        .accessibilityLabel(Text(StoryPageCopy.rolled(result).text(lang)))
                }
            }
        case .image(let url, let alt, let aspect):
            StoryImageView(url: url, alt: alt, aspect: aspect, revealKey: row.id)
        case .stop(let stop): StoryCompletedStop(stop: stop)
        case .side(let side):
            if side.done { StoryEchoBody(name: side.name, answer: side.answer) }
        case .roll, .rollEntry: EmptyView()
        }
    }
}

struct StoryCompletedStop: View {
    let stop: StoryStop
    @Environment(\.storyPage) private var page
    @Environment(\.storySkin) private var skin
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                expanded.toggle()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                    Text(verbatim: stop.name.isEmpty ? StoryStopCopy.number(stop.id).text(lang) : stop.name)
                        .font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                }
                .frame(minHeight: 52).contentShape(Rectangle())
            }
            .buttonStyle(.cheinRow)
            .accessibilityLabel(Text("\(stop.name) " + (lang == .en ? "Completed" : "已完成")))
            .accessibilityValue(Text(lang == .en ? (expanded ? "Expanded" : "Collapsed") : (expanded ? "已展开" : "已收起")))
            .accessibilityIdentifier("story.review.\(stop.id)")
            .sensoryFeedback(.selection, trigger: expanded)
            if expanded {
                let details = page.stop(stop)
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array((stop.review.isEmpty ? details.lines : stop.review).enumerated()), id: \.offset) { _, line in
                        StoryTextView(text: line, revealed: true, tail: nil)
                    }
                    if let kept = details.keepsake { kept } else { StoryStopMark(stop: stop) }
                }
                .environment(\.storyStill, true)
                .transition(.opacity)
            }
        }
        .foregroundStyle(skin.ink)
        .animation(reduced ? nil : .easeOut(duration: 0.2), value: expanded)
    }
}
