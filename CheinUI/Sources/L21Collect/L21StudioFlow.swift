import CheinRoute
import Foundation

// MARK: - sc-make (L21Studio): the flow
//
// One object per page: what the server says (list → status → page), the draft on the phone, and every write with the
// version last read. On a version conflict it reads again and says so; it never resends on its own.

@MainActor final class L21StudioFlow: ObservableObject {
    /// The page state id (the HTML's ids: intro … f-loading, counter, paused, retired, not-open, loading, …).
    @Published var state: String
    @Published var draft: L21StudioDraft
    @Published private(set) var list: L21StudioList?
    @Published private(set) var item: L21StudioItem?
    @Published var busy = false
    /// One line under the title (a conflict, a refused file, a failed write). Never a success that did not happen.
    @Published var note: String?
    /// The server's words after `COLLECTIBLE_TEXT_REJECTED`; the page marks the sentences the price rule hits.
    @Published private(set) var textRejected: String?
    /// The model file that was refused, shown on `blocked`.
    @Published var refused: (name: String, check: L21StudioFiles.Check)?

    let source: L21StudioSource
    let store: L21StudioDraftStore
    let now: () -> Date
    let canScan: Bool
    private var loaded = false
    private var lang: (String, String) -> String = { zh, _ in zh }

    /// The signed-in account (the app's one account source); nil when signed out.
    let account: @MainActor () -> String?
    /// account + shop: nil until both are known, and then no draft is read or written before it.
    private(set) var storeKey: String?

    static func currentAccount() -> String? {
        if let account = CheinData.resolve(Studio2Account.self) { return account.id() }
        #if DEBUG
        if CheinData.samplesAllowed { return "sample" }
        #endif
        return nil
    }

    init(initial: String, source: L21StudioSource, store: L21StudioDraftStore = .standard, canScan: Bool,
         builder: L21StudioBuilder = .shared, account: @escaping @MainActor () -> String? = { L21StudioFlow.currentAccount() },
         now: @escaping () -> Date = Date.init) {
        self.source = source
        self.builder = builder
        self.store = store
        self.now = now
        self.canScan = canScan
        self.account = account
        let zone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        // Nothing of any draft is shown before the account and the shop are known (`open(key:)`).
        draft = L21StudioDraft(today: L21StudioDay(now(), in: zone))
        state = initial == "normal" ? "loading" : initial
    }

    /// Reads the draft of this account and shop.
    func open(key: String) {
        storeKey = key
        draft = store.load(key) ?? L21StudioDraft(today: L21StudioDay(now(), in: zone))
        if draft.model.map({ !FileManager.default.fileExists(atPath: L21StudioFiles.url(for: $0.relativePath).path) }) == true {
            // The system emptied the caches folder: the model has to be made again.
            draft.model = nil
        }
        removeLeftovers()
    }

    /// Pictures with no owner any more: every session folder of this account and shop that is not the draft's model
    /// (nor my build's, while it still waits for 用这个). Nothing is removed while my build runs.
    func removeLeftovers() {
        if ownsBuild, builder.phase == .building { return }
        var keep: [URL] = []
        if let model = draft.model { keep.append(L21StudioFiles.url(for: model.relativePath).deletingLastPathComponent()) }
        if let candidate { keep.append(L21StudioFiles.url(for: candidate.relativePath).deletingLastPathComponent()) }
        if ownsBuild, let folder = builder.folder { keep.append(folder) }
        L21StudioFiles.removeLeftovers(in: filesRoot, keep: keep)
    }

    func setLanguage(_ t: @escaping (String, String) -> String) { lang = t }

    var shop: L21StudioShop? { list?.shop }
    var zone: TimeZone { shop?.zone ?? TimeZone(identifier: "Asia/Shanghai") ?? .current }

    // MARK: Reading

    /// `routeByServer`: the page follows the item's status (a live session). The review host keeps the state it opened.
    func load(routeByServer: Bool) async {
        if loaded && !routeByServer { return }
        loaded = true
        switch await source.list() {
        case .failed(let failure):
            if let page = failure.page { state = page } else { note = message(failure); if state == "loading" { state = startPage } }
        case .done(let list):
            self.list = list
            guard let account = account() else { state = "signed-out"; return }
            guard let shop = list.shop else {
                // No shop (location, time zone) in the merchant profile: nothing can be made or kept.
                state = "not-open"
                return
            }
            if storeKey == nil { open(key: L21StudioDraftStore.key(account: account, shop: shop.id)) }
            item = list.current
            if let item, item.status != .draft {
                if routeByServer || state == "loading" { state = item.status.page }
                if item.status.editable || item.status == .rejected { adopt(item) }
            } else {
                if let item { adopt(item) }
                if routeByServer || state == "loading" { state = startPage }
            }
        }
    }

