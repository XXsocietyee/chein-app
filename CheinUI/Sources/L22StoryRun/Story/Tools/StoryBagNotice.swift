import CheinDesign
import SRStory
import SwiftUI

public extension View {
    /// Attach to the preceding paragraph. The reader supplies the actual visible range,
    /// after stop locks and the top bar have been applied. Prefetch is not a read.
    func storyBagLine(_ line: StoryBagLine, visible: Bool, readOnly: Bool) -> some View {
        modifier(StoryBagDelivery(line: line, visible: visible, readOnly: readOnly))
    }
}

private struct StoryBagDelivery: ViewModifier {
    let line: StoryBagLine, visible: Bool, readOnly: Bool
    @Environment(\.storyBagRead) private var read

    func body(content: Content) -> some View {
        let ready = visible && !readOnly && read?.roster.contains(where: { $0.id == line.castId }) == true
        content.task(id: ready ? read?.journalScope.appending(line.id) : nil) {
            guard ready, let read, !Task.isCancelled else { return }
            StoryBagInbox.open(read).journal.receive(line, readOnly: readOnly, carol: read.isCarol)
        }
    }
}

struct StoryBagNotice: View {
    let line: StoryBagLine, person: StoryToolsPerson, target: CGRect?
    let onLand: () -> Void
    @State private var flying = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.storySkin) private var skin

    var body: some View {
        HStack(spacing: 12) {
            StoryBagAvatar(person: person)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: person.name).font(.headline)
                Text(verbatim: line.text).font(.body).lineLimit(2)
            }
            .foregroundStyle(skin.ink).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12).background(skin.ground, in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
        .visualEffect { [go = flying && !reduceMotion, target] view, proxy in
            let frame = proxy.frame(in: .global)
            return view
                .scaleEffect(go && target != nil ? 0.12 : 1)
                .offset(x: go ? (target?.midX ?? frame.midX) - frame.midX : 0,
                        y: go ? (target?.midY ?? frame.midY) - frame.midY : 0)
        }
        .opacity(flying ? 0 : 1)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .task {
            AccessibilityNotification.Announcement(person.name + "，" + line.text).post()
            guard (try? await Task.sleep(for: .milliseconds(3600))) != nil else { return }
            let duration = reduceMotion ? 0.15 : 0.5
            withAnimation(.easeInOut(duration: duration)) { flying = true }
            guard (try? await Task.sleep(for: .seconds(duration))) != nil else { return }
            onLand()
        }
    }
}

struct StoryBagFaces: View {
    let read: StoryToolsRead
    @State private var selected: String?
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let inbox = StoryBagInbox.open(read)
        let met = read.roster.filter { inbox.journal.met($0.id) }
        if !met.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(met) { person in
                        let unread = inbox.journal.unread(person.id)
                        Button { selected = person.id } label: {
                            StoryBagAvatar(person: person)
                                .overlay(alignment: .topTrailing) { if unread > 0 { StoryBagDot() } }
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: person.name))
                        .accessibilityValue(Text(verbatim: unread == 0 ? "" : lang == .en ? "\(unread) unread" : "\(unread) 条未读"))
                    }
                }
            }
            .scrollIndicators(.hidden)
            .sheet(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
                if let person = met.first(where: { $0.id == selected }) {
                    StoryBagCardDetail(person: person, inbox: inbox, reached: read.reachedChapters)
                }
            }
        }
    }
}

/// Place at the authored image position or next to the paragraph that triggers a line.
public struct StoryBagBlockView: View {
    let block: StoryBagBlock
    let visible: Bool, readOnly: Bool
    public init(_ block: StoryBagBlock, visible: Bool, readOnly: Bool) {
        self.block = block; self.visible = visible; self.readOnly = readOnly
    }
    public var body: some View {
        switch block {
        case .album(let album): StoryAlbumView(album)
        case .line(let line):
            Color.clear.frame(height: 0).accessibilityHidden(true)
                .storyBagLine(line, visible: visible, readOnly: readOnly)
        }
    }
}

#if DEBUG
/// Interactive fixture for delivery, landing, reopening the log and choosing a reply.
private struct StoryBagNoticePreview: View {
    @State private var open = false
    @State private var visible = false
    private var read: StoryToolsRead {
        var data = StoryToolsSample.plain
        data.scope = "preview-bag"
        data.people[0].clues = [.init(text: "失物柜台", chapterId: "a"), .init(text: "末班船", chapterId: "b")]
        return data
    }
    private var hud: StoryHud {
        var value = StoryHud()
        value.bag = StoryHudBag.count(read)
        value.onBag = { open = true }
        return value
    }
    var body: some View {
        VStack {
            StoryBarView(title: read.topic, snapshot: StoryRunSnapshot(vitals: nil), dragging: false, hud: hud) { _ in }
            if let line = StoryBagLine(key: "notice", chapterId: "a", chapterName: "失物柜台", speaker: "1",
                                       content: "最后一件失物", replies: ["看看", "等等"]) {
                Button("失物柜台") { visible = true }
                    .storyBagLine(line, visible: visible, readOnly: false)
            }
            Spacer()
        }
        .storyItemNotices(read, paused: open)
        .sheet(isPresented: $open) {
            StoryToolsSheet(kind: .bag, data: read, onClose: { open = false })
        }
        .background(StorySkin.preview.ground)
    }
}

#Preview("最后一件失物 · 角色消息") { StoryBagNoticePreview() }
#endif
