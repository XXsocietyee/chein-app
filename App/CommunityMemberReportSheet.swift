import SwiftUI

/// R8-PC-D9-1 / R7-PC-D9-2 (MP-first): the shared report half-sheet the MP mounts in chat as
/// `<cy-report-sheet target-type="MEMBER" title="举报对方">` (`subpackageB/pages/im/chat/index.wxml:250`).
/// Same endpoints, method, body and stages as `subpackageMember/components/cy/report-sheet/index.js:56-170`:
/// GET `community-trust/reports/taxonomy` → pick a reason → 具体说明 → POST `community-trust/reports/submit`.
/// The server's own checks decide (cannot report yourself, policy version, rate limits).
@MainActor final class CommunityMemberReportContext {
    let configuration: () -> APIConfiguration?
    let transport: () -> (any HTTPTransport)?
    let token: () -> String?

    init(configuration: @escaping () -> APIConfiguration?, transport: @escaping () -> (any HTTPTransport)?, token: @escaping () -> String?) {
        self.configuration = configuration
        self.transport = transport
        self.token = token
    }

    /// MP-first: the MP sends this report for every signed-in member, so writes are on (`writesEnabled: true`).
    func client() -> CommunityMemberReportClient? {
        guard let configuration = configuration(), let transport = transport() else { return nil }
        return CommunityMemberReportClient(configuration: configuration, transport: transport, writesEnabled: true)
    }
}

private struct CommunityMemberReportContextKey: EnvironmentKey {
    static var defaultValue: CommunityMemberReportContext? { nil }
}

extension EnvironmentValues {
    var communityMemberReportContext: CommunityMemberReportContext? {
        get { self[CommunityMemberReportContextKey.self] }
        set { self[CommunityMemberReportContextKey.self] = newValue }
    }
}

extension AppSession {
    func makeCommunityMemberReportContext() -> CommunityMemberReportContext {
        CommunityMemberReportContext(
            configuration: { [weak self] in self?.regionalConfiguration?.apiConfiguration },
            transport: { [weak self] in self?.runtimeHTTPTransport },
            token: { [weak self] in self?.token }
        )
    }
}

/// One reason from the taxonomy (`model.js:11-28` `normalizeTaxonomy`).
struct CommunityMemberReportReason: Equatable, Identifiable {
    let code: String
    let label: String
    let firstResponseMinutes: Int?
    let emergency: Bool
    var id: String { code }
}

