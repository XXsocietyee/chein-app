import SwiftUI

/// `PC-C-4-2` (Official event leaderboard), `PC-B-4-2`/`B-4-4` (Topic pricing extras),
/// and `PC-B-2-3` (Merchant host workbench commands, owner-gated).

public struct OfficialEventLeaderboardSection: View {
    public let rows: [OfficialEventLeaderboardRow]
    public let chipText: String
    public let myRank: Int?
    public let isFinal: Bool
    @Environment(\.locale) private var locale

    public init(rows: [OfficialEventLeaderboardRow], chipText: String = "", myRank: Int? = nil, isFinal: Bool = false) {
        self.rows = rows
        self.chipText = chipText
        self.myRank = myRank
        self.isFinal = isFinal
    }

    /// Catalog chip when the key resolves. Otherwise the Chinese `chipText` from the payload.
    private var chip: String? {
        let trimmed = chipText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let myRank, myRank > 0 else { return trimmed.isEmpty ? nil : trimmed }
        let key = isFinal ? "official.leaderboard.final" : "official.leaderboard.provisional"
        let localized = appLocalized(String.LocalizationValue(key), locale: locale)
        if localized != key {
            return String(format: localized, locale: locale, arguments: [String(myRank)])
        }
        return trimmed.isEmpty ? nil : trimmed
    }

    public var body: some View {
        if !rows.isEmpty || chip != nil {
            Section {
                ForEach(rows) { row in
                    HStack {
                        Text("#\(row.rank)")
                            .cyText(.numericBody, monospacedDigit: true)
                            .foregroundStyle(row.isSelf ? CYColor.brand : Color.secondary)
                            .fixedSize()
                            .frame(minWidth: 40, alignment: .leading)
                        Text(row.displayName)
                            .cyText(.bodyMedium)
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(row.scoreText)
                            .cyText(.numericBody, monospacedDigit: true)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                HStack {
                    Text("official.leaderboard.title")
                    Spacer()
                    if let chip {
                        Text(verbatim: chip)
                            .cyText(.meta, monospacedDigit: true)
                            .foregroundStyle(.tint)
                            .accessibilityIdentifier("official.leaderboard.chip")
                    }
                }
            }
        }
    }
}

