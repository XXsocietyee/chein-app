import SwiftUI
import PhotosUI

/// G2-wp-money WP-03 (MISSING-PAGE component): 「认领已有门店」, mini-program `pages/merchant/components/merchant-claim-sheet`
/// opened from the merchant apply intro (apply/index.wxml:30). Status read `GET /api/merchant/claims/status`, public store
/// search `POST /api/merchant/list {name}`, and `POST /api/merchant/claims/submit`. The China production capability
/// keeps the submit closed (`admitsMerchantOpsWp03`); there the form points to the mini-program instead of a button
/// that can only fail.
@MainActor struct MerchantClaimSheet: View {
    @ObservedObject var model: MerchantOnboardingModel
    let openMerchant: (() -> Void)?
    @Environment(\.merchantOpsWp03Bridge) private var bridge
    @Environment(\.dismiss) private var dismiss

    private enum Phase: Equatable { case loading, failed(MerchantClaimFlow.SubmitFailure?), ready }
    @State private var phase: Phase = .loading
    @State private var state: MerchantClaimFlow.State = .none
    @State private var keyword = ""
    @State private var searching = false
    @State private var searched = false
    @State private var searchFailure: String??
    @State private var candidates: [MerchantClaimSearchCandidate] = []
    @State private var picked: MerchantClaimSearchCandidate?
    @State private var form = MerchantClaimFlow.Form()
    @State private var requestID: String?
    @State private var submitting = false
    @State private var formProblem: MerchantClaimFlow.SubmitFailure?
    @State private var photo: PhotosPickerItem?
    @State private var uploading = false
    @State private var loadEpoch = 0
    @State private var searchEpoch = 0

    var body: some View {
        NavigationStack {
            Form { content }
                .navigationTitle(Text("merchantClaim.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("action.cancel") { dismiss() }.accessibilityIdentifier("merchantClaim.close")
                    }
                }
        }
        .task(id: bridge?.token) { await loadStatus() }
        .onChange(of: photo) { _, item in if let item { Task { await addProof(item) } } }
        .interactiveDismissDisabled(submitting || uploading)
        .accessibilityIdentifier("merchantClaim.sheet")
    }

    // MARK: content

    @ViewBuilder private var content: some View {
        switch phase {
        case .loading:
            Section { CYLoadingState() }.accessibilityIdentifier("merchantClaim.loading")
        case .failed(let sentence):
            Section {
                ContentUnavailableView {
                    Label { Text("merchantClaim.loadFailed") } icon: { Image(systemName: "exclamationmark.triangle") }
                } description: {
                    switch sentence {
                    case .sentence(let text)?: Text(verbatim: text)
                    case .key(let key)?: Text(LocalizedStringKey(key))
                    case nil: Text("merchantClaim.statusUnavailable")
                    }
                } actions: {
                    Button { Task { await loadStatus() } } label: { Text("merchantClaim.retry") }
                        .buttonStyle(.cy(.secondary, .m, fullWidth: false))
                        .accessibilityIdentifier("merchantClaim.retry")
                }
            }
        case .ready:
            if state == .none { formSections } else { statusSection }
        }
    }

    @ViewBuilder private var statusSection: some View {
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.sm) {
                if let title = state.titleKey { Text(LocalizedStringKey(title)).cyText(.cardTitle).foregroundStyle(CYColor.textPrimary) }
                if let desc = state.descriptionKey { Text(LocalizedStringKey(desc)).cyText(.body).foregroundStyle(CYColor.textSecondary) }
                if case .rejected(let reason) = state {
                    if let reason { Text("merchantClaim.rejected.reason \(reason)").cyText(.body).foregroundStyle(CYColor.warningText) }
                    else { Text("merchantClaim.rejected.reasonMissing").cyText(.body).foregroundStyle(CYColor.warningText) }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("merchantClaim.status")
        }
        Section {
            switch state {
            case .rejected:
                Button("merchantClaim.restart") { state = .none }.accessibilityIdentifier("merchantClaim.restart")
            case .approved where openMerchant != nil:
                Button("merchantClaim.enterWorkbench") { dismiss(); openMerchant?() }.accessibilityIdentifier("merchantClaim.enterWorkbench")
            default:
                Button("merchantClaim.gotIt") { dismiss() }.accessibilityIdentifier("merchantClaim.gotIt")
            }
        }
    }

