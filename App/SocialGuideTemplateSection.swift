import SwiftUI

/// Source guide is a six-row introduction, not a second template marketplace.
enum SocialGuideTemplateRows {
    static func select(_ home: DiscoveryTemplateHome) -> [DiscoveryPlayTemplate] {
        let source = !home.hot.isEmpty ? home.hot : !home.recommended.isEmpty ? home.recommended : home.mustPlay
        // Choose the nonempty source pool before filtering, as the mini-program does.
        return Array(source.filter { $0.id > 0 && !text($0.title).isEmpty }.prefix(6))
    }
    static func text(_ value: String?) -> String {
        // JavaScript String.trim whitespace, including BOM and excluding U+0085.
        let whitespace = CharacterSet(charactersIn:
            "\u{0009}\u{000A}\u{000B}\u{000C}\u{000D}\u{0020}\u{00A0}\u{1680}"
            + "\u{2000}\u{2001}\u{2002}\u{2003}\u{2004}\u{2005}\u{2006}\u{2007}\u{2008}\u{2009}\u{200A}"
            + "\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}")
        return (value ?? "").trimmingCharacters(in: whitespace)
    }
    static func useCount(_ item: DiscoveryPlayTemplate) -> Int? { item.useNum.flatMap { $0 > 0 ? $0 : nil } }
}

@MainActor final class SocialGuideTemplateModel: ObservableObject {
    struct ReaderKey: Equatable {
        let reader: ObjectIdentifier
        let scope: String
        let configured: Bool
        @MainActor init(_ reader: any DiscoveryReading) {
            self.reader = ObjectIdentifier(reader); scope = reader.discoveryPresentationIdentity; configured = reader.isConfigured
        }
    }
    struct Snapshot {
        let id = UUID()
        let key: ReaderKey
        let rows: [DiscoveryPlayTemplate]
    }
    struct Destination: Identifiable, Hashable {
        enum Target: Equatable { case detail(Int), catalog }
        nonisolated let id = UUID()
        let key: ReaderKey
        let target: Target
        nonisolated static func == (lhs: Destination, rhs: Destination) -> Bool { lhs.id == rhs.id }
        nonisolated func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }
    enum Phase: Equatable { case idle, loading, ready, failed, unavailable }
    @Published private(set) var phase = Phase.idle
    @Published private(set) var snapshot: Snapshot?
    @Published private(set) var selection: Destination?
    struct ReloadPermit { let generation: Int; let key: ReaderKey }
    struct CatalogPermit { let generation: Int; let key: ReaderKey }
    private var generation = 0

    func visibleSnapshot(reader: any DiscoveryReading) -> Snapshot? {
        guard reader.isConfigured, snapshot?.key == ReaderKey(reader) else { return nil }
        return snapshot
    }
    func destination(reader: any DiscoveryReading) -> Destination? {
        guard reader.isConfigured, selection?.key == ReaderKey(reader) else { return nil }
        return selection
    }
    func openDetail(index: Int, snapshotID: UUID, reader: any DiscoveryReading) {
        guard selection == nil, let snapshot = visibleSnapshot(reader: reader), snapshot.id == snapshotID,
              snapshot.rows.indices.contains(index) else { return }
        selection = .init(key: snapshot.key, target: .detail(snapshot.rows[index].id))
    }
    func catalogPermit(reader: any DiscoveryReading) -> CatalogPermit { .init(generation: generation, key: ReaderKey(reader)) }
    func openCatalog(reader: any DiscoveryReading, permit: CatalogPermit) {
        guard reader.isConfigured, permit.generation == generation, permit.key == ReaderKey(reader), selection == nil else { return }
        selection = .init(key: permit.key, target: .catalog)
    }
    func closeDestination(id: UUID) { if selection?.id == id { selection = nil } }
    func reloadPermit(reader: any DiscoveryReading) -> ReloadPermit { .init(generation: generation, key: ReaderKey(reader)) }
    func reload(reader: any DiscoveryReading, permit: ReloadPermit) async {
        guard permit.generation == generation, permit.key == ReaderKey(reader), !Task.isCancelled else { return }
        await load(reader: reader)
    }
    func invalidate() { generation += 1; snapshot = nil; selection = nil; phase = .idle }
    /// A presented destination may cover its owner. Cancel only in-flight results;
    /// retain the exact scoped rows/selection until normal dismissal or scope retirement.
    func suspend() { generation += 1; if phase == .loading { phase = .idle } }
    func load(reader: any DiscoveryReading) async {
        guard !Task.isCancelled else { return }
        invalidate(); let request = generation, key = ReaderKey(reader)
        guard key.configured else { phase = .unavailable; return }
        phase = .loading
        do {
            let home = try await reader.discoveryTemplateHome()
            guard request == generation, key == ReaderKey(reader), !Task.isCancelled else { return }
            snapshot = .init(key: key, rows: SocialGuideTemplateRows.select(home)); phase = .ready
        } catch {
            guard request == generation, key == ReaderKey(reader), !Task.isCancelled else { return }
            phase = error is CancellationError ? .idle : .failed
        }
    }
}

