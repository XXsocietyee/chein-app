import Foundation
import Testing
@testable import Questify
import L18Publish

// ui2 publish-topic send: the project editor's own protection against a second create, the cloud draft record that
// publishing continues from, the merge that keeps stored values the page did not change, the result words' source
// facts, and the place-country call. Offline: the editor service below is a counting double.

@MainActor private final class TopicSendService: ProjectEditServing {
    var authority: ProjectEditServiceAuthority { .approved }
    /// Answers in order; the last one repeats.
    var answers: [TopicSendAnswer] = [.acknowledged]
    var creates = 0
    var updates = 0
    var nextTopicID = 501
    var server: ProjectEditSnapshot?
    /// Preflight reads that fail (offline) before one goes through.
    var offlineReads = 0

    func preflight(topicID: Int?, session: ProjectEditSession) async throws -> ProjectEditPreflight {
        if offlineReads > 0 { offlineReads -= 1; throw URLError(.notConnectedToInternet) }
        return .init(capability: .init(canProPublish: true, remaining: nil), snapshot: topicID == nil ? nil : server)
    }

    func submit(_ operation: ProjectEditPending, session: ProjectEditSession) async -> ProjectEditWriteOutcome {
        if operation.identity.topicID == nil { creates += 1 } else { updates += 1 }
        let kind = answers.count > 1 ? answers.removeFirst() : (answers.first ?? .acknowledged)
        let id = operation.identity.topicID ?? nextTopicID
        switch kind {
        case .acknowledged: return .acknowledged(operationID: operation.operationID, topicID: id)
        case .rejected: return .rejected
        case .notSent: return .notSent
        case .unknown: return .unknown
        }
    }

    func terminalReceipt(operationID: UUID, session: ProjectEditSession) async throws -> ProjectEditWriteOutcome? { nil }
}

private enum TopicSendAnswer { case acknowledged, rejected, notSent, unknown }

@MainActor private final class TopicSendOwner {
    var session: ProjectEditSession? = try? ProjectEditSession(accountID: 7, epoch: 1, storageNamespace: "topic-send-1222")
}

@MainActor private func topicSendEditor(_ service: TopicSendService, storage: ProjectEditMemoryStorage,
                                        owner: TopicSendOwner) -> ProjectEditCoordinator {
    ProjectEditCoordinator(initial: .init(draft: ProjectEditDraft(product: .city)), service: service, store: .init(storage: storage),
                           currentSession: { owner.session })
}

@MainActor private func topicSendDraft() -> ProjectEditDraft {
    var draft = ProjectEditSyntheticFixtures.draft(product: .city)
    draft.imgUrl = "https://media.example/cover.jpg"
    draft.publishToCreative = false
    return draft
}

// MARK: the cloud draft record and the editor's own lock

@MainActor @Test func cloudDraftIsRecordedOnceAndASecondSaveDoesNotCreateAgain() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    let confirmation = try #require(editor.confirmation)
    #expect(confirmation.payload["saveDraft"] == .number(1))
    await editor.confirm(confirmation)
    #expect(L18PublishLive.l18CloudDraftID(editor) == 501)
    // The acknowledged editor refuses another create for the same draft.
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    #expect(editor.confirmation == nil)
    #expect(service.creates == 1)
    // A fresh editor (the app was closed) finds the same record: publishing continues on topic 501.
    let reopened = topicSendEditor(service, storage: storage, owner: owner)
    await reopened.load()
    #expect(L18PublishLive.l18CloudDraftID(reopened) == 501)
}

@MainActor @Test func nextNewRouteStartsOnAFreshIdentityOnlyAfterAnAcknowledgment() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    let refusedBeforeAnySend = editor.startNextNewTopic()
    #expect(refusedBeforeAnySend == false)
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    await editor.confirm(try #require(editor.confirmation))
    let first = editor.identity
    let started = editor.startNextNewTopic()
    #expect(started == true)
    #expect(editor.identity != first)
    #expect(editor.state == .idle)
    #expect(editor.pending == nil)
    // Persisted: a reopened editor is on the fresh identity, not on the acknowledged one.
    let reopened = topicSendEditor(service, storage: storage, owner: owner)
    await reopened.load()
    #expect(reopened.identity == editor.identity)
    #expect(reopened.pending == nil)
    #expect(L18PublishLive.l18CloudDraftID(reopened) == nil)
}

@MainActor @Test func unknownCreateIsNeverReleasedNorSentAgain() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    service.answers = [.unknown]
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    await editor.confirm(try #require(editor.confirmation))
    #expect(editor.isLocked)
    #expect(editor.state == .unknown)
    #expect(L18PublishLive.l18CloudDraftID(editor) == nil)
    let released = editor.startNextNewTopic()
    #expect(released == false)
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    #expect(editor.confirmation == nil)
    #expect(service.creates == 1)
    // Still locked after the app is reopened.
    let reopened = topicSendEditor(service, storage: storage, owner: owner)
    await reopened.load()
    #expect(reopened.isLocked)
}

