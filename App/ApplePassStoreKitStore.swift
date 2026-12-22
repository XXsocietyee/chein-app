import Foundation
import StoreKit
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The StoreKit 2 side of the platform pass (`ApplePassStore`). It decides nothing: which purchase may start, what is
/// sent and when a transaction is finished are rules of `ApplePassDesk`.
///
/// It only finishes transactions the desk names, and the desk only names pass products, so the creator-goods listener
/// (`WorkshopStoreKitLauncher`) and this one never finish each other's transactions.
@MainActor final class ApplePassStoreKitStore: ApplePassStore {
    private var catalog: [String: Product] = [:]
    /// Verified transactions seen so far, so `finish` can reach the StoreKit value by id.
    private var seen: [UInt64: StoreKit.Transaction] = [:]

    func storefront() async -> String? {
        await Storefront.current?.countryCode
    }

    func products(_ ids: [String]) async throws -> [ApplePassStoreProduct] {
        let found = try await Product.products(for: ids)
        var result: [ApplePassStoreProduct] = []
        for product in found where product.type == .nonRenewable {
            catalog[product.id] = product
            result.append(ApplePassStoreProduct(id: product.id, priceText: product.displayPrice))
        }
        return result
    }

    func purchase(productID: String, accountCode: UUID) async throws -> ApplePassPurchaseResult {
        guard AppStore.canMakePayments, let product = catalog[productID] else { throw StoreKitError.notAvailableInStorefront }
        let result = try await product.purchase(options: [.appAccountToken(accountCode)])
        switch result {
        case .success(let verification):
            guard let transaction = remember(verification) else { return .unverified }
            return .paid(transaction)
        case .pending:
            return .waitingForApproval
        case .userCancelled:
            return .cancelled
        @unknown default:
            // Unknown means unknown: wait for `Transaction.updates` instead of offering the purchase again.
            return .waitingForApproval
        }
    }

    func updates() -> AsyncStream<ApplePassTransaction> {
        AsyncStream { continuation in
            let task = Task { @MainActor [weak self] in
                for await result in StoreKit.Transaction.updates {
                    guard !Task.isCancelled, let self else { break }
                    if let transaction = self.remember(result) { continuation.yield(transaction) }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func unfinished() async -> [ApplePassTransaction] {
        var result: [ApplePassTransaction] = []
        for await verification in StoreKit.Transaction.unfinished {
            if let transaction = remember(verification) { result.append(transaction) }
        }
        return result
    }

    /// Non-renewing passes stay in `currentEntitlements` after they are finished, the latest one per product.
    func owned() async -> [ApplePassTransaction] {
        var result: [ApplePassTransaction] = []
        for await verification in StoreKit.Transaction.currentEntitlements {
            if let transaction = remember(verification) { result.append(transaction) }
        }
        return result
    }

    func finish(_ id: UInt64) async {
        guard let transaction = seen[id] else { return }
        await transaction.finish()
        seen[id] = nil
    }

    func sync() async throws -> Bool {
        do {
            try await AppStore.sync()
            return true
        } catch StoreKitError.userCancelled {
            return false
        }
    }

    func requestRefund(_ id: UInt64) async throws -> Bool {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) else { return false }
        let status = try await StoreKit.Transaction.beginRefundRequest(for: id, in: scene)
        return status == .success
    }

    /// Only transactions with a valid Apple signature leave this file. The server checks the signature again.
    private func remember(_ result: VerificationResult<StoreKit.Transaction>) -> ApplePassTransaction? {
        guard case .verified(let transaction) = result else { return nil }
        seen[transaction.id] = transaction
        return ApplePassTransaction(id: transaction.id, productID: transaction.productID,
                                    accountCode: transaction.appAccountToken, signed: result.jwsRepresentation)
    }
}
