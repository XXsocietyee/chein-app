import SwiftUI

/// MKT-7-1 / flows-g1 `free-explore?requestId=`: MP `loadEntry` reads
/// `GET /api/free-explore/bundle/order/receipt?requestId=` after a purchase. When the reply echoes the same
/// `requestId` with `receipt == "FOUND"`, the page switches to that order's bundle detail (its `registrationId`).
/// Any other `receipt` is 购买结果确认中，请稍后刷新. A mismatched id is 购买结果暂时读不到，请刷新.
/// A failed read shows the server sentence, or 加载失败，请稍后重试 when that sentence is missing.
/// The app's order detail already hosts the bundle read, so a found receipt lands there (no second renderer).
@MainActor struct FreeExploreReceiptResolveScreen: View {
    let requestID: String
    @ObservedObject var session: AppSession
    var onSignIn: () -> Void = {}

    /// `unreadable` is a mismatched receipt. `failed` is a read that did not succeed: the server sentence, or
    /// 加载失败，请稍后重试 when the reply has none (`loadEntry` `res.msg || '加载失败，请稍后重试'`).
    private enum Phase: Equatable { case loading, signedOut, pending, unreadable, failed(String?), found(Int) }
    @State private var phase: Phase = .loading
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    /// MP `index.js:29`: `/^[A-Za-z0-9_-]{1,64}$/`; anything else is a missing parameter.
    static func isValid(_ id: String) -> Bool {
        (1...64).contains(id.utf8.count) && id.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 95 || $0 == 45
        }
    }

    var body: some View {
        Group {
            // MP `onLoad`: a request id outside `/^[A-Za-z0-9_-]{1,64}$/` is not a receipt. With no other id the
            // page is `cy-empty` kind `missing-param` (链接已失效) and 返回.
            if !Self.isValid(requestID) { missingParameter }
            else { content }
        }
        .task(id: reloadKey) { await load() }
    }

    private var reloadKey: String {
        guard let context = session.currentRuntimeDependencyContext else { return "signedOut" }
        return "\(context.session.accountID)|\(context.session.epoch)|\(requestID)"
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .found(let registrationID):
            // MKT-7-1: the session-owned detail carries `freeExploreBundleReadProvider`, so 自由探索权益 shows.
            SessionOwnedOrderDetailView(session: session, id: registrationID)
        case .loading:
            CYLoadingStateView(rows: 3)
                .cyPageTitle("bundle.receipt.title")
                .accessibilityIdentifier("freeBundle.receipt.loading")
        case .signedOut:
            CYStateLayout(kind: .generic, title: Text("freeBundle.catalog.signIn"),
                          primary: (title: "mp.common.signIn", action: onSignIn),
                          primaryIdentifier: "freeBundle.receipt.signIn")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .cyPageTitle("bundle.receipt.title")
        case .pending:
            // Notice, not a failure: 购买结果确认中，请稍后刷新, then 刷新.
            CYEmptyState(systemImage: "clock", "freeBundle.receipt.pending",
                         messageIdentifier: "freeBundle.receipt.pending",
                         actionTitle: "刷新", actionIdentifier: "freeBundle.receipt.reload",
                         action: reload)
                .cyPageTitle("bundle.receipt.title")
        case .unreadable:
            receiptFailure("freeBundle.receipt.unreadable")
        case .failed(let message):
            if let message = FreeExploreServerReason.text(message, locale: locale) {
                CYEmptyState(systemImage: "exclamationmark.triangle", "freeBundle.catalog.loadFailed", detailVerbatim: message,
                             messageIdentifier: "freeBundle.receipt.failed",
                             actionTitle: "刷新", actionIdentifier: "freeBundle.receipt.reload",
                             kind: .failure, action: reload)
                    .cyPageTitle("bundle.receipt.title")
                    .accessibilityIdentifier("freeBundle.receipt.failed")
            } else {
                receiptFailure("freeBundle.catalog.loadFailed")
            }
        }
    }

    /// `cy-empty` kind `missing-param`: title 链接已失效, CTA 返回. No receipt request.
    private var missingParameter: some View {
        CYEmptyState(systemImage: "info.circle", "mp.common.linkExpired",
                     messageIdentifier: "freeBundle.receipt.missing",
                     actionTitle: "action.back", actionIdentifier: "freeBundle.receipt.missing.back",
                     action: { dismiss() })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cyPageTitle("bundle.receipt.title")
    }

    private func receiptFailure(_ title: LocalizedStringKey) -> some View {
        CYEmptyState(systemImage: "exclamationmark.triangle", title,
                     messageIdentifier: "freeBundle.receipt.failed",
                     actionTitle: "刷新", actionIdentifier: "freeBundle.receipt.reload",
                     kind: .failure, action: reload)
            .cyPageTitle("bundle.receipt.title")
            .accessibilityIdentifier("freeBundle.receipt.failed")
    }

    private func reload() { Task { await load() } }

    /// The reply shape the MP checks before trusting a receipt. Returns nil for 确认中, throws for unreadable.
    static func registrationID(from data: PlayWireValue, requestID: String) -> Int?? {
        guard data["requestId"].text == requestID else { return .none }
        guard data["receipt"].text == "FOUND" else { return .some(nil) }
        guard let id = data["order"]["registrationId"].tolerantInteger, id > 0 else { return .none }
        return .some(id)
    }

    private func load() async {
        guard Self.isValid(requestID) else { return }
        guard let context = session.currentRuntimeDependencyContext else { phase = .signedOut; return }
        phase = .loading
        let epoch = context.session.epoch, account = context.session.accountID
        let owner = session
        let service = MemberGapService(baseURL: context.baseURL, token: { [weak owner] in
            guard let now = owner?.currentRuntimeDependencyContext, now.session.epoch == epoch,
                  now.session.accountID == account else { return nil }
            return now.session.token
        }, transport: session.runtimeHTTPTransport)
        let reply = await service.fetchFreeExploreReceipt(requestID: requestID)
        guard !Task.isCancelled, let now = session.currentRuntimeDependencyContext,
              now.session.epoch == epoch, now.session.accountID == account else {
            if session.currentRuntimeDependencyContext == nil { phase = .signedOut }
            return
        }
        switch reply {
        case .ok(let data, _):
            switch Self.registrationID(from: data, requestID: requestID) {
            case .some(.some(let id)): phase = .found(id)
            case .some(.none): phase = .pending
            case .none: phase = .unreadable
            }
        case .unauthorized: phase = .signedOut
        // `loadEntry`: `res.msg || '加载失败，请稍后重试'`. A mismatched `requestId` or missing
        // `registrationId` is the separate sentence 购买结果暂时读不到，请刷新.
        case .refused(_, let message): phase = .failed(PlayerGapReply.sentence(message))
        case .retryable(let message): phase = .failed(PlayerGapReply.sentence(message))
        case .unknown: phase = .failed(nil)
        }
    }
}