    @ViewBuilder private var formSections: some View {
        Section { Text("merchantClaim.intro").cyText(.body).foregroundStyle(CYColor.textSecondary) }
        if let picked { pickedSections(picked) } else { searchSection }
    }

    @ViewBuilder private var searchSection: some View {
        Section {
            HStack {
                TextField("merchantClaim.searchPlaceholder", text: $keyword)
                    .submitLabel(.search)
                    .onSubmit { Task { await search() } }
                    .accessibilityIdentifier("merchantClaim.keyword")
                Button { Task { await search() } } label: { Text(LocalizedStringKey(searching ? "merchantClaim.searching" : "merchantClaim.search")) }
                    .disabled(searching || keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("merchantClaim.search")
            }
            ForEach(candidates) { candidate in
                Button { pick(candidate) } label: { Text(verbatim: candidate.name) }
                    .accessibilityLabel(Text("merchantClaim.pickLabel \(candidate.name)"))
                    .accessibilityIdentifier("merchantClaim.candidate.\(candidate.id)")
            }
            if searched && candidates.isEmpty {
                Text("merchantClaim.noResult").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .accessibilityIdentifier("merchantClaim.noResult")
            }
            if let failure = searchFailure {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text("merchantClaim.searchFailed").cyText(.body).foregroundStyle(CYColor.warningText)
                    if let failure { Text(verbatim: failure).cyText(.meta) } else { Text("merchantClaim.searchFailedSub").cyText(.meta) }
                }
                .accessibilityIdentifier("merchantClaim.searchFailure")
            }
        }
    }

    @ViewBuilder private func pickedSections(_ store: MerchantClaimSearchCandidate) -> some View {
        Section {
            LabeledContent {
                Button("merchantClaim.changeStore") { self.picked = nil; form.merchantID = nil; requestID = nil }
                    .accessibilityIdentifier("merchantClaim.changeStore")
            } label: { Text("merchantClaim.picked \(store.name)") }
            TextField("merchantClaim.contactName", text: limited(\.contactName, 64))
                .textContentType(.name)
                .accessibilityIdentifier("merchantClaim.contactName")
            TextField("merchantClaim.contactPhone", text: limited(\.contactPhone, 32))
                .keyboardType(.phonePad).textContentType(.telephoneNumber)
                .accessibilityIdentifier("merchantClaim.contactPhone")
            TextField("merchantClaim.statement", text: limited(\.statement, 1000), axis: .vertical)
                .lineLimit(3...6)
                .accessibilityIdentifier("merchantClaim.statement")
        }
        Section {
            ForEach(Array(form.proofURLs.enumerated()), id: \.offset) { index, url in
                HStack {
                    CYAsyncImage(url: URL(string: url)) { image in image.resizable().scaledToFill() } placeholder: { Color.secondary.opacity(0.15) }
                        .frame(width: 56, height: 56).clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                    Spacer()
                    Button(role: .destructive) { removeProof(at: index) } label: { Image(systemName: "xmark.circle.fill") }
                        .accessibilityLabel(Text("merchantClaim.removeProof \(index + 1)"))
                        .disabled(submitting || uploading)
                }
            }
            if form.proofURLs.count < MerchantClaimFlow.maxProofs {
                PhotosPicker(selection: $photo, matching: .images, photoLibrary: .shared()) {
                    Label(LocalizedStringKey(uploading ? "merchantClaim.uploading" : "merchantClaim.addProof"), systemImage: "plus")
                }
                .disabled(submitting || uploading || model.isBusy)
                .accessibilityIdentifier("merchantClaim.addProof")
            }
        } header: { Text("merchantClaim.proofHeader") }
        Section {
            if let formProblem {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text("merchantClaim.submitFailedTitle").cyText(.body).foregroundStyle(CYColor.warningText)
                    switch formProblem {
                    case .sentence(let text): Text(verbatim: text).cyText(.meta)
                    case .key(let key): Text(LocalizedStringKey(key)).cyText(.meta)
                    }
                }
                .accessibilityIdentifier("merchantClaim.formProblem")
            }
            if submitOpen {
                Button { Task { await submit() } } label: { Text(LocalizedStringKey(submitting ? "merchantClaim.submitting" : "merchantClaim.submit")) }
                    .disabled(submitting || uploading)
                    .accessibilityIdentifier("merchantClaim.submit")
            } else {
                Label("merchantClaim.submitInMiniProgram", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("merchantClaim.submitClosed")
            }
        }
    }

    // MARK: actions

