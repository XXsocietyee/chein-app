import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import L06Messages

@MainActor struct SquareWorkspaceView: View {
    @Bindable var coordinator: SquareWorkspaceCoordinator
    var initialPostID: Int? = nil
    var initialLane: SquareWorkspaceLane = .legacy
    @State private var editReady = false
    @State private var draft = SquareWorkspaceDraft()
    @State private var lane: SquareWorkspaceLane = .legacy
    @State private var issue = false
    @State private var showsReview = false
    @State private var acceptsGuideline = false
    @State private var localMedia = SquarePostLocalMediaPresentation()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var toastMessage: LocalizedStringKey?
    @State private var referenceType = "ACTIVITY"
    @State private var options: [SquareWorkspaceOption] = []
    @State private var locationReview: SquareWorkspacePost?
    @State private var showsDrafts = false
    @State private var showsActivityPicker = false
    @Environment(\.squareCompletedActivities) private var completedActivities
    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        Task { do { try await action() } catch { issue = true } }
    }
    private func readHistory(postID: Int) {
        do {
            let intent = try coordinator.prepareRevisions(postID: postID)
            Task {
                do { _ = try await coordinator.revisions(intent) }
                catch is CancellationError { }
                catch { issue = true }
            }
        } catch { issue = true }
    }
    var body: some View {
        // Disable editor actions, not the scroll container: busy content must remain readable.
        Form {
            Group {
                Section {
                    Text("squareWorkspace.boundary").font(.footnote)
                    Text(LocalizedStringKey(coordinator.status)).accessibilityIdentifier("squareWorkspace.status")
                    Picker("squareWorkspace.lane", selection: $lane) {
                        Text("squareWorkspace.legacy").tag(SquareWorkspaceLane.legacy)
                        Text("squareWorkspace.v1").tag(SquareWorkspaceLane.communityV1)
                    }.disabled(draft.postID != nil).accessibilityIdentifier("squareWorkspace.lane")
                    TextEditor(text: $draft.body).frame(minHeight: 130)
                        .accessibilityLabel(Text("squareWorkspace.body")).accessibilityIdentifier("squareWorkspace.body")
                    if draft.postID != nil {
                        // The post id, version and raw lifecycle code are wire facts; the author reads the status in words.
                        VStack(alignment: .leading, spacing: 2) {
                            Text("squareWorkspace.editingSaved")
                            if draft.expectedVersion != nil, let key = SquareWorkspaceCloudDraftSummary.statusKey(draft.sourceLifecycle) {
                                Text(key).font(.caption).foregroundStyle(.secondary)
                            } else if draft.expectedVersion == nil {
                                Text("squareWorkspace.legacy").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("squareWorkspace.editingSaved")
                    }
                }
                Section("squareWorkspace.media") {
                    SquarePostLocalMediaPreview(model: localMedia)
                    Button {
                        do {
                            try coordinator.refreshLocal()
                            localMedia.beginPicker(scope: try localMediaScope())
                        } catch { localMedia.invalidate(); issue = true }
                    } label: { SquarePostLocalMediaPickerLabel() }
                        .accessibilityIdentifier("squareWorkspace.selectPhoto")
                    if let selected = localMedia.imageUpload {
                        Button("squareWorkspace.upload") {
                            run {
                                guard localMediaScopeIsCurrent(selected.scope),
                                      localMedia.isCurrentUpload(selected) else { throw SquareWorkspaceFailure.sessionChanged }
                                // QA-589: the picture leaves the phone without place, time and device.
                                let bytes: Data = selected.bytes, mimeType: String = selected.mimeType
                                guard let file = await Task.detached(operation: { L06PictureFile.safeToSend(bytes, mimeType: mimeType) }).value else {
                                    throw SquareWorkspaceFailure.invalid
                                }
                                guard localMediaScopeIsCurrent(selected.scope),
                                      localMedia.isCurrentUpload(selected) else { throw SquareWorkspaceFailure.sessionChanged }
                                let result = try await coordinator.upload(bytes: file.data, mimeType: file.mimeType,
                                    lane: selected.scope.lane, workflowID: selected.scope.draftID, explicitIntent: true)
                                // Never attach a late acknowledgment to another draft/account/lane.
                                guard localMediaScopeIsCurrent(selected.scope) else { throw SquareWorkspaceFailure.sessionChanged }
                                guard localMedia.applyUploadAcknowledgment(selected, apply: { draft.media.append(result) }) else {
                                    throw SquareWorkspaceFailure.staleReview
                                }
                            }
                        }.disabled(!coordinator.grants.live || !coordinator.grants.media || coordinator.busy || draft.media.count >= 6).accessibilityIdentifier("squareWorkspace.upload")
                    }
                    if localMedia.hasSelection {
                        Button("squareWorkspace.removeSelected", role: .destructive) { localMedia.remove() }
                            .accessibilityIdentifier("squarePostLocalMedia.remove")
                    }
                    ForEach(draft.media) { item in
                        VStack(alignment: .leading) {
                            // The storage key is shown for review but not read aloud (same as the club composer).
                            Text(item.objectKey).lineLimit(2).accessibilityHidden(true)
                            Text(item.existingMediaID != nil ? "squareWorkspace.existingMedia" : item.hasProof ? "squareWorkspace.proofReady" : "squareWorkspace.legacyMedia").font(.caption)
                            Button(role: .destructive) { draft.media.removeAll { $0.id == item.id } } label: {
                                Text("squareWorkspace.remove")
                                    .frame(minHeight: 44, alignment: .leading)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain).foregroundStyle(CYDS.Tone.danger)
                            .accessibilityLabel(Text("a11y.label.removeImage \(mediaPosition(item))"))
                        }.accessibilityIdentifier("squareWorkspace.media.\(item.id)")
                    }
                    if draft.postID != nil && lane == .legacy { Text("squareWorkspace.editMediaRetained").font(.caption) }
                }
                Section("squareWorkspace.reference") {
                    Picker("squareWorkspace.referenceType", selection: $referenceType) {
                        ForEach(["ACTIVITY", "TOPIC", "ROUTE", "CLUB", "POI"], id: \.self) { Text(LocalizedStringKey("squareWorkspace.type." + $0)).tag($0) }
                    }
                    if let reference = draft.reference { Text("\(reference.type) #\(reference.id)"); Button("squareWorkspace.removeReference") { draft.removeReference() } }
                    // Mini `activity-picker`: attach a finished play (shown only when the completed-play read exists).
                    if let completedActivities, referenceType == "ACTIVITY" {
                        Button { showsActivityPicker = true } label: { Label { Text("activityPicker.entry", tableName: "SocialParity") } icon: { Image(systemName: "flag.checkered") } }
                            .disabled(!coordinator.grants.live)
                            .accessibilityIdentifier("squareWorkspace.activityPicker")
                            .cyLayeredSheet(isPresented: $showsActivityPicker) {
                                CYSquareActivityPicker(provider: completedActivities) { draft.reference = .init(type: "ACTIVITY", id: $0.id) }
                            }
                    }
                    Button("squareWorkspace.loadReferences") { run { options = try await coordinator.referenceOptions(type: referenceType) } }.disabled(!coordinator.grants.live)
                    ForEach(options) { option in
                        Button(option.name) {
                            if referenceType == "MEMBER" {
                                if !draft.mentionedMemberIDs.contains(option.id) { draft.mentionedMemberIDs.append(option.id) }
                            } else { draft.reference = .init(type: referenceType, id: option.id) }
                            if referenceType == "POI" { draft.address = option.name; draft.cityCode = option.cityCode }
                            options = []
                        }
                    }
                    Text("squareWorkspace.communityIdentity").font(.caption)
                }
                Section("squareWorkspace.location") {
                    TextField("squareWorkspace.place", text: Binding(get: { draft.address ?? "" }, set: { draft.address = $0.isEmpty ? nil : $0 }))
                    TextField("squareWorkspace.city", text: Binding(get: { draft.cityCode ?? "" }, set: { draft.cityCode = $0.isEmpty ? nil : $0 }))
                    Text("squareWorkspace.noCoordinates").font(.caption)
                    Button("squareWorkspace.clearLocation") { draft.address = nil; draft.cityCode = nil }
                    if let post = coordinator.lastPost, post.lane == .communityV1 {
                        Button("squareWorkspace.withdrawLocation", role: .destructive) { locationReview = post }
                            .disabled(!coordinator.grants.live).accessibilityIdentifier("squareWorkspace.withdraw")
                    }
                }
                if lane == .communityV1 { policyControls }
                Section("squareWorkspace.actions") {
                    Button("squareWorkspace.saveLocal") { run { try coordinator.saveLocal(draft, lane: lane) } }.accessibilityIdentifier("squareWorkspace.saveLocal")
                    Button("squareWorkspace.saveServer") { run { try await coordinator.saveServer(draft); if let resumed = coordinator.local.last(where: { $0.draft.postID == coordinator.lastPost?.id && !$0.pending && $0.receipt == nil }) { draft = resumed.draft } } }.disabled(!coordinator.grants.live || coordinator.busy || localMedia.hasSelection).accessibilityIdentifier("squareWorkspace.saveServer")
                    Button("squareWorkspace.review") { run { _ = try await coordinator.prepare(draft, lane: lane); acceptsGuideline = false; showsReview = true } }
                        .disabled(!coordinator.grants.live || coordinator.busy || localMedia.hasSelection).accessibilityIdentifier("squareWorkspace.review")
                    Button("squareWorkspace.newDraft") { draft = .init(); coordinator.cancelReview(); localMedia.invalidate() }
                        .accessibilityIdentifier("squareWorkspace.newDraft")
                }
                Section("squareWorkspace.localDrafts") {
                    ForEach(coordinator.local) { entry in
                        VStack(alignment: .leading) {
                            Group {
                                if entry.draft.body.isEmpty { Text("squareWorkspace.untitled") }
                                else { Text(verbatim: entry.draft.body) }
                            }.lineLimit(2).accessibilityIdentifier("squareWorkspace.local.\(entry.id)")
                            if entry.pending { Text("squareWorkspace.pending").font(.caption) }
                            Button { run { let resumed = try await coordinator.resume(entry); draft = resumed; lane = entry.lane; coordinator.cancelReview() } } label: {
                                Text("squareWorkspace.resume").frame(minHeight: 44, alignment: .leading).contentShape(.rect)
                            }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("squareWorkspace.resume.\(entry.id)")
                            Button(role: .destructive) {
                                run {
                                    try coordinator.discard(entry)
                                    toastMessage = "square.workspace.draftDeleted.toast"
                                }
                            } label: {
                                Text("squareWorkspace.discard").frame(minHeight: 44, alignment: .leading).contentShape(.rect)
                            }
                                .buttonStyle(.plain).disabled(entry.pending)
                                .accessibilityIdentifier("squareWorkspace.discard.\(entry.id)")
                        }
                    }
                }
                Section("squareWorkspace.serverDrafts") {
                    Button("squareWorkspace.refreshServer") { run { try await coordinator.loadServer() } }.disabled(!coordinator.grants.live)
                    ForEach(coordinator.server) { post in
                        VStack(alignment: .leading) {
                            SquareWorkspaceCloudDraftSummary(post: post)
                            // Borderless: a Form row with several default buttons fires all of them on one tap.
                            Button { run { draft = try post.editableDraft(); lane = .communityV1 } } label: {
                                Text("squareWorkspace.resume").frame(minHeight: 44, alignment: .leading).contentShape(.rect)
                            }
                            .buttonStyle(.cy(.text, fullWidth: false))
                            Button { readHistory(postID: post.id) } label: {
                                Text("squareWorkspace.revisions").frame(minHeight: 44, alignment: .leading).contentShape(.rect)
                            }
                            .buttonStyle(.cy(.text, fullWidth: false))
                                .accessibilityIdentifier("squareWorkspace.revisions.\(post.id)")
                            Button(role: .destructive) { locationReview = post } label: {
                                Text("squareWorkspace.withdrawLocation").frame(minHeight: 44, alignment: .leading).contentShape(.rect)
                            }
                            .buttonStyle(.plain).foregroundStyle(CYDS.Tone.danger)
                        }
                    }
                    if coordinator.hasMore { CYLoadMoreRow("squareWorkspace.more", isLoading: coordinator.busy) { run { try await coordinator.loadServer(more: true) } } }
                    if coordinator.revisionsLoading { CYSkeleton(variant: .row, label: "cy.state.loading").listRowBackground(Color.clear) }
                    if coordinator.revisionPostID != nil, let data = coordinator.revisionData {
                        SquareWorkspaceRevisionList(rows: SquareWorkspaceRevisionRow.rows(from: data))
                            .accessibilityIdentifier("squareWorkspace.revisions")
                    }
                }
            }.disabled(coordinator.busy || (initialPostID != nil && !editReady))
        }
        .cyPageTitle("squareWorkspace.title")
        .scrollContentBackground(.hidden)
        .socialLiquidCanvas()
        .toolbar {
            // Mini `cy-post-drafts` entry on the composer.
            ToolbarItem(placement: .topBarTrailing) {
                Button { try? coordinator.refreshLocal(); showsDrafts = true } label: {
                    Label { Text("drafts.title", tableName: "SocialParity") } icon: { Image(systemName: "doc.on.doc") }
                }
                .accessibilityIdentifier("squareWorkspace.draftsSheet")
            }
        }
        .cyLayeredSheet(isPresented: $showsDrafts) {
            CYSquarePostDraftsSheet(
                loading: false,
                drafts: coordinator.local.map { .init(id: $0.id, summary: $0.draft.body, updatedAt: $0.updatedAt, locked: $0.pending) },
                onSelect: { id in
                    guard let entry = coordinator.local.first(where: { $0.id == id }) else { return }
                    run { let resumed = try await coordinator.resume(entry); draft = resumed; lane = entry.lane; coordinator.cancelReview() }
                },
                onDelete: { id in
                    guard let entry = coordinator.local.first(where: { $0.id == id }), !entry.pending else { return }
                    run { try coordinator.discard(entry) }
                })
        }
        .task(id: initialPostID) {
            do {
                try coordinator.refreshLocal()
                if let initialPostID { lane = initialLane; draft = try await coordinator.editableDraft(postID: initialPostID, lane: initialLane); editReady = true }
            } catch { issue = true }
        }
        .cySheet(item: Binding(get: { localMedia.pickerRequest }, set: { if $0 == nil { localMedia.cancelPicker() } })) { request in Group {
            SquarePostLocalMediaPicker(request: request) { provider, captured in
                // Reuse the existing image-only byte bound; it is not a video rule.
                _ = localMedia.accept(provider: provider, request: captured, maximumImageBytes: SquareWorkspaceService.maximumUploadImageBytes,
                    scopeIsCurrent: { localMediaScopeIsCurrent(captured.scope) })
            }
        }.cySheet() }
        .onDisappear { localMedia.invalidate(); coordinator.clearRevisions() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { localMedia.invalidate(); coordinator.clearRevisions() } }
        .onChange(of: draft.workflowID) { _, _ in localMedia.invalidate(); coordinator.clearRevisions() }
        .onChange(of: coordinator.session) { _, _ in localMedia.invalidate(); coordinator.clearRevisions() }
        .onChange(of: coordinator.status) { _, status in
            if status == "squareWorkspace.sessionChanged" { localMedia.invalidate() }
        }
        .onChange(of: draft) { _, _ in coordinator.cancelReview() }
        .onChange(of: lane) { _, _ in coordinator.cancelReview(); options = []; localMedia.invalidate(); coordinator.clearRevisions() }
        .cyToast(message: $toastMessage, tone: .info)
        .cyDialogSheet(Text(verbatim: appLocalized("squareWorkspace.issue", locale: locale)), isPresented: $issue) {
            Button { issue = false } label: { Text(verbatim: appLocalized("squareWorkspace.close", locale: locale)) }
        } message: {
            Text(verbatim: appLocalized("squareWorkspace.issueDetail", locale: locale))
        }
        .cyDialogSheet(
            Text(verbatim: appLocalized("squareWorkspace.withdrawConfirm", locale: locale)),
            isPresented: Binding(get: { locationReview != nil }, set: { if !$0 { locationReview = nil } }),
            titleVisibility: .visible,
            presenting: locationReview
        ) { post in
            Button(role: .destructive) {
                locationReview = nil
                run { try await coordinator.withdrawLocation(reviewed: post, explicitIntent: true) }
            } label: {
                Text(verbatim: appLocalized("squareWorkspace.withdrawLocation", locale: locale))
            }
            Button(role: .cancel) { locationReview = nil } label: {
                Text(verbatim: appLocalized("action.cancel", locale: locale))
            }
        }
        .cySheet(isPresented: $showsReview, onDismiss: { coordinator.cancelReview() }) { Group {
            if let review = coordinator.review {
                NavigationStack {
                    Form {
                        Text(review.draft.body)
                        Text("squareWorkspace.reviewDetail")
                        if let guideline = review.guideline {
                            Text("#\(guideline.id)")
                            Text(String(data: guideline.raw, encoding: .utf8) ?? "")
                            Toggle("squareWorkspace.acceptGuideline", isOn: $acceptsGuideline).accessibilityIdentifier("squareWorkspace.acceptGuideline")
                        }
                        Button("squareWorkspace.confirm") {
                            run { try await coordinator.confirm(review, unchangedDraft: draft, acceptCurrentGuideline: acceptsGuideline); showsReview = false }
                        }.disabled(review.lane == .communityV1 && (!acceptsGuideline || !coordinator.grants.legal)).accessibilityIdentifier("squareWorkspace.confirm")
                        Button("squareWorkspace.cancel", role: .cancel) { showsReview = false; coordinator.cancelReview() }
                    }
                    .scrollContentBackground(.hidden)
                    .cyLiquidCanvas()
                    .navigationTitle("squareWorkspace.review").navigationBarTitleDisplayMode(.inline)
                }
            } else { Text("squareWorkspace.staleReview") }
        }.cySheet() }
    }
    private func mediaPosition(_ item: SquareWorkspaceMedia) -> Int {
        (draft.media.firstIndex { $0.id == item.id } ?? 0) + 1
    }
    private func localMediaScope() throws -> SquarePostLocalMediaScope {
        try .init(session: coordinator.session, draftID: draft.workflowID, lane: lane)
    }
    private func localMediaScopeIsCurrent(_ scope: SquarePostLocalMediaScope) -> Bool {
        guard scope.session == coordinator.session, scope.draftID == draft.workflowID, scope.lane == lane else { return false }
        do { try coordinator.refreshLocal(); return true } catch { return false }
    }
    private var policyControls: some View {
        Section("squareWorkspace.policy") {
            Picker("squareWorkspace.audience", selection: $draft.audience) {
                ForEach(["PUBLIC", "FOLLOWERS", "PRIVATE"] + (draft.communityID == nil ? [] : ["COMMUNITY"]), id: \.self) { Text(LocalizedStringKey("squareWorkspace.policy." + $0)).tag($0) }
            }
            Picker("squareWorkspace.comments", selection: $draft.commentPolicy) {
                ForEach(["EVERYONE", "FOLLOWERS", "MENTIONED", "OFF"] + (draft.communityID == nil ? [] : ["MEMBERS"]), id: \.self) { Text(LocalizedStringKey("squareWorkspace.policy." + $0)).tag($0) }
            }
            Toggle("squareWorkspace.replyApproval", isOn: $draft.replyApprovalEnabled)
            Toggle("squareWorkspace.slowMode", isOn: Binding(get: { draft.slowModeSeconds > 0 }, set: { draft.slowModeSeconds = $0 ? 30 : 0 }))
            Picker("squareWorkspace.disclosure", selection: $draft.disclosureType) {
                ForEach(["NONE", "SPONSORED", "GIFTED", "MERCHANT_OWNER", "MERCHANT_EMPLOYEE"], id: \.self) { Text(LocalizedStringKey("squareWorkspace.policy." + $0)).tag($0) }
            }
            ForEach(["DANGEROUS_ACTIVITY", "SENSITIVE_CONTENT", "FLASHING_IMAGES", "SPOILER", "TEMPORARY_CLOSURE", "ACCESSIBILITY_LIMIT", "WEATHER_RISK"], id: \.self) { label in
                Toggle(LocalizedStringKey("squareWorkspace.safety." + label), isOn: Binding(get: { draft.safetyLabels.contains(label) }, set: { enabled in
                    if enabled && draft.safetyLabels.count < 5 { draft.safetyLabels.append(label) }
                    else if !enabled { draft.safetyLabels.removeAll { $0 == label } }
                }))
            }
            Button("squareWorkspace.chooseMentions") { referenceType = "MEMBER"; run { options = try await coordinator.referenceOptions(type: "MEMBER") } }
            ForEach(draft.mentionedMemberIDs, id: \.self) { id in
                Button { draft.mentionedMemberIDs.removeAll { $0 == id } } label: { Text(verbatim: "#\(id) −") }
                    .accessibilityLabel(Text("a11y.label.removeMention \(id)"))
            }
        }
    }
}

/// One cloud-draft row: the draft's own text (or 未命名草稿) and its status in words.
/// The raw post id, version and lifecycle code are engineering facts, so a player never reads them.
struct SquareWorkspaceCloudDraftSummary: View {
    let post: SquareWorkspacePost

    private var draftText: String {
        let draft = try? post.editableDraft(lane: post.lane)
        return draft?.body.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    private var statusKey: LocalizedStringKey? { Self.statusKey(post.lifecycle) }

    /// Lifecycle code → the post-card status words; an unknown code is left out instead of printed raw.
    static func statusKey(_ raw: String?) -> LocalizedStringKey? {
        guard let raw else { return nil }
        if raw == "PUBLISHED" { return "square.xcx.lifecycle.PUBLISHED" }
        guard let known = SquarePostCardFacts.Lifecycle(rawValue: raw) else { return nil }
        return LocalizedStringKey("square.xcx.lifecycle." + known.rawValue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Group {
                if draftText.isEmpty { Text("squareWorkspace.untitled") }
                else { Text(verbatim: draftText) }
            }
            .lineLimit(2)
            if let statusKey {
                Text(statusKey).font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("squareWorkspace.cloud.\(post.id)")
    }
}

/// One entry of `GET /api/v1/community/posts/{id}/revisions`: the text the author wrote and, when the server sends them,
/// the version number and the time. The raw JSON is never shown.
struct SquareWorkspaceRevisionRow: Identifiable {
    let id: Int
    let version: Int?
    let date: Date?
    let body: String

    static func rows(from data: Data) -> [SquareWorkspaceRevisionRow] {
        guard let array = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return [] }
        var result: [SquareWorkspaceRevisionRow] = []
        for (index, row) in array.enumerated() {
            let text = (row["body"] ?? row["contents"] ?? row["content"]) as? String ?? ""
            let version = (row["version"] ?? row["revision"]) as? Int
            let stamp = (row["createdAt"] ?? row["createTime"] ?? row["updatedAt"]) as? String
            result.append(.init(id: index, version: version, date: stamp.flatMap(parseDate),
                                body: text.trimmingCharacters(in: .whitespacesAndNewlines)))
        }
        return result
    }

    private static func parseDate(_ value: String) -> Date? {
        let full = ISO8601DateFormatter()
        full.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = full.date(from: value) { return date }
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: value) { return date }
        let local = ISO8601DateFormatter()
        local.formatOptions = [.withFullDate, .withTime, .withDashSeparatorInDate, .withColonSeparatorInTime]
        local.timeZone = TimeZone.current
        return local.date(from: value.replacingOccurrences(of: " ", with: "T"))
    }
}

/// 修改历史: each revision as its own row (version · time, then the text), newest order as the server sends it.
struct SquareWorkspaceRevisionList: View {
    let rows: [SquareWorkspaceRevisionRow]

    var body: some View {
        if rows.isEmpty {
            Text("squareWorkspace.revisions.empty").font(.footnote).foregroundStyle(.secondary)
        } else {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if let version = row.version { Text("squareWorkspace.revisions.version \(version)") }
                        if let date = row.date { Text(date, format: .dateTime.month().day().hour().minute()) }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    Group {
                        if row.body.isEmpty { Text("squareWorkspace.untitled") }
                        else { Text(verbatim: row.body) }
                    }
                    .lineLimit(4)
                    .textSelection(.enabled)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
