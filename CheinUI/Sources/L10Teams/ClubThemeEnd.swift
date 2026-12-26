import CheinRoute
import SwiftUI
import CheinDesign

// MARK: - 结束主题 on the live 项目 console (the club owner takes the theme off sale and cancels its open sessions)

/// What the App's end-theme page needs: the club and theme, the theme's name for the confirmation, and the
/// `cancellationEpoch` of the topic-setting read as its decimal text. The page, its durable intent and its send are the
/// App's governance pipeline; this lane only offers the row and opens that page.
public struct L10ThemeEndTarget: Equatable, Sendable, Identifiable {
    public let clubID: Int
    public let topicID: Int
    public let name: String
    public let epoch: String

    public var id: String { "\(clubID)|\(topicID)|\(epoch)" }

    public init(clubID: Int, topicID: Int, name: String, epoch: String) {
        self.clubID = clubID
        self.topicID = topicID
        self.name = name
        self.epoch = epoch
    }
}

/// A reader without the end-theme page offers no 结束主题 row.
public extension L10ThemeConsoleData {
    var themeEndOffered: Bool { false }
    func themeEndPage(_ target: L10ThemeEndTarget) -> AnyView? { nil }
}

enum L10ThemeEndRules {
    static let title: CheinCopy = CheinCopy(zh: "结束主题", en: "End theme")

    /// The epoch as the server sent it: a whole number of at most 18 digits, no sign, no leading zero.
    static func epoch(_ text: String?) -> String? {
        guard let raw: String = text?.trimmingCharacters(in: .whitespaces), !raw.isEmpty, raw.count <= 18,
              raw.allSatisfy({ (c: Character) -> Bool in c.isASCII && c.isNumber }),
              raw == "0" || !raw.hasPrefix("0") else { return nil }
        return raw
    }

    /// The row is offered only when the reader has the page and the topic-setting read says this person can manage the
    /// theme, with a usable epoch. Anything missing: no row.
    static func target(clubID: Int, topicID: Int, name: String, settings: L10ThemeSettings?, offered: Bool) -> L10ThemeEndTarget? {
        guard offered, clubID > 0, topicID > 0, let settings, settings.canManage,
              let epoch: String = epoch(settings.endEpoch) else { return nil }
        return L10ThemeEndTarget(clubID: clubID, topicID: topicID,
                                 name: name.trimmingCharacters(in: .whitespacesAndNewlines), epoch: epoch)
    }
}

/// The red 结束主题 row in its own card under the switches. Tapping it opens the App's end-theme page.
struct L10ThemeEndRow: View {
    let onTap: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L10Card {
            Button(role: .destructive) {
                onTap()
            } label: {
                HStack(spacing: CheinRadius.s) {
                    L10Text(copy: L10ThemeEndRules.title, style: .body, weight: .semibold, color: CheinColor.destructive)
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L10Press())
            .accessibilityLabel(Text(L10ThemeEndRules.title.text(lang)))
        }
        .padding(.top, CheinSpace.sectionTop)
    }
}
