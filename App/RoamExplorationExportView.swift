import SwiftUI
import Combine
import UIKit
import UniformTypeIdentifiers

/// Mini-program subpackageTools/exploration-export. Its own file, like RoamHistoryShareView: the only roam surface
/// that hands a complete, user-chosen file to the system share sheet or the Files exporter.
// MARK: 导出探索记录

@MainActor struct RoamExplorationExportView: View {
    let tools: (any RoamPrivateToolsServing)?
    private let initialScope: RoamPrivatePageScope?
    private let initialConfigured: Bool?
    @ObservedObject private var scopeTracker = RoamHostedScopeTracker.shared
    init(tools: (any RoamPrivateToolsServing)?) {
        self.tools = tools
        self.initialScope = tools.map { RoamPrivatePageScope($0) }
        self.initialConfigured = tools?.isConfigured
        RoamHostedScopeTracker.shared.observePrivate(tools)
    }
    var body: some View {
        let _ = (scopeTracker.tick, initialScope, initialConfigured)
        let _ = RoamHostedScopeTracker.shared.observePrivate(tools)
        Group {
            if let tools {
                let scope = RoamPrivatePageScope(tools)
                RoamExportContent(tools: tools, isConfigured: tools.isConfigured).id(scope)
            } else {
                List { RoamPrivateIssueView(issue: .notConfigured) }.cyGroupedSurface()
                    .background { RoamHostedAccessibilityGroup(items: [RoamHostedAccessibilityItem(identifier: "roam.private.issue")]) }
                    .accessibilityIdentifier("roam.export.screen")
            }
        }.appNavigationTitle("roam.export.title").navigationBarTitleDisplayMode(.inline)
        .cyDomainScreen(.player)
    }
}

extension UTType {
    static var roamJSONL: UTType { UTType(filenameExtension: "jsonl", conformingTo: .text) ?? .plainText }
}

/// Complete JSONL handed to the system share sheet. The temporary copy is removed
/// when the share finishes, is cancelled, or the page goes away.
struct RoamExportShareItem: Transferable {
    let file: RoamExportFile
    let lease: RoamExportDeliveryLease
    let context: RoamExportDeliveryContext
    /// A unique folder per hand-off so two exports never share one temporary path.
    static func temporaryURL(_ name: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("roam-export-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent(name)
    }
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .roamJSONL) { item in
            guard let data = RoamExportHandoff.contents(file: item.file, lease: item.lease, context: item.context) else {
                throw CancellationError()
            }
            let url = temporaryURL(item.file.fileName)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            item.context.rememberTemporary(url)
            return SentTransferredFile(url)
        }
    }
}

struct RoamExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.roamJSONL] }
    let file: RoamExportFile
    let lease: RoamExportDeliveryLease
    let context: RoamExportDeliveryContext
    init(file: RoamExportFile, lease: RoamExportDeliveryLease, context: RoamExportDeliveryContext) {
        self.file = file; self.lease = lease; self.context = context
    }
    init(configuration: ReadConfiguration) throws { throw CocoaError(.fileReadUnsupportedScheme) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let data = RoamExportHandoff.contents(file: file, lease: lease, context: context) else {
            throw CocoaError(.userCancelled)
        }
        return FileWrapper(regularFileWithContents: data)
    }
}

/// System share with a real completion. Cancel deletes the temp file and is not a save.
@MainActor private struct RoamExportActivityShare: UIViewControllerRepresentable {
    let file: RoamExportFile
    let lease: RoamExportDeliveryLease
    let token: UUID
    let context: RoamExportDeliveryContext
    let isCurrent: @MainActor () -> Bool
    let finish: @MainActor (Bool) -> Void
    func makeUIViewController(context controllerContext: Context) -> UIActivityViewController {
        let target = RoamExportShareItem.temporaryURL(file.fileName)
        var items: [URL] = []
        if isCurrent(), let data = RoamExportHandoff.contents(file: file, lease: lease, context: context) {
            try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if (try? data.write(to: target, options: [.atomic, .completeFileProtection])) != nil {
                self.context.rememberTemporary(target, token: token)
                items = [target]
            }
        }
        let wrote = !items.isEmpty
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, error in
            let saved = wrote && RoamExportHandoff.recordsSave(completed: completed, errorIsSet: error != nil)
            Task { @MainActor in finish(saved) }
        }
        return controller
    }
    func updateUIViewController(_ controller: UIActivityViewController, context controllerContext: Context) {
        if !isCurrent() { controller.dismiss(animated: false) }
    }
}

