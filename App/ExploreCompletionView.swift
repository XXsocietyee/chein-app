import SwiftUI

private struct ExploreCompletionProviderKey: EnvironmentKey {
    static let defaultValue: ExploreCompletionProvider? = nil
}
extension EnvironmentValues {
    var exploreCompletionProvider: ExploreCompletionProvider? {
        get { self[ExploreCompletionProviderKey.self] }
        set { self[ExploreCompletionProviderKey.self] = newValue }
    }
}
/// A configured host must explicitly bind both independently approved reads to the same full context.
/// This module does not construct or install an AppSession approval/provider.
struct ExploreCompletionProvider {
    struct Owner: Hashable {
        let originID: ObjectIdentifier
        let originIdentity: ProfileReadIdentity
        let readerID: ObjectIdentifier
        let readIdentity: ExploreCompletionReadIdentity
    }
    let owner: Owner
    let reader: any ExploreCompletionReading
    private let originSession: OwnedOrderReadSession
    private let currentOrigin: @MainActor () -> OwnedOrderReadSession?
    @MainActor init?(origin: any ProfileReading, originSession: OwnedOrderReadSession,
                     currentOrigin: @escaping @MainActor () -> OwnedOrderReadSession?, reader: any ExploreCompletionReading) {
        guard origin.isConfigured, origin.identity == originSession.identity, currentOrigin() == originSession,
              reader.matches(context: originSession.context), let readIdentity = reader.identity,
              readIdentity.accountID == originSession.identity.accountID, readIdentity.epoch == originSession.identity.epoch else { return nil }
        owner = .init(originID: ObjectIdentifier(origin), originIdentity: originSession.identity,
                      readerID: ObjectIdentifier(reader), readIdentity: readIdentity)
        self.reader = reader; self.originSession = originSession; self.currentOrigin = currentOrigin
    }
    @MainActor func matches(origin: any ProfileReading) -> Bool {
        ObjectIdentifier(origin) == owner.originID && origin.isConfigured && origin.identity == owner.originIdentity
            && currentOrigin() == originSession && reader.identity == owner.readIdentity && reader.isConfigured
            && ObjectIdentifier(reader) == owner.readerID && reader.matches(context: originSession.context)
    }
}

/// The parent supplies only its freshly accepted owned-order detail, never a list-row shortcut.
@MainActor struct ExploreCompletionEntry: View {
    let order: ProfileOrder
    let requestedID: Int
    let origin: any ProfileReading
    @Environment(\.exploreCompletionProvider) private var provider
    private struct Target: Hashable {
        let id = UUID()
        let request: ExploreCompletionTarget
        let owner: ExploreCompletionProvider.Owner
    }
    @State private var selected: Target?
    @State private var visible = false
    @State private var presentationID = UUID()
    var body: some View {
        Group {
            if let provider, provider.matches(origin: origin),
               let request = ExploreCompletionTarget(order: order, requestedID: requestedID, accountID: provider.owner.readIdentity.accountID) {
                let renderedPresentation = presentationID
                Section {
                    Button("exploreCompletion.open", systemImage: "checkmark.seal") {
                        guard visible, selected == nil, renderedPresentation == presentationID,
                              provider.matches(origin: origin) else { return }
                        selected = Target(request: request, owner: provider.owner)
                    }.disabled(!visible).accessibilityIdentifier("exploreCompletion.open")
                }
            }
        }
        .onAppear { visible = true; presentationID = UUID() }
        .onDisappear { visible = false; presentationID = UUID() }
        .onChange(of: order) { _, _ in retire() }
        .onChange(of: requestedID) { _, _ in retire() }
        .onChange(of: origin.identity) { _, _ in retire() }
        .onChange(of: origin.isConfigured) { _, _ in retire() }
        .onChange(of: ObjectIdentifier(origin)) { _, _ in retire() }
        .onChange(of: provider?.owner) { _, _ in retire() }
        .onChange(of: provider?.reader.identity) { _, _ in retire() }
        .navigationDestination(item: $selected) { target in
            if let provider, target.owner == provider.owner, provider.matches(origin: origin),
               target.request == ExploreCompletionTarget(order: order, requestedID: requestedID, accountID: provider.owner.readIdentity.accountID) {
                ExploreCompletionView(target: target.request, reader: provider.reader, identity: provider.owner.readIdentity,
                                      isCurrent: { provider.matches(origin: origin) })
                    .id(target.id)
            } else { ExploreCompletionChangedState() }
        }
    }
    private func retire() { selected = nil; presentationID = UUID() }
}