@MainActor @Test func refusedCloudDraftLeavesNothingAndTheRetryCreatesExactlyOne() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    service.answers = [.rejected, .acknowledged]
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    await editor.confirm(try #require(editor.confirmation))
    #expect(editor.state == .rejected)
    #expect(editor.pending == nil)
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    await editor.confirm(try #require(editor.confirmation))
    #expect(L18PublishLive.l18CloudDraftID(editor) == 501)
    #expect(service.creates == 2)
}

@MainActor @Test func accountChangeDropsTheEditorsDraftAndRecord() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    await editor.confirm(try #require(editor.confirmation))
    #expect(L18PublishLive.l18CloudDraftID(editor) == 501)
    owner.session = try ProjectEditSession(accountID: 8, epoch: 2, storageNamespace: "topic-send-1222")
    editor.synchronizeSession()
    #expect(editor.snapshot == nil)
    #expect(L18PublishLive.l18CloudDraftID(editor) == nil)
    await editor.load()
    #expect(editor.pending == nil)
    let started = editor.startNextNewTopic()
    #expect(started == false)
}

// MARK: local drafts

@MainActor @Test func localDraftKeepsThePageFormAndNeverTheIDNumber() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    var wire = topicSendDraft()
    // What the page hands over: its form archive, which has no identity fields filled.
    let page = Data(#"{"form":{"idNo":"","realName":""},"version":1}"#.utf8)
    wire.preserved[L18PublishLive.l18PageKey] = .string(page.base64EncodedString())
    let saved = editor.saveLocal(wire)
    #expect(saved)
    let stored = storage.data.values.map { String(decoding: $0, as: UTF8.self) }.joined()
    #expect(!stored.contains("ID-NOT-A-REAL-NUMBER"))
    // The page key never reaches a payload.
    editor.prepare(wire, intent: .saveCloudDraft)
    let payload = try #require(editor.confirmation).payload
    #expect(payload[L18PublishLive.l18PageKey] == nil)
    // Only the copy written after a cloud save counts as saved; that mark stays on the device too.
    #expect(!L18PublishLive.l18PageSaved(wire))
    var kept = wire
    kept.preserved[L18PublishLive.l18PageSavedKey] = .string("1")
    #expect(L18PublishLive.l18PageSaved(kept))
    editor.prepare(kept, intent: .saveCloudDraft)
    #expect(try #require(editor.confirmation).payload[L18PublishLive.l18PageSavedKey] == nil)
    let reopened = topicSendEditor(service, storage: storage, owner: owner)
    await reopened.load()
    guard case .ready(let envelope) = reopened.restore else {
        Issue.record("the saved draft is offered again")
        return
    }
    #expect(L18PublishLive.l18Page(envelope.draft) == page)
    #expect(envelope.draft.name == wire.name)
}

// MARK: the merge for an existing route

@MainActor @Test func mergeKeepsStoredValuesThePageDidNotChange() {
    var baseline = ProjectEditDraft(product: .city)
    baseline.name = "城市线索路线"
    baseline.description = "原有简介"
    var ticket = ProjectEditTicket()
    ticket.name = "标准票"; ticket.price = "29.90"; ticket.totalStock = "80"; ticket.meetingPoint = "南门"
    baseline.tickets = [ticket]
    var chapter = ProjectEditChapter()
    chapter.name = "第一章"
    var node = ProjectEditNode()
    node.name = "思南公馆"; node.latitude = "31.2"; node.longitude = "121.4"; node.templateID = 9
    chapter.nodes = [node]
    baseline.chapters = [chapter]
    // The page's own echo of the loaded route shows the price rounded down; only the name is changed after that.
    var loaded = L18PublishLive.l18Draft(from: baseline)
    loaded.tickets[0].price = "29"
    var page = loaded
    page.name = "城市线索路线 · 新"
    var fresh = baseline
    fresh.name = page.name
    fresh.tickets = []
    fresh.chapters = []
    let merged = L18PublishLive.l18Merge(page: page, loaded: loaded, baseline: baseline, fresh: fresh)
    #expect(merged.name == "城市线索路线 · 新")
    #expect(merged.description == "原有简介")
    #expect(merged.tickets.count == 1)
    #expect(merged.tickets.first?.price == "29.90")
    #expect(merged.tickets.first?.meetingPoint == "南门")
    #expect(merged.chapters.first?.nodes.first?.latitude == "31.2")
    #expect(merged.chapters.first?.nodes.first?.templateID == 9)
}

@MainActor @Test func mergeWritesAChangedFieldAndKeepsTheRestOfThatRow() {
    var baseline = ProjectEditDraft(product: .city)
    var ticket = ProjectEditTicket()
    ticket.name = "标准票"; ticket.price = "39"; ticket.meetingPoint = "南门"
    baseline.tickets = [ticket]
    var chapter = ProjectEditChapter()
    chapter.name = "第一章"
    chapter.blocks = [ProjectEditBlock(kind: .text, content: "旧故事")]
    var node = ProjectEditNode()
    node.name = "周公馆"; node.latitude = "31.1"
    chapter.nodes = [node]
    chapter.blocks?.append(ProjectEditBlock(kind: .node, nodeID: node.id))
    baseline.chapters = [chapter]
    let loaded = L18PublishLive.l18Draft(from: baseline)
    var page = loaded
    page.tickets[0].price = "49"
    page.chapters[0].story = "新故事"
    var fresh = baseline
    fresh.tickets[0].price = "49"
    fresh.chapters[0].description = "新故事"
    let merged = L18PublishLive.l18Merge(page: page, loaded: loaded, baseline: baseline, fresh: fresh)
    #expect(merged.tickets.first?.price == "49")
    #expect(merged.tickets.first?.meetingPoint == "南门")
    #expect(merged.chapters.first?.story == "新故事")
    #expect(merged.chapters.first?.nodes.first?.latitude == "31.1")
    #expect(merged.chapters.first?.blocks?.count == 2)
}

// MARK: rows are matched by id (review of 8edb5d651)

@MainActor private func topicSendStoredRoute() -> ProjectEditDraft {
    var draft = ProjectEditDraft(product: .city)
    var chapters: [ProjectEditChapter] = []
    for (c, title) in ["第一章", "第二章"].enumerated() {
        var chapter = ProjectEditChapter()
        chapter.name = title
        chapter.preserved["id"] = .number(Decimal(100 + c))
        var nodes: [ProjectEditNode] = []
        for n in 0..<3 {
            var node = ProjectEditNode()
            node.name = "\(title)-站\(n + 1)"; node.address = "地址\(n + 1)"
            node.latitude = "31.\(c)\(n)"; node.longitude = "121.\(c)\(n)"; node.templateID = 10 * (c + 1) + n
            node.localMetadata["id"] = .number(Decimal(1000 + 10 * c + n))
            nodes.append(node)
        }
        chapter.nodes = nodes
        chapters.append(chapter)
    }
    draft.chapters = chapters
    var tickets: [ProjectEditTicket] = []
    for t in 0..<2 {
        var ticket = ProjectEditTicket()
        ticket.name = "票\(t + 1)"; ticket.price = "\(29 + t * 10)"; ticket.meetingPoint = "门\(t + 1)"
        ticket.localMetadata["id"] = .number(Decimal(500 + t))
        tickets.append(ticket)
    }
    draft.tickets = tickets
    return draft
}

@MainActor private func topicSendMerged(_ change: (inout L18TopicDraft) -> Void) -> ProjectEditDraft {
    let baseline = topicSendStoredRoute()
    let loaded = L18PublishLive.l18Draft(from: baseline)
    var page = loaded
    change(&page)
    // `fresh` is the page's draft built from scratch by the real builder: it never carries stored positions or ids.
    var fresh = baseline
    fresh.chapters = page.chapters.compactMap { L18TopicEditWire.chapter($0, product: .city) }
    fresh.tickets = page.tickets.map { L18TopicEditWire.ticket($0, product: .city) }
    return L18PublishLive.l18Merge(page: page, loaded: loaded, baseline: baseline, fresh: fresh)
}

@MainActor @Test func deletingTheFirstOfThreeStopsKeepsTheOthersOnTheirOwnPlaces() {
    let merged = topicSendMerged { $0.chapters[0].stops.removeFirst() }
    let nodes = merged.chapters[0].nodes
    #expect(nodes.count == 2)
    #expect(nodes.map { $0.name } == ["第一章-站2", "第一章-站3"])
    #expect(nodes.map { $0.latitude } == ["31.01", "31.02"])
    #expect(nodes.map { $0.templateID } == [11, 12])
    #expect(nodes.map { $0.localMetadata["id"] } == [.number(1001), .number(1002)])
}

@MainActor @Test func swappingTwoStopsMovesTheirPlacesWithThem() {
    let merged = topicSendMerged { $0.chapters[0].stops.swapAt(0, 2) }
    let nodes = merged.chapters[0].nodes
    #expect(nodes.map { $0.name } == ["第一章-站3", "第一章-站2", "第一章-站1"])
    #expect(nodes.map { $0.latitude } == ["31.02", "31.01", "31.00"])
    #expect(nodes.map { $0.templateID } == [12, 11, 10])
    #expect(nodes.map { $0.localMetadata["id"] } == [.number(1002), .number(1001), .number(1000)])
}

@MainActor @Test func swappingTwoChaptersKeepsEachChaptersStops() {
    let merged = topicSendMerged { $0.chapters.swapAt(0, 1) }
    #expect(merged.chapters.map { $0.name } == ["第二章", "第一章"])
    #expect(merged.chapters.map { $0.preserved["id"] } == [.number(101), .number(100)])
    #expect(merged.chapters.first?.nodes.first?.latitude == "31.10")
    #expect(merged.chapters.first?.nodes.first?.templateID == 20)
}

@MainActor @Test func deletingTheFirstTicketKeepsTheSecondOnItsOwnID() {
    let merged = topicSendMerged { $0.tickets.removeFirst() }
    #expect(merged.tickets.count == 1)
    #expect(merged.tickets.first?.name == "票2")
    #expect(merged.tickets.first?.price == "39")
    #expect(merged.tickets.first?.meetingPoint == "门2")
    #expect(merged.tickets.first?.localMetadata["id"] == .number(501))
}

@MainActor @Test func aNewStopIsNewAndAGoneOneIsRemoved() {
    let merged = topicSendMerged { page in
        page.chapters[1].stops.removeLast()
        page.chapters[1].stops.append(L18TopicStop(name: "新站", address: "新地址", about: "", minutes: 30, id: "page-n9"))
    }
    let nodes = merged.chapters[1].nodes
    #expect(nodes.map { $0.name } == ["第二章-站1", "第二章-站2", "新站"])
    #expect(nodes.last?.localMetadata["id"] == nil)
    #expect(nodes.last?.latitude == "")
}

@MainActor @Test func aMovedPinOnAStoredStopReachesTheDraft() {
    let merged = topicSendMerged { page in
        page.chapters[0].stops[1].latitude = 40.7128
        page.chapters[0].stops[1].longitude = -74.006
    }
    let node = merged.chapters[0].nodes[1]
    #expect(node.latitude.hasPrefix("40.7128"))
    #expect(node.longitude.hasPrefix("-74.006"))
    #expect(node.templateID == 11)
    #expect(node.localMetadata["id"] == .number(1001))
    // The other stops keep their own positions.
    #expect(merged.chapters[0].nodes[0].latitude == "31.00")
}

@MainActor @Test func aNewAddressWithoutANewPlaceDropsTheOldPosition() {
    let merged = topicSendMerged { $0.chapters[0].stops[2].address = "另一条街 8 号" }
    let node = merged.chapters[0].nodes[2]
    #expect(node.address == "另一条街 8 号")
    #expect(node.latitude.isEmpty)
    #expect(node.longitude.isEmpty)
    #expect(node.localMetadata["id"] == .number(1002))
}

@MainActor @Test func aChangedTemplateReachesTheStoredStop() {
    let merged = topicSendMerged { $0.chapters[1].stops[0].templateID = 77 }
    #expect(merged.chapters[1].nodes[0].templateID == 77)
    #expect(merged.chapters[1].nodes[0].latitude == "31.10")
}

@MainActor @Test func theStoryFlowRoundTripsAndPointsAtTheKeptStops() throws {
    var baseline = topicSendStoredRoute()
    var chapter = baseline.chapters[0]
    var branch = ProjectEditBlock(kind: .branch, content: "往哪走？")
    branch.setField("options", .array([.object(["text": .string("左"), "to": .string("chapter:2")]), .object(["text": .string("右"), "to": .string("continue")])]))
    chapter.blocks = [ProjectEditBlock(kind: .text, content: "开场"), ProjectEditBlock(kind: .node, nodeID: chapter.nodes[0].id),
                      branch, ProjectEditBlock(kind: .node, nodeID: chapter.nodes[1].id), ProjectEditBlock(kind: .node, nodeID: chapter.nodes[2].id)]
    baseline.chapters[0] = chapter
    #expect(L18PublishLive.l18Representable(baseline))
    let loaded = L18PublishLive.l18Draft(from: baseline)
    let flow = loaded.chapters[0].blocks
    #expect(flow.map { $0.kind } == [.text, .node, .branch, .node, .node])
    #expect(flow[1].stopID == "s1000")
    #expect(flow[2].options.map { $0.to } == ["chapter:2", "continue"])
    // The page swaps the last two stops and edits the question: the node blocks follow the stored nodes.
    var page = loaded
    page.chapters[0].stops.swapAt(1, 2)
    page.chapters[0].blocks[2].content = "往哪边走？"
    page.chapters[0].blocks.swapAt(3, 4)
    var fresh = baseline
    fresh.chapters = page.chapters.compactMap { L18TopicEditWire.chapter($0, product: .city) }
    let merged = L18PublishLive.l18Merge(page: page, loaded: loaded, baseline: baseline, fresh: fresh)
    let nodes = merged.chapters[0].nodes
    #expect(nodes.map { $0.localMetadata["id"] } == [.number(1000), .number(1002), .number(1001)])
    let blocks = try #require(merged.chapters[0].blocks)
    #expect(blocks.filter { $0.kind == .node }.map { $0.nodeID } == [nodes[0].id, nodes[1].id, nodes[2].id])
    #expect(blocks.first { $0.kind == .branch }?.content == "往哪边走？")
}

@MainActor @Test func openingAndMeetingPointReachTheStoredRows() {
    let merged = topicSendMerged { page in
        page.chapters[0].opening = true
        page.tickets[0].meetingPoint = "南京西路地铁站 2 号口"
    }
    #expect(merged.chapters[0].preserved["opening"] == .bool(true))
    #expect(merged.chapters[0].preserved["id"] == .number(100))
    #expect(merged.tickets[0].meetingPoint == "南京西路地铁站 2 号口")
    #expect(merged.tickets[0].localMetadata["id"] == .number(500))
}

@MainActor @Test func aStoredFalseIsNotAnEnding() {
    var draft = topicSendStoredRoute()
    draft.chapters[0].preserved["ending"] = .bool(false)
    draft.chapters[1].preserved["ending"] = .object(["fallback": .bool(true)])
    let page = L18PublishLive.l18Draft(from: draft)
    #expect(page.chapters[0].ending == false)
    #expect(page.chapters[1].ending == true)
}

@MainActor @Test func storyKindsThePageHasNoBlockForOpenViewOnly() {
    var draft = topicSendStoredRoute()
    draft.chapters[0].blocks = [ProjectEditBlock(kind: .text, content: "开场"), ProjectEditBlock(kind: .dream, content: "梦")]
    #expect(L18PublishLive.l18Representable(draft) == false)
}

/// The page's form built from scratch by the real builder, on a stored route.
@MainActor private func topicSendBuilt(_ page: L18TopicDraft, on stored: ProjectEditDraft) -> ProjectEditDraft {
    var fresh = stored
    fresh.name = page.name
    fresh.chapters = page.chapters.compactMap { L18TopicEditWire.chapter($0, product: .city) }
    fresh.tickets = page.tickets.map { L18TopicEditWire.ticket($0, product: .city) }
    return fresh
}

/// What the server returns after `sent`: the stops in the order of the request, every row with a new id.
@MainActor private func topicSendAnswer(_ sent: ProjectEditDraft, from first: Int, chaptersFrom: Int? = nil) -> ProjectEditDraft {
    var next = sent
    // Chapters, stops and tickets are numbered each on their own, so the same numbers come back in every kind (QA-595).
    var stop = first
    for c in next.chapters.indices {
        next.chapters[c].preserved["id"] = .number(Decimal((chaptersFrom ?? first) + c))
        next.chapters[c].nodes = L18PublishLive.l18SentNodes(next.chapters[c])
        for n in next.chapters[c].nodes.indices { next.chapters[c].nodes[n].localMetadata["id"] = .number(Decimal(stop)); stop += 1 }
    }
    for t in next.tickets.indices { next.tickets[t].localMetadata["id"] = .number(Decimal(first + t)) }
    return next
}

/// One visit to the page: each `save` does what 保存草稿 does with the page, the last written page and the row map.
/// `answered: false` is a save that arrived but whose answer was lost: nothing is learned, and the next save
/// compares with the stored copy.
@MainActor private struct TopicSendVisit {
    var stored: ProjectEditDraft
    var reference: L18TopicDraft
    var rows: [String: String] = [:]
    var next = 7000
    /// How far the chapter numbers run ahead of the stop numbers.
    var chapterLead = 0
    var unsure = false

    init(_ stored: ProjectEditDraft) {
        self.stored = stored
        reference = L18PublishLive.l18Draft(from: stored)
    }

    @discardableResult
    mutating func save(_ page: L18TopicDraft, answered: Bool = true) throws -> ProjectEditDraft {
        let named: L18TopicDraft = L18PublishLive.l18Rekeyed(page, rows)
        let settled: [String: String] = try #require(L18PublishLive.l18Settled(named, stored: stored))
        if !unsure { #expect(settled == [:]) }
        let keyed: L18TopicDraft = L18PublishLive.l18Rekeyed(named, settled)
        let compared: L18TopicDraft = L18PublishLive.l18Reference(written: reference, loaded: nil, unsure: unsure, stored: stored,
                                                                 rows: rows, settled: settled)
        rows = L18PublishLive.l18Chained(rows, settled)
        let sent: ProjectEditDraft = L18PublishLive.l18Merge(page: keyed, loaded: compared, baseline: stored,
                                                            fresh: topicSendBuilt(keyed, on: stored))
        stored = topicSendAnswer(sent, from: next, chaptersFrom: next + chapterLead)
        next += 1000
        guard answered else {
            unsure = true
            return sent
        }
        rows = L18PublishLive.l18Chained(rows, L18PublishLive.l18Learn(page: keyed, sent: sent, stored: stored))
        reference = page
        unsure = false
        return sent
    }
}

/// The stored route with a story flow over the first chapter's stops, and values the page doesn't show.
@MainActor private func topicSendStoryRoute() -> ProjectEditDraft {
    var route = topicSendStoredRoute()
    route.chapters[0].preserved["termsMode"] = .string("TRAFFIC")
    for n in route.chapters[0].nodes.indices { route.chapters[0].nodes[n].localMetadata["hookText"] = .string("钩子\(n + 1)") }
    route.chapters[0].blocks = [ProjectEditBlock(kind: .text, content: "开场")]
        + route.chapters[0].nodes.map { ProjectEditBlock(kind: .node, nodeID: $0.id) }
    return route
}

@MainActor @Test func aValueSetBackAfterASaveIsSentAgain() throws {
    var visit = TopicSendVisit(topicSendStoryRoute())
    var page = visit.reference
    page.tickets[0].price = "60"
    let first = try visit.save(page)
    #expect(first.tickets[0].price == "60")
    page.tickets[0].price = "29"
    let sent = try visit.save(page)
    #expect(sent.tickets[0].price == "29")
    #expect(sent.chapters[0].preserved["termsMode"] == .string("TRAFFIC"))
    #expect(sent.chapters[0].nodes.map { $0.localMetadata["hookText"] } == [.string("钩子1"), .string("钩子2"), .string("钩子3")])
}

@MainActor @Test func aValueSetBackAfterASaveWithALostAnswerIsSentAgain() throws {
    var visit = TopicSendVisit(topicSendStoryRoute())
    var page = visit.reference
    #expect(page.tickets[0].price == "29")
    page.tickets[0].price = "60"
    try visit.save(page, answered: false)
    #expect(visit.stored.tickets[0].price == "60")
    // Back to the value the page last wrote with an answer: the server has 60, so 29 goes out.
    page.tickets[0].price = "29"
    let sent = try visit.save(page)
    #expect(sent.tickets[0].price == "29")
    #expect(sent.chapters[0].preserved["termsMode"] == .string("TRAFFIC"))
    #expect(sent.chapters[0].nodes.map { $0.localMetadata["hookText"] } == [.string("钩子1"), .string("钩子2"), .string("钩子3")])
    // Answered: the next save compares with the page again.
    #expect(visit.unsure == false)
    page.tickets[0].price = "60"
    let last = try visit.save(page)
    #expect(last.tickets[0].price == "60")
}

@MainActor @Test func aLostAnswerTwiceStillComparesWithTheServer() throws {
    var visit = TopicSendVisit(topicSendStoryRoute())
    var page = visit.reference
    page.name = "新名字"
    try visit.save(page)
    page.chapters[0].title = "改过"
    page.tickets[1].price = "80"
    try visit.save(page, answered: false)
    page.chapters[0].title = "第一章"
    try visit.save(page, answered: false)
    page.tickets[1].price = "39"
    let sent = try visit.save(page)
    #expect(sent.chapters[0].name == "第一章")
    #expect(sent.tickets[1].price == "39")
    #expect(sent.tickets.map { $0.meetingPoint } == ["门1", "门2"])
    #expect(sent.chapters[0].nodes.map { $0.localMetadata["hookText"] } == [.string("钩子1"), .string("钩子2"), .string("钩子3")])
}

@MainActor @Test func theReferenceIsTheStoredCopyOnlyWhileAnOutcomeIsUnknown() {
    let stored = topicSendStoredRoute()
    var written = L18PublishLive.l18Draft(from: stored)
    written.tickets[0].price = "50"
    let sure = L18PublishLive.l18Reference(written: written, loaded: nil, unsure: false, stored: stored, rows: [:], settled: [:])
    #expect(sure.tickets[0].price == "50")
    let unsure = L18PublishLive.l18Reference(written: written, loaded: written, unsure: true, stored: stored, rows: [:], settled: [:])
    #expect(unsure == L18PublishLive.l18Draft(from: stored))
    let none = L18PublishLive.l18Reference(written: nil, loaded: nil, unsure: false, stored: stored, rows: [:], settled: [:])
    #expect(none == L18PublishLive.l18Draft(from: stored))
}

@MainActor @Test func anUpdateWithoutAnAnswerMarksTheTopicAndSettlingKeepsTheMark() async throws {
    let key = "test-unsure:501"
    L18TopicRowMemory.unsure.remove(key)
    defer { L18TopicRowMemory.unsure.remove(key) }
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let session: ProjectEditSession = try #require(owner.session)
    let (sent, baseline) = try topicSendStalePending()
    // An update that went out and got no answer, as the app finds it after a restart.
    var record = ProjectEditPending(operationID: UUID(), ownerKey: session.ownerKey, identity: sent.identity,
                                    payload: sent.payload, baseline: baseline)
    record.dispatchStarted = true
    let store = ProjectEditLocalStore(storage: storage)
    try store.savePending(record, session: session)
    service.server = baseline
    let editor = ProjectEditCoordinator(initial: .init(topicID: 501, draft: baseline.draft), service: service, store: store,
                                        currentSession: { owner.session })
    await editor.load()
    #expect(editor.isLocked)
    L18PublishLive.l18NoteUnsure(key, editor)
    #expect(L18TopicRowMemory.unsure.contains(key))
    // Settled later by reading the topic again: the mark stays until a write with an answer or a fresh opening.
    var other: ProjectEditDraft = baseline.draft
    other.description = "别处改过"
    other.baseRevision = "r3"
    service.server = ProjectEditSnapshot(topicID: 501, scope: .full, draft: other)
    await editor.resolveStaleUpdate(now: Date().addingTimeInterval(600))
    #expect(editor.isLocked == false)
    L18PublishLive.l18NoteUnsure(key, editor)
    #expect(L18TopicRowMemory.unsure.contains(key))
    #expect(L18PublishLive.l18Reference(written: nil, loaded: L18PublishLive.l18Draft(from: baseline.draft), unsure: true,
                                        stored: other, rows: [:], settled: [:]).about == "别处改过")
}

