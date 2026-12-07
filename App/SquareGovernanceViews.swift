import SwiftUI

@MainActor struct SquareGovernanceContext {
    let coordinator: SquareGovernanceCoordinator
    let access: any SquareGovernanceAccess
    let communityPostRead: Bool
    let openPost: (Int) -> Void
    let openDrafts: () -> Void
    let signIn: () -> Void
}
/// Normal Square/profile host embeds this entry in its existing NavigationStack.
/// The player opens the same sheet the settings page mounts: 帖文处置与申诉.
@MainActor struct SquareGovernanceEntryView: View {
    let context: SquareGovernanceContext
    var body: some View {
        NavigationLink { SquareGovernanceView(context: context) } label: {
            Label("mpd.postGov.title", systemImage: "checkmark.shield")
        }.accessibilityIdentifier("square.gov.entry")
    }
}
@MainActor struct SquareGovernanceView: View {
    let context: SquareGovernanceContext
    @Environment(\.locale) private var locale
    @State private var snapshot: SquareGovernanceSnapshot?
    @State private var phase: Phase = .loading
    @State private var editingID: Int?
    @State private var reason = ""
    @State private var submitting = false
    @State private var notice: Banner?
    @State private var toast: LocalizedStringKey?
    @State private var pageError = false
    @State private var loadingMore = false
    @State private var enforcementPages = 1
    @State private var generation = UUID()
    private static let reasonMax = 500

    /// MP `post-governance` `state`. Signed-out wins before a load flash.
    private enum Phase: Equatable { case loading, signedOut, failed, ready }
    /// Catalog line, or a live sentence that has no catalog key.
    private enum Banner: Equatable { case key(String), text(String) }

    private var phaseShown: Phase { context.access.identity == nil ? .signedOut : phase }

    var body: some View {
        List {
            Text("mpd.postGov.intro")
            switch phaseShown {
            case .loading:
                Text(verbatim: locale.pick("正在加载…", "Loading…"))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("square.gov.loading")
            case .signedOut:
                Text("mpd.postGov.signedOut").accessibilityIdentifier("square.gov.signedOut")
                Button("mp.common.signIn", action: context.signIn).accessibilityIdentifier("square.gov.signIn")
            case .failed:
                // Title and sub are the same sentence when the read has no separate server line.
                inlineError("mpd.postGov.loadFailed", sub: "mpd.postGov.loadFailed", retry: true)
                    .accessibilityIdentifier("square.gov.message")
            case .ready:
                let rows = PostGovernanceRow.rows(snapshot?.enforcements ?? [])
                if rows.isEmpty {
                    Text("mpd.postGov.empty").accessibilityIdentifier("square.gov.empty")
                } else {
                    ForEach(rows) { row in rowView(row) }
                    if loadingMore || (snapshot?.enforcements.count ?? 0) >= enforcementPages * 30 {
                        Button { loadMore() } label: {
                            Text(LocalizedStringKey(loadingMore ? "mpd.common.loading" : "mpd.postGov.more"))
                                .frame(maxWidth: .infinity)
                        }
                        .disabled(loadingMore)
                        .accessibilityIdentifier("square.gov.more")
                    }
                }
                if pageError {
                    inlineError("mpd.postGov.refreshFailed", sub: "mpd.postGov.refreshFailed", retry: false)
                }
            }
        }
        .listStyle(.insetGrouped)
        .cyPageTitle("mpd.postGov.title")
        .refreshable { await reload() }
        .task { await reload() }
        .onChange(of: context.access.identity) { _, _ in
            generation = UUID(); snapshot = nil; editingID = nil; reason = ""; notice = nil; pageError = false
            enforcementPages = 1; loadingMore = false; submitting = false
            phase = context.access.identity == nil ? .signedOut : .loading
            Task { await reload() }
        }
        .onDisappear { generation = UUID(); editingID = nil; reason = ""; notice = nil; submitting = false }
        .cyToast(message: $toast, tone: .success)
        .cyDomainScreen(.player)
    }

    @ViewBuilder private func inlineError(_ title: LocalizedStringKey, sub: LocalizedStringKey, retry: Bool) -> some View {
        VStack(alignment: .leading) {
            Text(title)
            Text(sub)
            if retry {
                Button("mpd.common.retry") { Task { await reload() } }.accessibilityIdentifier("square.gov.retry")
            }
        }
    }

    @ViewBuilder private func banner(_ banner: Banner) -> some View {
        switch banner {
        case .key(let key): Text(LocalizedStringKey(key))
        case .text(let value): Text(verbatim: value)
        }
    }

    @ViewBuilder private func rowView(_ row: PostGovernanceRow) -> some View {
        VStack(alignment: .leading) {
            HStack(alignment: .firstTextBaseline) {
                Text(LocalizedStringKey("mpd.postGov.type." + row.typeKey))
                Spacer(minLength: 8)
                Text(LocalizedStringKey("mpd.postGov.state." + row.state.rawValue))
            }
            metaLine(row)
            if row.state != .expired && row.state != .unknown {
                Text(LocalizedStringKey("mpd.postGov.note." + row.state.rawValue))
            }
            if !row.decisionReason.isEmpty {
                Text("mpd.postGov.decision \(row.decisionReason)")
            }
            if pendingUnknown(row) {
                Text("mpd.postGov.unknown")
            }
            if row.canAppeal { appealArea(row) }
        }
    }

