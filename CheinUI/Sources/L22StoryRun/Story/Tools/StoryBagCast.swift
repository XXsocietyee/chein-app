import CheinDesign
import SRStory
import SwiftUI

/// A tools sheet is presented outside the reader hierarchy. Share only the current run.
@MainActor @Observable final class StoryBagInbox {
    private static var current: StoryBagInbox?
    static func open(_ read: StoryToolsRead) -> StoryBagInbox {
        if let current, current.scope == read.journalScope { return current }
        let next = StoryBagInbox(read)
        if let current, current.beforeRoll, !(read.run?.sessionId ?? "").isEmpty, current.owner == read.scope {
            next.journal.adoptBeforeRoll(current.journal)
        }
        current = next
        return next
    }

    let scope: String, owner: String, beforeRoll: Bool
    var road = StoryRoadPickup()
    var finds: [StoryRoadPickup.Item] { road.finds }
    private let file: URL?
    private var pickedFile: URL? { file?.appendingPathExtension("finds") }
    var picked: Set<String> = [] {
        didSet {
            guard oldValue != picked, let pickedFile, let data = try? JSONEncoder().encode(picked) else { return }
            try? data.write(to: pickedFile, options: [.atomic, .completeFileProtection])
        }
    }
    var journal: StoryBagJournal {
        didSet {
            guard let file, let bytes = try? JSONEncoder().encode(journal) else { return }
            try? bytes.write(to: file, options: [.atomic, .completeFileProtection])
        }
    }

    private init(_ read: StoryToolsRead) {
        scope = read.journalScope
        owner = read.scope
        beforeRoll = read.run != nil && (read.run?.sessionId ?? "").isEmpty
        // Persist only with an authenticated run identity. No story content in preferences.
        if !read.scope.isEmpty, !read.scope.hasPrefix("|"), !(read.run?.sessionId ?? read.sessionID ?? "").isEmpty,
           let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let key = Data(scope.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_")
            file = folder.appendingPathComponent("story-dialogue-" + key)
        } else { file = nil }
        journal = file.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(StoryBagJournal.self, from: $0) } ?? StoryBagJournal()
        picked = pickedFile.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(Set<String>.self, from: $0) } ?? []
    }
}

private struct StoryBagReadKey: EnvironmentKey { static let defaultValue: StoryToolsRead? = nil }
extension EnvironmentValues {
    var storyBagRead: StoryToolsRead? {
        get { self[StoryBagReadKey.self] }
        set { self[StoryBagReadKey.self] = newValue }
    }
}

struct StoryBagDot: View {
    var body: some View {
        Circle().fill(StoryPaint.seal).frame(width: 10, height: 10)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct StoryBagAvatar: View {
    let person: StoryToolsPerson?
    @Environment(\.storySkin) private var skin
    var body: some View {
        ZStack {
            Circle().fill(Color(StoryToolsFace.panel))
            if let person {
                if let url = person.avatarURL { StoryToolsPicture(url: url) }
                else { Text(verbatim: String(person.name.prefix(1))).font(.headline).foregroundStyle(skin.ink) }
            } else {
                Image(systemName: "person.fill").font(.title).blur(radius: 4)
            }
        }
        .frame(width: 36, height: 36).clipShape(Circle()).accessibilityHidden(true)
    }
}

struct StoryBagRoster: View {
    let read: StoryToolsRead
    @State private var selected: String?
    @Environment(\.cheinLang) private var lang
    @Environment(\.storySkin) private var skin

    var body: some View {
        let inbox = StoryBagInbox.open(read)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(read.roster) { person in
                let met = inbox.journal.met(person.id)
                let count = inbox.journal.unread(person.id)
                Button { selected = person.id } label: {
                    HStack {
                        StoryBagAvatar(person: met ? person : nil)
                        VStack(alignment: .leading) {
                            Text(verbatim: met ? person.name : "？？？").font(.headline)
                            if let role = met ? person.role : (lang == .en ? "Not yet met" : "尚未遇见") {
                                Text(verbatim: role).font(.body).foregroundStyle(skin.inkSoft)
                            }
                        }
                        Spacer()
                        if count > 0 { StoryBagDot() }
                        if met { Image(systemName: "chevron.forward") }
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .disabled(!met).buttonStyle(.plain)
                .accessibilityValue(Text(verbatim: count == 0 ? "" : lang == .en ? "\(count) unread" : "\(count) 条未读"))
            }
        }
        .sheet(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
            if let person = read.roster.first(where: { $0.id == selected }), inbox.journal.met(person.id) {
                StoryBagCardDetail(person: person, inbox: inbox, reached: read.reachedChapters)
            }
        }
    }
}

struct StoryBagCardDetail: View {
    let person: StoryToolsPerson, inbox: StoryBagInbox, reached: Set<String>
    @Environment(\.cheinLang) private var lang
    @Environment(\.storySkin) private var skin
    @Environment(\.dismiss) private var dismiss
    @State private var log = false
    @State private var replies = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if log {
                        ForEach(inbox.journal.chapters(person.id)) { chapter in
                            Text(verbatim: chapter.name.isEmpty ? (lang == .en ? "Story" : "本段故事") : chapter.name)
                                .font(.headline).accessibilityAddTraits(.isHeader)
                            ForEach(chapter.items) { line in
                                if !line.precedingLine.isEmpty {
                                    Text(verbatim: line.precedingLine).foregroundStyle(skin.inkSoft)
                                }
                                Text(verbatim: line.text)
                                if let reply = line.playerReply {
                                    Text(verbatim: reply).frame(maxWidth: .infinity, alignment: .trailing)
                                        .accessibilityLabel(Text(verbatim: (lang == .en ? "You, " : "你，") + reply))
                                }
                            }
                        }
                    } else {
                        StoryBagAvatar(person: person)
                        if let role = person.role { Text(verbatim: role).font(.headline) }
                        if let gender = person.gender { Text(verbatim: gender) }
                        ForEach(person.background(in: inbox.journal, reached: reached), id: \.self) { Text(verbatim: $0) }
                    }
                }
                .font(.body).frame(maxWidth: .infinity, alignment: .leading).padding()
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    if !log {
                        Button {
                            inbox.journal.readLog(person.id)
                            log = true
                        } label: {
                            HStack {
                                Text(lang == .en ? "Conversations" : "对话记录")
                                if inbox.journal.unread(person.id) > 0 { StoryBagDot() }
                            }
                            .frame(minHeight: 44)
                        }
                    } else if let ask = inbox.journal.nextReply(person.id) {
                        ForEach(Array(ask.replies.prefix(3).enumerated()), id: \.offset) { _, choice in
                            Button {
                                if inbox.journal.reply(to: ask.id, text: choice) { replies += 1 }
                            } label: {
                                Text(verbatim: choice).frame(maxWidth: .infinity, minHeight: 44)
                                    .background(Color(StoryToolsFace.panel), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
                .padding(.horizontal).background(skin.ground)
            }
            .background(skin.ground).foregroundStyle(skin.ink)
            .navigationTitle(person.name)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang == .en ? "Close" : "合上") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onChange(of: inbox.journal.unread(person.id)) { _, count in
            if log && count > 0 { inbox.journal.readLog(person.id) }
        }
        .sensoryFeedback(.selection, trigger: replies)
    }
}