@MainActor @Test func anEditorWithAKnownOutcomeLeavesNoMark() async {
    let key = "test-unsure:502"
    L18TopicRowMemory.unsure.remove(key)
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    L18PublishLive.l18NoteUnsure(key, editor)
    #expect(L18TopicRowMemory.unsure.contains(key) == false)
}

@MainActor @Test func stopsMovedInTheStoryKeepTheirOwnValuesOverLaterSaves() throws {
    let route = topicSendStoryRoute()
    var visit = TopicSendVisit(route)
    var page = visit.reference
    func check(_ sent: ProjectEditDraft) {
        let nodes = L18PublishLive.l18SentNodes(sent.chapters[0])
        #expect(nodes.map { $0.name } == ["第一章-站2", "第一章-站1", "第一章-站3"])
        #expect(nodes.map { $0.localMetadata["hookText"] } == [.string("钩子2"), .string("钩子1"), .string("钩子3")])
        #expect(nodes.map { $0.latitude } == ["31.01", "31.00", "31.02"])
    }
    // The story flow moves its blocks; the stop list stays as it was.
    page.chapters[0].blocks.swapAt(1, 2)
    check(try visit.save(page))
    page.name = "新名字"
    check(try visit.save(page))
    page.chapters[0].title = "新章节"
    check(try visit.save(page))
    page.chapters[0].stops[0].about = "新介绍"
    let last = try visit.save(page)
    check(last)
    #expect(last.chapters[0].nodes.first { $0.name == "第一章-站1" }?.description == "新介绍")
    // The same page without its row map: which row is which can't be known, so nothing is sent.
    #expect(L18PublishLive.l18Settled(page, stored: visit.stored) == nil)
}

@MainActor @Test func stopsMovedInTheListKeepTheirOwnValuesOverLaterSaves() throws {
    var visit = TopicSendVisit(topicSendStoryRoute())
    var page = visit.reference
    page.chapters[0].stops.swapAt(0, 1)
    for title in ["第一章", "新章节", "再改一次"] {
        page.chapters[0].title = title
        let nodes = L18PublishLive.l18SentNodes(try visit.save(page).chapters[0])
        #expect(nodes.map { $0.name } == ["第一章-站2", "第一章-站1", "第一章-站3"])
        #expect(nodes.map { $0.localMetadata["hookText"] } == [.string("钩子2"), .string("钩子1"), .string("钩子3")])
    }
    #expect(L18PublishLive.l18Settled(page, stored: visit.stored) == nil)
}

@MainActor @Test func aNewStopIsLearnedAtTheStoryPlaceItWasSentTo() throws {
    var visit = TopicSendVisit(topicSendStoryRoute())
    var page = visit.reference
    page.chapters[0].stops.append(L18TopicStop(name: "新站", address: "新地址", about: "", minutes: 10, id: "page-new",
                                               latitude: 31.5, longitude: 121.5, countryCode: nil, templateID: 9, photoURL: nil))
    page.chapters[0].blocks.insert(L18TopicStoryBlock(kind: .node, stopID: "page-new"), at: 1)
    try visit.save(page)
    page.name = "新名字"
    let sent = try visit.save(page)
    let nodes = L18PublishLive.l18SentNodes(sent.chapters[0])
    #expect(nodes.map { $0.name } == ["新站", "第一章-站1", "第一章-站2", "第一章-站3"])
    #expect(nodes.map { $0.localMetadata["hookText"] } == [nil, .string("钩子1"), .string("钩子2"), .string("钩子3")])
    let key = try #require(visit.rows["page-new"])
    #expect(visit.stored.chapters[0].nodes.first { L18PublishLive.l18Key($0) == key }?.name == "新站")
}

/// QA-595: chapters, stops and tickets are numbered each on their own, so a stop, its chapter and a ticket can share a number.
@MainActor @Test func aStopWithItsChaptersNumberKeepsItsHookAndItsPlace() throws {
    // The numbers clash again after the save, or not.
    for (shared, lead) in [("chapter", 0), ("chapter", 500), ("ticket", 0), ("ticket", 500), ("both", 0), ("both", 500)] {
        var route = topicSendStoryRoute()
        let number: ProjectEditJSON = try #require(route.chapters[0].nodes[0].localMetadata["id"])
        if shared != "ticket" { route.chapters[0].preserved["id"] = number }
        if shared != "chapter" { route.tickets[0].localMetadata["id"] = number }
        var visit = TopicSendVisit(route)
        visit.chapterLead = lead
        var page = visit.reference
        // The second stop is dragged above the first text, then the chapter is renamed: two saves in one visit.
        page.chapters[0].blocks.insert(page.chapters[0].blocks.remove(at: 2), at: 0)
        try visit.save(page)
        page.chapters[0].title = "第一章 改"
        try visit.save(page)
        let chapter = visit.stored.chapters[0]
        #expect(chapter.name == "第一章 改")
        #expect(chapter.nodes.map { $0.name } == ["第一章-站2", "第一章-站1", "第一章-站3"])
        #expect(chapter.nodes.map { $0.localMetadata["hookText"] } == [.string("钩子2"), .string("钩子1"), .string("钩子3")])
        #expect(chapter.blocks?.map(\.nodeID) == [chapter.nodes[0].id, "", chapter.nodes[1].id, chapter.nodes[2].id])
        #expect(visit.stored.tickets.map { $0.name } == route.tickets.map { $0.name })
    }
}

@MainActor @Test func learnedRowsRekeyAPageDraftAfterAWrite() {
    let stored = topicSendStoredRoute()
    var page = L18PublishLive.l18Draft(from: stored)
    for c in page.chapters.indices {
        page.chapters[c].id = "page-c\(c)"
        for n in page.chapters[c].stops.indices { page.chapters[c].stops[n].id = "page-c\(c)n\(n)" }
    }
    let map = L18PublishLive.l18Learn(page: page, sent: topicSendBuilt(page, on: stored), stored: stored)
    #expect(map[L18PublishLive.l18ChapterRow("page-c0")] == L18PublishLive.l18ChapterRow("s100"))
    #expect(map["page-c1n2"] == "s1012")
    var later = page
    later.chapters[0].stops.removeFirst()
    let keyed = L18PublishLive.l18Rekeyed(later, map)
    #expect(keyed.chapters[0].stops.map { $0.id } == ["s1001", "s1002"])
}

/// The stored route as the server returns it after a save: every chapter, stop and ticket has a new id.
@MainActor private func topicSendRenumbered(_ stored: ProjectEditDraft, by offset: Int) -> ProjectEditDraft {
    var next = stored
    for c in next.chapters.indices {
        if let id = next.chapters[c].preserved["id"]?.integer { next.chapters[c].preserved["id"] = .number(Decimal(id + offset)) }
        for n in next.chapters[c].nodes.indices {
            if let id = next.chapters[c].nodes[n].localMetadata["id"]?.integer {
                next.chapters[c].nodes[n].localMetadata["id"] = .number(Decimal(id + offset))
            }
        }
    }
    for t in next.tickets.indices {
        if let id = next.tickets[t].localMetadata["id"]?.integer { next.tickets[t].localMetadata["id"] = .number(Decimal(id + offset)) }
    }
    return next
}

@MainActor @Test func aPageOfAnEarlierSaveKeepsWhatItDoesNotShow() throws {
    var before = topicSendStoredRoute()
    before.chapters[0].preserved["termsMode"] = .string("TRAFFIC")
    before.chapters[0].preserved["maxMerchant"] = .number(0)
    before.chapters[1].nodes[1].localMetadata["hookText"] = .string("钟声")
    let stored = topicSendRenumbered(before, by: 5000)
    // The app was closed: the page still names the rows of the earlier save.
    var page = L18PublishLive.l18Draft(from: before)
    page.name = "新名字"
    let map = try #require(L18PublishLive.l18Settled(page, stored: stored))
    let keyed = L18PublishLive.l18Rekeyed(page, map)
    let loaded = L18PublishLive.l18Draft(from: stored)
    let merged = L18PublishLive.l18Merge(page: keyed, loaded: loaded, baseline: stored, fresh: stored)
    #expect(merged.chapters.map { L18PublishLive.l18Key($0) } == stored.chapters.map { L18PublishLive.l18Key($0) })
    #expect(merged.chapters[0].preserved["termsMode"] == .string("TRAFFIC"))
    #expect(merged.chapters[0].preserved["maxMerchant"] == .number(0))
    #expect(merged.chapters[1].nodes[1].localMetadata["hookText"] == .string("钟声"))
    #expect(merged.tickets.map { L18PublishLive.l18Key($0) } == stored.tickets.map { L18PublishLive.l18Key($0) })
}

@MainActor @Test func aRowOfAnEarlierSaveNeverGoesOutAsNew() throws {
    let before = topicSendStoredRoute()
    let stored = topicSendRenumbered(before, by: 5000)
    // A new chapter is new; the old rows still find theirs.
    var page = L18PublishLive.l18Draft(from: before)
    var added = page.chapters[0]
    added.id = "page-new"
    added.stops = []
    page.chapters.insert(added, at: 0)
    let map = try #require(L18PublishLive.l18Settled(page, stored: stored))
    #expect(map["page-new"] == nil)
    #expect(map[L18PublishLive.l18ChapterRow("s100")] == L18PublishLive.l18ChapterRow("s5100"))
    // Counts that disagree leave a doubt: nothing is sent.
    page.chapters.removeLast()
    #expect(L18PublishLive.l18Settled(page, stored: stored) == nil)
    // Old rows in another order than their numbers: the same.
    var swapped = L18PublishLive.l18Draft(from: before)
    swapped.chapters.swapAt(0, 1)
    #expect(L18PublishLive.l18Settled(swapped, stored: stored) == nil)
    // On its own ids nothing is mapped, and a removed chapter is simply gone.
    var same = L18PublishLive.l18Draft(from: stored)
    same.chapters.removeLast()
    #expect(L18PublishLive.l18Settled(same, stored: stored) == [:])
}

