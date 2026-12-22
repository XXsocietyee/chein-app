#if DEBUG
import SwiftUI
import CheinDesign

struct StudioCompletionCard: Decodable, Equatable, Identifiable, Sendable {
    let cardId: UUID
    let stages: Int
    let partners: Int
    let decisions: Int
    let savedAt: Int64
    let shareVersion: UUID
    let shareExpiresAt: Int64?

    var id: UUID { cardId }
    var valid: Bool {
        (1...128).contains(stages) && (0...stages).contains(partners) &&
        (0...StudioStory.maximumForks).contains(decisions) && partners + decisions <= stages &&
        savedAt > 0 && (shareExpiresAt.map { $0 > savedAt } ?? true)
    }

    func sameRun(as other: Self) -> Bool {
        cardId == other.cardId && savedAt == other.savedAt && stages == other.stages &&
        partners == other.partners && decisions == other.decisions
    }

    func active(at now: Date) -> Bool {
        guard let expiry = shareExpiresAt else { return false }
        return Double(expiry) > now.timeIntervalSince1970 * 1_000
    }
}

struct StudioCompletionPage: Decodable, Sendable {
    let items: [StudioCompletionCard]
    let hasMore: Bool
    let removed: UUID?
    let token: String?

    func matches(_ route: StudioMemoryRoute, now: Date = .now) -> Bool {
        guard items.allSatisfy(\.valid), items.count <= 20, !hasMore || items.count == 20,
              Set(items.map(\.id)).count == items.count else { return false }
        if case .removeCard(let id) = route { return removed == id && items.isEmpty && token == nil }
        guard removed == nil else { return false }
        if case .shareCard(let id, let version) = route {
            guard items.count == 1, let card = items.first, card.id == id, card.shareVersion != version,
                  card.active(at: now), let expiry = card.shareExpiresAt,
                  Double(expiry) <= now.timeIntervalSince1970 * 1_000 + 86_400_000 + 60_000,
                  let token else { return false }
            return Self.canonicalToken(token)
        }
        guard token == nil else { return false }
        switch route {
        case .saveCard(_, let room, let consent):
            guard consent, room.finished, let recap = room.recap, recap.valid, items.count == 1,
                  let card = items.first else { return false }
            return card.stages == recap.stages && card.partners == recap.partners.count &&
                card.decisions == recap.decisions.count
        case .cards(let before, let exact):
            if let exact { return before == nil && items.count == 1 && items.first?.id == exact }
            return !items.contains { $0.id == before }
        case .revokeCard(let id, let version):
            guard items.count == 1, let card = items.first else { return false }
            return card.id == id && card.shareVersion != version && card.shareExpiresAt == nil
        default: return false
        }
    }

    private static func canonicalToken(_ token: String) -> Bool {
        guard token.utf8.count == 43 else { return false }
        let padded = token.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") + "="
        guard let bytes = Data(base64Encoded: padded), bytes.count == 32 else { return false }
        return bytes.base64EncodedString().dropLast().replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_") == token
    }

    // The request context contains a production-shaped route. Never use it as a sharing origin.
    static func previewEndpoint(host: String = E2ETestHostOverride.testHost,
                                enabled: Bool = E2ETestHostOverride.active && TestHostOnlyRouteAdmission.testHostActive) -> URL? {
        guard enabled, host == E2ETestHostOverride.testHost, let base = URL(string: host),
              base.scheme == "https", let name = base.host, !name.isEmpty,
              name != URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)?.host,
              host == "https://" + name else { return nil }
        return base.appendingPathComponent("api/studio/memory/preview")
    }

    func link(for original: StudioCompletionCard, verified: StudioCompletionCard,
              endpoint: URL, now: Date = .now) -> URL? {
        guard matches(.shareCard(original.id, expectedVersion: original.shareVersion), now: now),
              original.sameRun(as: verified), items.first == verified, let token,
              endpoint.absoluteString == E2ETestHostOverride.testHost + "/api/studio/memory/preview",
              var parts = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else { return nil }
        parts.fragment = token
        return parts.url
    }
}

