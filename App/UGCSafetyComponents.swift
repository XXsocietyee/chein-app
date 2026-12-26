import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

private struct UGCSafetyContextEnvironmentKey: EnvironmentKey {
    static let defaultValue: UGCSafetyContext? = nil
}

private struct UGCSafetySubjectIDEnvironmentKey: EnvironmentKey {
    static let defaultValue: Int? = nil
}

extension EnvironmentValues {
    var ugcSafetyContext: UGCSafetyContext? {
        get { self[UGCSafetyContextEnvironmentKey.self] }
        set { self[UGCSafetyContextEnvironmentKey.self] = newValue }
    }

    var ugcSafetySubjectID: Int? {
        get { self[UGCSafetySubjectIDEnvironmentKey.self] }
        set { self[UGCSafetySubjectIDEnvironmentKey.self] = newValue }
    }
}

/// Identifies a single UGC item or author for presenting `UGCReportSheet` or a block confirmation.
struct UGCReportPresentationTarget: Identifiable, Hashable {
    let id: String
    let target: UGCSafetyReportTarget
    let subjectTitle: String?
    let authorMemberID: Int?
    let authorName: String?
    let clubID: Int?

    init(
        target: UGCSafetyReportTarget,
        subjectTitle: String? = nil,
        authorMemberID: Int? = nil,
        authorName: String? = nil,
        clubID: Int? = nil
    ) {
        self.id = "\(target.routePath)::\(target.hashValue)::\(authorMemberID ?? 0)::\(authorName ?? "")"
        self.target = target
        self.subjectTitle = subjectTitle
        self.authorMemberID = authorMemberID
        self.authorName = authorName
        self.clubID = clubID
    }
}

/// App-level safety coordinator binding `UGCContentSafetyServing`, `UGCBlockedUsersStore`,
/// and `ChannelBlockedUsersStoring` to the current signed-in session.
@MainActor
final class UGCSafetyContext {
    let blockedStore: UGCBlockedUsersStore
    let channelBlockedStore: (any ChannelBlockedUsersStoring)?
    private let serviceProvider: () -> (any UGCContentSafetyServing)?
    private let tokenProvider: () -> String?
    private let accountIDProvider: () -> Int?
    private let realmProvider: () -> String

    init(
        blockedStore: UGCBlockedUsersStore,
        channelBlockedStore: (any ChannelBlockedUsersStoring)? = nil,
        serviceProvider: @escaping () -> (any UGCContentSafetyServing)?,
        tokenProvider: @escaping () -> String?,
        accountIDProvider: @escaping () -> Int?,
        realmProvider: @escaping () -> String
    ) {
        self.blockedStore = blockedStore
        self.channelBlockedStore = channelBlockedStore
        self.serviceProvider = serviceProvider
        self.tokenProvider = tokenProvider
        self.accountIDProvider = accountIDProvider
        self.realmProvider = realmProvider
        blockedStore.configureScope(accountID: accountIDProvider(), realm: realmProvider())
    }

    var viewerMemberID: Int? {
        accountIDProvider()
    }

    func canActOnAuthor(memberID: Int?) -> Bool {
        guard let memberID, memberID > 0 else { return true }
        guard let viewer = viewerMemberID, viewer > 0 else { return true }
        return memberID != viewer
    }

    func isBlocked(memberID: Int?, authorName: String? = nil) -> Bool {
        blockedStore.configureScope(accountID: accountIDProvider(), realm: realmProvider())
        return blockedStore.isBlocked(memberID: memberID, authorName: authorName)
    }

    func syncBlockedUsersIfNeeded() async {
        // No backend serves the blacklist list yet; the device store stays the source until it ships.
        guard !ChinaReviewedRouteCapability.isBackendMissing(NativeBlacklistApproval.listPath) else {
            blockedStore.configureScope(accountID: accountIDProvider(), realm: realmProvider()); return
        }
        await blockedStore.syncFromServerIfNeeded(
            accountID: accountIDProvider(),
            realm: realmProvider(),
            token: tokenProvider(),
            service: serviceProvider()
        )
    }

    func loadCapabilities() async -> UGCContentSafetyCapabilities {
        guard let service = serviceProvider() else {
            return UGCContentSafetyCapabilities(
                policyVersion: UGCReportReasonOption.fallbackPolicyVersion,
                reasons: UGCReportReasonOption.fallbackTaxonomy
            )
        }
        do {
            return try await service.fetchCapabilities(token: tokenProvider() ?? "")
        } catch {
            return UGCContentSafetyCapabilities(
                policyVersion: UGCReportReasonOption.fallbackPolicyVersion,
                reasons: UGCReportReasonOption.fallbackTaxonomy
            )
        }
    }

    func submitReport(
        target: UGCSafetyReportTarget,
        reason: UGCReportReasonOption,
        details: String,
        policyVersion: String,
        requestID: String? = nil
    ) async throws -> String? {
        guard let service = serviceProvider(), let token = tokenProvider() else {
            throw UGCContentSafetyError.signedOut
        }
        return try await service.submitReport(
            target: target,
            reason: reason,
            details: details,
            policyVersion: policyVersion,
            token: token,
            requestID: requestID
        )
    }

    func blockUser(memberID: Int?, authorName: String?, clubID: Int? = nil) async throws {
        blockedStore.configureScope(accountID: accountIDProvider(), realm: realmProvider())
        try await blockedStore.block(
            memberID: memberID,
            authorName: authorName,
            clubID: clubID,
            channelStore: channelBlockedStore,
            token: tokenProvider(),
            service: serviceProvider()
        )
    }