@MainActor @Test func theRowMapTravelsWithTheLocalCopyOnly() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    var wire = topicSendDraft()
    let map = ["page-c0": "s100", "s90": "s100"]
    wire.preserved[L18PublishLive.l18PageRowsKey] = L18PublishLive.l18RowsValue(map)
    let saved = editor.saveLocal(wire)
    #expect(saved)
    let reopened = topicSendEditor(service, storage: storage, owner: owner)
    await reopened.load()
    guard case .ready(let envelope) = reopened.restore else {
        Issue.record("the saved draft is offered again")
        return
    }
    #expect(L18PublishLive.l18RowsMap(envelope.draft) == map)
    editor.prepare(wire, intent: .saveCloudDraft)
    #expect(try #require(editor.confirmation).payload[L18PublishLive.l18PageRowsKey] == nil)
}

@MainActor @Test func contentThePageWouldCutOpensViewOnly() {
    var long = ProjectEditDraft(product: .city)
    long.name = String(repeating: "长", count: 31)
    #expect(L18PublishLive.l18Representable(long) == false)
    var text = ProjectEditDraft(product: .city)
    text.description = String(repeating: "字", count: 201)
    #expect(L18PublishLive.l18Representable(text) == false)
    var cents = ProjectEditDraft(product: .city)
    var ticket = ProjectEditTicket(); ticket.price = "29.90"
    cents.tickets = [ticket]
    #expect(L18PublishLive.l18Representable(cents) == false)
    ticket.price = "29"
    cents.tickets = [ticket]
    #expect(L18PublishLive.l18Representable(cents) == true)
}

@MainActor @Test func aStoryThePageCannotShowOpensViewOnly() {
    var draft = ProjectEditDraft(product: .city)
    var chapter = ProjectEditChapter()
    // A picture row (gallery) has no block on the page; a single picture has one.
    chapter.blocks = [ProjectEditBlock(kind: .text, content: "一"), ProjectEditBlock(kind: .gallery)]
    draft.chapters = [chapter]
    #expect(L18PublishLive.l18Representable(draft) == false)
    chapter.blocks = [ProjectEditBlock(kind: .text, content: "一"), ProjectEditBlock(kind: .image, url: "https://media.example/a.jpg")]
    draft.chapters = [chapter]
    #expect(L18PublishLive.l18Representable(draft) == true)
}

// MARK: the result comes from publish-status

@MainActor @Test func publishedOnlyWhenPublicAndOnSale() {
    let live = TopicPublicationStatus(review: .init(state: "APPROVED", passed: true), visibility: .init(visible: true), sale: .init(onSale: true))
    #expect(L18PublishLive.l18Outcome(live) == .published)
    let notOnSale = TopicPublicationStatus(review: .init(state: "APPROVED", passed: true), visibility: .init(visible: true), sale: .init(onSale: false))
    #expect(L18PublishLive.l18Outcome(notOnSale) == .inReview)
    let pending = TopicPublicationStatus(review: .init(state: "PENDING", pending: true), visibility: .init(visible: false))
    #expect(L18PublishLive.l18Outcome(pending) == .inReview)
    // Kept hidden because a text check could not run: still in review.
    let hidden = TopicPublicationStatus(review: .init(state: "PENDING", pending: true), visibility: .init(visible: false, reason: "TEXT_CHECK_UNAVAILABLE"))
    #expect(L18PublishLive.l18Outcome(hidden) == .inReview)
    let refused = TopicPublicationStatus(review: .init(state: "REJECTED", passed: false, detail: "封面需要更换"), visibility: .init(visible: false))
    #expect(L18PublishLive.l18Outcome(refused) == .refused("封面需要更换"))
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus()) == .inReview)
}

// MARK: dates go with create / update

@MainActor @Test func missingDatesAreTodayAndOneYearAndSaleEndsWithTheRoute() throws {
    var wire = ProjectEditDraft(product: .freeExplore)
    wire.recruitDeadline = "2027-01-01"
    let now = try #require(ISO8601DateFormatter().date(from: "2026-12-22T10:00:00Z"))
    L18PublishLive.l18Dates(&wire, now: now)
    #expect(wire.recruitDeadline.isEmpty)
    #expect(!wire.startDate.isEmpty)
    #expect(wire.endDate.hasPrefix("2027-12-2"))
    let end = try #require(ProjectEditValidation.dateTime(wire.endDate, endOfDay: true))
    #expect(wire.preserved["saleEndAt"] == .string(end))
    // A kept sale end that is after now and not after the end stays.
    var kept = ProjectEditDraft(product: .city)
    kept.startDate = "2027-01-02 09:00"; kept.endDate = "2027-03-01 21:00"
    kept.preserved["saleEndAt"] = .string("2027-02-01 12:00:00")
    L18PublishLive.l18Dates(&kept, now: now)
    #expect(kept.preserved["saleEndAt"] == .string("2027-02-01 12:00:00"))
    // One after the route's end is moved to the end.
    kept.preserved["saleEndAt"] = .string("2027-05-01 12:00:00")
    L18PublishLive.l18Dates(&kept, now: now)
    #expect(kept.preserved["saleEndAt"] == .string("2027-03-01 21:00:00"))
}

// MARK: v2 create carries its own request id

@MainActor @Test func v2CreateCarriesItsRequestIDAndTheBoundaryAdmitsIt() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = topicSendEditor(service, storage: storage, owner: owner)
    await editor.load()
    editor.prepare(topicSendDraft(), intent: .saveCloudDraft)
    let confirmation = try #require(editor.confirmation)
    let path = try ProjectEditStoryContract.path(payload: confirmation.payload, baseline: nil)
    #expect(path == ProjectEditStoryContract.createPath)
    #expect(confirmation.payload["requestId"] == .string(confirmation.id.uuidString.lowercased()))
    let base = URL(string: "https://publish-topic-send.test")!
    let request = try OperationAdapterHTTP.json(configuration: try APIConfiguration(baseURL: base), path: path,
                                                body: ProjectEditRequestContract.payloadBytes(confirmation.payload), token: "synthetic-topic-send-7")
    #expect(ProjectEditCompositionRoute(request: request, baseURL: base)?.path == ProjectEditStoryContract.createPath)
}

// MARK: 查看结果 after a lost publish-draft answer

@MainActor @Test func aKeptPublishRequestIsResentOnlyForTheSamePageWhileStillADraft() {
    let draft = TopicPublicationStatus(draft: .init(isDraft: true))
    let review = TopicPublicationStatus(draft: .init(isDraft: false), review: .init(state: "PENDING", pending: true))
    // Unchanged (same hash, or an older record without one), still a draft: the same request again.
    #expect(L18PublishLive.l18KeptRequestStep(draft, keptHash: "h1", pageHash: "h1") == .resend)
    #expect(L18PublishLive.l18KeptRequestStep(draft, keptHash: nil, pageHash: "h1") == .resend)
    #expect(L18PublishLive.l18KeptRequestStep(nil, keptHash: "h1", pageHash: "h1") == .resend)
    // Changed and no status: the first request may have arrived, so nothing is written.
    #expect(L18PublishLive.l18KeptRequestStep(nil, keptHash: "h1", pageHash: "h2") == .unconfirmed)
    #expect(L18PublishLive.l18KeptRequestStep(TopicPublicationStatus(review: .init(state: "DRAFT")), keptHash: "h1", pageHash: "h1") == .resend)
    // Changed, still a draft: update first, then publish-draft with the kept id.
    #expect(L18PublishLive.l18KeptRequestStep(draft, keptHash: "h1", pageHash: "h2") == .update)
    // Already sent: the state is shown; a changed page keeps its device copy.
    #expect(L18PublishLive.l18KeptRequestStep(review, keptHash: "h1", pageHash: "h1") == .sent(keepLocal: false))
    #expect(L18PublishLive.l18KeptRequestStep(review, keptHash: "h1", pageHash: "h2") == .sent(keepLocal: true))
}

@MainActor @Test func aRefusedPublishLooksOnceWhetherTheFirstRequestFinished() {
    // 该主题不是草稿: the first request finished in between, so the state is shown.
    #expect(L18PublishLive.l18PublishedMeanwhile(TopicPublicationStatus(draft: .init(isDraft: false), review: .init(state: "PENDING"))) == true)
    // Still a draft: the server's message, as before.
    #expect(L18PublishLive.l18PublishedMeanwhile(TopicPublicationStatus(draft: .init(isDraft: true))) == false)
    #expect(L18PublishLive.l18PublishedMeanwhile(nil) == false)
}

// MARK: every new route through v2/create

@MainActor @Test func freeExploreNewRouteGoesThroughV2WithItsRequestID() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let editor = ProjectEditCoordinator(initial: .init(draft: ProjectEditDraft(product: .freeExplore)), service: service,
                                        store: .init(storage: storage), currentSession: { owner.session })
    await editor.load()
    var wire = ProjectEditSyntheticFixtures.draft(product: .freeExplore)
    wire.imgUrl = "https://media.example/cover.jpg"
    wire.publishToCreative = false
    for index in wire.chapters.indices { wire.chapters[index].blocks = nil }
    L18PublishLive.l18UseV2(&wire)
    #expect(wire.chapters.allSatisfy { $0.blocks != nil })
    editor.prepare(wire, intent: .saveCloudDraft)
    let confirmation = try #require(editor.confirmation)
    #expect(try ProjectEditStoryContract.path(payload: confirmation.payload, baseline: nil) == ProjectEditStoryContract.createPath)
    #expect(confirmation.payload["requestId"] == .string(confirmation.id.uuidString.lowercased()))
}

// MARK: pass routes (owner's server notes, 22 Dec)

@MainActor @Test func passRouteDatesAreChinaTimeFromAPhoneInLosAngeles() throws {
    // 22 Dec 23:30 in Los Angeles is 23 Dec 15:30 in China.
    let now = try #require(ISO8601DateFormatter().date(from: "2026-12-23T07:30:00Z"))
    var wire = ProjectEditDraft(product: .city)
    wire.recruitDeadline = "2027-01-01"
    L18PublishLive.l18Dates(&wire, now: now)
    #expect(wire.startDate == "2026-12-23 15:30")
    #expect(wire.endDate == "2027-12-23 15:30")
    #expect(wire.preserved["saleEndAt"] == .string("2027-12-23 15:30:00"))
    #expect(wire.recruitDeadline.isEmpty)
    // A route end that already passed is set again when publish-check says the sale dates are wrong.
    var passed = ProjectEditDraft(product: .city)
    passed.startDate = "2026-01-01 09:00"; passed.endDate = "2026-06-01 21:00"
    L18PublishLive.l18Dates(&passed, force: true, now: now)
    #expect(passed.endDate == "2027-12-23 15:30")
    #expect(passed.preserved["saleEndAt"] == .string("2027-12-23 15:30:00"))
}

@MainActor @Test func passRouteSendsItsOwnedClubAndNoClubPool() {
    let baseline = topicSendStoredRoute()
    let loaded = L18PublishLive.l18Draft(from: baseline)
    var page = loaded
    page.clubID = 42
    var fresh = baseline
    fresh.clubID = 42
    let merged = L18PublishLive.l18Merge(page: page, loaded: loaded, baseline: baseline, fresh: fresh)
    #expect(merged.clubID == 42)
    #expect((try? ProjectClubLead.wireValue(merged)) == .number(0))
}

@MainActor @Test func checkCodesStopAPassRouteEvenAtWarn() throws {
    let body = #"{"code":200,"data":[{"level":"warn","code":"SALE_CLUB_REQUIRED","message":"x"},{"level":"warn","code":"NODE_POSITION_OUTSIDE_COUNTRY","nodeId":1001,"message":"y"},{"level":"warn","code":"SOMETHING_ELSE","message":"z"},{"level":"error","code":"NEW_CODE","message":"服务器的话"}]}"#
    let report = try TopicPublishCheckReport.decode(Data(body.utf8), status: 200, topicID: 501)
    let pass = L18PublishLive.l18Problems(report, pass: true)
    #expect(pass.map { $0.code } == ["SALE_CLUB_REQUIRED", "NODE_POSITION_OUTSIDE_COUNTRY", "NEW_CODE"])
    #expect(pass[1].stopID == "s1001")
    let city = L18PublishLive.l18Problems(report, pass: false)
    #expect(city.map { $0.code } == ["NEW_CODE"])
    #expect(city.first?.message == "服务器的话")
}