    /// A model scanned or picked but not yet chosen with 用这个. The draft's model stays until then.
    @Published var candidate: L21StudioModelFile?
    let builder: L21StudioBuilder

    /// The running or finished build belongs to this account and shop.
    var ownsBuild: Bool { builder.key != nil && builder.key == storeKey }

    /// The builder's phase as this account and shop see it: someone else's build is `idle` here (and goes on for them).
    var myBuild: L21StudioBuilder.Phase { ownsBuild ? builder.phase : .idle }

    /// A failed or unwanted build of mine: only its folder goes.
    func discardBuild() {
        if ownsBuild { builder.discard() }
    }

    /// A model finished while the shop was on other pages: it is waiting for 用这个.
    func takeBuilt() {
        guard case .done(let url) = myBuild else { return }
        let relative = L21StudioFiles.relativePath(of: url)
        guard candidate?.relativePath != relative, draft.model?.relativePath != relative else { return }
        let bytes = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        candidate = L21StudioModelFile(relativePath: relative, displayName: lang("扫描模型", "Scanned model"), bytes: bytes, origin: .scan)
    }

    /// Where a new collectible starts: a build that went on while the shop was away, else the camera on a phone that
    /// can scan, the file picker otherwise.
    var startPage: String {
        switch myBuild {
        case .building: return "processing"
        case .done: takeBuilt(); return "preview"
        case .failed: return "process-error"
        case .idle: break
        }
        if draft.model != nil || draft.modelAssetID != nil || draft.itemID != nil { return "details" }
        return canScan ? "intro" : "no-lidar"
    }

    /// A draft or sent-back item: everything comes back from the server (text, time, model and picture) unless the
    /// phone already holds this item's draft (newer typing), which keeps its text and only takes the version.
    private func adopt(_ item: L21StudioItem) {
        if draft.itemID != item.id {
            let redo = draft.take(item, zone: zone, today: L21StudioDay(now(), in: zone))
            if redo.contains(.model) {
                note = lang("模型未通过审核，请重新生成", "Model not approved. Make a new one")
            } else if redo.contains(.picture) {
                note = lang("预览图未通过审核，请重新选择模型", "Preview not approved. Choose the model again")
            }
        } else {
            draft.version = item.version
            if draft.modelAssetID == nil, item.modelReview != "REJECTED" { draft.modelAssetID = item.modelAssetID }
            if draft.thumbnailAssetID == nil, item.thumbnailReview != "REJECTED" { draft.thumbnailAssetID = item.thumbnailAssetID }
        }
        save()
    }

    func save() {
        guard let storeKey else { return }
        store.save(draft, key: storeKey)
    }

    // MARK: Writing

    var missing: [L21StudioDraft.Missing] { draft.missing(now: now(), zone: zone, hasShop: shop != nil) }
    var canSend: Bool { missing.isEmpty && !busy }

    /// 交去审核: upload the model and its picture (if not yet), create or update with the version last read, submit.
    func send(thumbnail: () async -> URL?) async {
        guard canSend else { return }
        busy = true
        note = nil
        defer { busy = false; save() }
        await steps(thumbnail: thumbnail, again: true)
    }