    func unblockUser(memberID: Int?, authorName: String?, clubID: Int? = nil) async throws {
        blockedStore.configureScope(accountID: accountIDProvider(), realm: realmProvider())
        try await blockedStore.unblock(
            memberID: memberID,
            authorName: authorName,
            clubID: clubID,
            channelStore: channelBlockedStore,
            token: tokenProvider(),
            service: serviceProvider()
        )
    }

    func precheckContent(_ text: String, scene: String) async -> UGCPrecheckResult {
        guard let service = serviceProvider(), let token = tokenProvider() else {
            return UGCPrecheckResult(allowed: true, message: nil)
        }
        do {
            return try await service.precheckContent(text: text, scene: scene, token: token)
        } catch {
            return UGCPrecheckResult(allowed: true, message: nil)
        }
    }
}

/// A block or unblock the server did not confirm. The block list changes only after the server confirms
/// (`UGCBlockedUsersStore.block` / `unblock`), so the person keeps the state they had before the tap.
struct UGCBlockFailure: Equatable {
    let unblock: Bool
    let signedOut: Bool
    /// No answer (HTTP 5xx, a body without a code, a timeout or a connection lost after sending): the server may have
    /// made the change, so this is neither done nor failed. `api/im/block` and `unblock` are idempotent on the server
    /// (insert … on duplicate key update, delete), so a retry is safe.
    var unconfirmed: Bool = false
    /// The server's own sentence of a refusal, when a player may read it (`SocialActionRefusal`).
    var reason: String? = nil

    var titleKey: String { unblock ? "ugc.safety.unblock.failed" : "ugc.safety.block.failed" }
    var messageKey: String { signedOut ? "ugc.safety.error.signedOut" : "ugc.safety.error.submitFailed" }

    /// Title for a result without an answer; nil when `titleKey` applies.
    func unconfirmedTitle(locale: Locale) -> String? {
        guard unconfirmed else { return nil }
        return ChannelCopy.text("暂时无法确认结果", "Result not confirmed", locale: locale)
    }

    /// The one line under the title in our own words; nil when `messageKey` applies. The server's sentence only on
    /// the Chinese page.
    func line(locale: Locale) -> String? {
        if unconfirmed {
            return ChannelCopy.text("可在设置的黑名单中查看", "Check your blocked list in Settings.", locale: locale)
        }
        if let reason, ChannelCopy.isChinese(locale) { return reason }
        return nil
    }

    /// True for an error after which the change may have reached the server.
    static func isUnconfirmed(_ error: Error) -> Bool {
        if let safetyError = error as? UGCContentSafetyError, safetyError == .notConfirmed { return true }
        guard let transport = error as? URLError else { return false }
        return transport.code == .timedOut || transport.code == .networkConnectionLost
    }

    /// Sends the change and returns nil only when the server confirmed it.
    @MainActor
    static func send(
        unblock: Bool,
        safety: UGCSafetyContext?,
        memberID: Int?,
        authorName: String?,
        clubID: Int?
    ) async -> UGCBlockFailure? {
        guard let safety else { return UGCBlockFailure(unblock: unblock, signedOut: true) }
        do {
            if unblock {
                try await safety.unblockUser(memberID: memberID, authorName: authorName, clubID: clubID)
            } else {
                try await safety.blockUser(memberID: memberID, authorName: authorName, clubID: clubID)
            }
            return nil
        } catch UGCContentSafetyError.signedOut {
            return UGCBlockFailure(unblock: unblock, signedOut: true)
        } catch UGCContentSafetyError.serverRejected(let message) {
            let sentence: String? = SocialActionRefusal(serverMessage: message)?.sentence
            return UGCBlockFailure(unblock: unblock, signedOut: false, reason: sentence)
        } catch {
            return UGCBlockFailure(unblock: unblock, signedOut: false, unconfirmed: isUnconfirmed(error))
        }
    }
}

private struct UGCBlockFailureAlert: ViewModifier {
    @Environment(\.locale) private var locale
    @Binding var failure: UGCBlockFailure?
    let retry: (UGCBlockFailure) -> Void

    func body(content: Content) -> some View {
        content.alert(
            Text(verbatim: failure?.unconfirmedTitle(locale: locale) ?? safetyText(failure?.titleKey ?? "ugc.safety.block.failed")),
            isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } }),
            presenting: failure
        ) { shown in
            if shown.signedOut {
                Button(role: .cancel) {} label: { Text(verbatim: actionText("action.close")) }
            } else {
                Button { retry(shown) } label: { Text(verbatim: actionText("action.retry")) }
                Button(role: .cancel) {} label: { Text(verbatim: actionText("action.cancel")) }
            }
        } message: { shown in
            Text(verbatim: shown.line(locale: locale) ?? safetyText(shown.messageKey))
        }
    }

    private func safetyText(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), table: "UGCSafety", locale: locale))
    }

    private func actionText(_ key: String) -> String {
        String(localized: LocalizedStringResource(String.LocalizationValue(key), locale: locale))
    }
}

extension View {
    /// Says that a block or unblock did not go through, with a retry.
    func ugcBlockFailureAlert(_ failure: Binding<UGCBlockFailure?>, retry: @escaping (UGCBlockFailure) -> Void) -> some View {
        modifier(UGCBlockFailureAlert(failure: failure, retry: retry))
    }
}

