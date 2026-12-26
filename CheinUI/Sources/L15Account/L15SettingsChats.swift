import CheinDesign
import CheinRoute
import SwiftUI

// 设置 › AI 对话记录: a person's own chat records. View, export (copy) and delete, whether or not the app offers AI chat.

/// One stored exchange. The texts are the person's own and are shown as they are in both languages.
public struct L15SettingsChatRecord: Sendable, Equatable, Identifiable {
    public let id: String
    public let ask: String?
    public let reply: String?
    /// Day and hour, ready to show; nil when the server sent nothing readable.
    public let time: String?

    public init(id: String, ask: String?, reply: String?, time: String?) {
        self.id = id
        self.ask = ask
        self.reply = reply
        self.time = time
    }
}

public enum L15SettingsChatRead: Sendable, Equatable {
    case failed
    /// Newest first. `retentionDays` is the server's number, nil when it sends none.
    case loaded([L15SettingsChatRecord], retentionDays: Int?)
}

/// Does the account have records?
public enum L15SettingsChatAnswer: Sendable, Equatable {
    case records, noRecords
    /// Asked, and no answer came.
    case failed
    /// This account may not read its records in the app, so nothing was asked.
    case unavailable
}

/// When 设置 shows the row. A person with records keeps the way to them on a bad connection; a person without never sees it.
struct L15SettingsChatRowState: Equatable {
    /// Nil while the first read runs.
    var answer: L15SettingsChatAnswer?
    /// The last answer this phone has for the account.
    var last: Bool?

    var shows: Bool {
        switch answer {
        case .records: return true
        case .noRecords: return false
        case .failed: return last ?? true
        case .unavailable, nil: return last ?? false
        }
    }

    /// The sheet was closed: a delete or a read in it may have changed the phone's answer.
    mutating func sheetClosed(last now: Bool?) {
        guard let now else { return }
        last = now
        answer = now ? .records : .noRecords
    }
}

public enum L15SettingsChatClear: Sendable, Equatable {
    /// The server confirmed the deletion.
    case cleared
    /// Not deleted, or not confirmed.
    case failed(zh: String, en: String)
}

/// One visit to the sheet. The app keeps the records only as long as this object lives.
@MainActor public protocol L15SettingsChatSource: AnyObject {
    func chatRecords() async -> L15SettingsChatRead
    /// Copies the loaded records as text. False when there was nothing to copy.
    func chatCopy() -> Bool
    func chatClear() async -> L15SettingsChatClear
}

@MainActor final class L15SettingsChatModel: ObservableObject {
    enum Phase: Equatable {
        /// The prototype rows; only without a live source, in a samples build.
        case sample
        case loading, failed, empty
        case list([L15SettingsChatRecord])
    }

    @Published private(set) var phase: Phase
    @Published private(set) var retentionDays: Int?
    private let source: L15SettingsChatSource?

    init(source: L15SettingsChatSource?, samplesAllowed: Bool) {
        self.source = source
        phase = source != nil ? .loading : (samplesAllowed ? .sample : .empty)
    }

    func load() async {
        guard let source else { return }
        phase = .loading
        switch await source.chatRecords() {
        case .failed:
            phase = .failed
        case .loaded(let records, let days):
            retentionDays = days
            phase = records.isEmpty ? .empty : .list(records)
        }
    }

    func copy() -> Bool { source?.chatCopy() ?? false }

    /// Nil only after the server confirmed. Otherwise the reason, and the list is read again to show what is left.
    func clear() async -> CheinCopy? {
        guard let source else { return nil }
        switch await source.chatClear() {
        case .cleared:
            phase = .empty
            return nil
        case .failed(let zh, let en):
            await load()
            return CheinCopy(zh: zh, en: en)
        }
    }
}

/// A record in the sheet's row look. It shows everything, so it opens nothing and has no chevron.
struct L15SettingsChatRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let record: L15SettingsChatRecord

    private var lines: [String] {
        [record.ask, record.reply].compactMap { line in
            guard let text = line?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            return text
        }
    }

    var body: some View {
        // At accessibility sizes the symbol stands over the text, as in `AccountRow`.
        AccountRowLayout.line(typeSize, spacing: 12, alignment: .top).callAsFunction {
            Image(systemName: "sparkles")
                .font(.chein(.body, weight: .semibold))
                .cheinBarText()
                .foregroundStyle(Color.white)
                .frame(width: AccountMetrics.tile, height: AccountMetrics.tile)
                .background(CheinPaper.leadWell, in: RoundedRectangle(cornerRadius: AccountMetrics.tileRadius, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AccountMetrics.hair) {
                if let first = lines.first {
                    Text(verbatim: first)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(Array(lines.dropFirst().enumerated()), id: \.offset) { _, line in
                    Text(verbatim: line)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let time = record.time, !time.isEmpty {
                    Text(verbatim: time)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinPaper.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, AccountMetrics.tight)
        .padding(.horizontal, 18)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
    }
}