@MainActor struct StudioCompletionSave: View {
    let api: StudioRemoteAPI
    let team: Int
    let room: StudioChannelState
    let current: () -> Bool
    @Environment(\.scenePhase) private var phase
    @State private var confirming = false
    @State private var attempt: UUID?
    @State private var verified = false
    @State private var failed = false

    private var active: Bool { phase == .active && api.current && current() }

    var body: some View {
        VStack(alignment: .leading) {
            if active {
                if verified {
                    Text("已回读确认。可在工作室的「TEST 我的通关凭证」查看。")
                } else {
                    Button("保存我的通关凭证") { confirming = true }
                        .disabled(attempt != nil)
                        .accessibilityIdentifier("studio.cards.save")
                    if attempt != nil { ProgressView() }
                    if failed { Text("未确认保存，可重试或在我的通关凭证中核对。") }
                }
            }
        }
        .confirmationDialog("确认保存到本人 TEST 账号？", isPresented: $confirming, titleVisibility: .visible) {
            Button("同意并保存") {
                guard active, attempt == nil else { return }
                failed = false
                attempt = UUID()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("本人参与作答后可保存本队完成场数、合作题数、分支次数和保存时间。仅本人可查，不会自动分享。")
        }
        .task(id: attempt) {
            guard let id = attempt, active else { return }
            do {
                let page = try await api.completionCards(.saveCard(team: team, room: room, consent: true))
                guard active, attempt == id, let saved = page.items.first else { return }
                let read = try await api.completionCards(.cards(cardId: saved.id))
                guard active, attempt == id else { return }
                verified = read.items.first == saved
                failed = !verified
            } catch {
                guard active, attempt == id else { return }
                failed = true
            }
            attempt = nil
        }
        .onChange(of: active) { _, value in if !value { reset() } }
        .onDisappear { reset() }
    }

    private func reset() {
        confirming = false
        attempt = nil
        verified = false
        failed = false
    }
}

@MainActor struct StudioCompletionCards: View {
    @ObservedObject var session: AppSession
    let api: StudioRemoteAPI

    private enum Operation { case share, revoke, remove }
    private struct Change {
        let card: StudioCompletionCard
        let operation: Operation
    }

    @Environment(\.scenePhase) private var phase
    @State private var cards: [StudioCompletionCard] = []
    @State private var more = false
    @State private var confirmation: Change?
    @State private var pending: UUID?
    @State private var notice: String?
    // Never persist the preview fragment. A refresh or any other operation drops it.
    @State private var preview: (card: StudioCompletionCard, url: URL)?

    private var active: Bool {
        phase == .active && session === api.session && api.current && (session.account?.id ?? 0) > 0
    }

    var body: some View {
        List {
            if active {
                Section("功能测试 · 待 UI 设计") {
                    Button("刷新我的凭证") { load() }
                    if pending != nil { ProgressView() }
                    if let notice { Text(verbatim: notice) }
                    if cards.isEmpty && notice == nil && pending == nil { Text("还没有保存的通关凭证。") }
                }
                ForEach(cards) { card in
                    Section {
                        Text("完成 \(card.stages) 场 · 合作题 \(card.partners) 场 · 分支 \(card.decisions) 次")
                        shareActions(card)
                        Button("删除凭证", role: .destructive) {
                            confirmation = Change(card: card, operation: .remove)
                        }
                    } header: {
                        Text(Date(timeIntervalSince1970: Double(card.savedAt) / 1_000), format: .dateTime)
                    }
                }
                if more, let id = cards.last?.id {
                    Button("加载更多凭证") { load(before: id) }
                }
            }
        }.cheinListSkin()
        .disabled(pending != nil)
        .privacySensitive()
        .navigationTitle("TEST 我的通关凭证")
        .confirmationDialog("确认操作", isPresented: Binding(
            get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }
        ), titleVisibility: .visible, presenting: confirmation) { change in
            switch change.operation {
            case .share: Button("确认生成分享链接") { apply(change) }
            case .revoke: Button("确认撤回", role: .destructive) { apply(change) }
            case .remove: Button("永久删除", role: .destructive) { apply(change) }
            }
            Button("取消", role: .cancel) {}
        } message: { change in
            switch change.operation {
            case .share:
                Text("链接有效 24 小时，任何获得链接的人都能查看三项数量并转发。生成新链接后旧链接立即失效。")
            case .revoke:
                Text("现有链接将失效，已被他人复制的内容无法收回。")
            case .remove:
                Text("删除后链接失效，本局凭证不能恢复或再次保存。")
            }
        }
        .onChange(of: active, initial: true) { _, value in
            clear()
            if value { load() }
        }
        .onDisappear { clear() }
    }