/// Filters content belonging to any blocked `memberID` or `authorName` reactively across feeds,
/// comments, chats, and reviews without requiring boilerplate observation at every call site.
struct UGCBlockedFilterContainer<Content: View, BlockedPlaceholder: View>: View {
    @Environment(\.ugcSafetyContext) private var safety
    private let memberID: Int?
    private let authorName: String?
    private let content: () -> Content
    private let blockedPlaceholder: () -> BlockedPlaceholder

    init(
        memberID: Int? = nil,
        authorName: String? = nil,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder blockedPlaceholder: @escaping () -> BlockedPlaceholder = { EmptyView() }
    ) {
        self.memberID = memberID
        self.authorName = authorName
        self.content = content
        self.blockedPlaceholder = blockedPlaceholder
    }

    var body: some View {
        if let safety {
            UGCBlockedObservedGate(
                store: safety.blockedStore,
                memberID: memberID,
                authorName: authorName,
                content: content,
                blockedPlaceholder: blockedPlaceholder
            )
            .task {
                await safety.syncBlockedUsersIfNeeded()
            }
        } else {
            content()
        }
    }
}

private struct UGCBlockedObservedGate<Content: View, BlockedPlaceholder: View>: View {
    @ObservedObject var store: UGCBlockedUsersStore
    let memberID: Int?
    let authorName: String?
    let content: () -> Content
    let blockedPlaceholder: () -> BlockedPlaceholder

    var body: some View {
        if store.isBlocked(memberID: memberID, authorName: authorName) {
            blockedPlaceholder()
        } else {
            content()
        }
    }
}

/// Compact banner shown when a user opens a blocked author's profile or wants to unblock a hidden item.
struct UGCBlockedNoticeBanner: View {
    @Environment(\.ugcSafetyContext) private var safety
    let messageKey: LocalizedStringKey
    let memberID: Int?
    let authorName: String?
    let clubID: Int?

    @State private var busy = false
    @State private var failure: UGCBlockFailure?
    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        messageKey: LocalizedStringKey = "ugc.safety.blockedBanner.hidden",
        memberID: Int? = nil,
        authorName: String? = nil,
        clubID: Int? = nil
    ) {
        self.messageKey = messageKey
        self.memberID = memberID
        self.authorName = authorName
        self.clubID = clubID
    }

    // a11y-dt r3: at accessibility sizes the Unblock button goes under the notice instead of squeezing it.
    private var bannerLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
                                     : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
    }

    var body: some View {
        bannerLayout {
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                Image(systemName: "hand.raised.slash")
                    .accessibilityHidden(true).foregroundStyle(CYColor.warningText)
                Text(messageKey, tableName: "UGCSafety")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if memberID != nil || authorName != nil {
                Button {
                    Task { await unblock() }
                } label: {
                    Text("ugc.safety.action.unblock", tableName: "UGCSafety")
                        .cyText(.caption)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .disabled(busy)
                .accessibilityLabel(Text("ugc.safety.action.unblock", tableName: "UGCSafety"))
                .accessibilityIdentifier("ugc.safety.unblockButton")
            }
        }
        .padding(CYSpacing.md)
        .background(CYColor.warningSoft, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ugc.safety.blockedBanner")
        .ugcBlockFailureAlert($failure) { _ in Task { await unblock() } }
    }

    /// The banner leaves by itself once the server confirms and the block list changes; until then it stays.
    private func unblock() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        failure = await UGCBlockFailure.send(
            unblock: true, safety: safety, memberID: memberID, authorName: authorName, clubID: clubID
        )
    }
}

/// The report form's top edge: a hard scroll edge under 关闭 on iOS 26, the page colour behind the bar before it.
private struct UGCReportTopEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.hard, for: .top)
        } else {
            content
                .toolbarBackground(CheinPaper.ground, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        }
    }
}

