import SwiftUI

@MainActor struct ClubWelcomeNoteEntry: View {
    @Environment(\.locale) private var locale
    let club: ClubRecord
    let identity: ClubReadIdentity?
    let access: any ClubOperationsAccess
    let enabled: Bool
    var onConfirmed: ((ClubWelcomeNoteConfirmedReturn) -> Void)? = nil
    @State private var visit: ClubWelcomeNoteVisit?
    @Environment(\.scenePhase) private var scenePhase
    /// MP detail wxml:858: the saved note, or the unset sentence when it is blank.
    private var welcomeNoteText: String {
        let note = club.welcomeNote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return note.isEmpty ? locale.pick("新成员加入后看到的第一段话，未设置", "The first words a new member sees. Not set yet.") : note
    }
    private var welcomeNoteIsSet: Bool {
        !(club.welcomeNote?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }
    var body: some View {
        // MP detail wxml:854-860: one row, title 入会欢迎语, the note or the unset sentence, trailing 去写 / 修改.
        Section {
            Button {
                guard visit == nil, scenePhase == .active, enabled, club.isOwner,
                      let identity, identity.isSignedIn, access.identity == identity else { return }
                visit = ClubWelcomeNoteVisit(clubID: club.id, identity: identity, access: access)
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: locale.pick("入会欢迎语", "Welcome message"))
                        Text(verbatim: welcomeNoteText)
                            .font(.subheadline)
                            .foregroundStyle(CYDS.Tone.text2)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: welcomeNoteIsSet ? locale.pick("修改", "Edit") : locale.pick("去写", "Write"))
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }
            .disabled(!enabled || !club.isOwner || identity == nil || access.identity != identity)
            .accessibilityLabel(Text(verbatim: locale.pick("编辑入会欢迎语", "Edit the welcome message")))
            .accessibilityIdentifier("club.welcome.edit")
        }
        .cySheet(item: Binding(get: { visit }, set: { next in
            if next == nil { visit?.retire() }; visit = next
        })) { opened in
            NavigationStack {
                ClubWelcomeNoteEditor(visit: opened, saved: { _ in
                    guard scenePhase == .active, enabled, club.isOwner, visit?.id == opened.id,
                          opened.matches(clubID: club.id, identity: identity, access: access) else { return }
                    // APPLIED is a historical acknowledgement, never a replacement current value.
                    if let result = ClubWelcomeNoteConfirmedReturn(visit: opened, access: access) { onConfirmed?(result) }
                })
            }.cySheet(detents: [.large]).id(opened.id)
        }
        .onChange(of: identity) { _, _ in retire() }
        .onChange(of: club.id) { _, _ in retire() }
        .onChange(of: club.isOwner) { _, owner in if !owner { retire() } }
        .onChange(of: ObjectIdentifier(access)) { _, _ in retire() }
        .onChange(of: access.welcomeNoteRevision) { _, _ in retire() }
        .onChange(of: access.welcomeNote.map(ObjectIdentifier.init)) { _, _ in retire() }
        .onChange(of: enabled) { _, value in if !value { retire() } }
        .onChange(of: scenePhase) { _, value in if value != .active { retire() } }
        .onDisappear { retire() }
    }
    private func retire() { visit?.retire(); visit = nil }
}