    /// `again`: one more round is allowed when the server refuses an old (non-PNG) small picture.
    private func steps(thumbnail: () async -> URL?, again: Bool) async {
        // 1 · the model and one small picture of it. Capture pictures never go up.
        if draft.modelAssetID == nil || draft.thumbnailAssetID == nil, let model = draft.model {
            let url = L21StudioFiles.url(for: model.relativePath)
            guard L21StudioFiles.checkModel(name: url.lastPathComponent, bytes: model.bytes) == .fine else {
                note = lang("文件超过 10 MB", "File over 10 MB"); return
            }
            if draft.thumbnailAssetID == nil {
                guard let picture = await thumbnail() else {
                    note = model.format == "GLB"
                        ? lang("无法生成预览图，请使用 USDZ", "Couldn't make a preview. Use a USDZ")
                        : lang("无法生成预览图，请重新选择模型", "Couldn't make a preview. Choose the model again")
                    return
                }
                switch await source.upload(picture, kind: .thumbnail) {
                case .failed(let f): return fail(f)
                case .done(let asset): draft.thumbnailAssetID = asset.assetID
                }
            }
            if draft.modelAssetID == nil {
                switch await source.upload(url, kind: .model) {
                case .failed(let f): return fail(f)
                case .done(let asset): draft.modelAssetID = asset.assetID
                }
            }
            save()
        }
        // 2 · create (one request id per attempt) or update (the version last read).
        if draft.itemID == nil { _ = draft.beginAttempt() }
        save()
        guard let body = L21StudioBody.make(draft, shop: shop, now: now()) else { return }
        if draft.itemID == nil {
            draft.noteSent(body)
            save()
            switch await source.create(body) {
            case .failed(let f):
                draft.ended(f)
                return fail(f)
            case .done(let item):
                // The same request id after a lost answer returns the draft first sent: bring it up to date.
                let stale = draft.needsUpdate(after: body)
                draft.landed(itemID: item.id, version: item.version)
                self.item = item
                save()
                if stale {
                    guard let current = L21StudioBody.make(draft, shop: shop, now: now()) else { return }
                    switch await source.update(current) {
                    case .failed(let f): return fail(f)
                    case .done(let updated):
                        draft.version = updated.version
                        self.item = updated
                    }
                }
            }
        } else {
            switch await source.update(body) {
            case .failed(let f):
                return fail(f)
            case .done(let item):
                draft.version = item.version
                self.item = item
            }
        }
        // 3 · submit
        guard let id = draft.itemID, let version = draft.version else { return }
        switch await source.submit(itemID: id, version: version) {
        case .failed(.thumbnailNotPNG) where again:
            // Only an older draft of ours can carry a non-PNG picture: make it again from the model and send once
            // more, without asking. Without the model file it has to be chosen again.
            draft.thumbnailAssetID = nil
            save()
            guard draft.model != nil else {
                note = lang("无法生成预览图，请重新选择模型", "Couldn't make a preview. Choose the model again")
                return
            }
            return await steps(thumbnail: thumbnail, again: false)
        case .failed(let f):
            return fail(f)
        case .done(let item):
            self.item = item
            textRejected = nil
            sent()
            state = item.status.page
        }
    }

    /// This account and shop's pictures and models (`L21Studio/<storeKey>/`).
    var filesRoot: URL { L21StudioFiles.root(for: storeKey) }

    /// After sending: the files go, the draft goes.
    private func sent() {
        L21StudioFiles.removeAll(in: filesRoot)
        if ownsBuild { builder.reset() }
        if let storeKey { store.clear(storeKey) }
        let today = L21StudioDay(now(), in: zone)
        draft = L21StudioDraft(today: today)
    }

    /// The person gives up the scan or the file: pictures and models go; typed text stays.
    func giveUpFiles() {
        L21StudioFiles.removeAll(in: filesRoot)
        if ownsBuild { builder.reset() }
        draft.model = nil
        draft.thumbnailPath = nil
        save()
    }

    /// 用这个: the new model replaces the draft's one (whose folder goes only now).
    func useCandidate() {
        guard let new = candidate else { return }
        if let old = draft.model, old.relativePath != new.relativePath { L21StudioFiles.removeFolder(of: old) }
        use(model: new)
        candidate = nil
        // The finished build is now the draft's model: keep its folder, forget the build.
        if case .done = myBuild { builder.reset() }
    }

    /// 再扫一次 / 换一个文件 on a model not chosen yet: only that model goes; the draft's model stays.
    func dropCandidate() {
        if let candidate { L21StudioFiles.removeFolder(of: candidate) }
        candidate = nil
        if case .done = myBuild { builder.reset() }
    }

    /// 清空: text, time, files and the asset ids go; the server item (if any) keeps its id and version.
    func clearDraft() {
        giveUpFiles()
        candidate = nil
        var fresh = L21StudioDraft(today: L21StudioDay(now(), in: zone))
        fresh.itemID = draft.itemID
        fresh.version = draft.version
        draft = fresh
        flaggedFields = []
        textRejected = nil
        save()
    }

    func use(model: L21StudioModelFile) {
        draft.model = model
        draft.modelAssetID = nil
        draft.thumbnailAssetID = nil
        refused = nil
        save()
    }