@MainActor struct SocialGuideTemplateSection: View {
    let reader: (any DiscoveryReading)?
    var body: some View {
        // Without a template reader the section is left out rather than shown as unavailable.
        if let reader { SocialGuideTemplateContent(reader: reader) }
    }
}

@MainActor private struct SocialGuideTemplateContent: View {
    let reader: any DiscoveryReading
    @Environment(\.socialGuideTemplateCatalog) private var catalogDestination
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @StateObject private var model = SocialGuideTemplateModel()
    @State private var readerRevision: UInt64 = 0
    private struct LoadKey: Equatable {
        let reader: SocialGuideTemplateModel.ReaderKey
        let active: Bool
    }
    private var loadKey: LoadKey {
        _ = readerRevision
        return .init(reader: .init(reader), active: scenePhase == .active)
    }
    /// R7-PC-D2-1 (MP infomation.js `goTemplateSquare` → `wx.switchTab('/pages/template/index')`): the 发布 tab
    /// root is the template square. A host without tabs keeps the catalog sheet.
    private func openSquare(_ catalogPermit: SocialGuideTemplateModel.CatalogPermit) {
        if rootTabSwitch.isAvailable { rootTabSwitch(.publish) }
        else { model.openCatalog(reader: reader, permit: catalogPermit) }
    }
    var body: some View {
        let presented = scenePhase == .active ? model.destination(reader: reader) : nil
        let catalogPermit = model.catalogPermit(reader: reader)
        let retryPermit = model.reloadPermit(reader: reader)
        // MP infomation.wxml `gl-sec` 现成玩法: a section title on the canvas, then one state or the Liquid card of rows.
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("social.guideTemplates.title")
                .cyText(.sectionTitle).foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            if !reader.isConfigured {
                CYGroupedCard {
                    Text("social.guideTemplates.unavailable").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x2)
                }
            }
            else if scenePhase == .active, let snapshot = model.visibleSnapshot(reader: reader) {
                if snapshot.rows.isEmpty {
                    // Mini-program empty: 还没有上架的现成玩法 with 去发布广场 (the template square).
                    // Section-level state in the section's own card, like the failure below.
                    CYGroupedCard {
                        ContentUnavailableView {
                            Label { Text("social.guideTemplates.empty").accessibilityIdentifier("social.guideTemplates.empty") } icon: {
                                Image(systemName: "tray")
                            }
                        } actions: { CYStateActions {
                            Button("social.guideTemplates.toSquare") {
                                guard scenePhase == .active else { return }
                                openSquare(catalogPermit)
                            }
                            .buttonStyle(.cy(.secondary, fullWidth: false))
                        } }
                    }
                } else {
                    CYGroupedCard {
                        ForEach(Array(snapshot.rows.enumerated()), id: \.offset) { index, item in
                            Button {
                                guard scenePhase == .active else { return }
                                model.openDetail(index: index, snapshotID: snapshot.id, reader: reader)
                            } label: {
                                // Mini-program `gl-tpl`: cover tile, name, description, then 已玩 N 次 and 开始.
                                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                                    let title = SocialGuideTemplateRows.text(item.title)
                                    Color.clear.frame(width: 72, height: 72)
                                        .overlay { E1CoverArt(seed: title, symbol: "map", imageURL: item.imgUrl, debugLabel: false) }
                                        .clipShape(RoundedRectangle(cornerRadius: CYRadius.inner, style: .continuous))
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                        Text(verbatim: title).cyText(.body, weight: .semibold).foregroundStyle(CYDS.Tone.text)
                                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                        let description = SocialGuideTemplateRows.text(item.description)
                                        if !description.isEmpty {
                                            Text(verbatim: description).cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                                .multilineTextAlignment(.leading).lineLimit(2)
                                        }
                                        HStack {
                                            // Mini-program `_usedText`: 已玩 N 次, only when it has been played.
                                            if let count = SocialGuideTemplateRows.useCount(item), count > 0 {
                                                Text("social.guideTemplates.playedTimes \(count)").cyText(.meta).foregroundStyle(CYDS.Tone.text2)
                                            }
                                            Spacer(minLength: 0)
                                            Text("social.guideTemplates.start").cyText(.bodyCompact, weight: .semibold)
                                                .foregroundStyle(CYDS.Tone.link)
                                        }
                                    }
                                }
                                .padding(.horizontal, CYDS.Space.x4).padding(.vertical, CYDS.Space.x2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(CYGroupedRowPressStyle())
                            .accessibilityIdentifier("social.guideTemplates.detail.\(item.id)")
                        }
                    }
                }
            } else if model.phase == .failed {
                // R7-PC-D2-3 (MP infomation.wxml:33-34): the failure is a state with its 重新加载 action (K50: MP retry copy, not 重试).
                CYGroupedCard {
                    ContentUnavailableView {
                        Label { Text("social.guideTemplates.failed").accessibilityIdentifier("social.guideTemplates.failed") } icon: {
                            Image(systemName: "exclamationmark.triangle")
                        }
                    } actions: { CYStateActions {
                        Button("action.reload") {
                            guard scenePhase == .active else { return }
                            Task { await model.reload(reader: reader, permit: retryPermit) }
                        }
                        .buttonStyle(.cy(.secondary, fullWidth: false))
                        .accessibilityIdentifier("social.guideTemplates.retry")
                    } }
                }
            } else {
                CYSkeleton(variant: .card, label: "guideXcx.templatesLoading")
            }
            // 更多玩法 follows the rows only (MP infomation.wxml wx:else block `gl-more`); not while loading, failed or empty.
            if scenePhase == .active, let rows = model.visibleSnapshot(reader: reader)?.rows, !rows.isEmpty {
                Button("social.guideTemplates.browse") {
                    guard scenePhase == .active else { return }
                    openSquare(catalogPermit)
                }
                    .buttonStyle(.cy(.text, fullWidth: true))
                    .disabled(!reader.isConfigured || scenePhase != .active)
                    .accessibilityIdentifier("social.guideTemplates.browse")
            }
        }
        .task(id: loadKey) {
            guard scenePhase == .active else { model.invalidate(); return }
            await model.load(reader: reader)
        }
        .onReceive(reader.discoveryPresentationChanges) { readerRevision &+= 1 }
        .onChange(of: scenePhase) { _, phase in if phase != .active { model.invalidate() } }
        .onDisappear {
            if model.selection == nil { model.invalidate() } else { model.suspend() }
        }
        // R7-PC-D2-1 (MP infomation.js:163-172 navigateTo): the template detail / catalog is pushed, not a sheet.
        .navigationDestination(item: Binding(get: { scenePhase == .active ? model.destination(reader: reader) : nil },
                                             set: { if $0 == nil, let id = presented?.id { model.closeDestination(id: id) } })) { destination in
            Group {
                if scenePhase == .active, model.destination(reader: reader)?.id == destination.id {
                    switch destination.target {
                    case .detail(let id): DiscoveryTemplateDetailView(id: id, reader: reader)
                    // R7-PC-A2-7: the host may supply the full template tab (应用 / 发布 / 搜索); otherwise the read-only browser.
                    case .catalog:
                        if let catalogDestination { catalogDestination() } else { DiscoveryTemplateBrowserView(reader: reader) }
                    }
                } else { Text("social.guideTemplates.unavailable") }
            }
        }
    }
}