/// CY-compliant reporting modal using mini-program taxonomy (`/api/v1/community/capabilities`),
/// optional user blocking (`/api/im/block`), and published support/safety contact navigation.
@MainActor
struct UGCReportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ugcSafetyContext) private var safety
    @Environment(\.locale) private var locale

    let presentation: UGCReportPresentationTarget
    /// Omitted title stays 举报与安全. The public profile passes 举报这位用户.
    var title: LocalizedStringKey = "ugc.safety.sheet.title"
    var onBlocked: (() -> Void)? = nil
    var onSubmitted: (() -> Void)? = nil

    @State private var capabilities: UGCContentSafetyCapabilities?
    @State private var loading = false
    @State private var selectedReason: UGCReportReasonOption?
    @State private var details = ""
    @State private var alsoBlockAuthor = false
    @State private var submitting = false
    /// MP report-sheet keeps one `requestId` until a definite result, so a retry after a lost response is not a second report.
    @State private var reportRequestID = UUID().uuidString.lowercased()
    @State private var errorKey: LocalizedStringKey?
    @State private var serverErrorMessage: String?
    @State private var completedMessage: String?
    /// The report went through but the block that goes with it did not.
    @State private var blockFailure: UGCBlockFailure?
    /// QA-256: the 补充说明 field's focus, so the keyboard Done and a scroll can put the keyboard away.
    @FocusState private var detailsFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CYSpacing.lg) {
                    CYHeroHeader(
                        title,
                        subtitle: "ugc.safety.sheet.subtitle",
                        tableName: "UGCSafety"
                    ) {
                        Image(systemName: "shield.lefthalf.filled")
                            .accessibilityHidden(true)
                            .cyText(.pageTitle)
                            .foregroundStyle(CYColor.brand)
                            .accessibilityHidden(true)
                    }

                    if let subject = presentation.subjectTitle, !subject.isEmpty {
                        CYStatusChip(verbatim: subject, tone: .neutral, systemImage: "doc.text")
                    }

                    if completedMessage != nil {
                        completedSection
                    } else {
                        formSection
                    }

                    Divider()

                    NavigationLink {
                        SettingsSupportSafetyView()
                    } label: {
                        HStack(spacing: CYSpacing.sm) {
                            Image(systemName: "headphones")
                                .foregroundStyle(CYColor.brand)
                                .accessibilityHidden(true)
                            Text("ugc.safety.action.contactSupport", tableName: "UGCSafety")
                                .cyText(.label)
                                .foregroundStyle(CYColor.textPrimary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .cyText(.caption)
                                .foregroundStyle(CYColor.textTertiary)
                                .accessibilityHidden(true)
                        }
                        .padding(CYSpacing.md)
                        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("ugc.safety.action.contactSupport", tableName: "UGCSafety"))
                    .accessibilityIdentifier("ugc.safety.contactSupportLink")
                }
                .padding(.horizontal, CYSpacing.pageHorizontal)
                .padding(.vertical, CYSpacing.lg)
            }
            // QA-256: dragging the form puts the keyboard away; the one primary is docked above the keyboard.
            .scrollDismissesKeyboard(.interactively)
            // The bars are solid: reasons scroll clear of 关闭 and 提交举报 instead of showing through them.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: CYSpacing.sm) { dockedPrimary }
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.vertical, CYSpacing.md)
                    .frame(maxWidth: .infinity)
                    .background(CheinPaper.ground.ignoresSafeArea(edges: .bottom))
            }
            .modifier(UGCReportTopEdge())
            .background(CheinPaper.ground.ignoresSafeArea())
            .preferredColorScheme(.dark)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("action.done") { putKeyboardAway() }
                        .accessibilityIdentifier("ugc.safety.keyboardDone")
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("ugc.safety.close", tableName: "UGCSafety")
                    }
                    .accessibilityLabel(Text("ugc.safety.close", tableName: "UGCSafety"))
                    .accessibilityIdentifier("ugc.safety.close")
                }
            }
            .task {
                await reloadCapabilities()
            }
            .ugcBlockFailureAlert($blockFailure) { _ in Task { await blockAuthor() } }
        }
        .cySheet(detents: [.large])
    }

    /// QA-256: 完成 above the keyboard must put it away. Clearing `detailsFocused` alone still left the keyboard up on
    /// device (the binding did not resign the sheet's first responder), so it also resigns whatever input holds it.
    private func putKeyboardAway() {
        detailsFocused = false
        UGCKeyboard.dismiss()
    }

    @ViewBuilder
    private var completedSection: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            CYEmptyState(
                systemImage: "checkmark.shield.fill",
                "ugc.safety.submitted.title",
                tableName: "UGCSafety",
                detail: "ugc.safety.submitted.subtitle",
                detailVerbatim: completedMessage?.isEmpty == false ? completedMessage : nil
            )
        }
    }

    /// QA-256: 提交举报 (or 关闭 once sent) sits in the bottom inset, so it rides above the keyboard
    /// instead of scrolling under it at the end of the form.
    @ViewBuilder
    private var dockedPrimary: some View {
        if completedMessage != nil {
            primaryPill("ugc.safety.close") {
                dismiss()
            }
        } else {
            if let serverErrorMessage, !serverErrorMessage.isEmpty {
                Text(verbatim: serverErrorMessage)
                    .cyText(.meta)
                    .foregroundStyle(CYColor.dangerText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if let errorKey {
                Text(errorKey, tableName: "UGCSafety")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.dangerText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            primaryPill("ugc.safety.submit", systemImage: "paperplane.fill") {
                putKeyboardAway()
                Task { await submit() }
            }
            .disabled(submitting || selectedReason == nil)
            .accessibilityLabel(Text("ugc.safety.submit", tableName: "UGCSafety"))
            .accessibilityIdentifier("ugc.safety.submitReportButton")
        }
    }

    @ViewBuilder
    private var formSection: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text("ugc.safety.reasonHeader", tableName: "UGCSafety")
                .cyText(.sectionTitle)
                .foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)

            if loading && capabilities == nil {
                CYSkeleton()
            } else if let reasons = capabilities?.reasons, !reasons.isEmpty {
                VStack(spacing: CYSpacing.sm) {
                    ForEach(reasons) { reason in
                        reasonRow(reason)
                    }
                }
            } else {
                CYEmptyState(
                    systemImage: "exclamationmark.triangle",
                    "ugc.safety.error.submitFailed",
                    tableName: "UGCSafety",
                    actionTitle: "ugc.safety.retry"
                ) {
                    Task { await reloadCapabilities() }
                }
            }

            if selectedReason?.isEmergency == true {
                HStack(alignment: .top, spacing: CYSpacing.sm) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .accessibilityHidden(true).foregroundStyle(CYColor.dangerText)
                    Text("ugc.safety.emergencyHint", tableName: "UGCSafety")
                        .cyText(.meta)
                        .foregroundStyle(CYColor.dangerText)
                }
                .padding(CYSpacing.md)
                .background(CYColor.dangerSoft, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            }

            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text("ugc.safety.detailsHeader", tableName: "UGCSafety")
                    .cyText(.label)
                    .foregroundStyle(CYColor.textPrimary)
                TextField(
                    "",
                    text: $details,
                    prompt: Text("ugc.safety.detailsPlaceholder", tableName: "UGCSafety"),
                    axis: .vertical
                )
                .lineLimit(3...6)
                .focused($detailsFocused)
                // a11y-dt r3: the field had an empty label, so VoiceOver read only the placeholder.
                .accessibilityLabel(Text("ugc.safety.detailsHeader", tableName: "UGCSafety"))
                .padding(CYSpacing.md)
                .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                        .stroke(CheinPaper.line, lineWidth: 1)
                )
            }

            if canOfferBlock {
                Toggle(isOn: $alsoBlockAuthor) {
                    Text("ugc.safety.alsoBlockUser", tableName: "UGCSafety")
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYColor.textPrimary)
                }
                .accessibilityIdentifier("ugc.safety.alsoBlock")
            }

            Text("ugc.safety.moderation.footer", tableName: "UGCSafety")
                .cyText(.caption)
                .foregroundStyle(CYColor.textTertiary)
                .accessibilityIdentifier("ugc.safety.moderation.notice")
        }
    }

    /// v3 §5: the sheet's one white primary — 提交举报 on the form, 关闭 once the report is sent (never both).
    private func primaryPill(_ title: LocalizedStringKey, systemImage: String? = nil, action: @escaping () -> Void) -> some View {
        CYPillButton(title, style: .primary, systemImage: systemImage, tableName: "UGCSafety", action: action)
    }

    private var canOfferBlock: Bool {
        let hasAuthor = (presentation.authorMemberID ?? 0) > 0 || (presentation.authorName?.isEmpty == false)
        return hasAuthor && (safety?.canActOnAuthor(memberID: presentation.authorMemberID) ?? true)
    }

    @ViewBuilder
    private func reasonRow(_ reason: UGCReportReasonOption) -> some View {
        let isSelected = selectedReason == reason
        Button {
            selectedReason = reason
        } label: {
            // a11y-dt r3: at accessibility sizes the Urgent chip goes under the reason instead of squeezing it.
            let rowLayout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                                                         : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
            rowLayout {
                HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? CYColor.brand : CYColor.textTertiary)
                    Text(verbatim: reason.label)
                        .cyText(.body)
                        .foregroundStyle(CYColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if reason.isEmergency {
                    // QA-165: the key lives in UGCSafety.xcstrings; without the table the chip painted the raw key.
                    CYStatusChip("ugc.safety.status.urgent", tone: .danger, systemImage: "bolt.fill", tableName: "UGCSafety")
                }
            }
            .padding(CYSpacing.md)
            // native-r3-b: system secondary background; selection is the checkmark + a tint wash, no custom stroke.
            .background(
                isSelected ? CheinPaper.raised : CheinPaper.card,
                in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: reason.label))
        // a11y-dt r3: the label override dropped the Urgent chip; it is spoken as the value.
        .accessibilityValue(reason.isEmergency ? Text("ugc.safety.status.urgent", tableName: "UGCSafety") : Text(verbatim: ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("ugc.safety.reason.\(reason.code)")
    }

    private func reloadCapabilities() async {
        loading = true
        defer { loading = false }
        let loaded = await safety?.loadCapabilities() ?? UGCContentSafetyCapabilities(
            policyVersion: UGCReportReasonOption.fallbackPolicyVersion,
            reasons: UGCReportReasonOption.fallbackTaxonomy
        )
        capabilities = loaded
        // QA-165: no reason is chosen for the reporter (the first one is 现实人身危险或违法行为); a choice that is
        // no longer offered after a reload is cleared, and 提交举报 stays disabled until one is picked.
        if let picked = selectedReason, !loaded.reasons.contains(picked) {
            selectedReason = nil
        }
    }

    /// a11y-dt r3: errors and the submitted state replace content without a focus change; VoiceOver hears them once.
    private func announce(_ key: String) {
        AccessibilityNotification.Announcement(String(localized: String.LocalizationValue(key), table: "UGCSafety")).post()
    }

    private func fail(_ key: String) {
        errorKey = LocalizedStringKey(key)
        announce(key)
    }

    private func blockAuthor() async {
        blockFailure = await UGCBlockFailure.send(
            unblock: false,
            safety: safety,
            memberID: presentation.authorMemberID,
            authorName: presentation.authorName,
            clubID: presentation.clubID
        )
        if blockFailure == nil { onBlocked?() }
    }

    private func submit() async {
        guard let selectedReason, !submitting else { return }
        guard let safety else {
            fail("ugc.safety.error.signedOut")
            return
        }
        submitting = true
        errorKey = nil
        serverErrorMessage = nil
        defer { submitting = false }

        do {
            let policyVersion = capabilities?.policyVersion ?? UGCReportReasonOption.fallbackPolicyVersion
            let msg = try await safety.submitReport(
                target: presentation.target,
                reason: selectedReason,
                details: details,
                policyVersion: policyVersion,
                requestID: reportRequestID
            )
            reportRequestID = UUID().uuidString.lowercased()
            if alsoBlockAuthor { await blockAuthor() }
            completedMessage = msg ?? ""
            announce("ugc.safety.submitted.title")
            onSubmitted?()
        } catch UGCContentSafetyError.signedOut {
            fail("ugc.safety.error.signedOut")
        } catch UGCContentSafetyError.serverRejected(let msg) {
            reportRequestID = UUID().uuidString.lowercased() // a definite refusal: a new attempt is a new request
            // The server's sentence only on the Chinese page and only one a player can read; else our own line.
            let sentence: String? = SocialActionRefusal(serverMessage: msg)?.sentence
            if let sentence, ChannelCopy.isChinese(locale) {
                serverErrorMessage = sentence
                AccessibilityNotification.Announcement(sentence).post()
            } else {
                fail("ugc.safety.error.submitFailed")
            }
        } catch {
            // No answer (HTTP 5xx, a body without a code, a timeout): the report may have arrived, so it is not
            // called failed. `reportRequestID` is kept, so sending again is the same request for the server.
            if UGCBlockFailure.isUnconfirmed(error) {
                let line: String = ChannelCopy.text("暂时无法确认提交结果，请在举报记录中查看",
                                                    "Submission not confirmed. Check your reports.", locale: locale)
                serverErrorMessage = line
                AccessibilityNotification.Announcement(line).post()
            } else {
                fail("ugc.safety.error.submitFailed")
            }
        }
    }
}

/// Reusable toolbar or inline `Menu` exposing Report Content, Block/Unblock User, and Support Contact.
@MainActor
struct UGCSafetyMenuButton: View {
    @Environment(\.ugcSafetyContext) private var safety
    @Environment(\.locale) private var locale

    let presentation: UGCReportPresentationTarget
    var compactLabel: Bool = false
    /// ADA 11-28: on detail pages the toolbar shows the standard "···" more glyph, not a top-level Report flag.
    var moreGlyph: Bool = false
    /// MP wave2 8a7e1589 (topic canReportTopic): nil keeps the Report item; a value shows it only when true
    /// and the author is not the viewer.
    var reportGate: Bool? = nil
    var onBlocked: (() -> Void)? = nil

    @State private var reportPresented: UGCReportPresentationTarget?
    @State private var blockFailure: UGCBlockFailure?
    @State private var confirmBlock = false
    @State private var showSupport = false
    @State private var feedbackMessage: String?
    @State private var showFeedback = false

    private var hasBlockTarget: Bool {
        (presentation.authorMemberID ?? 0) > 0 || (presentation.authorName?.isEmpty == false)
    }

    private var canBlockAuthor: Bool {
        hasBlockTarget && (safety?.canActOnAuthor(memberID: presentation.authorMemberID) ?? true)
    }

    private var currentlyBlocked: Bool {
        safety?.isBlocked(memberID: presentation.authorMemberID, authorName: presentation.authorName) ?? false
    }

    var body: some View {
        Menu {
            if reportGate.map({ $0 && (safety?.canActOnAuthor(memberID: presentation.authorMemberID) ?? true) }) ?? true {
            Button {
                reportPresented = presentation
            } label: {
                Label {
                    Text("ugc.safety.action.report", tableName: "UGCSafety")
                } icon: {
                    Image(systemName: "flag")
                }
            }
            .accessibilityLabel(Text("ugc.safety.action.report", tableName: "UGCSafety"))
            .accessibilityIdentifier("ugc.safety.menu.report")
            }

            if canBlockAuthor {
                if currentlyBlocked {
                    Button {
                        Task { await toggleBlock(unblock: true) }
                    } label: {
                        Label {
                            Text("ugc.safety.action.unblock", tableName: "UGCSafety")
                        } icon: {
                            Image(systemName: "hand.raised.slash")
                        }
                    }
                    .accessibilityLabel(Text("ugc.safety.action.unblock", tableName: "UGCSafety"))
                    .accessibilityIdentifier("ugc.safety.menu.unblock")
                } else {
                    Button(role: .destructive) {
                        confirmBlock = true
                    } label: {
                        Label {
                            Text("ugc.safety.action.block", tableName: "UGCSafety")
                        } icon: {
                            Image(systemName: "hand.raised")
                        }
                    }
                    .accessibilityLabel(Text("ugc.safety.action.block", tableName: "UGCSafety"))
                    .accessibilityIdentifier("ugc.safety.menu.block")
                }
            }

            Divider()

            Button {
                showSupport = true
            } label: {
                Label {
                    Text("ugc.safety.action.contactSupport", tableName: "UGCSafety")
                } icon: {
                    Image(systemName: "headphones")
                }
            }
            .accessibilityLabel(Text("ugc.safety.action.contactSupport", tableName: "UGCSafety"))
            .accessibilityIdentifier("ugc.safety.menu.contactSupport")
        } label: {
            if moreGlyph {
                Image(systemName: "ellipsis.circle")
            } else if compactLabel {
                Image(systemName: "shield")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                    .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                    .contentShape(Rectangle())
            } else {
                Label {
                    Text("ugc.safety.action.report", tableName: "UGCSafety")
                } icon: {
                    Image(systemName: "flag")
                }
            }
        }
        .accessibilityLabel(Text("ugc.safety.menu.accessibility", tableName: "UGCSafety"))
        .cySheet(item: $reportPresented) { item in
            UGCReportSheet(presentation: item, onBlocked: onBlocked)
        }
        .cySheet(isPresented: $showSupport) {
            NavigationStack {
                SettingsSupportSafetyView()
            }
        }
        .cyRevolutConfirmModal(
            isPresented: $confirmBlock,
            title: String(localized: LocalizedStringResource("ugc.safety.block.confirmTitle", table: "UGCSafety", locale: locale)),
            message: String(localized: LocalizedStringResource("ugc.safety.block.confirmMessage", table: "UGCSafety", locale: locale)),
            primaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.confirmButton", table: "UGCSafety", locale: locale)),
            secondaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.cancel", table: "UGCSafety", locale: locale)),
            onPrimary: {
                confirmBlock = false
                Task { await toggleBlock(unblock: false) }
            }
        )
        .cyRevolutFloatingConfirmCard(
            isPresented: $showFeedback,
            headline: String(localized: LocalizedStringResource("ugc.safety.sheet.title", table: "UGCSafety", locale: locale)),
            subtitle: feedbackMessage.map { String(localized: LocalizedStringResource(String.LocalizationValue($0), table: "UGCSafety", locale: locale)) }
        )
        .ugcBlockFailureAlert($blockFailure) { failed in
            Task { await toggleBlock(unblock: failed.unblock) }
        }
    }

    /// Only a confirmed change shows the success card; a failure used to show the same green card and success haptic.
    private func toggleBlock(unblock: Bool) async {
        blockFailure = await UGCBlockFailure.send(
            unblock: unblock,
            safety: safety,
            memberID: presentation.authorMemberID,
            authorName: presentation.authorName,
            clubID: presentation.clubID
        )
        guard blockFailure == nil else { return }
        feedbackMessage = unblock ? "ugc.safety.unblock.done" : "ugc.safety.block.done"
        showFeedback = true
        if !unblock { onBlocked?() }
    }
}

/// Inline safety footer designed for UGC cards, review rows, member badges, and sections
/// (such as `ActivityReviewsSection` and `TopicReviewsContent`) without leaking interactive UI
/// tokens into contract-locked presentation files.
@MainActor
struct UGCReviewSafetyFooter: View {
    @Environment(\.ugcSafetyContext) private var safety
    @Environment(\.locale) private var locale

    let target: UGCSafetyReportTarget
    let subjectTitle: String?
    let authorMemberID: Int?
    let authorName: String?
    let clubID: Int?

    @State private var reportPresented: UGCReportPresentationTarget?
    @State private var confirmBlock = false
    @State private var blocking = false
    @State private var blockFailure: UGCBlockFailure?

    init(
        target: UGCSafetyReportTarget,
        subjectTitle: String? = nil,
        authorMemberID: Int? = nil,
        authorName: String? = nil,
        clubID: Int? = nil
    ) {
        self.target = target
        self.subjectTitle = subjectTitle
        self.authorMemberID = authorMemberID
        self.authorName = authorName
        self.clubID = clubID
    }

    private var canBlock: Bool {
        let hasTarget = (authorMemberID ?? 0) > 0 || (authorName?.isEmpty == false)
        return hasTarget && (safety?.canActOnAuthor(memberID: authorMemberID) ?? true)
    }

    var body: some View {
        HStack(spacing: CYSpacing.md) {
            Button {
                reportPresented = UGCReportPresentationTarget(
                    target: target,
                    subjectTitle: subjectTitle,
                    authorMemberID: authorMemberID,
                    authorName: authorName,
                    clubID: clubID
                )
            } label: {
                Label {
                    Text("ugc.safety.action.report", tableName: "UGCSafety")
                } icon: {
                    Image(systemName: "flag")
                }
                .cyText(.caption)
                .foregroundStyle(CYColor.textSecondary)
                // a11y-dt r3: caption text button was ~16 pt tall; 44 pt hit area inside the label.
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("ugc.safety.action.report", tableName: "UGCSafety"))
            .accessibilityIdentifier("ugc.safety.footer.report")

            if canBlock {
                Button(role: .destructive) {
                    confirmBlock = true
                } label: {
                    Label {
                        Text("ugc.safety.action.block", tableName: "UGCSafety")
                    } icon: {
                        Image(systemName: "hand.raised")
                    }
                    .cyText(.caption)
                    .foregroundStyle(CYColor.dangerText)
                    // a11y-dt r3: caption text button was ~16 pt tall; 44 pt hit area inside the label.
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(blocking)
                .accessibilityLabel(Text("ugc.safety.action.block", tableName: "UGCSafety"))
                .accessibilityIdentifier("ugc.safety.footer.block")
            }
        }
        .cySheet(item: $reportPresented) { item in
            UGCReportSheet(presentation: item)
        }
        .cyRevolutConfirmModal(
            isPresented: $confirmBlock,
            title: String(localized: LocalizedStringResource("ugc.safety.block.confirmTitle", table: "UGCSafety", locale: locale)),
            message: String(localized: LocalizedStringResource("ugc.safety.block.confirmMessage", table: "UGCSafety", locale: locale)),
            primaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.confirmButton", table: "UGCSafety", locale: locale)),
            secondaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.cancel", table: "UGCSafety", locale: locale)),
            onPrimary: {
                confirmBlock = false
                Task { await block() }
            }
        )
        .ugcBlockFailureAlert($blockFailure) { _ in Task { await block() } }
    }

    /// The person's content hides by itself once the server confirms; until then it stays visible.
    private func block() async {
        guard !blocking else { return }
        blocking = true
        defer { blocking = false }
        blockFailure = await UGCBlockFailure.send(
            unblock: false, safety: safety, memberID: authorMemberID, authorName: authorName, clubID: clubID
        )
    }
}

/// Public profile / member safety card showing Report User, Block / Unblock User,
/// blocked status banner, and Community Rules & Contact link.
@MainActor
struct UGCProfileSafetyActionsSection: View {
    @Environment(\.ugcSafetyContext) private var safety
    @Environment(\.locale) private var locale
    let memberID: Int
    let displayName: String?

    @State private var reportPresented: UGCReportPresentationTarget?
    @State private var confirmBlock = false
    @State private var statusMessageKey: LocalizedStringKey?
    @Environment(\.dynamicTypeSize) private var typeSize

    private var isSelf: Bool {
        guard let viewer = safety?.viewerMemberID, viewer > 0 else { return false }
        return viewer == memberID
    }

    var body: some View {
        if !isSelf, memberID > 0 {
            if let safety {
                ObservedProfileSafetyContent(
                    store: safety.blockedStore,
                    memberID: memberID,
                    displayName: displayName
                ) { isBlocked in
                    actionsBody(isBlocked: isBlocked)
                }
            } else {
                actionsBody(isBlocked: false)
            }
        }
    }

    @ViewBuilder
    private func actionsBody(isBlocked: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            if isBlocked {
                UGCBlockedNoticeBanner(
                    messageKey: "ugc.safety.blockedBanner.profile",
                    memberID: memberID,
                    authorName: displayName
                )
            }
            // a11y-dt r3: Report / Block stack full width at accessibility sizes (same order) instead of truncating.
            let actionLayout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: CYSpacing.sm))
                                                            : AnyLayout(HStackLayout(spacing: CYSpacing.sm))
            actionLayout {
                CYPillButton(
                    "ugc.safety.action.reportUser",
                    style: .secondary,
                    systemImage: "flag",
                    fullWidth: true,
                    compact: true,
                    tableName: "UGCSafety"
                ) {
                    reportPresented = UGCReportPresentationTarget(
                        target: .member(memberID: memberID),
                        subjectTitle: displayName,
                        authorMemberID: memberID,
                        authorName: displayName
                    )
                }
                .accessibilityLabel(Text("ugc.safety.action.reportUser", tableName: "UGCSafety"))
                .accessibilityIdentifier("ugc.profile.reportButton")

                CYPillButton(
                    isBlocked ? "ugc.safety.action.unblock" : "ugc.safety.action.block",
                    style: .secondary,
                    systemImage: isBlocked ? "hand.raised.slash" : "hand.raised",
                    fullWidth: true,
                    compact: true,
                    tableName: "UGCSafety"
                ) {
                    if isBlocked {
                        Task { await unblockNow() }
                    } else {
                        confirmBlock = true
                    }
                }
                .accessibilityLabel(Text(isBlocked ? "ugc.safety.action.unblock" : "ugc.safety.action.block", tableName: "UGCSafety"))
                .accessibilityIdentifier("ugc.profile.blockButton")
            }

            if let statusMessageKey {
                Text(statusMessageKey, tableName: "UGCSafety")
                    .cyText(.caption)
                    .foregroundStyle(CYColor.textSecondary)
            }
        }
        .cySheet(item: $reportPresented) { item in
            UGCReportSheet(presentation: item)
        }
        .cyRevolutConfirmModal(
            isPresented: $confirmBlock,
            title: String(localized: LocalizedStringResource("ugc.safety.block.confirmTitle", table: "UGCSafety", locale: locale)),
            message: String(localized: LocalizedStringResource("ugc.safety.block.confirmMessage", table: "UGCSafety", locale: locale)),
            primaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.confirmButton", table: "UGCSafety", locale: locale)),
            secondaryTitle: String(localized: LocalizedStringResource("ugc.safety.block.cancel", table: "UGCSafety", locale: locale)),
            onPrimary: {
                confirmBlock = false
                Task { await blockNow() }
            }
        )
    }

    /// a11y-dt r3: the result line appears without a focus change, so VoiceOver also hears it once.
    private func setStatus(_ key: String) {
        statusMessageKey = LocalizedStringKey(key)
        AccessibilityNotification.Announcement(String(localized: String.LocalizationValue(key), table: "UGCSafety")).post()
    }

    private func blockNow() async {
        guard let safety else { setStatus("ugc.safety.error.signedOut"); return }
        do {
            try await safety.blockUser(memberID: memberID, authorName: displayName)
            setStatus("ugc.safety.block.done")
        } catch {
            setStatus("ugc.safety.error.submitFailed")
        }
    }

    private func unblockNow() async {
        guard let safety else { setStatus("ugc.safety.error.signedOut"); return }
        do {
            try await safety.unblockUser(memberID: memberID, authorName: displayName)
            setStatus("ugc.safety.unblock.done")
        } catch {
            setStatus("ugc.safety.error.submitFailed")
        }
    }
}

private struct ObservedProfileSafetyContent<Content: View>: View {
    @ObservedObject var store: UGCBlockedUsersStore
    let memberID: Int
    let displayName: String?
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        content(store.isBlocked(memberID: memberID, authorName: displayName))
    }
}

/// QA-256: resigns the current first responder, so a keyboard Done always puts the keyboard away.
enum UGCKeyboard {
    @MainActor static func dismiss() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}