private struct RoamExportShareOffer: Identifiable {
    let id = UUID()
    let file: RoamExportFile
    let lease: RoamExportDeliveryLease
    let token: UUID
}

private struct RoamExportSaveTicket: Identifiable {
    let id = UUID()
    let file: RoamExportFile
    let lease: RoamExportDeliveryLease
}

/// One fileExporter per save. The callback closes over this ticket, not a queue of earlier taps.
private struct RoamExportFileSaveLink: View {
    let ticket: RoamExportSaveTicket
    let context: RoamExportDeliveryContext
    let finish: (UUID, RoamExportDeliveryLease, Result<URL, Error>) -> Void
    @State private var presented = true
    var body: some View {
        Color.clear.fileExporter(isPresented: $presented,
                                 document: RoamExportDocument(file: ticket.file, lease: ticket.lease, context: context),
                                 contentType: .roamJSONL, defaultFilename: ticket.file.fileName) { result in
            finish(ticket.id, ticket.lease, result)
        }
    }
}

@MainActor private struct RoamExportContent: View {
    let tools: any RoamPrivateToolsServing
    let isConfigured: Bool
    @StateObject private var owner: RoamExportReadPresentation
    private var model: RoamExportCoordinator { owner.model }
    @State private var preset: RoamExportRangePreset.Kind = .last30Days
    @State private var startDate = ""
    @State private var endDate = ""
    @State private var saveResult: LocalizedStringKey?
    private var deliveryContext: RoamExportDeliveryContext { owner.deliveryContext }
    @State private var shareOffer: RoamExportShareOffer?
    /// The save currently presented. Its own view owns the callback; a later save does not inherit it.
    @State private var saveTicket: RoamExportSaveTicket?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    init(tools: any RoamPrivateToolsServing, isConfigured: Bool) {
        self.tools = tools
        self.isConfigured = isConfigured
        // Offline the fixture echoes a two-row page size so chunked reading stays visible; live reads use 100.
        let presentation = RoamExportReadPresentation(tools: tools)
        _owner = StateObject(wrappedValue: presentation)
        if let initial = presentation.model.presets.first(where: { $0.kind == .last30Days }) {
            _startDate = State(initialValue: initial.startDate)
            _endDate = State(initialValue: initial.endDateExclusive)
        }
    }
    private func presetKey(_ kind: RoamExportRangePreset.Kind) -> LocalizedStringKey {
        switch kind { case .last30Days: return "roam.export.range.30"; case .thisYear: return "roam.export.range.year"; case .lastYear: return "roam.export.range.365" }
    }
    private var prepared: Bool { model.checkpoint != nil }
    /// A configured reader prepares only while its approval is live. An unconfigured reader stays tappable so the closed approval can be shown without a request.
    private var exportPrepareEnabled: Bool {
        !model.isBusy && RoamExportContract.isValidRange(start: startDate, end: endDate) && (owner.active || !tools.isConfigured)
    }
    /// The preset's name when the chosen dates are exactly that preset, else the two dates as chosen.
    private var fileRangeText: Text {
        if let value = model.presets.first(where: { $0.kind == preset }),
           value.startDate == startDate, value.endDateExclusive == endDate {
            return Text(presetKey(preset))
        }
        return Text(verbatim: "\(startDate) – \(endDate)")
    }
    /// Readers stay live. A later account, permission, clock, or scene change is visible
    /// at the write without another call here.
    private func bindDeliveryFacts() {
        let readOwner = owner
        deliveryContext.bind(clock: { [tools] in tools.now },
                             identity: { [weak readOwner] in readOwner?.deliveryIdentity },
                             foreground: { UIApplication.shared.applicationState == .active })
    }
    var body: some View {
        List {
            if tools.isOfflineExample { Section { RoamExperienceNotice(offline: true) } }
            if let issue = model.issue {
                Section { RoamPrivateIssueView(issue: issue, retry: { if prepared { owner.readNext() } else { owner.prepare(startDate: startDate, endDate: endDate) } }) }
            }
            if model.sourceChanged {
                Section { Text("roam.export.sourceChanged").accessibilityIdentifier("roam.export.sourceChanged") }
            }
            if let saveResult { Section { Text(saveResult).accessibilityIdentifier("roam.export.saveResult") } }
            if prepared { if owner.active { progress } } else { chooser }
        }.cyGroupedSurface().scrollContentBackground(.hidden).cyLiquidCanvas()
        .task { if startDate.isEmpty { use(.last30Days) } }
        .background(RoamExportReadLifetime(owner: owner).frame(width: 0, height: 0))
        .onAppear { bindDeliveryFacts(); owner.appear(foreground: scenePhase == .active) }
        .onChange(of: RoamPrivatePageScope(tools)) { _, _ in
            deliveryContext.publish()
            owner.suspend(); saveTicket = nil; shareOffer = nil
            owner.resume(foreground: scenePhase == .active)
        }
        .onChange(of: isConfigured) { _, _ in
            deliveryContext.publish(); owner.suspend(); saveTicket = nil; shareOffer = nil
            owner.resume(foreground: scenePhase == .active)
        }
        .onChange(of: tools.isConfigured) { _, _ in
            deliveryContext.publish(); owner.suspend(); saveTicket = nil; shareOffer = nil
            owner.resume(foreground: scenePhase == .active)
        }
        .onChange(of: scenePhase) { _, phase in
            deliveryContext.publish()
            if phase == .active {
                // Foreground return rechecks identity and expiry. It does not make a revoked file deliverable.
                owner.resume(foreground: true); model.renewDelivery()
            } else {
                owner.suspend(); saveTicket = nil; shareOffer = nil
            }
        }
        .background {
            if let ticket = saveTicket {
                RoamExportFileSaveLink(ticket: ticket, context: deliveryContext) { id, lease, result in
                    guard owner.active, model.fileForDelivery(foreground: scenePhase == .active) != nil else { return }
                    guard saveTicket?.id == id else { return }
                    guard RoamExportHandoff.callbackMatches(lease, current: model.deliveryLease) else { return }
                    saveTicket = nil
                    switch result {
                    case .success:
                        // Motion r3: one success tap when the file lands (MP 已保存 toast).
                        saveResult = "roam.export.saved"; HapticsService.shared.play(.success)
                    case .failure(let error):
                        let cancelled = (error as? CocoaError)?.code == .userCancelled
                        saveResult = cancelled ? "roam.export.cancelled" : "roam.export.saveFailed"
                        if cancelled { model.revokeDelivery() }
                    }
                }.id(ticket.id)
            }
        }
        .cySheet(item: $shareOffer) { offer in
            RoamExportActivityShare(file: offer.file, lease: offer.lease, token: offer.token, context: deliveryContext,
                                    isCurrent: { owner.active && model.deliveryLease === offer.lease && model.fileForDelivery(foreground: scenePhase == .active) != nil },
                                    finish: { saved in
                                        deliveryContext.releaseTemporary(token: offer.token)
                                        guard shareOffer?.id == offer.id else { return }
                                        if owner.active, model.fileForDelivery(foreground: scenePhase == .active) != nil,
                                           RoamExportHandoff.callbackMatches(offer.lease, current: model.deliveryLease) {
                                            // pp12: MP lib/files.js:29 says 文件分享已完成 for a share, 文件保存已完成 for a save.
                                            if saved { saveResult = "roam.export.shared"; HapticsService.shared.play(.success) }
                                            // MP lib/files.js:33: a cancelled share says 已取消，未完成文件操作.
                                            else { saveResult = "roam.export.cancelled"; model.revokeDelivery() }
                                        }
                                        shareOffer = nil
                                    })
            // Tier 2 (v3 §7): the system share sheet at Apple's detents with the grabber.
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .background { RoamHostedAccessibilityGroup(items: exportAccessibilityItems) }
        .accessibilityIdentifier("roam.export.screen")
    }
    private var exportAccessibilityItems: [RoamHostedAccessibilityItem] {
        let _ = isConfigured
        var items: [RoamHostedAccessibilityItem] = []
        if let issue = model.issue {
            items.append(RoamHostedAccessibilityItem(identifier: "roam.private.issue"))
            if issue != .outcomeUnknown, issue != .signInRequired, issue != .notConfigured {
                items.append(
                    RoamHostedAccessibilityItem(
                        identifier: "roam.private.retry",
                        action: {
                            if prepared { owner.readNext() }
                            else { owner.prepare(startDate: startDate, endDate: endDate) }
                        }
                    )
                )
            }
        }
        if prepared {
            if owner.active {
                if model.fileForDelivery(foreground: scenePhase == .active) != nil {
                    items.append(RoamHostedAccessibilityItem(identifier: "roam.export.file"))
                }
                if model.phase != .reading && model.phase != .complete && !model.isBusy {
                    items.append(
                        RoamHostedAccessibilityItem(
                            identifier: "roam.export.readNext",
                            action: { owner.readNext() }
                        )
                    )
                }
            }
        } else if owner.active && !model.isBusy && RoamExportContract.isValidRange(start: startDate, end: endDate) {
            items.append(
                RoamHostedAccessibilityItem(
                    identifier: "roam.export.prepare",
                    action: {
                        saveResult = nil
                        owner.prepare(startDate: startDate, endDate: endDate)
                    }
                )
            )
        }
        return items
    }
    private func use(_ kind: RoamExportRangePreset.Kind) {
        guard let value = model.presets.first(where: { $0.kind == kind }) else { return }
        preset = kind; startDate = value.startDate; endDate = value.endDateExclusive
    }
    @ViewBuilder private var chooser: some View {
        Section {
            Picker("roam.export.range", selection: Binding(get: { preset }, set: { use($0) })) {
                ForEach(RoamExportRangePreset.Kind.allCases, id: \.self) { Text(presetKey($0)).tag($0) }
            }.cyAdaptiveSegmented().accessibilityIdentifier("roam.export.rangePicker")
            DatePicker("roam.export.start", selection: Binding(get: { RoamShanghaiPicker.date(startDate) }, set: { startDate = RoamShanghaiPicker.text($0) }), displayedComponents: .date)
                .environment(\.timeZone, RoamShanghaiPicker.timeZone).accessibilityIdentifier("roam.export.startDate")
            DatePicker("roam.export.end", selection: Binding(get: { RoamShanghaiPicker.date(endDate) }, set: { endDate = RoamShanghaiPicker.text($0) }),
                       in: RoamShanghaiPicker.date(startDate)..., displayedComponents: .date)
                .environment(\.timeZone, RoamShanghaiPicker.timeZone).accessibilityIdentifier("roam.export.endDate")
            if !RoamExportContract.isValidRange(start: startDate, end: endDate) {
                Text("roam.export.rangeLimit").cyText(.meta).foregroundStyle(CYDS.Tone.text2).accessibilityIdentifier("roam.export.rangeLimit")
            }
        }.disabled(model.isBusy)
        Section {
            // pp12: MP exploration-export `tu-btn--w` 准备导出 (wxml:22) — the chooser's one white primary capsule.
            Button("roam.export.prepare") { saveResult = nil; owner.prepare(startDate: startDate, endDate: endDate) }
                .buttonStyle(.cy(.primary, .l, isLoading: model.phase == .preparing))
                .listRowBackground(Color.clear)
                // Unconfigured readers still offer prepare. The tap records the closed approval and does not dispatch.
                .disabled(!exportPrepareEnabled)
                .accessibilityIdentifier("roam.export.prepare")
                .background {
                    if exportPrepareEnabled {
                        RoamHostedAccessibilityAnchor(identifier: "roam.export.prepare") {
                            saveResult = nil
                            owner.prepare(startDate: startDate, endDate: endDate)
                        }
                    }
                }
        }
    }
    @ViewBuilder private var progress: some View {
        Section {
            // a11y-dt r3: at accessibility sizes the read count goes under the percent instead of squeezing it, and
            // VoiceOver says "Read 3 of 10" instead of "3 slash 10".
            (typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.xs))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))) {
                // vf 12-11: MP .ex-pct (77rpx 900 italic) and .ex-n (--cy-type-label, white .80).
                Text(verbatim: "\(model.percent)%").cyText(.dataXL, weight: .black).italic().monospacedDigit()
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("roam.export.readCount \(model.read) \(model.expected)").cyText(.meta).foregroundStyle(ProfileSettingsMP.toolTextSecondary).monospacedDigit()
                    .accessibilityLabel(Text("roam.export.readCount.a11y \(model.read) \(model.expected)"))
            }.accessibilityElement(children: .combine).accessibilityIdentifier("roam.export.progress")
            // MP .tu-bar: white fill.
            ProgressView(value: Double(model.percent), total: 100).tint(CYDS.Tone.text).accessibilityLabel(Text("roam.export.title"))
        }
        if model.phase == .complete && model.expected == 0 {
            Section { CYEmptyState(systemImage: "doc", "roam.export.noRecords").accessibilityIdentifier("roam.export.noRecords") }
        }
        if let file = model.fileForDelivery(foreground: scenePhase == .active) {
            Section {
                LabeledContent { Text("roam.export.rows \(file.rows)") } label: {
                    // TEXPORT-2 (MP wxml:33): 探索记录 · <range> as the title; the long filename is a middle-truncated subtitle.
                    Label {
                        VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                            (Text("mp.export.fileTitle") + Text(verbatim: " · ") + fileRangeText)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(verbatim: file.fileName).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                .lineLimit(1).truncationMode(.middle)
                        }
                    } icon: {
                        // vf 12-11: MP .ex-file__ic — a 92×108rpx white tile (--cy-radius-sm) reading 探索记录 in micro 800 ink.
                        Text("mp.export.fileTitle").cyText(.micro, weight: .heavy)
                            .foregroundStyle(CYDS.Tone.onAccent)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, ProfileSettingsMP.rpx(6))
                            .frame(minWidth: ProfileSettingsMP.rpx(92), minHeight: ProfileSettingsMP.rpx(108))
                            .background(CYDS.Tone.text, in: RoundedRectangle(cornerRadius: ProfileSettingsMP.rpx(16), style: .continuous))
                            .accessibilityHidden(true)
                    }
                }.accessibilityIdentifier("roam.export.file")
                CYPillButton("roam.export.share") {
                    if owner.active, let lease = model.deliveryLease, model.fileForDelivery(foreground: scenePhase == .active) != nil {
                        shareOffer = RoamExportShareOffer(file: file, lease: lease, token: UUID())
                    } else if model.isFileExpired { model.discardExpired() }
                }.listRowBackground(Color.clear).accessibilityLabel(Text("roam.export.share.a11y")).accessibilityIdentifier("roam.export.share")
                CYPillButton("roam.export.save", style: .secondary) {
                    saveResult = nil
                    // The exporter asks for bytes later. That write reads the clock again.
                    if owner.active, let lease = model.deliveryLease, model.fileForDelivery(foreground: scenePhase == .active) != nil {
                        saveTicket = RoamExportSaveTicket(file: file, lease: lease)
                    } else if model.isFileExpired { model.discardExpired() }
                }.listRowBackground(Color.clear).accessibilityLabel(Text("roam.export.save.a11y")).accessibilityIdentifier("roam.export.save")
            }
        } else if model.phase == .complete && model.isFileExpired {
            // TEXPORT-4: a stated expiry with one 重新准备 action, not a bare list button.
            Section {
                CYEmptyState(systemImage: "clock.arrow.circlepath", "roam.export.expired",
                             actionTitle: "mp.export.prepareAgain", actionIdentifier: "roam.export.prepareAgain",
                             action: { model.discardExpired() })
                    .accessibilityIdentifier("roam.export.expired")
            }
        }
        Section {
            if model.phase == .reading {
                // MP exploration-export wxml:40 paints 正在读取下一块… (`tu-loading`). The skeleton keeps the same words for VoiceOver.
                CYSkeleton(label: "roam.export.reading").accessibilityIdentifier("roam.export.reading")
                Text("roam.export.reading")
                    .cyText(.meta)
                    .foregroundStyle(CYColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
                    .listRowBackground(Color.clear)
            } else if model.phase != .complete {
                CYPillButton(LocalizedStringKey(model.read > 0 ? "roam.export.readNext" : "roam.export.startReading")) { owner.readNext() }
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("roam.export.readNext")
            }
            // MP .tu-btn--s 重新选择范围: the dark hex 3A3A3C pill (secondary), not a text button.
            CYPillButton("roam.export.restart", style: .secondary) { saveTicket = nil; shareOffer = nil; saveResult = nil; owner.restart() }
                .listRowBackground(Color.clear)
                .disabled(!owner.active || model.isBusy).accessibilityIdentifier("roam.export.restart")
        }
    }
}

