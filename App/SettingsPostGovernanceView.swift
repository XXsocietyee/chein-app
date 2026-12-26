import SwiftUI

/// Settings 「帖文处置与申诉」 (mini-program `pages/shezhi/components/post-governance`): my own post and
/// account dispositions with a plain-text appeal. Data and writes go through the existing
/// `SquareGovernanceCoordinator` (GET /api/v1/community/me/enforcements, POST /api/v1/community/appeals);
/// its capability gates stay as they are. No coordinator (no regional configuration) ⇒ entry hidden.
@MainActor struct SettingsPostGovernanceEntry: View {
    @ObservedObject var session: AppSession
    @State private var presented = false
    var body: some View {
        if let coordinator = session.squareGovernance() {
            SettingsEntrySection {
                Button { presented = true } label: {
                    Label { Text("mpd.postGov.title") } icon: { AccountPublishMPGlyph(MPAsset.FeatureIcon.iconLcShieldAlert) }
                }
                .accessibilityIdentifier("settings-post-governance")
            }
            .cySheet(isPresented: $presented) {
                SettingsPostGovernanceSheet(coordinator: coordinator, access: session.squareGovernanceAccess())
                    .cySheet(detents: [.medium, .large])
            }
        }
    }
}

/// One disposition as the mini-program `enforcementRows` shows it.
struct PostGovernanceRow: Identifiable, Equatable {
    enum State: String { case reversed, upheld, appealing, active, expired, unknown }
    let id: Int
    let typeKey: String
    let isPost: Bool
    let created: String
    let ends: String
    let state: State
    let decisionReason: String
    let canAppeal: Bool

    private static let knownTypes: Set<String> = ["LABEL", "DOWNRANK", "SEARCH_EXCLUDE", "INTERACTION_LIMIT", "HIDE_PENDING_REVIEW", "REMOVE",
        "WARNING", "POST_RATE_LIMIT", "COMMENT_TIMEOUT", "READ_ONLY", "TEMP_SUSPEND", "PERMANENT_BAN"]

    /// `stateOf(status, appealStatus)`.
    static func state(status: String, appealStatus: String) -> State {
        if status == "REVERSED" || appealStatus == "REVERSED" { return .reversed }
        if appealStatus == "UPHELD" { return .upheld }
        if appealStatus == "SUBMITTED" || appealStatus == "REVIEWING" { return .appealing }
        if status == "ACTIVE" { return .active }
        if status == "EXPIRED" { return .expired }
        return .unknown
    }
    /// `timeText`: ISO strings cut to minutes, epoch millis formatted; anything else empty.
    static func time(_ value: SquareGovernanceJSON, locale: Locale) -> String {
        if let text = value.string { return LocaleDisplay.civil(String(text.prefix(16)).replacingOccurrences(of: "T", with: " "), locale: locale) }
        if let millis = value.int, millis > 0 {
            // i18n r1: Chinese keeps `yyyy-MM-dd HH:mm`; English reads `Nov 27, 2026, 3:05 PM`.
            return LocaleDisplay.dayTime(Date(timeIntervalSince1970: Double(millis) / 1000), locale: locale)
        }
        return ""
    }
    /// Newest first; rows keep the latest appeal per enforcement (mini-program dedupe by `appeal_id`).
    /// The times are written for `locale`: the language chosen in the app, not the phone's.
    static func rows(_ enforcements: [SquareEnforcement], locale: Locale = cheinLiveLocale) -> [PostGovernanceRow] {
        var byID: [Int: (SquareEnforcement, Int?)] = [:]
        for record in enforcements where record.id > 0 {
            let appealID = record.raw["appeal_id"].int.flatMap { $0 > 0 ? $0 : nil }
            if let previous = byID[record.id], appealID == nil || (previous.1 ?? 0) > (appealID ?? 0) { continue }
            byID[record.id] = (record, appealID)
        }
        return byID.values.sorted { $0.0.id > $1.0.id }.map { record, appealID in
            let status = record.status.uppercased()
            let appeal = appealID == nil ? "" : (record.appealStatus ?? "").uppercased()
            let state = state(status: status, appealStatus: appeal)
            let type = record.type.uppercased()
            let reason = (record.raw["decision_reason"].string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return .init(id: record.id, typeKey: knownTypes.contains(type) ? type : "OTHER",
                         isPost: (record.raw["post_id"].int ?? 0) > 0,
                         created: time(record.raw["create_time"], locale: locale), ends: time(record.raw["ends_at"], locale: locale),
                         state: state,
                         decisionReason: state == .upheld || state == .reversed ? reason : "",
                         canAppeal: status == "ACTIVE" && appeal.isEmpty)
        }
    }
}

@MainActor struct SettingsPostGovernanceSheet: View {
    let coordinator: SquareGovernanceCoordinator
    let access: any SquareGovernanceAccess
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var phase: Phase = .loading
    @State private var snapshot: SquareGovernanceSnapshot?
    @State private var pages = 1
    @State private var loadingMore = false
    @State private var editingID: Int?
    @State private var reason = ""
    @State private var submitting = false
    @State private var notice: LocalizedStringKey?
    @State private var toastMessage: LocalizedStringKey?
    @State private var generation = UUID()
    private static let reasonMax = 500

    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn

    /// MP global 登录 from a sheet: close this sheet first, then open the root sign-in once the dismissal finished
    /// (same hand-off as `ParticipantFormView.signInFromSheet`).
    private func signInFromSheet() {
        let signIn = rootSignIn
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            signIn()
        }
    }

    /// MP `done(requestError(res, '申诉未提交'))`: the server's own refusal sentence when it is safe to show.
    /// Server text is Chinese, so English keeps the fixed copy instead of mixing languages.
    static func refusalNotice(_ message: String?, locale: Locale) -> LocalizedStringKey {
        guard let message, locale.language.languageCode?.identifier == "zh" else { return "mpd.postGov.submitFailed" }
        return "\(message)"
    }

    enum Phase: Equatable { case loading, signedOut, failed, ready }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    content
                } header: {
                    Text("mpd.postGov.intro").textCase(nil)
                }
                .listRowBackground(CYDS.Tone.card)
                if let notice {
                    Section {
                        Label { Text(notice) } icon: { Image(systemName: "exclamationmark.triangle") }
                            .foregroundStyle(CYDS.Tone.warning)
                            .accessibilityIdentifier("settings.postGov.notice")
                    }
                    .listRowBackground(CYDS.Tone.card)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle(Text("mpd.postGov.title"))
            .navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .toolbar { ToolbarItem(placement: .confirmationAction) { CYTextPill("action.done") { dismiss() } } }
            .refreshable { await reload() }
        }
        .themeDomain(.player)
        .task { await reload() }
        .onChange(of: notice) { _, next in
            if let next { toastMessage = next }
        }
        .cyToast(message: $toastMessage, tone: notice == "mpd.postGov.submitted" ? .success : .warning)
        .accessibilityIdentifier("settings.postGov.sheet")
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            // MP pg-loading paints 正在加载…. `mpd.common.loading` is 加载中…, so the words stay inline.
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                Text(verbatim: ChannelCopy.text("正在加载…", "Loading…", locale: locale))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CYSkeleton(variant: .row, labelText: Text(verbatim: ChannelCopy.text("正在加载…", "Loading…", locale: locale))) // k60 #24, P42
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.postGov.loading")
        case .signedOut:
            ContentUnavailableView {
                Label("mpd.postGov.signedOut", systemImage: "person.crop.circle.badge.questionmark")
            } actions: { CYStateActions {
                if rootSignIn.isAvailable {
                    Button("mp.common.signIn") { signInFromSheet() }
                        .buttonStyle(.cy(.primary, fullWidth: false))
                        .accessibilityIdentifier("settings.postGov.signIn")
                }
            } }
            .accessibilityIdentifier("settings.postGov.signedOut")
        case .failed:
            ContentUnavailableView {
                Label("mpd.postGov.loadFailed", systemImage: "wifi.exclamationmark")
            } actions: { CYStateActions {
                Button("mpd.common.retry") { Task { await reload() } }
                    .buttonStyle(.cy(.secondary, fullWidth: false))
                    .accessibilityIdentifier("settings.postGov.retry")
            } }
            .accessibilityIdentifier("settings.postGov.error")
        case .ready:
            let rows = PostGovernanceRow.rows(snapshot?.enforcements ?? [], locale: locale)
            if rows.isEmpty {
                ContentUnavailableView("mpd.postGov.empty", systemImage: "checkmark.shield").accessibilityIdentifier("settings.postGov.empty")
            } else {
                ForEach(rows) { row in rowView(row) }
                if loadingMore || (snapshot?.enforcements.count ?? 0) >= pages * 30 {
                    // mp-mine r3: MP pg-more 加载更多 / 加载中… on the shared paging row (loads when it scrolls in).
                    // Spoken label stays 加载更多处置记录 while the visible title stays 加载更多 / 加载中….
                    CYLoadMoreRow("mpd.postGov.more", isLoading: loadingMore) { loadMore() }
                        .accessibilityLabel(Text(verbatim: ChannelCopy.text("加载更多处置记录", "Load more action records", locale: locale)))
                        .accessibilityIdentifier("settings.postGov.more")
                }
            }
        }
    }

    private func tone(_ state: PostGovernanceRow.State) -> Color {
        switch state {
        case .reversed: return CYDS.Tone.success
        case .upheld, .active: return CYDS.Tone.danger
        case .appealing: return CYDS.Tone.warning
        case .expired, .unknown: return CYDS.Tone.text2
        }
    }

    @ViewBuilder private func rowView(_ row: PostGovernanceRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(LocalizedStringKey("mpd.postGov.type." + row.typeKey)).font(.headline)
                Spacer(minLength: 8)
                Text(LocalizedStringKey("mpd.postGov.state." + row.state.rawValue))
                    .font(.footnote).foregroundStyle(tone(row.state))
            }
            HStack(spacing: 0) {
                Text(LocalizedStringKey(row.isPost ? "mpd.postGov.target.post" : "mpd.postGov.target.account"))
                if !row.created.isEmpty { Text(verbatim: " · " + row.created) }
                if !row.ends.isEmpty { Text(verbatim: " · "); Text("mpd.postGov.until \(row.ends)") }
            }
            .font(.footnote).foregroundStyle(.secondary).monospacedDigit()
            if row.state != .expired && row.state != .unknown {
                Text(LocalizedStringKey("mpd.postGov.note." + row.state.rawValue)).font(.subheadline).foregroundStyle(.secondary)
            }
            if !row.decisionReason.isEmpty {
                Text("mpd.postGov.decision \(row.decisionReason)").font(.subheadline).foregroundStyle(.secondary)
            }
            if pendingUnknown(row) {
                // MP pg-warn is its own row: it stays up when canAppeal is also true, and does not replace 提交申诉.
                Label { Text("mpd.postGov.unknown") } icon: { Image(systemName: "clock.badge.questionmark") }
                    .font(.footnote).foregroundStyle(CYColor.warningText)
                    .accessibilityIdentifier("settings.postGov.pending.\(row.id)")
            }
            if row.canAppeal {
                appealArea(row)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("settings.postGov.row.\(row.id)")
    }

    private func pendingUnknown(_ row: PostGovernanceRow) -> Bool {
        guard let snapshot else { return false }
        return coordinator.dispatched(.appeal(enforcementID: row.id, reason: ""), snapshot: snapshot)
    }

    @ViewBuilder private func appealArea(_ row: PostGovernanceRow) -> some View {
        let action = SquareGovernanceAction.appeal(enforcementID: row.id, reason: reason.trimmingCharacters(in: .whitespacesAndNewlines))
        if editingID != row.id {
            Button("mpd.postGov.appeal") { reason = ""; notice = nil; editingID = row.id }
                .buttonStyle(.cy(.text, fullWidth: false))
                .accessibilityLabel(Text(verbatim: ChannelCopy.text("对这条处置提交申诉", "Submit an appeal for this action", locale: locale)))
                .accessibilityIdentifier("settings.postGov.appeal.\(row.id)")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                // Liquid Dark: multiline capsule-card field (std-api CYField); the MP count line stays below it.
                CYField(
                    label: appLocalized("mpd.postGov.reasonPlaceholder", locale: locale),
                    text: $reason,
                    multiline: true,
                    isDisabled: submitting
                )
                    .onChange(of: reason) { _, value in if value.count > Self.reasonMax { reason = String(value.prefix(Self.reasonMax)) } }
                    .submitLabel(.done)
                    .accessibilityIdentifier("settings.postGov.reason")
                // a11y-dt: count, 取消 and 提交 stack at accessibility sizes so 提交 never wraps inside its capsule.
                let actionLayout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                    : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
                actionLayout {
                    // MP pg-count: {{reason.length}}/{{reasonMax}} under the textarea.
                    Text(verbatim: "\(reason.count)/\(Self.reasonMax)")
                        .font(.footnote).monospacedDigit().foregroundStyle(.secondary)
                        .accessibilityLabel(Text("a11y.value.characters \(Int(reason.count)) \(Int(Self.reasonMax))"))
                        .accessibilityIdentifier("settings.postGov.count")
                    if !typeSize.isAccessibilitySize { Spacer() }
                    Button("action.cancel") { editingID = nil; reason = "" }.buttonStyle(.cy(.text, fullWidth: false)).disabled(submitting)
                        .accessibilityLabel(Text(verbatim: ChannelCopy.text("取消申诉", "Cancel appeal", locale: locale)))
                        .accessibilityIdentifier("settings.postGov.cancel")
                    Button { Task { await submit(action) } } label: {
                        Text(LocalizedStringKey(submitting ? "mpd.postGov.submitting" : "mpd.postGov.submit"))
                    }
                    .buttonStyle(.cy(.primary))
                    .disabled(submitting || !coordinator.service.allows(action))
                    .accessibilityLabel(Text(verbatim: ChannelCopy.text("提交申诉", "Submit appeal", locale: locale)))
                    .accessibilityIdentifier("settings.postGov.submit")
                }
                if !coordinator.service.allows(action) {
                    Text("mpd.postGov.liveDisabled").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    /// MP `loadMore()`: one next-page read at a time.
    private func loadMore() {
        guard !loadingMore else { return }
        loadingMore = true; pages += 1
        Task {
            await reload()
            loadingMore = false
        }
    }

    private func reload() async {
        generation = UUID(); let ticket = generation
        guard access.identity != nil else { phase = .signedOut; return }
        if snapshot == nil { phase = .loading }
        do {
            let value = try await coordinator.load(access: access, enforcementPages: pages)
            guard ticket == generation else { return }
            snapshot = value; phase = .ready
        } catch SquareGovernanceFailure.signedOut {
            guard ticket == generation else { return }; phase = .signedOut
        } catch {
            guard ticket == generation else { return }
            // Keep the last list on a refresh failure (mini-program 「更多处置记录暂未取回」).
            if snapshot == nil { phase = .failed } else { notice = "mpd.postGov.refreshFailed" }
        }
    }

    private func submit(_ action: SquareGovernanceAction) async {
        guard case .appeal(let enforcementID, let text) = action else { return }
        if text.isEmpty { notice = "mpd.postGov.reasonRequired"; return }
        guard access.identity != nil else { notice = "mpd.postGov.signInFirst"; return }
        guard let snapshot, !submitting else { return }
        submitting = true; notice = nil
        defer { submitting = false }
        do {
            let review = try coordinator.prepare(action, snapshot: snapshot, access: access)
            _ = try await coordinator.confirm(review, access: access)
            editingID = nil; reason = ""; notice = "mpd.postGov.submitted"
            await reload()
        } catch SquareGovernanceFailure.unknown, SquareGovernanceFailure.outcomeLocked {
            // Result unknown: read back first (MP `unknown()`). A row that no longer takes an appeal
            // means it landed; otherwise the row keeps the pending warning.
            editingID = nil; reason = ""
            notice = "mpd.postGov.confirming"
            await reload()
            let landed = PostGovernanceRow.rows(self.snapshot?.enforcements ?? [], locale: locale).first { $0.id == enforcementID }.map { !$0.canAppeal } ?? false
            notice = landed ? nil : "mpd.postGov.unconfirmed"
        } catch SquareGovernanceFailure.appealRefused(let message) {
            notice = Self.refusalNotice(message, locale: locale)
        } catch {
            notice = "mpd.postGov.submitFailed"
        }
    }
}