@MainActor struct ExploreCompletionView: View {
    let target: ExploreCompletionTarget
    let reader: any ExploreCompletionReading
    let identity: ExploreCompletionReadIdentity
    let isCurrent: @MainActor () -> Bool
    @State private var model: ExploreCompletionReadModel
    init(target: ExploreCompletionTarget, reader: any ExploreCompletionReading, identity: ExploreCompletionReadIdentity,
         isCurrent: @escaping @MainActor () -> Bool) {
        self.target = target; self.reader = reader; self.identity = identity; self.isCurrent = isCurrent
        _model = State(initialValue: ExploreCompletionReadModel(reader: reader))
    }
    var body: some View {
        // Capture during rendering, before Retry/refresh can queue asynchronous work.
        let renderedPresentation = model.presentationID
        List {
            if !isCurrent() || reader.identity != identity || !reader.isConfigured {
                ExploreCompletionChangedState()
            } else if model.isLoading { CYSkeleton(label: "exploreCompletion.loading") }
            else if let error = model.error {
                // mp-states r3: one system failure state; a denied read has no retry (system back leaves).
                if error as? APIError == .httpStatus(403) || error as? APIError == .businessCode(403) {
                    CYEmptyState(systemImage: "lock", "exploreCompletion.denied", messageIdentifier: "exploreCompletion.denied", kind: .failure)
                        .listRowBackground(Color.clear)
                } else {
                    CYEmptyState(systemImage: "exclamationmark.triangle", "exploreCompletion.failed", detailVerbatim: rejectedMessage(error),
                                 messageIdentifier: "exploreCompletion.failed", actionTitle: "exploreCompletion.retry",
                                 actionIdentifier: "exploreCompletion.retry", kind: .failure) {
                        guard let ticket = renderedPresentation else { return }
                        Task { await load(presentationID: ticket) }
                    }
                        .listRowBackground(Color.clear)
                }
            } else if let value = model.value {
                if value.hasTopic { facts(value) }
                else { CYEmptyState(systemImage: "questionmark.folder", "exploreCompletion.noTopic") }
            } else { CYSkeleton(label: "exploreCompletion.loading") }
            Section { Text("exploreCompletion.readOnly").cyText(.meta).foregroundStyle(CYColor.textTertiary) }
        }.cyGroupedSurface()
        .navigationTitle("exploreCompletion.title").navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .onAppear { model.beginPresentation() }
        .task(id: renderedPresentation) {
            guard let ticket = renderedPresentation else { return }
            await load(presentationID: ticket)
        }
        .refreshable {
            guard let ticket = renderedPresentation else { return }
            await load(presentationID: ticket)
        }
        .onChange(of: reader.identity) { _, _ in model.endPresentation() }
        .onDisappear { model.endPresentation() }
        .accessibilityIdentifier("exploreCompletion.view")
    }
    /// The server sentence of a rejected read, shown under the failure title.
    private func rejectedMessage(_ error: Error) -> String? {
        guard case ExploreCompletionFailure.rejected(_, let message) = error, let message, !message.isEmpty else { return nil }
        return message
    }