    /// 正在店里展示 on / off.
    func show(_ on: Bool) async {
        guard let item else { return }
        busy = true
        defer { busy = false }
        let result = on ? await source.resume(itemID: item.id, version: item.version) : await source.pause(itemID: item.id, version: item.version)
        apply(result)
    }

    /// 换一个码 (asked first: the printed card stops working).
    func newCode() async {
        guard let item else { return }
        busy = true
        defer { busy = false }
        apply(await source.newCode(itemID: item.id, version: item.version))
    }

    /// 下架 (asked first: cannot be undone).
    func retire() async {
        guard let item else { return }
        busy = true
        defer { busy = false }
        apply(await source.retire(itemID: item.id, version: item.version))
    }

    private func apply(_ result: L21StudioResult<L21StudioItem>) {
        switch result {
        case .failed(let f): fail(f)
        case .done(let item):
            self.item = item
            state = item.status.page
        }
    }

    /// A new collectible after 下架 (six per shop that are not taken down).
    func startAgain() {
        if let list, list.items.filter({ $0.status != .retired }).count >= list.activeLimit {
            state = "limit"
            return
        }
        item = nil
        draft = L21StudioDraft(today: L21StudioDay(now(), in: zone))
        save()
        state = startPage
    }

    private func fail(_ failure: L21StudioFailure) {
        switch failure {
        case .textRejected(let message):
            textRejected = message
            markFields()
            state = "f-error"
        case .versionConflict, .stateConflict, .notFound:
            note = lang("内容已更新，请重新确认", "Updated elsewhere. Check again")
            Task { await load(routeByServer: true) }
        default:
            if let page = failure.page { state = page } else { note = message(failure) }
        }
    }

    func message(_ failure: L21StudioFailure) -> String {
        switch failure {
        case .notOpen: return lang("暂未开放", "Not available yet")
        case .signedOut: return lang("请先登录", "Sign in")
        case .noPermission: return lang("只有店主和店长能做", "Only the owner or a manager can do this")
        case .textRejected(let m), .mediaInvalid(let m), .badRequest(let m), .server(let m): return m
        case .limitReached: return lang("每家店最多 6 个", "6 per shop max")
        case .stateConflict, .versionConflict, .notFound: return lang("内容已更新，请重新确认", "Updated elsewhere. Check again")
        case .inFlight: return lang("提交处理中，请稍后重试", "Still submitting. Try again later")
        case .offline: return lang("网络异常", "No connection")
        case .thumbnailNotPNG: return lang("无法生成预览图，请重新选择模型", "Couldn't make a preview. Choose the model again")
        }
    }

    enum TextKind: Hashable, Sendable { case name, story, hint }

    /// The fields the server's answer was about: each field that really has a price or offer, found one by one.
    /// Set when the answer comes in; a field drops out as soon as its marked sentence is edited away.
    @Published private(set) var flaggedFields: Set<TextKind> = []

    func text(_ field: TextKind) -> String {
        switch field {
        case .name: return draft.name
        case .story: return draft.story
        case .hint: return draft.when.kind == .hours ? draft.when.hint : ""
        }
    }

    /// The sentences to mark in `field` (empty when the field was not part of the answer).
    func flagged(_ field: TextKind) -> [Range<String.Index>] {
        flaggedFields.contains(field) ? L21StudioText.flagged(text(field)) : []
    }

    /// 改一下标出来的那句 only when a sentence was found; otherwise the note says 没通过 with the server's text.
    var hasMarks: Bool { flaggedFields.contains { !flagged($0).isEmpty } }

    func markFields() {
        flaggedFields = Set([TextKind.name, .story, .hint].filter { L21StudioText.looksPromotional(text($0)) })
    }

    func clearTextFlag() {
        flaggedFields = flaggedFields.filter { !flagged($0).isEmpty }
    }


    /// Review states (DEBUG host only): show the server's answer for f-error / rejected without touching the draft file.
    func showReviewSample(_ state: String) {
        #if DEBUG
        // Only for a state opened from the review host's list, never after a real check.
        if state == "f-error" || state == "rejected" {
            if state == "f-error" { textRejected = "收藏品不带价格和优惠信息,写这件东西本身的故事就好" }
            if L21StudioText.flagged(draft.story).isEmpty { draft.story += "今天 8 折。" }
            markFields()
        }
        if state == "f-empty" { draft.name = ""; draft.story = "" }
        #endif
    }
}