@MainActor struct ClubWelcomeNoteEditor: View {
    @Environment(\.locale) private var locale
    @StateObject private var flow: ClubWelcomeNoteFlow
    @ObservedObject private var visit: ClubWelcomeNoteVisit
    let saved: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirming = false
    init(visit: ClubWelcomeNoteVisit, saved: @escaping (String) -> Void) {
        self.visit = visit
        _flow = StateObject(wrappedValue: ClubWelcomeNoteFlow(clubID: visit.clubID, identity: visit.identity, access: visit.access))
        self.saved = saved
    }
    private var editorDisabled: Bool {
        !visit.isCurrent || !flow.ownerConfirmed || flow.state == .saving || flow.state == .unknown || flow.state == .revoked
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                CYRevolutTextArea(
                    label: locale.pick("入会欢迎语", "Welcome message"),
                    text: $flow.draft,
                    placeholder: locale.pick("比如：欢迎！我们每周六晚上夜行，第一次来先看「活动」报个名", "For example: welcome — we walk on Saturday nights. Sign up under Activities for your first time."),
                    helper: locale.pick("新成员首次加入后会看到这段话。仅主理人可以修改；可清空，最多 200 字。", "New members see this message after joining. Only the owner can edit it; it can be cleared. Up to 200 characters."),
                    errorMessage: flow.count > 200 ? locale.pick("超出 200 字限制", "Over the 200-character limit") : nil,
                    maxLength: 200,
                    minHeight: 150
                )
                .disabled(editorDisabled)
                .accessibilityIdentifier("club.welcome.text")
                .padding(.horizontal, CYDS.Space.pageX)

                welcomeActionsBlock
                welcomeStateBlock
                welcomeFooterBlock
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, 96)
        }
        .scrollDismissesKeyboard(.interactively)
        .socialLiquidCanvas()
        .cyFloatingPrimary {
            Button { guard visit.isCurrent, scenePhase == .active else { return }; confirming = true } label: {
                CYBusyLabel(busy: flow.state == .saving) { Text(locale.pick("保存", "Save")) }
            }
            .buttonStyle(.cy(.primary, fullWidth: true))
            .disabled(!flow.canSave || !visit.isCurrent)
            .accessibilityIdentifier("club.welcome.save")
        }
        .navigationTitle(locale.pick("入会欢迎语", "Welcome message")).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(locale.pick("关闭", "Close")) { retire(); dismiss() } } }
        .cyDialogSheet(appLocalized("club.welcome.title", locale: locale), isPresented: $confirming, titleVisibility: .visible) {
            let clearing = flow.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            Button(appLocalized(clearing ? "club.welcome.clear" : "club.welcome.save", locale: locale), role: clearing ? .destructive : nil) {
                confirming = false
                guard visit.isCurrent, scenePhase == .active else { return }
                Task {
                    await flow.save()
                    guard visit.isCurrent, scenePhase == .active, !Task.isCancelled else { return }
                    if case .saved(let note) = flow.state { saved(note) }
                }
            }
            Button(appLocalized("club.welcome.keep", locale: locale), role: .cancel) { confirming = false }
        } message: {
            Text(verbatim: appLocalized(flow.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "club.welcome.clearBody" : "club.welcome.saveBody", locale: locale))
        }
        .task { guard visit.isCurrent, scenePhase == .active else { return }; await flow.load() }
        .onDisappear { retire() }
        .onChange(of: visit.isCurrent) { _, current in if !current { retire(); dismiss() } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { retire(); dismiss() } }
    }
    private var welcomeActionsBlock: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Button(locale.pick("清空文本", "Clear text"), role: .destructive) { flow.draft = "" }
                .buttonStyle(.cy(.destructive, fullWidth: true))
                .disabled(editorDisabled)
            if flow.state != .loading && flow.state != .saving {
                Button(locale.pick("刷新保存结果", "Refresh save result")) { Task { await flow.load() } }
                    .buttonStyle(.cy(.secondary, fullWidth: true))
                    .accessibilityIdentifier("club.welcome.readback")
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
    }
    @ViewBuilder private var welcomeStateBlock: some View {
        switch flow.state {
        case .loading:
            CYSkeleton(variant: .formSection, labelText: Text(locale.pick("正在读取欢迎语…", "Loading the welcome message…")))
                .padding(.horizontal, CYDS.Space.pageX)
        case .saving, .ready:
            EmptyView()
        case .saved(let note):
            CYGroupedSectionCard {
                Text(locale.pick("已保存", "Saved")).cyText(.cardTitle).foregroundStyle(CYDS.Tone.success)
                Text(locale.pick("欢迎语已更新，管理页会显示最新内容。", "The welcome message is updated. The management page shows the latest text."))
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: note.isEmpty ? locale.pick("当时已清空欢迎语", "The welcome message was cleared") : locale.pick("当时保存：", "Saved: ") + note)
                    .cyText(.body).foregroundStyle(CYDS.Tone.text)
            }
        case .unknown:
            CYGroupedSectionCard {
                Text(locale.pick("还没确认是否保存成功。我们不会自动重发，请稍后点“刷新保存结果”查看。", "We couldn't confirm the save yet. Nothing is sent again automatically; tap “Refresh save result” in a moment to check."))
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                if let current = flow.currentNote {
                    Text(verbatim: current.isEmpty ? locale.pick("当前欢迎语：空", "Current welcome message: empty") : locale.pick("当前欢迎语：", "Current welcome message: ") + current)
                        .cyText(.body).foregroundStyle(CYDS.Tone.text)
                }
            }
        case .revoked:
            CYGroupedSectionCard {
                Text(locale.pick("登录已失效或你已不是主理人，这次修改没有保存。请重新登录后再试。", "Your sign-in expired or you're no longer the owner, so this change wasn't saved. Sign in again and retry."))
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.danger)
                if rootSignIn.isAvailable {
                    // v3 §5: the floating Save stays the one white primary; signing in again is the secondary.
                    Button("mp.common.signIn") { retire(); dismiss(); rootSignIn() }
                        .buttonStyle(.cy(.secondary, fullWidth: true))
                        .accessibilityIdentifier("club.welcome.signIn")
                }
            }
        case .notSent:
            CYGroupedSectionCard {
                Text(locale.pick("这次修改没有发出。请检查网络后再保存。", "This change wasn't sent. Check your connection and save again."))
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.danger)
            }
        case .rejected:
            CYGroupedSectionCard {
                Text(locale.pick("这次修改未通过，欢迎语没有更新。", "This change wasn't accepted. The welcome message didn't change."))
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.danger)
            }
        case .unavailable:
            CYGroupedSectionCard {
                Text(locale.pick("当前无法确认主理人身份或读取欢迎语。", "Can't confirm your owner status or read the welcome message right now."))
                    .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
            }
        }
    }
    @ViewBuilder private var welcomeFooterBlock: some View {
        if flow.recoveryUnavailable {
            Text(locale.pick("暂时查不到保存结果，也没有重发。稍后可在俱乐部详情的“我的欢迎语保存记录”里查看。", "The save result isn't available right now, and nothing was sent again. Check later under “Your welcome message saves” in club details."))
                .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.pageX)
        }
        if visit.isCurrent, !flow.originalResults.isEmpty {
            CYGroupedSectionCard {
                Text(locale.pick("我的保存记录", "Your save history"))
                    .cyText(.meta, weight: .semibold).foregroundStyle(CYDS.Tone.text2)
                ForEach(Array(flow.originalResults.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                    ClubWelcomeNoteOriginalRow(value: row)
                }
            }
        }
        if flow.ownerConfirmed && !flow.canSave && flow.state == .ready {
            Text(locale.pick("修改内容后才能保存；如仍无法保存，暂时只能查看欢迎语。", "Change the text to save it. If saving still isn't available, you can only view the welcome message for now."))
                .cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.pageX)
        }
    }
    private func retire() { confirming = false; visit.retire(); flow.close() }
}