/// Original read recovery adapted to the existing one-way delivery lease and real system callbacks.
/// This object owns only presentation lifetime and POST reads; it grants no write permission.
@MainActor final class RoamExportReadPresentation: @preconcurrency ObservableObject {
    let objectWillChange = ObservableObjectPublisher()
    let model: RoamExportCoordinator
    let deliveryContext = RoamExportDeliveryContext()
    private let tools: any RoamPrivateToolsServing
    private let identity: RoamExperienceIdentity?
    private let scope: RoamPrivatePageScope
    private var visitActive = false
    var isCurrent: Bool { identity != nil && tools.identity == identity && scope == RoamPrivatePageScope(tools) && tools.isConfigured }
    var active: Bool { visitActive && isCurrent }
    var deliveryIdentity: RoamExperienceIdentity? { isCurrent ? identity : nil }
    private var mounted = false
    private var ticket = UUID()
    private var lifetimeID: UUID?
    private var readTask: Task<Void, Never>?
    init(tools: any RoamPrivateToolsServing) {
        self.tools = tools; identity = tools.identity; scope = .init(tools)
        model = RoamExportCoordinator(tools: tools, pageSize: tools.isOfflineExample ? RoamPrivateToolsOfflineExample.pageSize : RoamExportContract.defaultPageSize)
        model.suspend()
    }
    func appear(foreground: Bool) { mounted = true; resume(foreground: foreground) }
    func resume(foreground: Bool) {
        guard mounted, foreground else { return }
        guard scope == RoamPrivatePageScope(tools) else { suspend(); return }
        guard !visitActive else { return }
        model.resume()
        visitActive = identity != nil && tools.identity == identity && tools.isConfigured
        objectWillChange.send()
    }
    func suspend(publishing: Bool = true) {
        visitActive = false; ticket = UUID(); readTask?.cancel(); readTask = nil
        model.suspend(); deliveryContext.cleanupTemporary()
        if publishing { objectWillChange.send() }
    }
    func leave() { mounted = false; suspend(publishing: false) }
    func attachLifetime() -> UUID {
        if lifetimeID != nil { leave() }
        let id = UUID(); lifetimeID = id; return id
    }
    func isCurrentLifetime(_ id: UUID) -> Bool { lifetimeID == id }
    func dismantleLifetime(_ id: UUID) {
        guard isCurrentLifetime(id) else { return }
        lifetimeID = nil; leave()
    }
    private var canRead: Bool { mounted && active && identity != nil && tools.identity == identity && tools.isConfigured }
    private func run(_ work: @escaping @MainActor (RoamExportCoordinator) async -> Void) {
        guard canRead, !model.isBusy else { return }
        ticket = UUID(); let offered = ticket, original = model
        readTask?.cancel()
        readTask = Task { [weak self] in
            guard let self, offered == self.ticket, self.canRead, !Task.isCancelled else { return }
            await work(original)
        }
    }
    func prepare(startDate: String, endDate: String) {
        guard !model.isBusy else { return }
        // A missing approval stays on this page: say so, and do not prepare or read.
        guard tools.isConfigured else { model.closeWithoutDispatch(); return }
        guard canRead else { return }
        deliveryContext.cleanupTemporary()
        run { await $0.prepare(startDate: startDate, endDateExclusive: endDate) }
    }
    func readNext() { run { await $0.readNext() } }
    func restart() {
        guard canRead, !model.isBusy else { return }
        ticket = UUID(); readTask?.cancel(); readTask = nil
        deliveryContext.cleanupTemporary(); model.restart()
    }
}

