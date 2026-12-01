import SwiftUI

/// Mini-program 俱乐部 tab (`pages/talent/list`) details layered on `ClubHomeView`.
struct ClubTabTagLine: View {
    let club: ClubRecord
    let section: ClubTabPresentation.Section
    /// Core page model topic count for this row; nil when no page model, em dash when the server omitted it.
    var topicCount: ClubTabPageModel.Count? = nil
    @Environment(\.locale) private var locale
    var body: some View {
        let tags = ClubTabPresentation.tags(club, in: section)
        // G8-pages club (MP components/cy/club-card/index.js:24-28): the player card's tags are the club types and
        // keywords, 免费加入, then 成员优先报名. The card shows no organiser level, so `levelKey` is not drawn here.
        let level: (key: String?, fallback: String?) = (nil, nil)
        if !tags.labels.isEmpty || tags.freeToJoin || club.prioritySignupEnabled == true || topicCount != nil {
            chipLayout(tags: tags, level: level)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("clubTab.tags.\(club.id)")
        }
    }
    // Sweep 8dccab524 d4-directory: an HStack never wraps, so in the narrow 查找俱乐部 column every tag was squeezed to
    // one character per line. Sweeps f2154c521 / 6778563ac: a custom flow Layout of Labels inside the List row still
    // came apart (star, person icon and Apply each on their own line). The tag line is now ONE Text with inline SF
    // Symbols, so it wraps like the MP tag line (whole words onto the next line) and never splits the row.
    private func chipLayout(tags: (labels: [String], freeToJoin: Bool), level: (key: String?, fallback: String?)) -> some View {
        let all = Self.pieces(tags: tags, level: level, priority: club.prioritySignupEnabled == true, topicCount: topicCount, locale: locale)
        let first = all.filter { $0.symbol == nil || $0.symbol == "star" }
        let second = all.filter { $0.symbol != nil && $0.symbol != "star" }
        // Sweep 8b103a0d8 en-d4-directory: one wrapping Text broke after a separator ("L2 Steady · Fixture type ·" /
        // "Free to join"). The line now picks whole lines: everything on one line, else level + tags over
        // free-to-join + topics, else one tag per line, so a " · " never ends a line.
        return ViewThatFits(in: .horizontal) {
            Self.tagText(pieces: all)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 2) {
                Self.tagText(pieces: first)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Self.tagText(pieces: second)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(all.indices), id: \.self) { index in
                    Self.tagText(pieces: [all[index]])
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.leading)
    }

    private struct Piece {
        let symbol: String?
        let text: Text
    }

    private static func pieces(tags: (labels: [String], freeToJoin: Bool), level: (key: String?, fallback: String?),
                               priority: Bool = false, topicCount: ClubTabPageModel.Count?, locale: Locale) -> [Piece] {
        var result: [Piece] = []
        if let key = level.key {
            let value = String(localized: LocalizedStringResource(String.LocalizationValue(key), locale: locale))
            result.append(Piece(symbol: "star", text: Text(verbatim: unbroken(value))))
        } else if let fallback = level.fallback {
            result.append(Piece(symbol: "star", text: Text(verbatim: unbroken(fallback))))
        }
        for label in tags.labels {
            result.append(Piece(symbol: nil, text: Text(verbatim: unbroken(label))))
        }
        if tags.freeToJoin {
            let value = String(localized: LocalizedStringResource("club.tab.freeToJoin", locale: locale))
            result.append(Piece(symbol: "person.badge.plus", text: Text(verbatim: unbroken(value))))
        }
        if priority {
            let value = String(localized: LocalizedStringResource("club.tab.prioritySignup", locale: locale))
            result.append(Piece(symbol: "clock.badge.checkmark", text: Text(verbatim: unbroken(value))))
        }
        if let topicCount {
            let key: LocalizedStringKey = "club.tab.topicCount \(topicCount.text)"
            result.append(Piece(symbol: "text.bubble", text: Text(key)))
        }
        return result
    }