@MainActor @Test func nextStepCodeNamesTheStateAndOnSaleAloneIsPublished() {
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus(sale: .init(onSale: true))) == .published)
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus(review: .init(passed: false), sale: .init(onSale: true))) == .published)
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus(sale: .init(onSale: false, nextStepCode: "PROJECT_REVIEW"))) == .inReview)
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus(sale: .init(onSale: false, nextStepCode: "SALE_REVIEW"))) == .inReview)
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus(sale: .init(onSale: false, nextStepCode: "PRICING_NEEDED"))) == .pricingNeeded)
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus(sale: .init(onSale: false, nextStepCode: "RECRUITING"))) == .recruiting)
    #expect(L18PublishLive.l18Outcome(TopicPublicationStatus(review: .init(passed: true), visibility: .init(visible: true))) == .inReview)
}

@MainActor @Test func aRefusedWriteKeepsTheServersOwnText() {
    #expect(ProjectEditHTTPService.rejectionText(Data(#"{"code":500,"msg":"节点坐标不在所选国家"}"#.utf8)) == "节点坐标不在所选国家")
    #expect(ProjectEditHTTPService.rejectionText(Data(#"{"code":500}"#.utf8)) == nil)
}

// MARK: a lost answer on an update

@MainActor private func topicSendStalePending() throws -> (ProjectEditPending, ProjectEditSnapshot) {
    var stored = topicSendDraft()
    stored.baseRevision = "r1"
    let baseline = ProjectEditSnapshot(topicID: 501, scope: .full, draft: stored)
    var changed = stored
    changed.name = "城市线索路线 · 改"
    let payload = try ProjectEditContract.payload(changed, topicID: 501, scope: .full, baseline: baseline)
    var pending = ProjectEditPending(operationID: UUID(), ownerKey: "17:topic-send-1222:7", identity: try ProjectEditDraftIdentity(topicID: 501),
                                     payload: payload, baseline: baseline)
    pending.dispatchStarted = true
    return (pending, baseline)
}

@MainActor @Test func aStaleUpdateIsSettledByReadingTheTopicAgain() throws {
    let now = Date()
    let (pending, baseline) = try topicSendStalePending()
    let sentAt: Date? = now.addingTimeInterval(-120)
    // Arrived: the stored content is what the update sent.
    var arrived = pending.baseline!.draft
    arrived.name = "城市线索路线 · 改"
    arrived.baseRevision = "r2"
    #expect(ProjectEditCoordinator.staleUpdateDecision(pending, sentAt: sentAt, fresh: .init(topicID: 501, draft: arrived), now: now) == .acknowledged)
    // Not arrived: the stored revision is still the baseline's.
    #expect(ProjectEditCoordinator.staleUpdateDecision(pending, sentAt: sentAt, fresh: baseline, now: now) == .notSent)
    // Something else changed it: the fresh read becomes the baseline.
    var other = baseline.draft
    other.description = "别处改过"
    other.baseRevision = "r3"
    #expect(ProjectEditCoordinator.staleUpdateDecision(pending, sentAt: sentAt, fresh: .init(topicID: 501, draft: other), now: now) == .rebased)
    // The read failed: stays unknown.
    #expect(ProjectEditCoordinator.staleUpdateDecision(pending, sentAt: sentAt, fresh: nil, now: now) == .wait)
}

@MainActor @Test func aYoungUpdateOrACreateIsNeverSettledThisWay() throws {
    let now = Date()
    let (pending, baseline) = try topicSendStalePending()
    #expect(ProjectEditCoordinator.staleUpdateDecision(pending, sentAt: now.addingTimeInterval(-10), fresh: baseline, now: now) == .wait)
    // A record from before the dispatch time was kept counts as old.
    #expect(ProjectEditCoordinator.staleUpdateDecision(pending, sentAt: nil, fresh: baseline, now: now) == .notSent)
    let create = ProjectEditPending(operationID: UUID(), ownerKey: "17:topic-send-1222:7", identity: try ProjectEditDraftIdentity(),
                                    payload: [:], baseline: nil)
    #expect(ProjectEditCoordinator.staleUpdateDecision(create, sentAt: nil, fresh: baseline, now: now) == .wait)
}

// MARK: place-country

@MainActor @Test func placeCountryIsTheExactTwoFieldForm() throws {
    let base = URL(string: "https://publish-topic-send.test")!
    let request = try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "us", token: "synthetic-topic-send-7")
    #expect(request.httpMethod == "POST")
    #expect(request.url == base.appendingPathComponent("api/template/topic-template/place-country"))
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body.contains("name=\"placeCountryCode\"\r\n\r\nUS\r\n"))
    #expect(body.contains("name=\"topicId\"\r\n\r\n501\r\n"))
    #expect(TopicPlaceCountry.accepts(request, baseURL: base))
    #expect(ProjectEditCompositionRoute(request: request, baseURL: base)?.path == TopicPlaceCountry.path)
    #expect(ProjectEditCompositionRoute(request: request, baseURL: base)?.feature == .projectWrite)
    var tampered = request
    tampered.httpBody = Data(body.replacingOccurrences(of: "US", with: "USA").utf8)
    #expect(!TopicPlaceCountry.accepts(tampered, baseURL: base))
    let cleared = try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "", token: "synthetic-topic-send-7")
    #expect(TopicPlaceCountry.accepts(cleared, baseURL: base))
    #expect(throws: APIError.self) { try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "U1", token: "synthetic-topic-send-7") }
}

@MainActor @Test func placeCountryIsSkippedForANewRouteInChinaOrWithoutAValue() {
    #expect(TopicPlaceCountry.shouldSend(nil, newRoute: true) == false)
    #expect(TopicPlaceCountry.shouldSend("CN", newRoute: true) == false)
    #expect(TopicPlaceCountry.shouldSend("cn", newRoute: true) == false)
    #expect(TopicPlaceCountry.shouldSend("", newRoute: true) == false)
    #expect(TopicPlaceCountry.shouldSend("US", newRoute: true) == true)
    #expect(TopicPlaceCountry.shouldSend("CN", newRoute: false) == true)
    #expect(TopicPlaceCountry.shouldSend("", newRoute: false) == true)
    #expect(TopicPlaceCountry.shouldSend(nil, newRoute: false) == false)
    #expect(TopicPlaceCountry.shouldSend("USA", newRoute: false) == false)
}

@MainActor @Test func placeCountryAnswers() {
    #expect(TopicPlaceCountry.decode(Data(#"{"code":200,"data":null}"#.utf8), status: 200) == .saved)
    #expect(TopicPlaceCountry.decode(Data(#"{"code":500,"msg":"国家代码无效"}"#.utf8), status: 200) == .rejected("国家代码无效"))
    #expect(TopicPlaceCountry.decode(Data(), status: 401) == .unauthorized)
    #expect(TopicPlaceCountry.decode(Data("<html>".utf8), status: 502) == .unconfirmed)
}

@MainActor @Test func placeCountryIsAProjectWriteRoute() throws {
    #expect(BusinessRuntimeFeature.projectWrite.accepts(try BusinessRuntimeRoute.post(TopicPlaceCountry.path)))
    #expect(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + TopicPlaceCountry.path))
}

// MARK: the registration form is never printed

@MainActor @Test func registrationFormDescriptionsAreRedacted() {
    let form = L18PublisherRegistration(name: "测试姓名", idNumber: "ID-NOT-A-REAL-NUMBER", consent: true)
    #expect(!String(describing: form).contains("ID-NOT-A-REAL-NUMBER"))
    #expect(!String(reflecting: form).contains("ID-NOT-A-REAL-NUMBER"))
    #expect(!"\(form)".contains("测试姓名"))
    #expect(Mirror(reflecting: form).children.isEmpty)
}

@MainActor @Test func aStoredDraftSentWithUSPlacesCanGoBackToChina() {
    // Created by this send: CN (and nothing) is skipped.
    #expect(!L18PublishLive.l18SendsCountry("CN", justCreated: true))
    #expect(!L18PublishLive.l18SendsCountry(nil, justCreated: true))
    #expect(L18PublishLive.l18SendsCountry("US", justCreated: true))
    // A topic that already existed (also a new route sent before): CN goes out and replaces US.
    #expect(L18PublishLive.l18SendsCountry("CN", justCreated: false))
    #expect(L18PublishLive.l18SendsCountry("US", justCreated: false))
}

// MARK: a blocked editor is read again

@MainActor @Test func aBlockedEditorIsReadAgainAndTheDraftSavesOnceOnline() async throws {
    let service = TopicSendService(), storage = ProjectEditMemoryStorage(), owner = TopicSendOwner()
    let stored = topicSendDraft()
    service.server = ProjectEditSnapshot(topicID: 501, scope: .full, draft: stored, isServerDraft: true)
    service.offlineReads = 1
    let editor = ProjectEditCoordinator(initial: .init(topicID: 501, draft: stored), service: service,
                                        store: .init(storage: storage), currentSession: { owner.session })
    await editor.load()
    #expect(editor.state == .blocked)
    var changed = stored
    changed.name = "城市线索路线 · 本机"
    let refusedOffline = editor.saveLocal(changed)
    #expect(refusedOffline == false)
    // Back online: the page's next step leaves the blocked state and reads again.
    await L18PublishLive.l18Ready(editor)
    #expect(editor.state != .blocked)
    #expect(editor.snapshot?.topicID == 501)
    let saved = editor.saveLocal(changed)
    #expect(saved)
}

// MARK: a lost first create and a different route

