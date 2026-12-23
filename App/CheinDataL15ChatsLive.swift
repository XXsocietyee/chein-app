import Foundation
import L15Account

/// 设置 › AI 对话记录 on live data: the same reader, export text and deletion as `NPCChatDataReadSettingsEntry`.
/// It does not follow `PlayerLaunch.aiFeaturesEnabled`: people can have records from the mini-program.
@MainActor final class L15SettingsChatsLive: L15SettingsChatSource {
    private weak var session: AppSession?
    /// The records stay in this coordinator's memory and go with the sheet.
    private var coordinator: NPCChatDataCoordinator?
    /// False when this account has no permission to read, so nothing was sent.
    private var mayRead = false

    init(session: AppSession) {
        self.session = session
    }

    func chatRecords() async -> L15SettingsChatRead {
        coordinator?.invalidate()
        coordinator = nil
        guard let session, session.isSignedIn else { return .failed }
        let reader = session.makeNPCChatDataReadCoordinator()
        coordinator = reader
        reader.appear(active: true)
        mayRead = reader.canLoad
        await reader.load()
        guard coordinator === reader, let data = reader.data else { return .failed }
        Self.save(!data.records.isEmpty, session)
        let records: [L15SettingsChatRecord] = data.records.reversed().map { record in
            L15SettingsChatRecord(id: record.id, ask: record.userMessage, reply: record.npcReply, time: record.sourceTime)
        }
        return .loaded(records, retentionDays: data.retentionDays)
    }

    /// The export address has no page or limit, so this reads the export; only yes or no is kept, the texts go at once.
    func answer() async -> L15SettingsChatAnswer {
        let read = await chatRecords()
        coordinator?.invalidate()
        coordinator = nil
        switch read {
        case .loaded(let records, _): return records.isEmpty ? .noRecords : .records
        case .failed: return mayRead ? .failed : .unavailable
        }
    }

    static func last(_ session: AppSession) -> Bool? {
        guard let account = session.account, let namespace = session.storageScope?.service else { return nil }
        return NPCChatRecordsAnswer(defaults: .standard).last(namespace: namespace, accountID: account.id)
    }

    /// Removed at sign-out and account deletion (`DeletedAccountLocalData.clearCaches`).
    private static func save(_ hasRecords: Bool, _ session: AppSession) {
        guard let account = session.account, let namespace = session.storageScope?.service else { return }
        NPCChatRecordsAnswer(defaults: .standard).save(hasRecords, namespace: namespace, accountID: account.id)
    }

    func chatCopy() -> Bool {
        guard let data = coordinator?.data else { return false }
        let transcript = NPCChatDataExportFormatter.formatTranscript(from: data)
        guard !transcript.isEmpty else { return false }
        LocalPasteboard.copy(transcript)
        return true
    }

    func chatClear() async -> L15SettingsChatClear {
        guard let reader = coordinator, reader.canRequestDeletion else { return Self.failure("unavailable") }
        reader.requestDeletion()
        await reader.confirmDeletion()
        switch reader.deletion {
        case .deleted:
            if let session { Self.save(false, session) }
            return .cleared
        case .unknown: return Self.failure("failed")
        case .failed(let failure): return Self.failure(failure.rawValue)
        // The account or the approval changed while the request was out: the result was dropped.
        case .idle, .confirming, .deleting: return Self.failure("staleSession")
        }
    }

    private static func failure(_ name: String) -> L15SettingsChatClear {
        let key = String.LocalizationValue("npcLogDelete.failure." + name)
        return .failed(zh: MemberPopupCopy.table(key, table: "NPCChatLogDeletion", locale: Locale(identifier: "zh-Hans")),
                       en: MemberPopupCopy.table(key, table: "NPCChatLogDeletion", locale: Locale(identifier: "en")))
    }
}