    /// Sweep b787844f1 en-d4-directory: "Free / to join" split inside one tag. Each tag keeps its own words together
    /// (no-break spaces), so the line only wraps at the " · " separators, like the MP tag chips.
    private static func unbroken(_ value: String) -> String {
        value.replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    private static func tagText(pieces: [Piece]) -> Text {
        var text = Text(verbatim: "")
        for (index, piece) in pieces.enumerated() {
            if index > 0 {
                text = text + Text(verbatim: " · ")
            }
            if let symbol = piece.symbol {
                text = text + Text(Image(systemName: symbol)) + Text(verbatim: "\u{00A0}")
            }
            text = text + piece.text
        }
        return text
    }
}

/// polish-d-r1: the creation quota in plain words; above the limit gets a warning tag instead of reading as `5 / 2`.
struct ClubLeaderQuotaLine: View {
    let leader: ClubTabPageModel.LeaderStatus
    @Environment(\.locale) private var locale
    var body: some View {
        switch leader.quota {
        case .over(let owned, let limit):
            VStack(alignment: .leading, spacing: 4) {
                Label(clubR1("quota.overTag", locale), systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(CYColor.warningText)
                line(String(format: clubR1("quota.over", locale), owned, limit))
            }
        case .full(let owned):
            line(String(format: clubR1("quota.full", locale), owned))
        case .within(let owned, let remaining):
            line(String(format: clubR1("quota.within", locale), owned, remaining))
        case .unknown:
            Text("club.tab.leaderQuota \(leader.ownedCount.text) \(leader.maxOwned.text)")
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }
    private func line(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.subheadline).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct ClubTabEmptyState: View {
    let merchant: Bool
    var body: some View {
        // Mini-program cy-empty shows only the title here; the create action sits in the row above.
        let keys = ClubTabPresentation.emptyKeys(merchant: merchant)
        ContentUnavailableView {
            Label {
                Text(LocalizedStringKey(keys.title)).accessibilityIdentifier("clubTab.empty")
            } icon: {
                Image(systemName: "person.3")
            }
        }
    }
}

/// One club-tab load: the typed home plus the optional Core page model (nil = capability off or unusable body).
struct ClubTabLoaded {
    let home: ClubHome
    let page: ClubTabPageModel?
}

extension ClubReading {
    /// The raw home body, or nil when this reader keeps none or the read failed (never an empty list).
    func clubHomeBodyIfAvailable() async -> Data? { (try? await clubHomeBody()) ?? nil }
}

private struct ClubEditDetailBodyKey: EnvironmentKey {
    static let defaultValue: (@MainActor (Int) async throws -> Data?)? = nil
}
extension EnvironmentValues {
    /// Raw club detail body read. Unset means the capability is off and the edit facts stay hidden.
    var clubEditDetailBody: (@MainActor (Int) async throws -> Data?)? {
        get { self[ClubEditDetailBodyKey.self] }
        set { self[ClubEditDetailBodyKey.self] = newValue }
    }
}

/// pages/club/edit facts over `ClubEditPage.make`: members, reserved quota and (owner with governance) blockers.
/// Unknown values are an em dash, never 0. No read port in the environment means nothing is drawn.
struct ClubEditFactsSection: View {
    let clubID: Int
    let governanceAvailable: Bool
    @Environment(\.clubEditDetailBody) private var readBody
    @State private var page: ClubEditPage?
    var body: some View {
        if let readBody {
            Section {
                switch page?.state {
                case nil, .loading?:
                    // mp-states-b r3 (MP scene-club-edit wxml:3): the facts read says 正在读取俱乐部资料 in words.
                    CYSkeleton(variant: .formSection, label: "club.ops.edit.loading")
                        .accessibilityIdentifier("club.ops.facts.loading")
                case .error?:
                    // mp-states-b r3 (MP scene-club-edit wxml:6): 编辑资料没能打开 with 重新加载, never a bare line.
                    Label {
                        Text("club.ops.edit.loadFailed")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(CYColor.warningText)
                    }
                    .accessibilityIdentifier("club.ops.facts.error")
                    Button("club.ops.edit.reload") { Task { await load(readBody) } }
                        .buttonStyle(.cy(.secondary, .m, fullWidth: false))
                        .accessibilityIdentifier("club.ops.facts.reload")
                case .empty?, .unknown?, .ready?:
                    if let page {
                        LabeledContent("club.ops.facts.members") { Text(verbatim: page.memberCountText) }
                            .accessibilityIdentifier("club.ops.facts.members")
                        LabeledContent("club.ops.facts.quota") { Text(verbatim: page.reservedQuotaText) }
                            .accessibilityIdentifier("club.ops.facts.quota")
                        if page.showsDissolve {
                            LabeledContent("club.ops.facts.blockers") { Text(verbatim: page.blockerCountText) }
                                .accessibilityIdentifier("club.ops.facts.blockers")
                        }
                    }
                }
            } header: { Text("club.ops.facts") }
            .task(id: clubID) { await load(readBody) }
        }
    }
    private func load(_ read: @MainActor (Int) async throws -> Data?) async {
        func make(_ value: ClubEditPage.Read) -> ClubEditPage {
            ClubEditPage.make(read: value, surface: .manage, clubID: clubID, governanceAvailable: governanceAvailable)
        }
        page = make(.loading)
        do {
            let body = try await read(clubID)
            guard !Task.isCancelled else { return }
            page = make(body.map { ClubEditPage.Read.detail($0, blockers: nil) } ?? .unknown)
        } catch {
            guard !Task.isCancelled else { return }
            page = make(.error)
        }
    }
}
