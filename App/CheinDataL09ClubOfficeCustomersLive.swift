import CheinRoute
import Foundation
import L09ClubOffice

/// Live data for the native `club-customers` and `club-customer-detail` pages (lane L09ClubOffice, wave 2).
///
/// Same paths as the old 客户 screens (`ClubGovernanceReadView` `.customers` / `.customer` in
/// App/ClubGovernanceViews.swift, `ClubCustomerInlineEditor`):
/// - list: `clubGovernanceAccess.read(.customers)` with `filter` / `keyword` / `pageNum` / `pageSize`, parsed by
///   `ClubOpsCustomerListPresentation`;
/// - detail: `read(.customer)` parsed by `ClubOpsCustomerDetailPresentation`, call link via `ClubPhoneCall`;
/// - 标签与备注: the reviewed `saveCustomer` command (`ClubGovernanceFormDraft` → `clubGovernanceCoordinator`
///   prepare + confirm), exactly as the old inline editor sent it.
extension L09ClubOfficeLive: L09CustomersData {
    func l09Customers(clubID: Int, filter: String, keyword: String, pageNum: Int) async -> CheinLoad<L09LiveCustomerPage> {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID)
        let pageSize: Int = ClubOpsCustomerListPresentation.pageSize
        let options: [String: ClubGovernanceValue] = [
            "filter": .string(filter),
            "keyword": .string(keyword),
            "pageNum": .integer(pageNum),
            "pageSize": .integer(pageSize)
        ]
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.customers, scope: scope, options: options)
            let list: ClubOpsCustomerListPresentation = try ClubOpsCustomerListPresentation(value: snapshot.value)
            let rows: [L09LiveCustomer] = list.rows.map { (row: ClubOpsCustomerRow) -> L09LiveCustomer in Self.l09Customer(row) }
            let reached: Int = (pageNum - 1) * pageSize + list.rows.count
            let hasMore: Bool = list.rows.count >= pageSize && reached < list.total
            if pageNum == 1 && rows.isEmpty && list.total == 0 && list.monthNew == 0 && filter == "all" && keyword.isEmpty {
                return .empty
            }
            return .loaded(L09LiveCustomerPage(total: list.total, monthNew: list.monthNew, rows: rows, hasMore: hasMore))
        } catch {
            return Self.l09GovernanceFailure(error)
        }
    }

    func l09Customer(clubID: Int, memberID: Int) async -> CheinLoad<L09LiveCustomerDetail> {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, memberID: memberID)
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.customer, scope: scope)
            let detail: ClubOpsCustomerDetailPresentation = try ClubOpsCustomerDetailPresentation(value: snapshot.value, memberID: memberID)
            let records: [L09LiveCustomerRecord] = detail.records.map { (row: ClubOpsCustomerRecord) -> L09LiveCustomerRecord in
                L09LiveCustomerRecord(id: row.id, topicID: row.topicID, title: row.title, month: row.month, day: row.day,
                                      status: row.status.rawValue)
            }
            let call: URL? = ClubPhoneCall.url(phoneText: detail.phoneText, callable: detail.phoneCallable)
            return .loaded(L09LiveCustomerDetail(
                memberID: detail.memberID,
                displayName: detail.displayName,
                phoneText: detail.phoneText,
                callURL: call?.absoluteString,
                lastMonth: detail.lastInteraction?.month,
                lastDay: detail.lastInteraction?.day,
                remark: detail.remark,
                paidAmountText: detail.paidAmountText,
                arrivedCount: detail.arrivedCount,
                pendingCount: detail.pendingCount,
                refundedCount: detail.refundedCount,
                records: records,
                tags: detail.tags,
                canEdit: detail.canEdit,
                avatarURL: detail.avatar
            ))
        } catch let failure as ClubGovernanceFailure {
            // The old page's refusal copy: a server sentence for a business refusal, else the generic states.
            if case .rejected(let code, let message) = failure,
               let sentence = ClubCustomerDetailRefusal.sentence(code: code, message: message) {
                return .failed(message: sentence)
            }
            return Self.l09GovernanceFailure(failure)
        } catch {
            return Self.l09GovernanceFailure(error)
        }
    }

    func l09SaveCustomer(clubID: Int, memberID: Int, tags: [String], remark: String) async -> L09CustomerSaveResult {
        guard let session else { return .failed(message: "") }
        if ClubOpsCustomerTagRemarkDraft.issue(tags: tags, remark: remark) != nil { return .failed(message: "") }
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, memberID: memberID)
        var draft: ClubGovernanceFormDraft = ClubGovernanceFormDraft(operation: .saveCustomer, scope: scope)
        draft.text["tags"] = tags.joined(separator: ",")
        draft.text["remark"] = remark
        let coordinator: ClubGovernanceCoordinator = session.clubGovernanceCoordinator
        do {
            let command: ClubGovernanceCommand = try draft.command()
            let review: ClubGovernanceReview = try await coordinator.prepare(command)
            _ = try await coordinator.confirm(review)
            return .saved
        } catch let failure as ClubGovernanceFailure {
            switch failure {
            case .outcomeLocked, .unknown:
                return .unknown
            default:
                return .failed(message: failure.message ?? "")
            }
        } catch {
            return .failed(message: "")
        }
    }

    func l09CheckCustomer(clubID: Int, memberID: Int, tags: [String], remark: String) async -> L09CustomerCheck {
        guard let session else { return .unknown }
        var draft: ClubGovernanceFormDraft = ClubGovernanceFormDraft(operation: .saveCustomer, scope: ClubGovernanceScope(clubID: clubID, memberID: memberID))
        draft.text["tags"] = tags.joined(separator: ",")
        draft.text["remark"] = remark
        guard let command: ClubGovernanceCommand = try? draft.command() else { return .unknown }
        switch await session.clubGovernanceCoordinator.settleUnconfirmed(command) {
        case .applied: return .saved
        case .unknown: return .unknown
        default: return .notSaved
        }
    }

    // MARK: mapping

    private static func l09Customer(_ row: ClubOpsCustomerRow) -> L09LiveCustomer {
        switch row.meta {
        case .pending(let count, let topic):
            return L09LiveCustomer(id: row.id, displayName: row.displayName, hasRemark: row.hasRemark, pendingCount: count,
                                   pendingTopic: topic, verifiedCount: 0, lastVisit: nil, subText: row.subText, avatarURL: row.avatar)
        case .verified(let count, let monthDay):
            return L09LiveCustomer(id: row.id, displayName: row.displayName, hasRemark: row.hasRemark, pendingCount: 0,
                                   pendingTopic: nil, verifiedCount: count, lastVisit: monthDay, subText: row.subText, avatarURL: row.avatar)
        }
    }
}