enum CommunityMemberReportTaxonomy {
    /// `normalizeTaxonomy`: needs a non-empty `policyVersion` and at least one reason with code + label.
    static func decode(_ data: Data) -> (policyVersion: String, reasons: [CommunityMemberReportReason])? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              communityReportBusinessOK(root),
              let body = root["data"] as? [String: Any] else { return nil }
        let policy = (body["policyVersion"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !policy.isEmpty, let raw = body["reasons"] as? [[String: Any]] else { return nil }
        let reasons = raw.compactMap { row -> CommunityMemberReportReason? in
            guard let code = row["code"] as? String, !code.isEmpty,
                  let label = row["label"] as? String, !label.isEmpty else { return nil }
            return CommunityMemberReportReason(code: code, label: label,
                                               firstResponseMinutes: (row["firstResponseMinutes"] as? NSNumber)?.intValue,
                                               emergency: (row["emergency"] as? Bool) == true)
        }
        return reasons.isEmpty ? nil : (policy, reasons)
    }

    /// `model.js:30-45` `minutesText` + `reasonResponseText`. Empty when the field is missing.
    static func responseText(_ reason: CommunityMemberReportReason, locale: Locale) -> String {
        guard let minutes = reason.firstResponseMinutes, minutes > 0 else { return "" }
        let minuteUnit = appLocalized("im.reportPeer.unit.minutes", locale: locale)
        let hourUnit = appLocalized("im.reportPeer.unit.hours", locale: locale)
        let span: String
        if minutes < 60 { span = "\(minutes) " + minuteUnit }
        else if minutes % 60 == 0 { span = "\(minutes / 60) " + hourUnit }
        else { span = "\(minutes / 60) " + hourUnit + " \(minutes % 60) " + minuteUnit }
        let prefix = appLocalized(reason.emergency ? "im.reportPeer.response.urgentPrefix" : "im.reportPeer.response.prefix", locale: locale)
        return prefix + span + appLocalized("im.reportPeer.response.suffix", locale: locale)
    }
}

/// `isBizOk` (`utils/response-shape.js`): a business success is `code` 200, as a number or the string `"200"`.
private func communityReportBusinessOK(_ root: [String: Any]?) -> Bool {
    if let code = root?["code"] as? Int { return code == 200 }
    if let code = root?["code"] as? String { return code == "200" }
    return false
}

/// L09-093: the mini program keeps the sheet mounted, so closing on 提交结果未知 and opening the same
/// person again stays on that result and replays the same request id.
private struct CommunityMemberReportUnknownPending {
    let memberID: Int
    let requestID: String
    let policyVersion: String
    let reasons: [CommunityMemberReportReason]
    let reason: CommunityMemberReportReason
    let detail: String
}

@MainActor private enum CommunityMemberReportUnknownStore {
    static var pending: CommunityMemberReportUnknownPending?
}

/// `index.wxml` of the MP report sheet: loading / loadfail / pick / form / busy / ok / fail / unknown.
@MainActor struct CommunityMemberReportSheet: View {
    let memberID: Int
    @Environment(\.communityMemberReportContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    private enum Stage: Equatable { case loading, loadFailed(String), pick, form, busy, ok(String), failed(String), unknown }
    @State private var stage: Stage = .loading
    @State private var policyVersion = ""
    @State private var reasons: [CommunityMemberReportReason] = []
    @State private var reason: CommunityMemberReportReason?
    /// Option-sheet radio (`cy-option-sheet`, not immediate). 下一步 stays disabled until a row is chosen.
    /// Reopening the list (换个原因) clears it, the same way `show` resets `picked` to -1.
    @State private var pickedCode: String?
    @State private var detail = ""
    @State private var detailError: String?
    /// `_requestId`: kept for a replay of the same content (unknown → 再试一次), cleared when reason or text changes.
    @State private var requestID = ""
    @State private var loadSequence = 0

    init(memberID: Int) {
        self.memberID = memberID
        if let pending = CommunityMemberReportUnknownStore.pending, pending.memberID == memberID {
            _stage = State(initialValue: .unknown)
            _policyVersion = State(initialValue: pending.policyVersion)
            _reasons = State(initialValue: pending.reasons)
            _reason = State(initialValue: pending.reason)
            _detail = State(initialValue: pending.detail)
            _requestID = State(initialValue: pending.requestID)
        }
    }

    // Same request flow as the MP report sheet. The reason list is a radio plus 下一步 (not an immediate tap).
    // 提交 stays in the toolbar. Load-failed and result states stay ContentUnavailableView.
    var body: some View {
        NavigationStack {
            Form { content }
            .socialLiquidCanvas()
            .navigationTitle(Text("im.chat.more.reportPeer"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Text("im.reportPeer.cancel") }
                        .disabled(stage == .busy || stage == .loading)
                        .accessibilityIdentifier("im.reportPeer.close")
                }
                if stage == .pick {
                    ToolbarItem(placement: .confirmationAction) {
                        Button { confirmPickedReason() } label: {
                            Text(verbatim: locale.pick("下一步", "Next"))
                        }
                        .disabled(pickedCode == nil)
                        .accessibilityIdentifier("im.reportPeer.next")
                    }
                }
                if stage == .form || stage == .busy {
                    ToolbarItem(placement: .confirmationAction) {
                        if stage == .busy {
                            ProgressView().accessibilityLabel(Text("im.reportPeer.busy"))
                        } else {
                            Button("im.reportPeer.submit") { Task { await submit() } }
                                .accessibilityIdentifier("im.reportPeer.submit")
                        }
                    }
                }
            }
        }
        .interactiveDismissDisabled(stage == .busy || stage == .loading)
        .task { await loadTaxonomy() }
        .accessibilityIdentifier("im.reportPeer.sheet")
    }