@MainActor @Test func aLostCreateIsContinuedOnlyByItsOwnRoute() {
    let kept = Data(#"{"form":{"routeID":"route-a","name":"第一条路线"},"version":1}"#.utf8)
    // The same route with a changed name after the lost answer: continue (the change goes out as the update).
    let edited = Data(#"{"form":{"routeID":"route-a","name":"第一条路线 · 改"},"version":1}"#.utf8)
    #expect(L18PublishLive.l18ContinuesLockedCreate(kept: kept, page: edited))
    // Two new routes with the same content but their own ids: not continued.
    let other = Data(#"{"form":{"routeID":"route-b","name":"第一条路线"},"version":1}"#.utf8)
    #expect(!L18PublishLive.l18ContinuesLockedCreate(kept: kept, page: other))
    // No id kept (an older page), or nothing kept: never continued.
    let older = Data(#"{"form":{"name":"第一条路线"},"version":1}"#.utf8)
    #expect(!L18PublishLive.l18ContinuesLockedCreate(kept: older, page: older))
    #expect(!L18PublishLive.l18ContinuesLockedCreate(kept: nil, page: edited))
}

@MainActor @Test func aStopPhotoIsSentAsTheNodePicture() {
    let with = L18TopicEditWire.node(L18TopicStop(name: "钟楼", address: "一号路", about: "", minutes: 30, photoURL: "https://media.example/stop.jpg"))
    #expect(with.imgUrl == "https://media.example/stop.jpg")
    let without = L18TopicEditWire.node(L18TopicStop(name: "钟楼", address: "一号路", about: "", minutes: 30))
    #expect(without.imgUrl.isEmpty)
}

@MainActor @Test func aNewStopPhotoReachesTheStoredStopAndTheOthersKeepTheirs() {
    let merged = topicSendMerged { $0.chapters[0].stops[1].photoURL = "https://media.example/new.jpg" }
    #expect(merged.chapters[0].nodes.map { $0.imgUrl } == ["", "https://media.example/new.jpg", ""])
    #expect(merged.chapters[0].nodes.map { $0.localMetadata["id"] } == [.number(1000), .number(1001), .number(1002)])
}

@MainActor @Test func aFailedCheckBeforeTheCreateIsTheDraftStepNotABlockedAccount() {
    #expect(L18PublishLive.l18Blocked("projectEdit.preflightFailed", step: .draft, topicID: nil)
            == .failed(step: .draft, topicID: nil, network: false, message: nil))
    #expect(L18PublishLive.l18Blocked("projectEdit.preflightFailed", step: .publish, topicID: 501)
            == .failed(step: .publish, topicID: 501, network: false, message: nil))
    let other = L18PublishLive.l18Blocked("projectEdit.memberMismatch", step: .draft, topicID: nil)
    #expect(other != .failed(step: .draft, topicID: nil, network: false, message: nil))
}

@MainActor @Test func realNameFollowsTheServersRuleOnTicketsAndSelfPlay() {
    var route = L18TopicDraft(name: "路线", about: "", categoryIDs: [], coverURL: nil, freeExplore: false, start: "2027-01-01",
                              end: "2027-12-31", recruitDeadline: "", chapters: [], tickets: [], galleryURLs: [])
    // No tickets: required.
    #expect(L18PublishLive.l18IdentityRequired(route))
    // A pass route has no tickets and a self-play price: required, whatever the account's market.
    route.pass = true
    #expect(L18PublishLive.l18IdentityRequired(route))
    route.pass = false
    // Every ticket free: not required.
    route.tickets = [L18TopicTicket(name: "免费票", price: "0", stock: "10", saleStart: "", saleEnd: "", note: "")]
    #expect(!L18PublishLive.l18IdentityRequired(route))
    // One priced ticket (or one without a price): required.
    route.tickets.append(L18TopicTicket(name: "成人票", price: "29", stock: "10", saleStart: "", saleEnd: "", note: ""))
    #expect(L18PublishLive.l18IdentityRequired(route))
    route.tickets = [L18TopicTicket(name: "未定价", price: "", stock: "10", saleStart: "", saleEnd: "", note: "")]
    #expect(L18PublishLive.l18IdentityRequired(route))
}

// MARK: 发布活动 (QA-445, QA-446)

@MainActor private func activityForm(template: Int?, place: L18PublishPlace?) -> L18ActivityDraft {
    L18ActivityDraft(name: "外滩夜行", about: "沿江走一圈", placeName: place?.name ?? "外滩源", start: "2030-01-05 19:00",
                     end: "2030-01-05 21:00", categoryIDs: [3], templateID: template, collaboratorIDs: [],
                     tickets: [L18ActivityTicket(name: "标准票", price: "0", stock: "20")],
                     coverURL: "https://media.example/cover.jpg", place: place)
}

@Test @MainActor func anEventGoesOutWithItsMapPointAndWithoutATemplate() throws {
    let place = L18PublishPlace(name: "外滩源", address: "圆明园路 169 号", latitude: 31.2431, longitude: 121.4862, countryCode: "CN")
    let wire = L18PublishLive.l18ActivityWire(activityForm(template: nil, place: place), coverURL: "https://media.example/cover.jpg")
    #expect(L18PublishLive.l18ActivityMissing(wire) == nil)
    let body = try wire.wire()
    #expect(body["templateId"] == nil)
    #expect(body["addressName"] == .string("外滩源"))
    #expect(body["address"] == .string("圆明园路 169 号"))
    #expect(body["latitude"] == .string("31.2431"))
    #expect(body["longitude"] == .string("121.4862"))
    let played = L18PublishLive.l18ActivityWire(activityForm(template: 21, place: place), coverURL: "https://media.example/cover.jpg")
    #expect(try played.wire()["templateId"] == .number(21))
}

@Test @MainActor func anEventWithoutAMapPointNamesThePlace() {
    let bare = L18PublishPlace(name: "外滩源", address: "")
    for place in [nil, bare] {
        let wire = L18PublishLive.l18ActivityWire(activityForm(template: nil, place: place), coverURL: "https://media.example/cover.jpg")
        #expect(L18PublishLive.l18ActivityMissing(wire) == "addressName")
    }
    var form = activityForm(template: nil, place: nil)
    form.about = " "
    #expect(L18PublishLive.l18ActivityMissing(L18PublishLive.l18ActivityWire(form, coverURL: "https://media.example/cover.jpg")) == "description")
}

// MARK: 编辑活动

@MainActor private func storedEvent(tickets: ProjectEditJSON? = nil, locked: Bool = false) throws -> ActivityEditingSnapshot {
    let body: [String: ProjectEditJSON] = [
        "id": .number(411), "memberId": .number(7), "timeLocationLocked": .bool(locked), "name": .string("外滩夜行"),
        "description": .string("沿江走一圈"), "imgUrl": .string("https://media.example/a.jpg"),
        "imgArr": .string("https://media.example/a.jpg,https://media.example/b.jpg"),
        "addressName": .string("外滩源"), "address": .string("圆明园路 169 号"),
        "latitude": .string("31.24310"), "longitude": .string("121.48620"),
        "startDate": .string("2030-01-05 19:03:00"), "endDate": .string("2030-01-05 21:00:00"),
        "categoryIds": .string("3"), "templateId": .number(21), "templateName": .string("夜行"),
        "sysCategoryList": .array([.object(["id": .number(3), "categoryName": .string("城市")])]),
        "collaboratorsList": .array([.object(["memberId": .number(7), "memberNickname": .string("我")]),
                                     .object(["memberId": .number(9), "memberNickname": .string("林野")])]),
        "omsTicketList": tickets ?? .array([.object(["id": .number(81), "name": .string("早鸟票"), "price": .number(0),
                                                    "totalInventory": .number(20), "description": .string("含饮料")])]),
    ]
    let session = PublishingSession(namespace: "test", accountID: 7, epoch: UUID(), role: "club", region: .china)
    return try ActivityEditingSnapshot(id: 411, value: .object(body), session: session)
}

@MainActor @Test func anUntouchedEventGoesBackAsItCame() throws {
    let source = try storedEvent()
    let seed = L18PublishLive.l18ActivitySeed(source)
    #expect(seed.draft.start == "2030-01-05 19:03")
    #expect(seed.draft.collaboratorIDs == [9])
    #expect(seed.draft.tickets.first?.serverID == 81)
    #expect(seed.template?.name == "夜行")
    let wire = L18PublishLive.l18ActivityEditDraft(seed.draft, edit: L18ActivityEdit(source: source, seed: seed.draft))
    #expect(wire.inputs == ActivityEditingDraft(source: source).inputs)
    #expect(!wire.changed)
}

@MainActor @Test func aTitleOnlyChangeLeavesTicketsAndPartnersOut() throws {
    let source = try storedEvent()
    let seed = L18PublishLive.l18ActivitySeed(source).draft
    var form = seed
    form.name = "外滩夜行二"
    let wire = L18PublishLive.l18ActivityEditDraft(form, edit: L18ActivityEdit(source: source, seed: seed))
    #expect(wire.changed)
    #expect(wire.tickets == nil)
    #expect(wire.collaborators == nil)
}

@MainActor @Test func aChangedEventSendsOnlyWhatChanged() throws {
    let source = try storedEvent()
    let seed = L18PublishLive.l18ActivitySeed(source).draft
    var form = seed
    form.name = "外滩夜行二"
    form.coverURL = "https://media.example/c.jpg"
    form.start = "2030-01-05 19:30"
    form.templateID = nil
    form.collaboratorIDs = []
    form.tickets.append(L18ActivityTicket(name: "标准票", price: "0", stock: "5"))
    let wire = L18PublishLive.l18ActivityEditDraft(form, edit: L18ActivityEdit(source: source, seed: seed))
    #expect(wire.text(.name) == "外滩夜行二")
    #expect(wire.text(.imgUrl) == "https://media.example/c.jpg")
    #expect(wire.text(.imgArr) == "https://media.example/c.jpg")
    #expect(wire.text(.startDate) == "2030-01-05 19:30:00")
    #expect(wire.text(.endDate) == source.text(.endDate))
    #expect(wire.text(.latitude) == "31.24310")
    #expect(wire.text(.templateId).isEmpty == true)
    #expect(wire.collaborators == [7])
    #expect(wire.tickets?.map(\.id) == [81, nil])
    #expect(wire.tickets?.first?.note == "含饮料")
}

// MARK: 发布活动 / 编辑活动 at the place's time (plan us-event-timezone-20261224)
// `draft.timeZone` is set by the page only while the server's `clubEventTimezone` switch is on; nil is today's request.
// The request never reads the phone's zone: a Los Angeles or a Shanghai phone sends the same bytes.

private let placeLA = L18PublishPlace(name: "Griffith", address: "2800 E Observatory Rd", latitude: 34.1184, longitude: -118.3004,
                                      countryCode: "US", timeZone: "America/Los_Angeles")
private let placeSH = L18PublishPlace(name: "外滩源", address: "圆明园路 169 号", latitude: 31.2431, longitude: 121.4862,
                                      countryCode: "CN", timeZone: "Asia/Shanghai")

@MainActor private func placeForm(_ place: L18PublishPlace?, zone: String?, start: String = "2030-01-05 19:00",
                                  end: String = "2030-01-05 21:00") -> L18ActivityDraft {
    var form = activityForm(template: nil, place: place)
    form.start = start
    form.end = end
    form.timeZone = zone
    return form
}

@MainActor private func placeBody(_ form: L18ActivityDraft) throws -> [String: ProjectEditJSON] {
    try L18PublishLive.l18ActivityWire(form, coverURL: "https://media.example/cover.jpg").wire()
}

@Test @MainActor func switchOffOrNoZoneIsTodaysRequestByteForByte() throws {
    var bare = placeLA
    bare.timeZone = nil
    let today = try placeBody(placeForm(bare, zone: nil))
    #expect(try placeBody(placeForm(placeLA, zone: nil)) == today)
    #expect(today["timezone"] == nil)
    #expect(today["startDate"] == .string("2030-01-05 19:00:00"))
}

@Test @MainActor func shanghaiPlaceSendsTodaysTimesWithItsZone() throws {
    let today = try placeBody(placeForm(placeSH, zone: nil))
    var sent = try placeBody(placeForm(placeSH, zone: "Asia/Shanghai"))
    #expect(sent.removeValue(forKey: "timezone") == .string("Asia/Shanghai"))
    #expect(sent == today)
}

@Test @MainActor func losAngelesPlaceSendsChinaTimeAndTheZone() throws {
    let sent = try placeBody(placeForm(placeLA, zone: "America/Los_Angeles"))
    #expect(sent["timezone"] == .string("America/Los_Angeles"))
    #expect(sent["startDate"] == .string("2030-01-06 11:00:00"))
    #expect(sent["endDate"] == .string("2030-01-06 13:00:00"))
    let ticket = sent["tickets"]?.array?.first?.object
    #expect(ticket?["startTime"] == .string("2030-01-06 11:00:00"))
    #expect(ticket?["endTime"] == .string("2030-01-06 13:00:00"))
}

@Test @MainActor func theNightsTheClocksChange() throws {
    // 2026-03-08 02:30 does not exist in Los Angeles: it is 03:30 PDT. 2026-11-01 01:30 happens twice: the first (PDT).
    let spring = try placeBody(placeForm(placeLA, zone: "America/Los_Angeles", start: "2026-03-08 02:30", end: "2026-03-08 04:00"))
    #expect(spring["startDate"] == .string("2026-03-08 18:30:00"))
    #expect(spring["endDate"] == .string("2026-03-08 19:00:00"))
    let autumn = try placeBody(placeForm(placeLA, zone: "America/Los_Angeles", start: "2026-11-01 01:30", end: "2026-11-01 03:00"))
    #expect(autumn["startDate"] == .string("2026-11-01 16:30:00"))
    #expect(autumn["endDate"] == .string("2026-11-01 19:00:00"))
}

@Test func aZoneThatIsNotAnIanaNameIsNotKept() {
    for value in ["+08:00", "GMT-8", "PST", ""] {
        #expect(L18PublishPlace(name: "x", address: "", timeZone: value).timeZone == nil, "\(value)")
    }
}

@MainActor private func zonedEvent(timezone: String?) throws -> ActivityEditingSnapshot {
    var body: [String: ProjectEditJSON] = [
        "id": .number(412), "memberId": .number(7), "timeLocationLocked": .bool(false), "name": .string("Night walk"),
        "description": .string("Up the hill"), "imgUrl": .string("https://media.example/a.jpg"), "imgArr": .string("https://media.example/a.jpg"),
        "addressName": .string("Griffith"), "address": .string("2800 E Observatory Rd"),
        "latitude": .string("34.1184"), "longitude": .string("-118.3004"),
        "startDate": .string("2030-01-06 11:00:00"), "endDate": .string("2030-01-06 13:00:00"),
        "startAtUtc": .string("2030-01-06T03:00:00Z"), "endAtUtc": .string("2030-01-06T05:00:00Z"),
        "categoryIds": .string("3"), "templateId": .number(0),
        "omsTicketList": .array([.object(["id": .number(91), "name": .string("Standard"), "price": .number(0),
                                          "totalInventory": .number(20), "startTime": .string("2030-01-06 11:00:00"),
                                          "endTime": .string("2030-01-06 13:00:00")])]),
    ]
    if let timezone { body["timezone"] = .string(timezone) }
    let session = PublishingSession(namespace: "test", accountID: 7, epoch: UUID(), role: "club", region: .china)
    return try ActivityEditingSnapshot(id: 412, value: .object(body), session: session)
}

@MainActor @Test func editingStartsAtThePlaceAndAnUntouchedSaveSendsNothing() throws {
    let source = try zonedEvent(timezone: "America/Los_Angeles")
    let seed = L18PublishLive.l18ActivitySeed(source, placeTimes: true).draft
    #expect(seed.start == "2030-01-05 19:00")
    #expect(seed.end == "2030-01-05 21:00")
    #expect(seed.timeZone == "America/Los_Angeles")
    #expect(seed.place?.timeZone == "America/Los_Angeles")
    let wire = L18PublishLive.l18ActivityEditDraft(seed, edit: L18ActivityEdit(source: source, seed: seed))
    #expect(!wire.changed)
    #expect(wire.inputs == ActivityEditingDraft(source: source).inputs)
}

@MainActor @Test func editingWithoutTheSwitchIsTodays() throws {
    let source = try zonedEvent(timezone: "America/Los_Angeles")
    let seed = L18PublishLive.l18ActivitySeed(source).draft
    #expect(seed.start == "2030-01-06 11:00")
    #expect(seed.timeZone == nil)
    var form = seed
    form.name = "Night walk 2"
    let wire = L18PublishLive.l18ActivityEditDraft(form, edit: L18ActivityEdit(source: source, seed: seed))
    #expect(wire.timezone == nil)
    #expect(wire.text(.startDate) == "2030-01-06 11:00:00")
}

@MainActor @Test func aNewClockTimeAtThePlaceGoesOutAsChinaTimeWithTheSameZone() throws {
    let source = try zonedEvent(timezone: "America/Los_Angeles")
    let seed = L18PublishLive.l18ActivitySeed(source, placeTimes: true).draft
    var form = seed
    form.start = "2030-01-05 19:30"
    let wire = L18PublishLive.l18ActivityEditDraft(form, edit: L18ActivityEdit(source: source, seed: seed))
    #expect(wire.text(.startDate) == "2030-01-06 11:30:00")
    #expect(wire.text(.endDate) == "2030-01-06 13:00:00")
    #expect(wire.timezone == "America/Los_Angeles")
    var nameOnly = seed
    nameOnly.name = "Night walk 2"
    let named = L18PublishLive.l18ActivityEditDraft(nameOnly, edit: L18ActivityEdit(source: source, seed: seed))
    #expect(named.text(.startDate) == "2030-01-06 11:00:00")
    #expect(named.timezone == "America/Los_Angeles")
    #expect(named.tickets == nil)
}

@MainActor @Test func aPlaceInAnotherZoneKeepsTheClockAndMovesTheMoment() throws {
    // An event without a zone (China time) moved to a Los Angeles place: 11:00 stays 11:00, now in Los Angeles.
    let source = try zonedEvent(timezone: nil)
    let seed = L18PublishLive.l18ActivitySeed(source, placeTimes: true).draft
    #expect(seed.start == "2030-01-06 11:00")
    var form = seed
    form.place = placeLA
    form.timeZone = "America/Los_Angeles"
    let wire = L18PublishLive.l18ActivityEditDraft(form, edit: L18ActivityEdit(source: source, seed: seed))
    #expect(wire.text(.startDate) == "2030-01-07 03:00:00")
    #expect(wire.text(.endDate) == "2030-01-07 05:00:00")
    #expect(wire.timezone == "America/Los_Angeles")
    #expect(wire.tickets?.map(\.id) == [91])
}

// MARK: place-country with the first stop's zone (server draft feat/route-timezone)

@MainActor @Test func placeCountryWithoutAZoneIsTodaysTwoFieldBody() throws {
    let base = URL(string: "https://publish-topic-send.test")!
    let today = try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "US", token: "synthetic-topic-send-7", boundary: "B-1")
    let none = try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "US", timezone: nil, token: "synthetic-topic-send-7", boundary: "B-1")
    #expect(none.httpBody == today.httpBody)
    #expect(TopicPlaceCountry.fields(topicID: 501, code: "US") == ["topicId": "501", "placeCountryCode": "US"])
}