    private func metaLine(_ row: PostGovernanceRow) -> Text {
        var line = Text(LocalizedStringKey(row.isPost ? "mpd.postGov.target.post" : "mpd.postGov.target.account"))
        if !row.created.isEmpty { line = line + Text(verbatim: " · " + row.created) }
        if !row.ends.isEmpty { line = line + Text(verbatim: " · ") + Text("mpd.postGov.until \(row.ends)") }
        return line
    }

    private func pendingUnknown(_ row: PostGovernanceRow) -> Bool {
        guard row.canAppeal, let snapshot else { return false }
        return context.coordinator.dispatched(.appeal(enforcementID: row.id, reason: ""), snapshot: snapshot)
    }

    @ViewBuilder private func appealArea(_ row: PostGovernanceRow) -> some View {
        if editingID != row.id {
            Button("mpd.postGov.appeal") {
                reason = ""; notice = nil; editingID = row.id
            }
            .disabled(submitting)
            .accessibilityIdentifier("square.gov.appeal.\(row.id)")
        } else {
            VStack(alignment: .leading) {
                TextField("mpd.postGov.reasonPlaceholder", text: $reason, axis: .vertical)
                    .lineLimit(3...6)
                    .disabled(submitting)
                    .onChange(of: reason) { _, value in
                        notice = nil
                        if value.count > Self.reasonMax { reason = String(value.prefix(Self.reasonMax)) }
                    }
                    .accessibilityIdentifier("square.gov.reason")
                if let notice { banner(notice) }
                Text(verbatim: "\(reason.count)/\(Self.reasonMax)")
                    .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    .accessibilityLabel(Text("a11y.value.characters \(Int(reason.count)) \(Int(Self.reasonMax))"))
                HStack {
                    Button("action.cancel") {
                        guard !submitting else { return }
                        editingID = nil; reason = ""; notice = nil
                    }
                    Button { Task { await submit(row.id) } } label: {
                        Text(LocalizedStringKey(submitting ? "mpd.postGov.submitting" : "mpd.postGov.submit"))
                    }
                    .disabled(submitting)
                }
            }
        }
    }

    private func loadMore() {
        guard !loadingMore, let snapshot, snapshot.enforcements.count >= enforcementPages * 30 else { return }
        enforcementPages += 1
        Task { await reload(more: true) }
    }

    private func reload(more: Bool = false) async {
        generation = UUID()
        let ticket = generation
        guard context.access.identity != nil else {
            phase = .signedOut; snapshot = nil; pageError = false; loadingMore = false; enforcementPages = 1
            return
        }
        if more { loadingMore = true }
        else if snapshot == nil { phase = .loading; pageError = false }
        else { pageError = false }
        do {
            let value = try await context.coordinator.load(access: context.access, enforcementPages: enforcementPages, notificationPages: 1)
            guard ticket == generation else { return }
            snapshot = value; phase = .ready; pageError = false; loadingMore = false
        } catch SquareGovernanceFailure.signedOut {
            guard ticket == generation else { return }
            snapshot = nil; phase = .signedOut; pageError = false; loadingMore = false; enforcementPages = 1
        } catch {
            guard ticket == generation else { return }
            loadingMore = false
            if more, snapshot != nil {
                enforcementPages = max(1, enforcementPages - 1)
                pageError = true; phase = .ready
            } else {
                snapshot = nil; phase = .failed; pageError = false; enforcementPages = 1
            }
        }
    }

    private func submit(_ enforcementID: Int) async {
        let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { notice = .key("mpd.postGov.reasonRequired"); return }
        guard context.access.identity != nil else { notice = .key("mpd.postGov.signInFirst"); return }
        guard let snapshot, !submitting else { return }
        let action = SquareGovernanceAction.appeal(enforcementID: enforcementID, reason: text)
        submitting = true; notice = nil
        defer { submitting = false }
        do {
            let review = try context.coordinator.prepare(action, snapshot: snapshot, access: context.access)
            _ = try await context.coordinator.confirm(review, access: context.access)
            editingID = nil; reason = ""; notice = nil
            toast = "mpd.postGov.submitted"
            await reload()
        } catch SquareGovernanceFailure.signedOut {
            notice = .key("mpd.postGov.signInFirst")
        } catch SquareGovernanceFailure.unknown, SquareGovernanceFailure.outcomeLocked {
            notice = .key("mpd.postGov.confirming")
            await reload()
            let rows = PostGovernanceRow.rows(self.snapshot?.enforcements ?? [])
            if let row = rows.first(where: { $0.id == enforcementID }), !row.canAppeal {
                editingID = nil; reason = ""; notice = nil
            } else if self.snapshot != nil, phase == .ready {
                notice = .text(locale.pick("没有查到这条申诉，可以再次提交（不会重复提交）", "This appeal wasn't found. You can submit again (it will not be duplicated)."))
            } else {
                notice = .key("mpd.postGov.unconfirmed")
            }
        } catch SquareGovernanceFailure.appealRefused(let message) {
            notice = refusalLine(message)
        } catch {
            notice = .text(locale.pick("申诉未提交", "Appeal not submitted"))
        }
    }

    /// MP `requestError`: the server sentence when it is safe to show. English keeps the fixed fallback.
    private func refusalLine(_ message: String?) -> Banner {
        if let message, !message.isEmpty, AppLanguage.interfaceIsChinese(locale) { return .text(message) }
        return .text(locale.pick("申诉未提交", "Appeal not submitted"))
    }
}
