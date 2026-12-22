import SwiftUI
import CheinDesign
import CheinRoute
import L06Messages
import L19Games

/// 消息, the left screen of City Orienteering (design/ui1-1222 `ui1-citygame` A1 and A2, lane city-messages).
///
/// - In a team: the strip (faces, "我们队 · 3 人", time left), then the team's own chat: #664's hosted `U3TeamChat`, which
///   draws no bar of its own, with the quick phrases in its slot above the input. No second chat is built.
/// - Switch on, no team: 还没有队伍, 找人一起玩 (opens the channel), then the recent conversations.
/// - Switch off: only the recent conversations, from the list the Messages tab reads (`L06MessagesData`). A tap opens page
///   `im-chat` over the game; Close or back returns here.
/// - Signed out: the app's sign-in state, then back here.
/// The team chat stays behind `L19CityPlay.shared.available`: the chat is not connected to live data yet and says so in a
/// release build. Nothing here is stored. No number sits on the word 消息 in this version.
struct CheinCityMessagesScreen: View {
    let visit: CheinCityShell.Visit

    @ObservedObject private var play = L19CityPlay.shared
    /// Which screen has settled; only the chat's `isVisible` reads it (the recent list does not read again on a change).
    @ObservedObject private var shell = CheinCityShell.shared
    @StateObject private var recent = CheinCityMessagesRecent()
    @StateObject private var phrases = CheinCityMessagesPhrases()
    @StateObject private var sheets = CheinCityMessagesSheets()
    @State private var channelOpen = false
    @State private var returnAfterSignIn: String?
    @Environment(\.cheinMe) private var me
    @Environment(\.cheinFrameOpen) private var frameOpen

    private var lang: CheinLang { visit.lang }

    private var state: CheinCityMessagesState {
        CheinCityMessagesRules.state(signedIn: me != nil, available: play.available, team: play.team,
                                     teamGone: play.notice == .teamGone)
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinCityMessagesPalette.ground)
            .foregroundStyle(Color.white)
            .tint(Color.white)
            .environment(\.colorScheme, .dark)
            .task(id: CheinCityScreens.accountKey()) { await recent.load(force: true) }
            // Back from a chat: read the list again so its unread dot goes, without a spinner over the rows.
            .sheet(item: $sheets.page, onDismiss: { Task { await recent.load(force: true) } }) { page in
                CheinCityMessagesPageSheet(page: page, sheets: sheets, lang: lang)
            }
            .sheet(isPresented: $channelOpen) {
                L19CityChannel(visit: visit, close: { channelOpen = false }, signIn: signIn)
            }
            .cheinResumesAfterSignIn($returnAfterSignIn) { _ in
                Task { await recent.load(force: true) }
            }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .signedOut:
            signedOut
        case .team(let team):
            VStack(spacing: 0) {
                CheinCityMessagesStrip(team: team, people: play.people, me: me?.nickname, lang: lang,
                                       opens: true) { channelOpen = true }
                U3TeamChat(conversationID: String(team.conversationID), kind: .team,
                           isVisible: CheinCityMessagesRules.chatVisible(showing: shell.showing, channelOpen: channelOpen,
                                                                         pageOpen: sheets.page != nil),
                           open: { page, params in
                    sheets.open(page, params)
                }) {
                    CheinCityMessagesPhraseRow(team: team, model: phrases, lang: lang)
                }
                .id(team.conversationID)
            }
        case .noTeam, .teamEnded, .recent:
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if state != .recent { noTeam(ended: state == .teamEnded) }
                    recentSection
                }
                .padding(.bottom, 24)
            }
        }
    }

    private func noTeam(ended: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text((ended ? CheinCityMessagesCopy.teamEnded : CheinCityMessagesCopy.noTeam).text(lang))
                .font(.title3.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Button { channelOpen = true } label: {
                Text(CheinCityMessagesCopy.findPeople.text(lang))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.black)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .padding(.horizontal, 16)
                    .background(Capsule().fill(Color.white))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
    }

    @ViewBuilder private var recentSection: some View {
        switch recent.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 88)
        case .unavailable:
            EmptyView()
        case .empty:
            line(CheinCityMessagesCopy.noConversations)
        case .failed:
            VStack(alignment: .leading, spacing: 4) {
                line(CheinCityMessagesCopy.loadFailed)
                Button(CheinCityMessagesCopy.retry.text(lang)) { Task { await recent.load(force: true) } }
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
                    .padding(.horizontal, 16)
            }
        case .loaded(let rows):
            VStack(alignment: .leading, spacing: 0) {
                Text(CheinCityMessagesCopy.recent.text(lang))
                    .font(.headline)
                    .padding(.horizontal, 16)
                    .padding(.top, 24)
                    .padding(.bottom, 6)
                    .accessibilityAddTraits(.isHeader)
                ForEach(rows) { row in
                    CheinCityMessagesRow(row: row, lang: lang) { sheets.open("im-chat", row.params) }
                }
            }
        }
    }

    private func line(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.subheadline)
            .foregroundStyle(CheinCityMessagesPalette.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.top, 20)
    }

    private var signedOut: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock")
                .font(.title2)
                .foregroundStyle(CheinCityMessagesPalette.secondary)
                .accessibilityHidden(true)
            Text(CheinCityMessagesCopy.signedOut.text(lang))
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if frameOpen != nil {
                Button(action: signIn) {
                    Text(CheinCityMessagesCopy.signIn.text(lang))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 28)
                        .frame(minHeight: 52)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func signIn() {
        returnAfterSignIn = "messages"
        channelOpen = false
        frameOpen?("login")
    }
}