    /// Production keeps the claim write closed until the owner opens it; TEST hosts send it.
    private var submitOpen: Bool {
        guard let host = bridge?.host else { return false }
        return host != ReviewedAreaSwitch.productionAPIHost
            || ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/merchant/claims/submit")
    }

    private func claimClient() -> (MerchantRound4Client, String)? {
        guard let bridge, let base = bridge.baseURL, let token = bridge.token,
              let configuration = try? APIConfiguration(baseURL: base) else { return nil }
        return (MerchantRound4Client(configuration: configuration, transport: bridge.transport), token)
    }

    /// Form edits mint a new request id on the next submit (MP: same id + other content is IDEMPOTENCY_CONFLICT).
    private func limited(_ field: WritableKeyPath<MerchantClaimFlow.Form, String>, _ limit: Int) -> Binding<String> {
        Binding(get: { form[keyPath: field] }, set: { value in
            let next = String(value.prefix(limit))
            if next != form[keyPath: field] { form[keyPath: field] = next; requestID = nil; formProblem = nil }
        })
    }

    private func loadStatus() async {
        loadEpoch += 1
        let epoch = loadEpoch
        phase = .loading
        guard let pair = claimClient() else { phase = .failed(nil); return }
        let (api, token) = pair
        do {
            let rows = try await api.claimStatusList(token: token)
            guard epoch == loadEpoch else { return }
            state = MerchantClaimFlow.describe(rows); phase = .ready
        } catch {
            guard epoch == loadEpoch, !(error is CancellationError) else { return }
            if let refusal = error as? MPGapServerRefusal, let text = refusal.message?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                phase = .failed(.sentence(text))
            } else if case .key(let key) = MerchantClaimFlow.submitFailure(error), key == "merchantClaim.error.network" {
                phase = .failed(.key(key))
            } else {
                phase = .failed(nil)
            }
        }
    }

    private func search() async {
        let text = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !searching, let pair = claimClient() else { return }
        let (api, token) = pair
        searchEpoch += 1
        let epoch = searchEpoch
        searching = true; searched = false; searchFailure = nil
        defer { if epoch == searchEpoch { searching = false } }
        do {
            let rows = try await api.searchMerchantsForClaim(keyword: text, token: token)
            guard epoch == searchEpoch else { return }
            candidates = Array(rows.filter { $0.id > 0 }.prefix(10)); searched = true
        } catch {
            guard epoch == searchEpoch else { return }
            // A failed search is never shown as 「未找到门店」: that would send the owner to apply again.
            candidates = []
            let sentence = (error as? MPGapServerRefusal)?.message?.trimmingCharacters(in: .whitespacesAndNewlines)
            searchFailure = .some(sentence?.isEmpty == false ? sentence : nil)
        }
    }

    private func pick(_ candidate: MerchantClaimSearchCandidate) {
        picked = candidate
        form.merchantID = candidate.id
        requestID = MerchantClaimFlow.newRequestID()
        formProblem = nil
    }

    private func addProof(_ item: PhotosPickerItem) async {
        defer { photo = nil }
        guard !uploading, form.proofURLs.count < MerchantClaimFlow.maxProofs else { return }
        uploading = true; formProblem = nil
        defer { uploading = false }
        if let url = await model.uploadClaimProof(item) {
            form.proofURLs = Array((form.proofURLs + [url]).prefix(MerchantClaimFlow.maxProofs))
            requestID = nil
        } else {
            formProblem = .key("merchantClaim.error.uploadFailed")
        }
    }

    private func removeProof(at index: Int) {
        guard form.proofURLs.indices.contains(index) else { return }
        form.proofURLs.remove(at: index)
        requestID = nil
    }

    private func submit() async {
        guard !submitting, submitOpen else { return }
        if let key = form.problemKey() { formProblem = .key(key); return }
        let id = requestID ?? MerchantClaimFlow.newRequestID()
        requestID = id
        guard let dto = form.submitDTO(requestID: id), let pair = claimClient() else {
            formProblem = .key("merchantClaim.error.submitFailed"); return
        }
        let (api, token) = pair
        submitting = true; formProblem = nil
        defer { submitting = false }
        do {
            try await api.submitClaim(dto, token: token)
            requestID = nil
            await loadStatus()
        } catch {
            // The same request id is kept so an unchanged retry stays idempotent.
            formProblem = MerchantClaimFlow.submitFailure(error)
        }
    }
}