@MainActor @Test func placeCountryWithAZoneIsTheExactThreeFieldForm() throws {
    let base = URL(string: "https://publish-topic-send.test")!
    let request = try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "US", timezone: "America/Los_Angeles",
                                                token: "synthetic-topic-send-7", boundary: "B-1")
    let body = String(decoding: try #require(request.httpBody), as: UTF8.self)
    #expect(body == "--B-1\r\nContent-Disposition: form-data; name=\"placeCountryCode\"\r\n\r\nUS\r\n"
        + "--B-1\r\nContent-Disposition: form-data; name=\"placeTimezone\"\r\n\r\nAmerica/Los_Angeles\r\n"
        + "--B-1\r\nContent-Disposition: form-data; name=\"topicId\"\r\n\r\n501\r\n--B-1--\r\n")
    #expect(TopicPlaceCountry.accepts(request, baseURL: base))
    #expect(ProjectEditCompositionRoute(request: request, baseURL: base)?.path == TopicPlaceCountry.path)
    var tampered = request
    tampered.httpBody = Data(body.replacingOccurrences(of: "America/Los_Angeles", with: "GMT-8").utf8)
    #expect(!TopicPlaceCountry.accepts(tampered, baseURL: base))
    for value in ["+08:00", "Etc/GMT+8", "GMT-8", "PST", "", "Not/AZone"] {
        #expect(throws: APIError.self) {
            try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "US", timezone: value, token: "synthetic-topic-send-7")
        }
    }
}

@MainActor @Test func theRouteZoneIsTheFirstPlacedStopsAndNeverALaterOne() {
    func route(_ stops: [L18TopicStop]) -> L18TopicDraft {
        L18TopicDraft(name: "路线", about: "", categoryIDs: [], coverURL: nil, freeExplore: false, start: "2027-01-01",
                      end: "2027-12-31", recruitDeadline: "", chapters: [L18TopicChapter(title: "一", story: "", stops: stops)],
                      tickets: [], galleryURLs: [])
    }
    let opening = L18TopicStop(name: "序", address: "", about: "", minutes: 30)
    let la = L18TopicStop(name: "Griffith", address: "", about: "", minutes: 30, latitude: 34.1184, longitude: -118.3004,
                          countryCode: "US", timeZone: "America/Los_Angeles")
    let ny = L18TopicStop(name: "Bryant Park", address: "", about: "", minutes: 30, latitude: 40.7536, longitude: -73.9832,
                          countryCode: "US", timeZone: "America/New_York")
    var unknown = la
    unknown.timeZone = nil
    #expect(L18PublishLive.l18RouteZone(route([opening, la, ny])) == "America/Los_Angeles")
    #expect(L18PublishLive.l18RouteZone(route([unknown, ny])) == nil)
    #expect(L18PublishLive.l18RouteZone(route([opening])) == nil)
    #expect(L18TopicStop(name: "x", address: "", about: "", minutes: 30, timeZone: "+08:00").timeZone == nil)
}

// MARK: NODE_TIMEZONE_REQUIRED (an existing route whose stops came back without country or zone)

@MainActor @Test func anEmptyCountryCodeNeverCarriesAZone() throws {
    let base = URL(string: "https://publish-topic-send.test")!
    #expect(TopicPlaceCountry.fields(topicID: 501, code: "", timezone: "America/Los_Angeles") == ["topicId": "501", "placeCountryCode": ""])
    let cleared = try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "", timezone: "America/Los_Angeles",
                                                token: "synthetic-topic-send-7", boundary: "B-1")
    let plain = try TopicPlaceCountry.request(baseURL: base, topicID: 501, code: "", token: "synthetic-topic-send-7", boundary: "B-1")
    #expect(cleared.httpBody == plain.httpBody)
    let forged = "--B-1\r\nContent-Disposition: form-data; name=\"placeCountryCode\"\r\n\r\n\r\n"
        + "--B-1\r\nContent-Disposition: form-data; name=\"placeTimezone\"\r\n\r\nAmerica/Los_Angeles\r\n"
        + "--B-1\r\nContent-Disposition: form-data; name=\"topicId\"\r\n\r\n501\r\n--B-1--\r\n"
    var tampered = plain
    tampered.httpBody = Data(forged.utf8)
    #expect(!TopicPlaceCountry.accepts(tampered, baseURL: base))
}

@MainActor private final class ZoneRetryProbe {
    var lookUps: [(Double, Double)] = []
    var sent: [(String, String)] = []
    var checks = 0
    var found: (country: String?, zone: String?) = ("US", "America/Los_Angeles")
    var outcome: L18PublishLive.L18CountryOutcome = .saved
    var after: [L18TopicProblem] = []

    func run(_ problems: [L18TopicProblem], stops: [L18TopicStop], country: String?) async throws -> L18PublishLive.L18ZoneRetry {
        let draft = L18TopicDraft(name: "路线", about: "", categoryIDs: [], coverURL: nil, freeExplore: false, start: "2027-01-01",
                                  end: "2027-12-31", recruitDeadline: "", chapters: [L18TopicChapter(title: "一", story: "", stops: stops)],
                                  tickets: [], galleryURLs: [])
        return try await L18PublishLive.l18RetryZone(problems, draft: draft, countryCode: country,
                                                     lookUp: { self.lookUps.append(($0, $1)); return self.found },
                                                     send: { self.sent.append(($0, $1)); return self.outcome },
                                                     check: { self.checks += 1; return self.after })
    }
}

private let zoneProblem = L18TopicProblem(code: "NODE_TIMEZONE_REQUIRED", stopID: "s1001")
private let reloadedStop = L18TopicStop(name: "Griffith", address: "", about: "", minutes: 30, id: "s1001",
                                        latitude: 34.1184, longitude: -118.3004)

@MainActor @Test func theZoneIsLookedUpSentAndCheckedOnceOnly() async throws {
    let probe = ZoneRetryProbe()
    probe.after = [zoneProblem]
    let retry = try await probe.run([zoneProblem], stops: [reloadedStop], country: nil)
    #expect(retry == .problems([zoneProblem]))
    #expect(probe.lookUps.count == 1)
    #expect(probe.sent.map { "\($0.0) \($0.1)" } == ["US America/Los_Angeles"])
    #expect(probe.checks == 1)
}

@MainActor @Test func aKnownCountryIsKeptAndAFailedSendStops() async throws {
    let probe = ZoneRetryProbe()
    probe.found = ("CA", "America/Los_Angeles")
    probe.outcome = .rejected("no")
    let retry = try await probe.run([zoneProblem], stops: [reloadedStop], country: "us")
    #expect(probe.sent.map(\.0) == ["US"])
    #expect(retry == .country(.rejected("no")))
    #expect(probe.checks == 0)
}

@MainActor @Test func noLookUpForChinaWithoutAPlacedStopOrAtZeroZero() async throws {
    var zero = reloadedStop
    zero.latitude = 0
    zero.longitude = 0
    let unplaced = L18TopicStop(name: "序", address: "", about: "", minutes: 30)
    for (stops, country) in [([reloadedStop], "CN"), ([unplaced], nil), ([zero, reloadedStop], nil)] as [([L18TopicStop], String?)] {
        let probe = ZoneRetryProbe()
        #expect(try await probe.run([zoneProblem], stops: stops, country: country) == .problems([zoneProblem]))
        #expect(probe.lookUps.isEmpty && probe.sent.isEmpty && probe.checks == 0)
    }
}

@MainActor @Test func aLookUpWithoutAZoneShowsTheProblemAndNeverThePhonesZone() async throws {
    for found in [("US", nil), ("US", "GMT-8"), (nil, "America/Los_Angeles")] as [(String?, String?)] {
        let probe = ZoneRetryProbe()
        probe.found = found
        #expect(try await probe.run([zoneProblem], stops: [reloadedStop], country: nil) == .problems([zoneProblem]))
        #expect(probe.sent.isEmpty && probe.checks == 0)
    }
    let other = ZoneRetryProbe()
    let problems = [L18TopicProblem(code: "NODE_COUNTRY_REQUIRED")]
    #expect(try await other.run(problems, stops: [reloadedStop], country: nil) == .problems(problems))
    #expect(other.lookUps.isEmpty)
    #expect(L18PublishLive.l18PassStopCodes.contains("NODE_TIMEZONE_REQUIRED"))
}

// MARK: theme settings the page sets (L18TopicTheme.swift): a stored value the page did not change goes out as stored

private func topicThemePage(_ theme: String?) -> Data {
    let form: String = theme.map { "{\"theme\":\($0)}" } ?? "{}"
    return Data("{\"version\":1,\"form\":\(form)}".utf8)
}

@MainActor private func topicThemeStored(_ rule: String) -> ProjectEditDraft {
    var draft = topicSendStoredRoute()
    draft.preserved["completeRuleJson"] = .string(rule)
    return draft
}