/// Mounted outside the mutable detail/manage gates: losing club ownership must not
/// strand the same account's original request. It never grants settings visibility/write.
@MainActor struct ClubWelcomeNoteRecoveryEntry: View {
    @Environment(\.locale) private var locale
    let clubID: Int
    let identity: ClubReadIdentity
    let access: any ClubOperationsAccess
    var body: some View {
        if identity.isSignedIn, access.identity == identity, let service = access.welcomeNote, service.hasOriginalRequests(clubID: clubID, identity: identity) {
            NavigationLink {
                ClubWelcomeNoteOriginalHistoryView(clubID: clubID, identity: identity, access: access)
            } label: { Label(locale.pick("我的欢迎语保存记录", "Your welcome message saves"), systemImage: "clock.arrow.circlepath") }
                .accessibilityIdentifier("club.welcome.original.entry")
        }
    }
}
@MainActor private struct ClubWelcomeNoteOriginalHistoryView: View {
    @Environment(\.locale) private var locale
    let clubID: Int
    let identity: ClubReadIdentity
    let access: any ClubOperationsAccess
    @StateObject private var visit: ClubWelcomeNoteVisit
    init(clubID: Int, identity: ClubReadIdentity, access: any ClubOperationsAccess) {
        self.clubID = clubID; self.identity = identity; self.access = access
        _visit = StateObject(wrappedValue: ClubWelcomeNoteVisit(clubID: clubID, identity: identity, access: access))
    }
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var rows: [ClubWelcomeNoteOriginalHistory] = []
    @State private var loadedIdentity: ClubReadIdentity?
    @State private var message: String?
    @State private var busy = false
    @State private var active = false
    @State private var generation = UUID()
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                CYGroupedSectionCard {
                    Text(locale.pick("这里列出你提交过的欢迎语修改和结果。查看不会重新保存；当前欢迎语可能已被之后的修改替换。", "These are the welcome message changes you submitted and their results. Viewing them doesn't save again; the current message may have changed since."))
                        .cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                }
                if busy {
                    CYSkeleton(variant: .row, labelText: Text(verbatim: locale.pick("正在读取保存记录…", "Loading your saves…")))
                        .padding(.horizontal, CYDS.Space.pageX)
                }
                if let message {
                    CYGroupedSectionCard {
                        Text(verbatim: message).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    }
                }
                if active, phase == .active, visit.isCurrent, visit.service?.canRecover(identity: identity) == true, loadedIdentity == identity, !rows.isEmpty {
                    CYGroupedSectionCard {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                            ClubWelcomeNoteOriginalRow(value: row)
                        }
                    }
                }
                Button(locale.pick("刷新", "Refresh")) { Task { await load() } }
                    .buttonStyle(.cy(.secondary, fullWidth: true))
                    .disabled(busy || phase != .active || !visit.isCurrent)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("club.welcome.original.recover")
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .socialLiquidCanvas()
        .navigationTitle(locale.pick("欢迎语保存记录", "Welcome message saves")).navigationBarTitleDisplayMode(.inline)
        .task { guard visit.isCurrent else { return }; active = true; await load() }
        .onDisappear { retire() }
        .onChange(of: identity) { _, _ in retire(); dismiss() }
        .onChange(of: ObjectIdentifier(access)) { _, _ in retire(); dismiss() }
        .onChange(of: access.welcomeNoteRevision) { _, _ in retire(); dismiss() }
        .onChange(of: access.welcomeNote.map(ObjectIdentifier.init)) { _, _ in retire(); dismiss() }
        .onChange(of: phase) { _, value in if value != .active { retire(); dismiss() } }
        .cyDomainScreen(.player)
    }
    private func retire() { visit.retire(); active = false; generation = UUID(); rows = []; loadedIdentity = nil; message = nil; busy = false }
    private func load() async {
        guard active, phase == .active, !busy, visit.isCurrent, let service = visit.service else { return }
        generation = UUID(); let ticket = generation
        rows = []; loadedIdentity = nil; message = nil; busy = true
        defer { if generation == ticket { busy = false } }
        do {
            let result = try await service.recoverOriginal(clubID: clubID, identity: identity,
                viewCurrent: { visit.isCurrent && active && generation == ticket && phase == .active })
            guard visit.isCurrent, active, generation == ticket, phase == .active, service.canRecover(identity: identity), !Task.isCancelled else { return }
            rows = result; loadedIdentity = identity
            if result.isEmpty { message = locale.pick("还没有保存记录。", "No saves yet.") }
        } catch {
            guard active, generation == ticket, phase == .active else { return }
            rows = []; loadedIdentity = nil
            message = locale.pick("暂时无法读取保存记录，记录仍保留，也不会重发。请重新登录后再试。", "Your saves can't be loaded right now. They're kept and nothing is sent again. Sign in again and retry.")
        }
    }
}
private struct ClubWelcomeNoteOriginalRow: View {
    @Environment(\.locale) private var locale
    let value: ClubWelcomeNoteOriginalHistory
    @Environment(\.themeDomain) private var domain
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Generated.length("--cy-space-1-5", in: domain)) {
            Text(verbatim: locale.pick("编号 ", "Ref ") + String(value.entry.requestID.prefix(8))).cyText(.meta).textSelection(.enabled)
            if let receipt = value.receipt, receipt.state == "APPLIED", let note = receipt.welcomeNote {
                Text(locale.pick("已保存", "Saved"))
                Text(verbatim: note.isEmpty ? locale.pick("当时已清空欢迎语", "The welcome message was cleared") : locale.pick("当时保存：", "Saved: ") + note)
                if let audit = receipt.auditId { Text(verbatim: locale.pick("记录编号 \(audit)", "Record \(audit)")).cyText(.meta) }
            } else if let receipt = value.receipt, receipt.state == "REJECTED" {
                Text(locale.pick("未通过 · 欢迎语没有更新", "Not accepted · welcome message unchanged"))
                if let message = receipt.message { Text(verbatim: message) }
                if let audit = receipt.auditId { Text(verbatim: locale.pick("记录编号 \(audit)", "Record \(audit)")).cyText(.meta) }
            } else if value.entry.state == "NOT_SENT" {
                Text(locale.pick("没有发出，未重发。", "Not sent, and not sent again."))
            } else {
                Text(locale.pick("结果待确认", "Result pending"))
            }
        }
        .accessibilityIdentifier("club.welcome.original." + value.entry.requestID)
    }
}