    private func load(presentationID: UUID) async {
        guard !Task.isCancelled, model.matchesPresentation(presentationID) else { return }
        guard isCurrent(), reader.identity == identity else { model.invalidate(); return }
        await model.load(target, expectedIdentity: identity, presentationID: presentationID, isCurrent: {
            model.matchesPresentation(presentationID) && isCurrent()
        })
    }
    @ViewBuilder private func facts(_ value: ExploreCompletionSnapshot) -> some View {
        Section("exploreCompletion.progress") {
            CYStatusChip(LocalizedStringKey(value.completed ? "exploreCompletion.completed" : "exploreCompletion.inProgress"),
                         tone: value.completed ? .success : .info, systemImage: value.completed ? "checkmark.seal.fill" : "hourglass")
            if value.requiredChapterCount > 0 {
                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                    Text(verbatim: "\(value.redeemedChapterCount)/\(value.requiredChapterCount)").accessibilityLabel(Text("a11y.value.ofTotal \(Int(value.redeemedChapterCount)) \(Int(value.requiredChapterCount))"))
                        .cyText(.dataXL).monospacedDigit().foregroundStyle(CYColor.textPrimary)
                    Text("exploreCompletion.collected").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                }.accessibilityElement(children: .combine)
            }
        }
        Section("exploreCompletion.stamps") {
            if value.stamps.isEmpty { Text("exploreCompletion.noStamps") }
            ForEach(Array(value.stamps.enumerated()), id: \.offset) { _, stamp in
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    if let title = stamp.title, !title.isEmpty { Text(verbatim: title).cyText(.cardTitle) }
                    else { LabeledContent("exploreCompletion.chapter", value: String(stamp.chapterID)) }
                    Label(LocalizedStringKey(stamp.collected ? "exploreCompletion.collected" : "exploreCompletion.notCollected"),
                          systemImage: stamp.collected ? "checkmark.seal" : "circle")
                    if let time = stamp.obtainedAt { recordedTime(time).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                }.fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
            }
        }
        Section("exploreCompletion.awards") {
            if !value.awards.credited || value.awards.items.isEmpty {
                Text(LocalizedStringKey(value.completed ? "exploreCompletion.awardsNotReported" : "exploreCompletion.notCompletedAwards"))
            }
            if let points = value.awards.points { LabeledContent("exploreCompletion.points", value: String(points)) }
            if let xp = value.awards.earnedXP { LabeledContent("exploreCompletion.xp", value: String(xp)) }
            if let coupon = value.awards.couponGranted {
                LabeledContent("exploreCompletion.coupon") { Text(LocalizedStringKey(coupon ? "exploreCompletion.granted" : "exploreCompletion.notGranted")) }
            }
            ForEach(Array(value.awards.items.enumerated()), id: \.offset) { _, award in
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    if let title = award.title, !title.isEmpty { Text(verbatim: title).cyText(.cardTitle) }
                    else { Text(verbatim: award.kind).cyText(.cardTitle) }
                    if let amount = award.amount { LabeledContent("exploreCompletion.amount", value: String(amount)) }
                    if let time = award.grantedAt { recordedTime(time).cyText(.meta).foregroundStyle(CYColor.textSecondary) }
                }.fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
            }
        }
        // R11-MEM-17-3: MP 下次再来 card (scene-member-order-detail/index.wxml:314-327).
        if let revisit = value.revisit, let clubID = revisit.clubID {
            ExploreCompletionRevisitSection(revisit: revisit, clubID: clubID)
        }
    }
    @ViewBuilder private func recordedTime(_ time: ExploreCompletionTime) -> some View {
        switch time {
        case .text(let raw): if !raw.isEmpty { Text(verbatim: raw) }
        case .milliseconds(let value):
            let date = Date(timeIntervalSince1970: TimeInterval(value) / 1_000)
            Text(date, style: .date) + Text(verbatim: " ") + Text(date, style: .time)
        }
    }
}

/// k60-states H1: "页面内容已变化，请返回后重新打开" with 返回 / Back, so the pushed page is not a dead end.
private struct ExploreCompletionChangedState: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented

    var body: some View {
        if isPresented {
            CYEmptyState(systemImage: "lock", "exploreCompletion.changed", actionTitle: "action.back",
                         actionIdentifier: "exploreCompletion.changed.back", action: { dismiss() })
        } else {
            CYEmptyState(systemImage: "lock", "exploreCompletion.changed")
        }
    }
}