// MARK: - Strip

/// `.tmh`: faces, "我们队 · 3 人", time left, chevron. Opens the channel (#758's `L19CityChannel`) as a sheet. Time left reads `expiresAt` every 30 s and ends the team on
/// screen when it runs out, as the channel does.
struct CheinCityMessagesStrip: View {
    let team: L19CityTeam
    let people: [L19CityPerson]
    let me: String?
    let lang: CheinLang
    let opens: Bool
    let open: () -> Void

    var body: some View {
        if opens {
            Button(action: open) { label }
                .buttonStyle(.plain)
                .accessibilityHint(Text(CheinCityMessagesCopy.openChannel.text(lang)))
        } else {
            label
        }
    }

    private var label: some View {
        HStack(spacing: 12) {
            HStack(spacing: -5) {
                ForEach(Array(CheinCityMessagesRules.faces(team: team, people: people, me: me).enumerated()), id: \.offset) { index, letter in
                    let mine = me != nil && index == CheinCityMessagesRules.faces(team: team, people: people, me: me).count - 1
                    Circle()
                        .fill(mine ? Color.white : CheinCityMessagesPalette.face)
                        .overlay(Circle().stroke(Color.black, lineWidth: 2.5))
                        .frame(width: 30, height: 30)
                        .overlay {
                            Text(verbatim: letter)
                                .font(.footnote.weight(.semibold))
                                .minimumScaleFactor(0.5)
                                .foregroundStyle(mine ? Color.black : Color.white)
                        }
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(CheinCityMessagesCopy.team(team.count).text(lang))
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(CheinCityMessagesRules.timeLeft(minutes: team.minutesLeft(now: context.date)).text(lang))
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(CheinCityMessagesPalette.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .onChange(of: team.ended(now: context.date), initial: true) { _, ended in
                            if ended { L19CityPlay.shared.teamTimeUp() }
                        }
                }
            }
            Spacer(minLength: 0)
            if opens {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(CheinCityMessagesPalette.chevron)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Quick phrases

/// `.qk` above the chat's input: only what the catalogue returned; left out for a 404 or an empty list. Chips wrap onto a
/// second line instead of scrolling sideways (the pager swipes there).
struct CheinCityMessagesPhraseRow: View {
    let team: L19CityTeam
    @ObservedObject var model: CheinCityMessagesPhrases
    let lang: CheinLang

    var body: some View {
        Group {
            if !model.phrases.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text(CheinCityMessagesCopy.toTeam.text(lang))
                        .font(.footnote)
                        .foregroundStyle(CheinCityMessagesPalette.secondary)
                        .accessibilityHidden(true)
                    CheinCityMessagesFlow(spacing: 8) {
                        ForEach(model.phrases) { phrase in
                            Button {
                                Task { await model.send(phrase, team: team) }
                            } label: {
                                Text(verbatim: phrase.text(english: lang == .en))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.white)
                            }
                            .buttonStyle(CheinCityMessagesChipStyle())
                            .disabled(model.sending != nil)
                            .accessibilityHint(Text(CheinCityMessagesCopy.toTeam.text(lang)))
                        }
                    }
                    if model.failed != nil {
                        Text(CheinCityMessagesCopy.phraseFailed.text(lang))
                            .font(.footnote)
                            .foregroundStyle(CheinCityMessagesPalette.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .task(id: team.teamID) { await model.load(teamID: team.teamID) }
        .sensoryFeedback(.impact(weight: .light), trigger: model.sentTick)
    }
}

struct CheinCityMessagesChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(configuration.isPressed ? CheinCityMessagesPalette.chipPressed : CheinCityMessagesPalette.chip))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// Lays chips out left to right and starts a new line when one does not fit.
struct CheinCityMessagesFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let widest = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(width: bounds.width, subviews: subviews) {
            for (index, x) in row.items {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + row.y),
                                      proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
            }
        }
    }

    private struct Row {
        var y: CGFloat
        var height: CGFloat = 0
        var width: CGFloat = 0
        var items: [(Int, CGFloat)] = []
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row(y: 0)
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let w = min(size.width, width)
            if !row.items.isEmpty, row.width + spacing + w > width {
                rows.append(row)
                row = Row(y: row.y + row.height + spacing)
            }
            let x = row.items.isEmpty ? 0 : row.width + spacing
            row.items.append((index, x))
            row.width = x + w
            row.height = max(row.height, size.height)
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}

// MARK: - Recent conversations

struct CheinCityMessagesRow: View {
    let row: CheinCityMessagesConversation
    let lang: CheinLang
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                Circle()
                    .fill(CheinCityMessagesPalette.face)
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(verbatim: CheinCityMessagesRules.initial(row.title.text(lang)))
                            .font(.body.weight(.semibold))
                            .minimumScaleFactor(0.5)
                    }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: row.title.text(lang))
                        .font(.body.weight(.semibold))
                        .lineLimit(2)
                    if let at = row.lastAt {
                        Text(verbatim: CheinCityMessagesTime.relative(at, lang: lang))
                            .font(.footnote)
                            .foregroundStyle(CheinCityMessagesPalette.secondary)
                    }
                }
                Spacer(minLength: 0)
                if row.unread > 0 {
                    Circle().fill(Color.white).frame(width: 8, height: 8)
                        .accessibilityLabel(Text(CheinCityMessagesCopy.unread.text(lang)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

enum CheinCityMessagesTime {
    /// Under a minute ago, or a server time slightly ahead of the phone: 刚刚 / Just now, never "0 秒钟后" / "in 0 sec".
    static func relative(_ date: Date, lang: CheinLang, now: Date = Date()) -> String {
        if now.timeIntervalSince(date) < 60 {
            return CheinCopy(zh: "刚刚", en: "Just now").text(lang)
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: lang == .en ? "en" : "zh-Hans")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

/// Reads the conversations the Messages tab reads. Nothing registered (previews, CheinHost) shows no list in a release
/// build; DEBUG keeps the empty line.
@MainActor
final class CheinCityMessagesRecent: ObservableObject {
    enum Phase: Equatable {
        case loading
        case loaded([CheinCityMessagesConversation])
        case empty
        case failed
        case unavailable
    }

    /// What one read found: no messages provider (previews, CheinHost), signed out, or the provider's answer.
    enum Reading {
        case unavailable
        case signedOut
        case answer(CheinLoad<[L06LiveConversation]>)
    }

    @Published private(set) var phase: Phase = .loading
    private let read: @MainActor () async -> Reading
    private let account: @MainActor () -> String?
    /// The account whose rows are on screen. Another account never sees them, not even while its own read is out.
    private(set) var readFor: String?

    init(
        read: @escaping @MainActor () async -> Reading = CheinCityMessagesRecent.liveRead,
        account: @escaping @MainActor () -> String? = { CheinCityScreens.accountKey() }
    ) {
        self.read = read
        self.account = account
    }

    static func liveRead() async -> Reading {
        guard let data = CheinData.resolve((any L06MessagesData).self) else { return .unavailable }
        guard data.isSignedIn else { return .signedOut }
        return .answer(await data.conversations())
    }

    func load(force: Bool = false) async {
        let asking = account()
        let switched = asking != readFor
        if switched {
            // Another account (or signed out): the last account's rows go at once, before anything is read.
            readFor = asking
            phase = .loading
        } else if !force, case .loaded = phase {
            return
        }
        // A second read for the same account keeps the rows on screen: no spinner over them.
        if case .loaded = phase {} else { phase = .loading }
        let reading = await read()
        // The account changed while the read was out: this answer is not for the one on screen.
        guard account() == asking else { return }
        switch reading {
        case .unavailable: phase = .unavailable
        case .signedOut: phase = .empty
        case .answer(let answer): phase = Self.next(phase, after: answer)
        }
    }

    /// The phase after a read. A failed read again (e.g. after a chat closed) keeps the rows already on screen.
    static func next(_ current: Phase, after answer: CheinLoad<[L06LiveConversation]>) -> Phase {
        switch answer {
        case .loaded(let rows):
            let mapped = CheinCityMessagesRules.recent(rows.map(row))
            return mapped.isEmpty ? .empty : .loaded(mapped)
        case .empty:
            return .empty
        case .failed:
            if case .loaded = current { return current }
            return .failed
        case .loading:
            return current
        }
    }

    static func row(_ conversation: L06LiveConversation) -> CheinCityMessagesConversation {
        let kind: CheinCityMessagesCopy.L06Kind = switch conversation.kind {
        case .direct: .direct
        case .system: .system
        case .merchant: .merchant
        case .group: .group
        case .other: .other
        }
        let name = conversation.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return CheinCityMessagesConversation(
            id: conversation.id,
            title: name.isEmpty ? CheinCityMessagesCopy.fallback(kind) : CheinCopy(zh: name, en: name),
            lastAt: conversation.lastAt, unread: conversation.unread, isRequest: conversation.isRequest,
            peerID: conversation.peerID
        )
    }
}

// MARK: - Pages over the game

struct CheinCityMessagesPage: Identifiable, Equatable {
    let id = UUID()
    let pageID: String
    let params: [String: String]
}

@MainActor
final class CheinCityMessagesSheets: ObservableObject {
    @Published var page: CheinCityMessagesPage?

    func open(_ pageID: String, _ params: [String: String]) {
        page = CheinCityMessagesPage(pageID: pageID, params: params)
    }

    func close() {
        page = nil
    }
}

/// A page the screen opens over the game (a recent conversation's `im-chat`, or what the team chat reports as tapped).
/// The page's own back at its root closes the sheet (`cheinLocalBack`), so the player is back on 消息, never off the game.
struct CheinCityMessagesPageSheet: View {
    let page: CheinCityMessagesPage
    let sheets: CheinCityMessagesSheets
    let lang: CheinLang

    var body: some View {
        // A member profile is drawn by the app (`cheinSessionPage`, which the pager hands down), not by a lane, so the page
        // goes through `CheinRoutedPage`; `im-chat` has no session path and stays the lane's page.
        CheinRoutedPage(id: page.pageID, params: page.params) {
            NavigationStack {
                Text(CheinCityMessagesCopy.unavailable.text(lang))
                    .font(.body)
                    .foregroundStyle(CheinCityMessagesPalette.secondary)
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            if #available(iOS 26.0, *) {
                                Button(role: .close) { sheets.close() }
                            } else {
                                Button(CheinCopy(zh: "关闭", en: "Close").text(lang)) { sheets.close() }
                            }
                        }
                    }
            }
        }
        .environment(\.cheinLocalBack, { [sheets] in sheets.close() })
        .presentationDragIndicator(.visible)
    }
}
