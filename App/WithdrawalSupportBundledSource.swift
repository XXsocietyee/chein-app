import Foundation

/// Owner decisions #5 / #23 / #41. 提现 shows the organiser's or merchant's WeChat, never the platform support id.
/// The bundled `QuestifyWithdrawSupportWeChatID` is kept only so older builds can still parse the Info.plist key.
/// This reader does not use it. No request moves money.
enum WithdrawalSupportBundledSource {
    static let infoKey = "QuestifyWithdrawSupportWeChatID"
    static let revision = "counterpart-wechat-2026-12-19"
    static let approvalID = "counterpart-withdraw-wechat"
    static let lifetime: TimeInterval = 86_400

    static func weChatID(_ raw: Any?) -> String? {
        guard let text = (raw as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty,
              !text.contains("$("), (try? WithdrawalSupportContact(weChatID: text)) != nil else { return nil }
        return text
    }

    /// Platform support is never the withdraw contact.
    static var bundledWeChatID: String? { nil }

    static func approval(reviewed: Bool, market: RegionalMarket?, weChatID: String?) -> WithdrawalSupportApproval? {
        guard reviewed, let market, weChatID != nil else { return nil }
        return WithdrawalSupportApproval(id: approvalID, market: market)
    }

    static func configuration(namespace: String?, market: RegionalMarket?, weChatID: String?, now: Date) -> WithdrawalSupportConfiguration? {
        guard let namespace, let market, let weChatID, let contact = try? WithdrawalSupportContact(weChatID: weChatID) else { return nil }
        return try? WithdrawalSupportConfiguration(namespace: namespace, market: market, revision: revision,
                                                   expiresAt: now.addingTimeInterval(lifetime), contact: contact)
    }
}

@MainActor extension AppSession {
    /// Counterpart WeChat only. A missing counterpart leaves the contact unconfigured, and the entry stays closed.
    func makeBundledWithdrawalSupportReader() -> WithdrawalSupportReader {
        let market = regionalConfiguration?.market
        let reviewed = composition.reviewed != nil
        let namespace = storageScope?.service
        return makeWithdrawalSupportReader(source: { [weak self] in
            let id = try await self?.counterpartWithdrawWeChatID()
            return WithdrawalSupportBundledSource.configuration(namespace: namespace, market: market, weChatID: id, now: Date())
        }, approval: {
            guard reviewed, let market else { return nil }
            return WithdrawalSupportApproval(id: WithdrawalSupportBundledSource.approvalID, market: market)
        })
    }
}