    @ViewBuilder private var content: some View {
        switch stage {
        case .loading:
            VStack(alignment: .leading, spacing: 4) {
                Text("im.reportPeer.loading")
                CYSkeleton(variant: .formSection, label: "im.reportPeer.loading")
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowBackground(Color.clear)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("im.reportPeer.loading")
        case .loadFailed(let why):
            result(title: "im.reportPeer.loadFailed.title", why: why, identifier: "im.reportPeer.loadFailed",
                   systemImage: "exclamationmark.triangle") {
                Button("im.reportPeer.retry") { Task { await loadTaxonomy() } }.buttonStyle(.cy(.primary))
                Button("im.reportPeer.cancel") { dismiss() }.buttonStyle(.cy(.secondary))
            }
        case .pick:
            Section {
                ForEach(reasons) { option in
                    let selected = pickedCode == option.code
                    Button { pickedCode = option.code } label: {
                        HStack {
                            Text(verbatim: option.label).foregroundStyle(.primary)
                            Spacer()
                            if selected {
                                Image(systemName: "checkmark")
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityIdentifier("im.reportPeer.reason." + option.code)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        case .form:
            form
        case .busy:
            Text("im.reportPeer.busy")
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("im.reportPeer.busy")
        case .ok(let receipt):
            result(title: "im.reportPeer.ok.title",
                   why: (receipt.isEmpty ? "" : appLocalized("im.reportPeer.ok.receiptPrefix", locale: locale) + receipt + appLocalized("im.reportPeer.ok.receiptSuffix", locale: locale))
                        + appLocalized("im.reportPeer.ok.sub", locale: locale),
                   identifier: "im.reportPeer.ok", systemImage: "checkmark.circle") {
                Button("im.reportPeer.ok.done") { dismiss() }.buttonStyle(.cy(.primary))
            }
        case .failed(let why):
            result(title: "im.reportPeer.failed.title", why: why, identifier: "im.reportPeer.failed",
                   systemImage: "xmark.octagon") {
                Button("im.reportPeer.backToForm") { stage = .form }.buttonStyle(.cy(.primary))
                Button("im.reportPeer.cancel") { dismiss() }.buttonStyle(.cy(.secondary))
            }
        case .unknown:
            result(title: "im.reportPeer.unknown.title", why: appLocalized("im.reportPeer.unknown.why", locale: locale),
                   identifier: "im.reportPeer.unknown", systemImage: "questionmark.circle") {
                Button("im.reportPeer.unknown.retry") { Task { await submit() } }.buttonStyle(.cy(.primary))
                Button("im.reportPeer.unknown.later") { dismiss() }.buttonStyle(.cy(.secondary))
            }
        }
    }

    @ViewBuilder private var form: some View {
        Section {
            Text(verbatim: appLocalized("im.reportPeer.reasonPrefix", locale: locale) + (reason?.label ?? ""))
            Button("im.reportPeer.changeReason") {
                pickedCode = nil
                stage = .pick
            }
            .disabled(stage == .busy)
        } footer: {
            if let picked = reason, case let note = CommunityMemberReportTaxonomy.responseText(picked, locale: locale), !note.isEmpty {
                Text(verbatim: note)
            }
        }
        Section {
            TextField(text: $detail, prompt: Text("im.reportPeer.detailPlaceholder"), axis: .vertical) {
                Text("im.reportPeer.detailLabel")
            }
            .lineLimit(4...10)
            .disabled(stage == .busy)
            .onChange(of: detail) { _, _ in
                // Restoring 提交结果未知 writes the saved text without minting a new request id.
                guard stage == .form else { return }
                requestID = ""
                detailError = nil
            }
            .accessibilityIdentifier("im.reportPeer.detail")
        } header: {
            Text("im.reportPeer.detailLabel")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let message = detailError {
                    Text(verbatim: message).foregroundStyle(CYColor.dangerText)
                        .accessibilityIdentifier("im.reportPeer.detailError")
                }
                Text(verbatim: "\(detail.count)/\(CommunityMemberReportDraft.descriptionMax)").accessibilityLabel(Text("a11y.value.characters \(Int(detail.count)) \(Int(CommunityMemberReportDraft.descriptionMax))")).monospacedDigit()
                Text("im.reportPeer.anonymous")
            }
        }
    }

    private func result<Actions: View>(title: LocalizedStringKey, why: String, identifier: String, systemImage: String,
                                       @ViewBuilder actions: () -> Actions) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            if !why.isEmpty { Text(verbatim: why) }
        } actions: {
            actions()
        }
        .accessibilityIdentifier(identifier)
    }

    /// 下一步 on the reason list. Choosing a different code drops the replay id (`onReasonSelect`).
    private func confirmPickedReason() {
        guard let code = pickedCode, let option = reasons.first(where: { $0.code == code }) else { return }
        if option.code != reason?.code { requestID = "" }
        reason = option
        detailError = nil
        stage = .form
    }

    /// `loadTaxonomy` (index.js). A newer load wins (BL-218 sequence).
    /// HTTP 200 with a bad body uses the taxonomy sentence. Any other status uses the network sentence,
    /// because the request client sends non-200 to `successStatusAbnormal`.
    private func loadTaxonomy() async {
        if stage == .unknown, CommunityMemberReportUnknownStore.pending?.memberID == memberID { return }
        CommunityMemberReportUnknownStore.pending = nil
        loadSequence += 1
        let sequence = loadSequence
        guard memberID > 0 else { stage = .loadFailed(appLocalized("im.reportPeer.invalidTarget", locale: locale)); return }
        guard let context, let client = context.client(), let transport = context.transport() else {
            stage = .loadFailed(appLocalized("im.reportPeer.loadFailed.network", locale: locale)); return
        }
        stage = .loading
        pickedCode = nil
        do {
            let request = try client.taxonomyRequest(token: context.token())
            let (data, status) = try await transport.send(request)
            guard sequence == loadSequence else { return }
            guard status == 200 else {
                stage = .loadFailed(appLocalized("im.reportPeer.loadFailed.network", locale: locale)); return
            }
            guard let taxonomy = CommunityMemberReportTaxonomy.decode(data) else {
                stage = .loadFailed(appLocalized("im.reportPeer.loadFailed.taxonomy", locale: locale)); return
            }
            policyVersion = taxonomy.policyVersion
            reasons = taxonomy.reasons
            stage = .pick
        } catch {
            guard sequence == loadSequence else { return }
            stage = .loadFailed(appLocalized("im.reportPeer.loadFailed.network", locale: locale))
        }
    }

    /// `submit`: HTTP 200 and a business code other than 200 → 举报没有提交成功, with the server message and a new key.
    /// Any other HTTP status, and a transport failure, → 提交结果未知. The request client routes non-200 to
    /// `successStatusAbnormal`, which this sheet treats as unknown, and the same key is kept for 再试一次.
    private func submit() async {
        guard stage != .busy, let reason else { return }
        let text = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { detailError = appLocalized("im.reportPeer.detailRequired", locale: locale); stage = .form; return }
        guard text.count <= CommunityMemberReportDraft.descriptionMax else {
            detailError = appLocalized("im.reportPeer.detailTooLong", locale: locale); stage = .form; return
        }
        guard let context, let client = context.client(), let transport = context.transport(), let token = context.token() else {
            // A replay that is still 提交结果未知 must keep its request id. The login gate does not replace that result.
            if case .unknown = stage { return }
            stage = .failed(appLocalized("im.reportPeer.signInRequired", locale: locale)); return
        }
        if requestID.isEmpty {
            requestID = CommunityMemberReportDraft.requestID(targetType: .member, targetID: memberID,
                nowMillis: Int(Date().timeIntervalSince1970 * 1000), random: String(UUID().uuidString.lowercased().filter(\.isLetter).prefix(8)))
        }
        let draft: CommunityMemberReportDraft
        do {
            draft = try CommunityMemberReportDraft(targetType: .member, targetID: memberID, reasonCode: reason.code,
                                                   policyVersion: policyVersion, description: text, requestID: requestID)
        } catch {
            clearUnknownPending()
            requestID = ""
            stage = .failed(appLocalized("im.reportPeer.failed.default", locale: locale)); return
        }
        stage = .busy
        do {
            let request = try client.submitRequest(draft, token: token)
            // `client.submit(_:token:)` drops the receipt id and the server message the MP shows, so the sheet
            // sends the client's own request through the session transport.
            let (data, status) = try await transport.send(request)
            let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            if status == 200, communityReportBusinessOK(root) {
                clearUnknownPending()
                requestID = ""
                let id = (root?["data"] as? [String: Any])?["id"]
                stage = .ok(id.map { "\($0)" } ?? "")
            } else if status == 200 {
                clearUnknownPending()
                requestID = ""
                let message = (root?["msg"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                stage = .failed(message ?? appLocalized("im.reportPeer.failed.default", locale: locale))
            } else {
                noteUnknown()
            }
        } catch {
            noteUnknown()
        }
    }

    private func noteUnknown() {
        if let reason {
            CommunityMemberReportUnknownStore.pending = CommunityMemberReportUnknownPending(
                memberID: memberID, requestID: requestID, policyVersion: policyVersion,
                reasons: reasons, reason: reason, detail: detail)
        }
        stage = .unknown
    }

    private func clearUnknownPending() {
        if CommunityMemberReportUnknownStore.pending?.memberID == memberID {
            CommunityMemberReportUnknownStore.pending = nil
        }
    }
}