/// System share/Files cover is not a departure; actual pop/dismiss/removal retires reads.
@MainActor struct RoamExportReadLifetime: UIViewControllerRepresentable {
    let owner: RoamExportReadPresentation
    func makeUIViewController(context: Context) -> RoamExportReadLifetimeController { .init(owner: owner) }
    func updateUIViewController(_ controller: RoamExportReadLifetimeController, context: Context) {}
    static func dismantleUIViewController(_ controller: RoamExportReadLifetimeController, coordinator: ()) {
        controller.owner?.dismantleLifetime(controller.lifetimeID)
    }
}
@MainActor final class RoamExportReadLifetimeController: UIViewController {
    weak var owner: RoamExportReadPresentation?
    let lifetimeID: UUID
    private var departing = false
    init(owner: RoamExportReadPresentation) {
        self.owner = owner; lifetimeID = owner.attachLifetime()
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { return nil }
    private var ancestry: [UIViewController] {
        var values: [UIViewController] = [], next: UIViewController? = self
        while let value = next { values.append(value); next = value.parent }; return values
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard let owner, owner.isCurrentLifetime(lifetimeID) else { return }
        departing = false
        owner.appear(foreground: UIApplication.shared.applicationState == .active)
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        departing = ancestry.contains { $0.isMovingFromParent || $0.isBeingDismissed }
        if departing, let owner, owner.isCurrentLifetime(lifetimeID) { owner.leave() }
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard let owner, owner.isCurrentLifetime(lifetimeID) else { return }
        let source = ancestry
        if departing || source.contains(where: { $0.isMovingFromParent || $0.isBeingDismissed }) ||
           !source.contains(where: { $0.presentedViewController != nil }) { owner.leave() }
    }
}