@MainActor @Test func aPageThatSetNoThemeValueLeavesTheStoredClearRuleUntouched() {
    let stored: String = #"{"bingo":{"enabled":true,"cells":[{"label":"a","couponId":3},{},{},{},{},{},{},{},{}]},"nodeCompletion":{"mode":"AT_LEAST","requiredCount":2},"later":1}"#
    var wire = topicThemeStored(stored)
    #expect(L18PublishLive.l18StoredTheme(wire).clearRule == L18TopicClearRule(all: false, count: 2))
    for page in [topicThemePage(nil), topicThemePage("{}"), Data(), topicThemePage(#"{"clearRule":{"all":false,"count":2}}"#)] {
        L18PublishLive.l18ApplyTheme(&wire, page: page, chapterIDs: [])
        #expect(wire.completionRules == nil)
        #expect(wire.preserved["completeRuleJson"] == .string(stored))
    }
}

@MainActor @Test func aChangedClearRuleKeepsTheStoredGridAndUnknownKeys() throws {
    let stored: String = #"{"bingo":{"enabled":true,"cells":[{"label":"a","couponId":3},{},{},{},{},{},{},{},{}]},"nodeCompletion":{"mode":"AT_LEAST","requiredCount":2},"later":1}"#
    var wire = topicThemeStored(stored)
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"clearRule":{"all":true,"count":0}}"#), chapterIDs: [])
    let rules = try #require(wire.completionRules)
    let sent = try #require(try rules.serialized(matching: wire.preserved["completeRuleJson"])?.text)
    let object = try #require(try JSONDecoder().decode(ProjectEditJSON.self, from: Data(sent.utf8)).object)
    #expect(object["nodeCompletion"] == .object(["mode": .string("ALL")]))
    #expect(object["later"] == .number(1))
    #expect(object["bingo"]?.object?["cells"]?.array?.first?.object?["couponId"] == .number(3))

    var most = topicThemeStored(#"{"nodeCompletion":{"mode":"ALL"}}"#)
    L18PublishLive.l18ApplyTheme(&most, page: topicThemePage(#"{"clearRule":{"all":false,"count":4}}"#), chapterIDs: [])
    #expect(most.completionRules?.mode == "AT_LEAST")
    #expect(most.completionRules?.requiredCount == "4")
}

@MainActor @Test func aStoredClearRuleThePageCannotShowIsNeverReplaced() {
    let odd: String = #"{"nodeCompletion":{"mode":"SOME","requiredCount":2}}"#
    var wire = topicThemeStored(odd)
    #expect(L18PublishLive.l18StoredTheme(wire).clearRule == nil)
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"clearRule":{"all":true,"count":0}}"#), chapterIDs: [])
    #expect(wire.completionRules == nil)
    #expect(wire.preserved["completeRuleJson"] == .string(odd))
    // Free explore is always 完成全部: a page value is not applied there.
    var free = topicThemeStored(#"{"nodeCompletion":{"mode":"ALL"}}"#)
    free.product = .freeExplore
    L18PublishLive.l18ApplyTheme(&free, page: topicThemePage(#"{"clearRule":{"all":false,"count":2}}"#), chapterIDs: [])
    #expect(free.completionRules == nil)
}

@MainActor @Test func aChangedPaletteKeepsTheRestOfTheStoredLook() throws {
    let stored: String = #"{"map":{"pin":"x"},"params":{"climate":"SAND","edge":"FIXED"},"storyFont":"KAI","style":"SURVIVAL","textFx":"ink","times":["NIGHT"]}"#
    var wire = topicSendStoredRoute()
    wire.preserved["look"] = .string(stored)
    #expect(L18PublishLive.l18StoredTheme(wire).look == L18TopicLook(style: "SURVIVAL", palette: "", weather: "SAND", times: ["NIGHT"]))
    // Untouched, or set to the stored values: the stored string goes out as it is.
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"look":{"style":"SURVIVAL","weather":"SAND","times":{"c1":"NIGHT"}}}"#), chapterIDs: ["c1", "c2"])
    #expect(wire.preserved["look"] == .string(stored))
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"look":{"palette":"BLUE","times":{"c2":"DAWN"}}}"#), chapterIDs: ["c1", "c2"])
    let text = try #require(wire.preserved["look"]?.text)
    let look = try #require(try JSONDecoder().decode(ProjectEditJSON.self, from: Data(text.utf8)).object)
    #expect(look["palette"] == .string("BLUE"))
    #expect(look["times"] == .array([.string("NIGHT"), .string("DAWN")]))
    #expect(look["params"]?.object?["climate"] == .string("SAND"))
    #expect(look["params"]?.object?["edge"] == .string("FIXED"))
    #expect(look["storyFont"] == .string("KAI"))
    #expect(look["textFx"] == .string("ink"))
    #expect(look["map"] == .object(["pin": .string("x")]))
}

@MainActor @Test func aStoredLookThePageCannotShowIsNeverReplaced() {
    for stored in [ProjectEditJSON.string(#"{"style":"NEON","palette":"BLUE"}"#), .string("not json"), .string(#"{"palette":"GOLD"}"#), .number(3)] {
        var wire = topicSendStoredRoute()
        wire.preserved["look"] = stored
        #expect(L18PublishLive.l18StoredTheme(wire).look == nil)
        L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"look":{"style":"PAPER","palette":"RED"}}"#), chapterIDs: [])
        #expect(wire.preserved["look"] == stored)
    }
    // A 末世 weather the page has no choice for stays, while the palette may change.
    var odd = topicSendStoredRoute()
    odd.preserved["look"] = .string(#"{"params":{"climate":"FOG"},"style":"SURVIVAL"}"#)
    #expect(L18PublishLive.l18StoredTheme(odd).look?.weather == nil)
    L18PublishLive.l18ApplyTheme(&odd, page: topicThemePage(#"{"look":{"weather":"RAIN","palette":"RED"}}"#), chapterIDs: [])
    #expect(odd.preserved["look"]?.text?.contains(#""climate":"FOG""#) == true)
    #expect(odd.preserved["look"]?.text?.contains(#""palette":"RED""#) == true)
}

@MainActor @Test func teamModeWritesOnlyTheKeyThePageChanged() {
    var wire = topicSendStoredRoute()
    #expect(L18PublishLive.l18StoredTheme(wire).team == L18TopicTeam(mode: 0, maximum: 4))
    // Shown defaults sent back unchanged: no key appears.
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"team":{"mode":0,"maximum":4}}"#), chapterIDs: [])
    #expect(wire.preserved["teamMode"] == nil && wire.preserved["teamMaxMembers"] == nil)
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"team":{"mode":2,"maximum":4}}"#), chapterIDs: [])
    #expect(wire.preserved["teamMode"] == .number(2))
    #expect(wire.preserved["teamMaxMembers"] == nil)

    var odd = topicSendStoredRoute()
    odd.preserved["teamMaxMembers"] = .number(9)
    #expect(L18PublishLive.l18StoredTheme(odd).team == nil)
    L18PublishLive.l18ApplyTheme(&odd, page: topicThemePage(#"{"team":{"mode":1,"maximum":3}}"#), chapterIDs: [])
    #expect(odd.preserved["teamMode"] == nil)
    #expect(odd.preserved["teamMaxMembers"] == .number(9))
}

@MainActor @Test func merchantAndClubLeadChangeOnlyWhatThePageSet() {
    var wire = topicSendStoredRoute()
    wire.openMerchantPool = true
    #expect(L18PublishLive.l18StoredTheme(wire).merchantPool == true)
    #expect(L18PublishLive.l18StoredTheme(wire).clubLead == false)
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"clubLead":false}"#), chapterIDs: [])
    #expect(wire.openMerchantPool == true)
    #expect(wire.preserved["openClubPool"] == nil)
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"merchantPool":false,"clubLead":true}"#), chapterIDs: [])
    #expect(wire.openMerchantPool == false)
    #expect(wire.preserved["openClubPool"] == .number(1))

    // A future club-lead value, or a route with an owning club: never replaced.
    var odd = topicSendStoredRoute()
    odd.preserved["openClubPool"] = .number(2)
    #expect(L18PublishLive.l18StoredTheme(odd).clubLead == nil)
    L18PublishLive.l18ApplyTheme(&odd, page: topicThemePage(#"{"clubLead":true}"#), chapterIDs: [])
    #expect(odd.preserved["openClubPool"] == .number(2))
    var owned = topicSendStoredRoute()
    owned.clubID = 8
    L18PublishLive.l18ApplyTheme(&owned, page: topicThemePage(#"{"clubLead":true}"#), chapterIDs: [])
    #expect(owned.preserved["openClubPool"] == nil)
}

@MainActor @Test func aVisitMethodIsSavedOnlyWhenTheServerTookIt() {
    let rows = [L18StopVisit(stopID: 7, method: .scan, radius: nil, hasPlace: true)]
    #expect(L18PublishLive.l18VisitResult(.saved, rows: rows) == .saved(rows))
    #expect(L18PublishLive.l18VisitResult(.unknown, rows: rows) == .unconfirmed(rows))
    #expect(L18PublishLive.l18VisitResult(.failed(.unknownResult), rows: nil) == .unconfirmed(nil))
    #expect(L18PublishLive.l18VisitResult(.saving, rows: rows) == .failed)
    #expect(L18PublishLive.l18VisitResult(nil, rows: rows) == .failed)
    #expect(L18PublishLive.l18VisitResult(.failed(.rejected("该节点已下线")), rows: rows) == .refused(message: "该节点已下线"))
    #expect(L18PublishLive.l18VisitResult(.failed(.radiusInvalid), rows: rows) == .refused(message: nil))
    #expect(L18PublishLive.l18VisitResult(.failed(.gpsCoordinatesRequired), rows: rows) == .needsPlace)
    #expect(L18PublishLive.l18VisitResult(.failed(.disabled), rows: rows) == .failed)
}

// MARK: 发布到创意广场 and 开放给商家承接 on the wire

@MainActor @Test func aPlainCreateSendsThePlazaValueAsSet() throws {
    var on: ProjectEditDraft = topicSendDraft()
    on.publishToCreative = true
    let sentOn: [String: ProjectEditJSON] = try ProjectEditContract.payload(on, topicID: nil, scope: .full)
    #expect(sentOn["publishToCreative"] == .number(1))
    var off: ProjectEditDraft = topicSendDraft()
    off.publishToCreative = false
    let sentOff: [String: ProjectEditJSON] = try ProjectEditContract.payload(off, topicID: nil, scope: .full)
    #expect(sentOff["publishToCreative"] == .number(0))
}

@MainActor @Test func aCloudDraftAnEditAndADraftsSubmissionNeverSendThePlaza() throws {
    var draft: ProjectEditDraft = topicSendDraft()
    draft.publishToCreative = true
    let cloud: [String: ProjectEditJSON] = try ProjectEditContract.payload(draft, topicID: nil, scope: .full, intent: .saveCloudDraft)
    #expect(cloud["saveDraft"] == .number(1))
    #expect(cloud["publishToCreative"] == .number(0))
    var stored: ProjectEditDraft = topicSendDraft()
    stored.baseRevision = "r1"
    let baseline = ProjectEditSnapshot(topicID: 501, scope: .full, draft: stored)
    var changed: ProjectEditDraft = stored
    changed.publishToCreative = true
    let edit: [String: ProjectEditJSON] = try ProjectEditContract.payload(changed, topicID: 501, scope: .full, baseline: baseline)
    #expect(edit["publishToCreative"] == .number(0))
    // A draft's submission carrying 1 is refused before anything is sent.
    let submission: [String: ProjectEditJSON] = ["saveDraft": .number(0), "id": .number(501), "publishToCreative": .number(1)]
    #expect(throws: ProjectEditError.self) { try ProjectEditStoryContract.validatePayload(submission) }
}

@MainActor @Test func aDraftKeptOnThePhoneComesBackWithItsValues() throws {
    for value in [true, false] {
        var draft: ProjectEditDraft = topicSendDraft()
        draft.publishToCreative = value
        draft.storedMerchantStatus = value ? .number(2) : nil
        let data: Data = try JSONEncoder().encode(draft)
        let back: ProjectEditDraft = try JSONDecoder().decode(ProjectEditDraft.self, from: data)
        #expect(back.publishToCreative == value)
        #expect(back.storedMerchantStatus == draft.storedMerchantStatus)
        #expect(back == draft)
    }
}

@MainActor @Test func anUnknownMerchantStatusGoesBackUnchangedAndHidesItsSwitch() throws {
    var wire: ProjectEditDraft = topicSendStoredRoute()
    wire.storedMerchantStatus = .number(2)
    #expect(ProjectEditContract.merchantPoolWire(wire) == .number(2))
    #expect(L18PublishLive.l18StoredTheme(wire).merchantPool == nil)
    L18PublishLive.l18ApplyTheme(&wire, page: topicThemePage(#"{"merchantPool":true}"#), chapterIDs: [])
    #expect(wire.openMerchantPool == false)
    #expect(ProjectEditContract.merchantPoolWire(wire) == .number(2))
    var known: ProjectEditDraft = topicSendStoredRoute()
    #expect(ProjectEditContract.merchantPoolWire(known) == .number(0))
    known.openMerchantPool = true
    #expect(ProjectEditContract.merchantPoolWire(known) == .number(1))
}

@MainActor @Test func theEditReadKeepsOnlyAMerchantStatusThatIsNeitherZeroNorOne() throws {
    func read(_ status: ProjectEditJSON?) throws -> ProjectEditDraft {
        var topic: [String: ProjectEditJSON] = ["id": .number(501), "productType": .number(1), "updateTime": .string("r1")]
        if let status { topic["merchantStatus"] = status }
        let response: ProjectEditJSON = .object(["code": .number(200), "data": .object([
            "editScope": .string("FULL"), "topic": .object(topic), "chapters": .array([]), "tickets": .array([])])])
        let data: Data = try JSONEncoder().encode(response)
        return try ProjectEditContract.decodeEditDetail(data, expectedTopicID: 501, owner: .personal).draft
    }
    let odd: ProjectEditDraft = try read(.number(2))
    #expect(odd.openMerchantPool == false)
    #expect(odd.storedMerchantStatus == .number(2))
    let open: ProjectEditDraft = try read(.number(1))
    #expect(open.openMerchantPool == true)
    #expect(open.storedMerchantStatus == nil)
    #expect(try read(.number(0)).storedMerchantStatus == nil)
    #expect(try read(nil).storedMerchantStatus == nil)
    #expect(try read(.null).storedMerchantStatus == nil)
}