    @ViewBuilder private func shareActions(_ card: StudioCompletionCard) -> some View {
        if StudioCompletionPage.previewEndpoint() != nil {
            if let preview, preview.card == card, let end = card.shareExpiresAt {
                ShareLink("分享只读链接", item: preview.url)
                    .task(id: card.shareVersion) {
                        let seconds = max(0, Double(end) / 1_000 - Date.now.timeIntervalSince1970)
                        try? await Task.sleep(for: .seconds(seconds))
                        if !Task.isCancelled, self.preview?.card == card { self.preview = nil }
                    }
            }
            Button(card.active(at: .now) ? "更换分享链接" : "生成分享链接") {
                confirmation = Change(card: card, operation: .share)
            }
        }
        if let end = card.shareExpiresAt {
            let date = Date(timeIntervalSince1970: Double(end) / 1_000)
            Text("链接到期时间 \(date, format: .dateTime)")
            Button("撤回分享链接", role: .destructive) {
                confirmation = Change(card: card, operation: .revoke)
            }
        }
    }

    private func clear() {
        pending = nil
        confirmation = nil
        preview = nil
        notice = nil
        cards = []
        more = false
    }

    private func load(before: UUID? = nil) {
        guard active, pending == nil else { return }
        let id = UUID()
        pending = id
        preview = nil
        notice = nil
        Task {
            guard active, pending == id else { return }
            do {
                let page = try await api.completionCards(.cards(beforeCardId: before))
                guard active, pending == id else { return }
                let previous = before == nil ? [] : cards
                guard Set(previous.map(\.id)).isDisjoint(with: page.items.map(\.id)) else { throw APIError.malformedResponse }
                cards = previous + page.items
                more = page.hasMore
            } catch {
                guard active, pending == id else { return }
                if before == nil { clear() }
                notice = String(localized: "凭证读取失败，请刷新。")
            }
            pending = nil
        }
    }

    private func apply(_ change: Change) {
        let card = change.card
        guard active, pending == nil, cards.contains(card) else { return }
        let route: StudioMemoryRoute
        switch change.operation {
        case .remove: route = .removeCard(card.id)
        case .share:
            guard StudioCompletionPage.previewEndpoint() != nil else { return }
            route = .shareCard(card.id, expectedVersion: card.shareVersion)
        case .revoke: route = .revokeCard(card.id, expectedVersion: card.shareVersion)
        }
        let id = UUID()
        pending = id
        preview = nil
        notice = nil
        Task {
            guard active, pending == id else { return }
            do {
                let receipt = try await api.completionCards(route)
                guard active, pending == id else { return }
                if change.operation == .remove {
                    do {
                        _ = try await api.completionCards(.cards(cardId: card.id))
                        throw APIError.malformedResponse
                    } catch APIError.businessCode(404) {
                        // Only an authenticated missing-card response confirms removal.
                    }
                    guard active, pending == id else { return }
                    cards.removeAll { $0.id == card.id }
                    notice = String(localized: "已确认删除凭证。")
                } else {
                    let page = try await api.completionCards(.cards(cardId: card.id))
                    guard active, pending == id else { return }
                    guard let verified = page.items.first, receipt.items.first == verified, card.sameRun(as: verified),
                          let index = cards.firstIndex(of: card) else { throw APIError.malformedResponse }
                    cards[index] = verified
                    if change.operation == .share {
                        guard let endpoint = StudioCompletionPage.previewEndpoint(),
                              let url = receipt.link(for: card, verified: verified, endpoint: endpoint) else {
                            throw APIError.malformedResponse
                        }
                        preview = (verified, url)
                    } else {
                        notice = String(localized: "已确认撤回分享链接。")
                    }
                }
            } catch {
                guard active, pending == id else { return }
                clear()
                notice = String(localized: "操作结果未确认，请刷新后核对链接或凭证状态。")
            }
            pending = nil
        }
    }
}
#endif
