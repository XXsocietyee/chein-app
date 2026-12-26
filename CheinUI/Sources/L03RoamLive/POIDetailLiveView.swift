import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(MapKit)
import MapKit
#endif

/// poi-detail with the real node (std-roam-1223, completed in std-poi-detail-1223): the R4 page of the approved HTML
/// (`zzzz-r4-1219f.js` poi-detail) filled with what the server sends. The node comes from `L03PlaceDetailData`; the
/// merchant, 我的进度, reviews and sources from `L03PlaceDetailParts`. A part without data is left out; a part whose
/// read failed shows its own error and 重试 while the rest of the page stays.
struct POIDetailLivePage: View {
    let data: L03PlaceDetailData
    /// The page param (`id` / `poiId`); nil when the caller sent none.
    let poiParam: String?
    /// The shop id (`merchantId`) when no node id came along: the shop's place, or the shop alone (part 5).
    var merchantParam: Int? = nil
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var read: L03PlaceRead?
    @State private var attempt = 0
    @State private var saved = false
    @State private var saving = false
    @State private var saveTaps = 0
    /// nil: no merchant behind the node, or its read has not answered yet.
    @State private var merchant: L03PartRead<L03LiveMerchant>?
    @State private var merchantAttempt = 0
    @State private var progress: L03PlaceProgress?
    @State private var extras: L03PlaceExtras?
    /// The node the parts were made for, so a reread of the same node keeps them.
    @State private var partsFor: Int?
    /// The account the parts were made for: signing in from 我的进度 as someone else makes them anew.
    @State private var partsViewer: Int?
    @State private var viewer: L03LivePhoto?
    @State private var writing = false
    @State private var rereading = false
    @State private var reverifyTick = 0
    /// The node the shop id led to.
    @State private var resolved: String?
    /// A shop without a place: its own blocks only.
    @State private var shopOnly: L03LiveMerchant?

    /// The node to read: the page param, else the one the shop id led to.
    private var nodeParam: String? { poiParam ?? resolved }

    private var parts: L03PlaceDetailParts? { L03PlaceDetailPartsWire.data }

    private var loadedPlace: L03LivePlaceDetail? {
        if case .loaded(let place)? = read { return place }
        return nil
    }

    private var loadedMerchant: L03LiveMerchant? {
        if case .loaded(let value)? = merchant { return value }
        return nil
    }

    private var favourite: PlaceCardFavouriteData? {
        guard let live = l03Live(PlaceCardFavouriteData.self), live.isAvailable else { return nil }
        return live
    }

    var body: some View {
        Group {
            if poiParam == nil && merchantParam == nil {
                L03StatePage { missingBox }
            } else if let shopOnly {
                shopPage(shopOnly)
            } else {
                switch read {
                case nil:
                    L03Skeleton(kind: .detail)
                case .loaded(let place)?:
                    page(place)
                case .notFound?:
                    L03StatePage { missingBox }
                case .unavailable?:
                    L03StatePage {
                        L03StateBox(symbol: "lock", title: L03Text.offlineStop.text(lang), actionTitle: L03Text.backMap.text(lang)) { back() }
                    }
                case .signedOut?:
                    L03StatePage {
                        L03StateBox(symbol: "person", title: L03Text.signInTitle.text(lang), actionTitle: L03Text.signIn.text(lang)) {
                            chrome.go(CheinLink.to("login"))
                        }
                    }
                case .failed?:
                    L03StatePage { failedBox }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle((read == .failed ? L03Text.nodeDetail : L03Text.spot).text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .toolbar {
            if let place = loadedPlace, let url = parts?.shareURL(poiID: place.id) {
                ToolbarItem(placement: .l03Trail) {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                    .accessibilityLabel(L03Text.share.text(lang))
                }
            }
        }
        // Rows end at the bar: no gap beside or under the buttons; the bar's kit fade covers what scrolls under it.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let place = loadedPlace {
                progressReader { snapshot in dock(place, snapshot: snapshot) }
            }
        }
        .task(id: attempt) { await load() }
        .task(id: "\(loadedPlace?.merchantID ?? 0)-\(merchantAttempt)") { await loadMerchant() }
        .cheinHaptic(.selection, trigger: saveTaps)
        .cheinCover(item: $viewer) { photo in
            L03LivePhotoView(url: photo.url)
        }
    }

    private var missingBox: some View {
        L03StateBox(symbol: "mappin", title: L03Text.missingNode.text(lang), actionTitle: L03Text.backMap.text(lang)) { back() }
    }

    private var failedBox: some View {
        L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.cantOpen.text(lang), detail: L03Text.cantOpenDetail.text(lang),
                    actionTitle: L03Text.retry.text(lang), icon: false) {
            read = nil
            attempt += 1
        }
        .padding(.top, typeSize.isAccessibilitySize ? 0 : CheinSpace.rowHeight * 2)
    }

    // MARK: Reads

    private func load() async {
        var target = nodeParam
        if target == nil, let merchantParam {
            let answer = await data.shop(merchantID: merchantParam)
            guard !Task.isCancelled else { return }
            switch answer {
            case .place(let id):
                target = String(id)
                resolved = String(id)
            case .shopOnly(let shop):
                shopOnly = shop
                return
            case .notFound:
                read = .notFound
                return
            case .signedOut:
                read = .signedOut
                return
            case .failed:
                read = .failed
                return
            }
        }
        guard let target else { return }
        let result = await data.place(id: target)
        guard !Task.isCancelled else { return }
        // The read runs again when the page comes back on screen: without an answer the place it shows stays.
        if case .failed = result, loadedPlace != nil { return }
        if case .loaded(let place) = result {
            let finishedNow = place.completed && loadedPlace?.completed == false
            saved = place.favourited
            adoptParts(place)
            // Finished in poi-challenge meanwhile: 评价 is offered from the parts' own read.
            if finishedNow { extras?.load() }
        }
        read = result
    }

    /// 查询当前状态: reread the node and let the check-in settle or keep its open attempt.
    private func reread() {
        guard let nodeParam, !rereading else { return }
        rereading = true
        Task {
            let result = await data.place(id: nodeParam)
            rereading = false
            guard case .loaded(let place) = result else {
                chrome.say(L03PartsCopy.actionFailed, lang)
                return
            }
            saved = place.favourited
            read = result
            progress?.noteReloaded(completed: place.completed, needRedeem: place.pendingRedeem)
        }
    }

    private func adoptParts(_ place: L03LivePlaceDetail) {
        let viewer = CheinSafety.data?.viewerID
        guard partsFor != place.id || partsViewer != viewer else { return }
        if partsFor != place.id { merchant = nil }
        partsFor = place.id
        partsViewer = viewer
        progress = place.published ? parts?.progress(poiID: place.id) : nil
        let made = parts?.extras(poiID: place.id)
        extras = made
        made?.load()
    }

    private func loadMerchant() async {
        guard let id = loadedPlace?.merchantID, let parts else {
            merchant = nil
            return
        }
        // Coming back to the page keeps the shop on screen while it is read again, and without an answer.
        if loadedMerchant?.id != id { merchant = nil }
        let result = await parts.merchant(id: id)
        guard !Task.isCancelled else { return }
        if result == .failed, loadedMerchant?.id == id { return }
        merchant = result
    }

    private func back() {
        if isRoot { chrome.go(CheinLink.to("roam-map")) } else { chrome.pop() }
    }

    // MARK: Page

    /// Picture runs cannot scroll: `@live-review` opens at the review, the last part. The app opens at the top.
    private var pictureAnchor: UnitPoint? {
        #if DEBUG
        return L03LiveSampleStore.opensAtEnd ? .bottom : nil
        #else
        return nil
        #endif
    }

    private func page(_ place: L03LivePlaceDetail) -> some View {
        // The shop's first photo; a place without a shop has its own.
        let hero: URL? = loadedMerchant?.photos.first ?? place.photos.first
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let hero {
                    heroView(hero)
                }
                header(place)
                    .padding(.top, hero != nil ? -26 : CheinSpace.titleToContent)
                actions(place)
                    .padding(.top, 22)
                progressReader { snapshot in
                    challengeBlock(place, snapshot: snapshot)
                }
                merchantParts(place)
                if let text = place.description {
                    L03R4Section(title: L03Text.placeDetails.text(lang))
                    Text(text)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .padding(.horizontal, CheinSpace.side)
                }
                if let progress {
                    L03LiveProgressSection(
                        progress: progress, place: place, codeOpen: parts?.codeOpen ?? false,
                        rereading: rereading, reverifyTick: reverifyTick, reread: { reread() },
                        finished: { extras?.load() }
                    )
                } else if parts?.codeOpen == true, place.published {
                    // Signed in without check-in writes: the code still opens on its own.
                    L03R4Header(text: L03PartsCopy.progress.text(lang))
                    L03R4Group {
                        Button { openCode(place) } label: {
                            L03R4Row(lead: .symbol("qrcode"), title: L03PartsCopy.code.text(lang))
                        }
                        .buttonStyle(L03R4RowStyle())
                    }
                }
                if let extras {
                    L03LiveExtrasSection(extras: extras, place: place, writing: $writing)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .defaultScrollAnchor(pictureAnchor)
    }

    /// A shop without a place (opened by `merchantId`): the approved page with the shop's own blocks only: hero, name and
    /// business dot, 店铺相册, 店铺 rows, 品牌故事. No check-in, favourite, code, progress, share or dock.
    private func shopPage(_ shop: L03LiveMerchant) -> some View {
        let carrier = L03LivePlaceDetail.shopCarrier(shop)
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let hero = shop.photos.first {
                    heroView(hero)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(shop.name ?? L03POILiveCopy.merchant.text(lang))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                        .accessibilityAddTraits(.isHeader)
                    if let word = businessLine(shop) {
                        L03R4Dot(word: word, tone: shop.business == .open ? CheinColor.success : CheinColor.textTertiary)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, shop.photos.first != nil ? -26 : CheinSpace.titleToContent)
                merchantLoaded(shop, place: carrier)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    /// `.r4-hero`: 280 high cover, fading into the ground over its last 90 pt; tap opens the photo.
    private func heroView(_ url: URL) -> some View {
        Button { viewer = L03LivePhoto(url: url) } label: {
            CheinRemotePicture(url: url) { _ in
                CheinColor.raised
            }
            .frame(maxWidth: .infinity)
            .frame(height: 280)
            .clipped()
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground], startPoint: .top, endPoint: .bottom)
                    .frame(height: 90)
                    .allowsHitTesting(false)
            }
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityLabel(L03Text.fullPhoto.text(lang))
    }

    /// `.r4-poihd`: name, the merchant's business dot, kind line, the place seal (on once stamped).
    private func header(_ place: L03LivePlaceDetail) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(place.name)
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .accessibilityAddTraits(.isHeader)
                if let merchant = loadedMerchant, let word = businessLine(merchant) {
                    L03R4Dot(word: word, tone: merchant.business == .open ? CheinColor.success : CheinColor.textTertiary)
                }
                Text(kindLine(place))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                if place.closed {
                    L03R4Dot(word: L03PartsCopy.offline.text(lang), tone: CheinColor.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            progressReader { snapshot in
                let done = snapshot.completed ?? place.completed
                L03R4Seal(glyph: String(place.name.prefix(1)), size: 56, state: done ? .on : .todo)
                    .overlay {
                        Color.clear
                            .accessibilityElement()
                            .accessibilityLabel((done ? L03POICopy.stamped : L03POICopy.stampHint).text(lang))
                    }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// `营业中 · 10:00–22:00`: only the parts the merchant read sent.
    private func businessLine(_ merchant: L03LiveMerchant) -> String? {
        var parts: [String] = []
        switch merchant.business {
        case .open: parts.append(L03PartsCopy.open.text(lang))
        case .closed: parts.append(L03PartsCopy.closed.text(lang))
        case .unknown: break
        }
        if let hours = merchant.hours { parts.append(hours) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func kindLine(_ place: L03LivePlaceDetail) -> String {
        var parts: [String] = Array(place.tags.prefix(2))
        parts.append(L03POILiveCopy.cityNode.text(lang))
        if let rating = place.rating { parts.append("★ " + rating) }
        return parts.joined(separator: " · ")
    }

    // MARK: Action tiles

    /// `.r4-acts`: only the tiles with a live action: 收藏 (write approved), 导航 (the node has a point), 投一张 (stamp
    /// writes approved), 评价 (the player may write one).
    @ViewBuilder private func actions(_ place: L03LivePlaceDetail) -> some View {
        let canSave = favourite != nil
        // 投一张 only where the stamp may be written (#946 `CheinCityStampGate`, the flag behind l04CityStampEnabled).
        let canStamp = CheinCityStampGate.isOpen
        extrasReader { snapshot in
            let canReview = snapshot?.canWrite == true
            let count: Int = [canSave, place.located, canStamp, canReview].filter { $0 }.count
            if count > 0 {
                L03TileGrid(count: count) {
                    if canSave {
                        tile(saved ? L03Text.saved.text(lang) : L03Text.save.text(lang), symbol: saved ? "heart.fill" : "heart") {
                            toggleSave(place)
                        }
                        .disabled(saving)
                        .accessibilityValue(saved ? L03Text.saved.text(lang) : "")
                    }
                    if place.located {
                        tile(L03Text.navigate.text(lang), symbol: "mappin") { directions(place) }
                            .cheinMenuSource()
                    }
                    if canStamp {
                        tile(L03Text.drop.text(lang), symbol: "camera.fill") {
                            chrome.go(CheinLink.to("city-stamp"), state: "cam")
                        }
                    }
                    if canReview {
                        tile(L03POICopy.review.text(lang), symbol: "star.fill") { writing = true }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private func tile(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                L03Glyph(symbol, .subhead, weight: .semibold)
                    .foregroundStyle(CheinColor.accent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, L03Measure.tight)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L03L03MapPressStyle())
    }

    // MARK: Challenge

    /// The challenge works natively when `poi-challenge` can finish the node: a photo or a quiz, and no typed answer
    /// or code besides (`L03CheckInRule.challengeFinishes`); those finish from 我的进度.
    private func challengeReady(_ place: L03LivePlaceDetail) -> Bool {
        place.published && parts?.challengeOpen == true && place.checkIn.challengeFinishes
    }

    @ViewBuilder private func challengeBlock(_ place: L03LivePlaceDetail, snapshot: L03ProgressSnapshot) -> some View {
        let done = snapshot.completed ?? place.completed
        let redeem = snapshot.needRedeem ?? place.pendingRedeem
        let pending = snapshot.pending && !done
        if place.challengeTitle != nil || challengeReady(place) {
            challengeCard(place, done: done, redeem: redeem, pending: pending)
                .padding(.top, 14)
        }
        if pending {
            // HTML pending: 查询状态 / 重新核验 side by side under the card.
            L03AdaptiveRow(spacing: 10) {
                CheinButton(L03Text.checkStatus.text(lang), kind: .secondary, enabled: !rereading && !snapshot.working) { reread() }
                if place.published, !snapshot.storageFailed {
                    // 重新现场核验: the check-in flow again on the open attempt (L03LiveProgressSection).
                    CheinButton(L03Text.recheck.text(lang), kind: .secondary, enabled: !rereading && !snapshot.working) {
                        reverifyTick += 1
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.s)
        }
    }

    /// `.r4-chal`: kicker, title, the parts the node asks for, and the status dot. It opens `poi-challenge` when the
    /// challenge works here; done or pending say so, as the HTML card does.
    private func challengeCard(_ place: L03LivePlaceDetail, done: Bool, redeem: Bool, pending: Bool) -> some View {
        let ready = challengeReady(place)
        let line = place.checkIn.challengeParts.map { $0.text(lang) }.joined(separator: " · ")
        let label = VStack(alignment: .leading, spacing: 4) {
            L03R4Kick(text: L03POICopy.challengeKick.text(lang))
            Text(place.challengeTitle ?? L03POILiveCopy.challenge.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            if !line.isEmpty {
                Text(line)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            Group {
                if done && !redeem {
                    L03R4Dot(word: L03POILiveCopy.done.text(lang), tone: CheinColor.success)
                } else if redeem {
                    L03R4Dot(word: L03POILiveCopy.redeem.text(lang), tone: CheinColor.warning)
                } else if pending {
                    L03R4Dot(word: L03POICopy.pending.text(lang), tone: CheinColor.warning)
                } else {
                    L03R4Dot(word: L03POICopy.notDone.text(lang), tone: CheinColor.accent)
                }
            }
            .padding(.top, L03Measure.tight)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
        return Group {
            if ready || done || pending || redeem {
                Button {
                    if redeem {
                        if parts?.codeOpen == true { openCode(place) } else { chrome.say(L03PartsCopy.checkInRedeem, lang) }
                    } else if done { chrome.say(L03PartsCopy.challengeDoneToast, lang) }
                    else if pending { chrome.say(L03POICopy.pending, lang) }
                    else { openChallenge(place) }
                } label: { label }
                .buttonStyle(L03L03MapPressStyle())
            } else {
                label.accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func openChallenge(_ place: L03LivePlaceDetail) {
        chrome.go(CheinLink.to("poi-challenge"), params: ["poiId": String(place.id)])
    }

    private func openCode(_ place: L03LivePlaceDetail) {
        chrome.go(CheinLink.to("citynode-code"), params: ["poiId": String(place.id)])
    }

    // MARK: Merchant

    @ViewBuilder private func merchantParts(_ place: L03LivePlaceDetail) -> some View {
        switch merchant {
        case .loaded(let value)?:
            merchantLoaded(value, place: place)
        case .failed?:
            // `.banner.err` (tappable): 商家信息没读到 · 轻点重试. The node part of the page stays.
            Button { merchantAttempt += 1 } label: {
                L03Banner(text: L03PartsCopy.merchantFailed.text(lang), symbol: "exclamationmark.triangle", tone: .error)
            }
            .buttonStyle(L03PressStyle())
            .accessibilityHint(L03Text.retry.text(lang))
            .padding(.top, CheinSpace.titleToContent)
            if let address = place.address { shopGroup(rows: [.address(address)], place: place) }
        case .empty?, nil:
            if place.merchantID == nil {
                if place.photos.count > 1 {
                    L03R4Section(title: L03Text.placeAlbum.text(lang))
                    L03LiveGallery(photos: Array(place.photos.prefix(4))) { viewer = L03LivePhoto(url: $0) }
                }
                shopGroup(rows: nodeShopRows(place), place: place)
            }
        }
    }

    private func nodeShopRows(_ place: L03LivePlaceDetail) -> [L03ShopRow] {
        var rows: [L03ShopRow] = []
        if let name = place.merchantName { rows.append(.plain(L03POILiveCopy.merchant.text(lang), name)) }
        if let address = place.address { rows.append(.address(address)) }
        return rows
    }

    @ViewBuilder private func merchantLoaded(_ value: L03LiveMerchant, place: L03LivePlaceDetail) -> some View {
        if value.photos.count > 1 {
            L03R4Section(title: L03Text.album.text(lang))
            L03LiveGallery(photos: Array(value.photos.prefix(4))) { viewer = L03LivePhoto(url: $0) }
        }
        shopGroup(rows: merchantRows(value, place: place), place: place)
        if let story = value.story {
            L03R4Section(title: value.storyTitle ?? L03PartsCopy.brandStory.text(lang))
            Text(story)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
                .padding(.horizontal, CheinSpace.side)
        }
    }

    /// `R4.list(…, { h: '店铺' })`: 招牌, 品类, 收费, 地址; each only when the read sent it. The hours stand under the name.
    /// 商家 only where the shop has another name than the place in the title.
    private func merchantRows(_ value: L03LiveMerchant, place: L03LivePlaceDetail) -> [L03ShopRow] {
        var rows: [L03ShopRow] = []
        if let featured = value.featuredName {
            switch value.featured {
            case .activity(let id) where parts?.activityOpen == true:
                rows.append(.featured(featured, L03PartsCopy.openActivity.text(lang), .activity(id)))
            case .couponWallet where parts?.couponWalletOpen == true:
                rows.append(.featured(featured, L03PartsCopy.openWallet.text(lang), .couponWallet))
            default:
                rows.append(.featured(featured, nil, nil))
            }
        }
        if let name = value.name ?? place.merchantName, name != place.name {
            rows.append(.plain(L03POILiveCopy.merchant.text(lang), name))
        }
        if !value.categories.isEmpty {
            rows.append(.plain(L03Text.category.text(lang), value.categories.joined(separator: " · ")))
        }
        // 收费方式 (`charge`) says what a shop asks of a club that wants to use it, so a player's page leaves it out.
        if let address = value.address ?? place.address {
            rows.append(.address(address))
        }
        return rows
    }

    @ViewBuilder private func shopGroup(rows: [L03ShopRow], place: L03LivePlaceDetail) -> some View {
        if !rows.isEmpty {
            L03R4Header(text: L03POICopy.shop.text(lang))
            L03R4Group {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    shopRow(row, divider: index > 0, place: place)
                }
            }
        }
    }

    @ViewBuilder private func shopRow(_ row: L03ShopRow, divider: Bool, place: L03LivePlaceDetail) -> some View {
        switch row {
        case .plain(let title, let value):
            L03R4Row(title: title, value: value, chevron: false, divider: divider)
                .accessibilityElement(children: .combine)
        case .address(let address):
            if place.located {
                Button { directions(place) } label: { addressRow(address, chevron: true, divider: divider) }
                .buttonStyle(L03R4RowStyle())
                .cheinMenuSource()
            } else {
                addressRow(address, chevron: false, divider: divider)
                    .accessibilityElement(children: .combine)
            }
        case .featured(let name, let hint, let target):
            if let target {
                Button { openFeatured(target) } label: {
                    L03R4Row(title: L03PartsCopy.featured.text(lang) + " · " + name, subtitle: hint, divider: divider)
                }
                .buttonStyle(L03R4RowStyle())
            } else {
                L03R4Row(title: L03PartsCopy.featured.text(lang) + " · " + name, chevron: false, divider: divider)
                    .accessibilityElement(children: .combine)
            }
        }
    }

    /// 地址 with the address at the right, as in the HTML; one that does not fit in the line stands under the word.
    private func addressRow(_ address: String, chevron: Bool, divider: Bool) -> some View {
        let title = L03POICopy.place.text(lang)
        return ViewThatFits(in: .horizontal) {
            L03R4Row(title: title, value: address, chevron: chevron, divider: divider)
            L03R4Row(title: title, subtitle: address, chevron: chevron, divider: divider)
        }
    }

    private func openFeatured(_ target: L03FeaturedTarget) {
        switch target {
        case .activity(let id): chrome.go(CheinLink.to("activity-detail"), params: ["id": String(id)])
        case .couponWallet: chrome.go(CheinLink.to("coupon-wallet"))
        }
    }

    // MARK: Dock

    /// `.r4-cta`: 导航 and 开始挑战 (挑战已完成 / 结果待确认, disabled); stacked at accessibility sizes.
    @ViewBuilder private func dock(_ place: L03LivePlaceDetail, snapshot: L03ProgressSnapshot) -> some View {
        let done = snapshot.completed ?? place.completed
        let pending = snapshot.pending && !done
        // The reward waits: the server takes no second check-in, only the code finishes the visit (MP 出示核销码).
        let redeem = snapshot.needRedeem ?? place.pendingRedeem
        let challenge = redeem || challengeReady(place) || (place.challengeTitle != nil && (done || pending) && parts?.challengeOpen == true)
        if place.located || challenge {
            L03R4Dock {
                if typeSize.isAccessibilitySize || !(place.located && challenge) {
                    VStack(spacing: L03Measure.tight) {
                        dockButtons(place, challenge: challenge, redeem: redeem, done: done, pending: pending)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(alignment: .top, spacing: CheinRadius.s) {
                        dockButtons(place, challenge: challenge, redeem: redeem, done: done, pending: pending, shared: true)
                    }
                }
            }
        }
    }

    @ViewBuilder private func dockButtons(_ place: L03LivePlaceDetail, challenge: Bool, redeem: Bool, done: Bool, pending: Bool, shared: Bool = false) -> some View {
        if place.located {
            CheinButton(L03Text.navigate.text(lang), kind: challenge ? .secondary : .primary) { directions(place) }
                .cheinMenuSource()
                .modifier(L03DockShare(part: shared ? 1 : nil))
        }
        if redeem {
            let open: Bool = parts?.codeOpen == true
            CheinButton((open ? L03PartsCopy.code : L03PartsCopy.checkInRedeem).text(lang), enabled: open) { openCode(place) }
                .modifier(L03DockShare(part: shared ? 1.4 : nil))
        } else if challenge {
            CheinButton(done ? L03Text.challengeDone.text(lang) : pending ? L03Text.pending.text(lang) : L03Text.startChallenge.text(lang),
                        enabled: !done && !pending) {
                openChallenge(place)
            }
            .modifier(L03DockShare(part: shared ? 1.4 : nil))
        }
    }

    // MARK: Observers

    /// Reads the check-in model's snapshot; an empty snapshot when there is none.
    @ViewBuilder private func progressReader<Content: View>(@ViewBuilder _ content: @escaping (L03ProgressSnapshot) -> Content) -> some View {
        if let progress {
            L03Observe(model: progress) { model in content(model.snapshot) }
        } else {
            content(L03ProgressSnapshot())
        }
    }

    @ViewBuilder private func extrasReader<Content: View>(@ViewBuilder _ content: @escaping (L03ExtrasSnapshot?) -> Content) -> some View {
        if let extras {
            L03Observe(model: extras) { model in content(model.snapshot) }
        } else {
            content(nil)
        }
    }

    // MARK: Writes

    private func toggleSave(_ place: L03LivePlaceDetail) {
        guard let favourite, !saving else { return }
        saving = true
        saveTaps += 1
        Task {
            do {
                let now = try await favourite.toggle(poiID: place.id)
                saved = now
                chrome.say(now ? L03Text.saved : L03Text.unsaved, lang)
            } catch is CancellationError {
            } catch {
                chrome.say(PlaceCardText.saveFailed, lang)
            }
            saving = false
        }
    }

    /// 导航: the map apps this phone has (`L03Chrome.maps`); Apple Maps walks to the node's own point.
    private func directions(_ place: L03LivePlaceDetail) {
        chrome.maps(for: place.name, address: place.address ?? "",
                    point: CheinMapPoint(latitude: place.latitude, longitude: place.longitude), lang: lang) { appleDirections(place) }
    }

    /// Apple Maps, walking, to the node's point (the same hand-over as the place card's 路线).
    private func appleDirections(_ place: L03LivePlaceDetail) {
        #if canImport(MapKit)
        guard let latitude = place.latitude, let longitude = place.longitude else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
        item.name = place.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
        #endif
    }
}

/// `.r4-acts`: the action tiles share one row; above the normal text size two stand in a row, at the accessibility sizes
/// one, so "Directions" is never broken inside the word.
struct L03TileGrid<Content: View>: View {
    let count: Int
    @ViewBuilder var content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    private var inRow: Int {
        if typeSize.isAccessibilitySize { return 1 }
        return typeSize > .large ? min(2, count) : count
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: L03Measure.tight), count: max(1, inRow))
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: L03Measure.tight) { content() }
    }
}

/// `.r4-cta`: 导航 (flex 1) and 开始挑战 (flex 1.4) beside each other; nil keeps the full width.
struct L03DockShare: ViewModifier {
    let part: CGFloat?

    func body(content: Content) -> some View {
        if let part {
            content.containerRelativeFrame(.horizontal) { width, _ in
                (width - 2 * CheinSpace.side - CheinRadius.s) / 2.4 * part
            }
        } else {
            content
        }
    }
}

/// One row of the 店铺 list.
enum L03ShopRow {
    case plain(String, String)
    case address(String)
    case featured(String, String?, L03FeaturedTarget?)
}

enum L03FeaturedTarget {
    case activity(Int)
    case couponWallet
}

struct L03LivePhoto: Identifiable {
    let url: URL
    var id: URL { url }
}

/// Redraws `content` whenever the model publishes.
struct L03Observe<Model: ObservableObject, Content: View>: View {
    @ObservedObject var model: Model
    @ViewBuilder var content: (Model) -> Content

    var body: some View { content(model) }
}

/// `photo` (`cover: true`): the photo on a full screen, under the kit's round ✕.
struct L03LivePhotoView: View {
    let url: URL
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinRemotePicture(url: url, mode: .fit, hugs: true) { _ in
            CheinColor.raised
                .frame(maxWidth: .infinity, minHeight: 240)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .accessibilityLabel(L03Text.fullPhoto.text(lang))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinHit.minimum + CheinRadius.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.ground.ignoresSafeArea())
    }
}

/// `.r4-gal`: 2fr | 1fr 1fr grid, two 84 pt rows, 6 pt gaps; the first plate spans both rows, the fourth two columns.
/// With fewer photos the plates share the row.
struct L03LiveGallery: View {
    let photos: [URL]
    let open: (URL) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            if photos.count >= 4 {
                HStack(spacing: 6) {
                    plate(0, radius: CheinRadius.m)
                    VStack(spacing: 6) {
                        HStack(spacing: 6) {
                            plate(1, radius: CheinRadius.s)
                            plate(2, radius: CheinRadius.s)
                        }
                        plate(3, radius: CheinRadius.s)
                    }
                }
            } else if photos.count == 3 {
                HStack(spacing: 6) {
                    plate(0, radius: CheinRadius.m)
                    VStack(spacing: 6) {
                        plate(1, radius: CheinRadius.s)
                        plate(2, radius: CheinRadius.s)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    ForEach(photos.indices, id: \.self) { index in
                        plate(index, radius: CheinRadius.m)
                    }
                }
            }
        }
        .frame(height: 84 * 2 + 6)
        .padding(.horizontal, CheinSpace.side)
    }

    private func plate(_ index: Int, radius: CGFloat) -> some View {
        Button { open(photos[index]) } label: {
            CheinRemotePicture(url: photos[index]) { _ in
                CheinColor.raised
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(CheinRadius.continuous(radius))
            .contentShape(CheinRadius.continuous(radius))
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityLabel(lang == .en ? "Photo \(index + 1)" : "照片 \(index + 1)")
    }
}

enum L03POILiveCopy {
    static let cityNode = CheinCopy(zh: "城市据点", en: "City spot")
    static let merchant = CheinCopy(zh: "商家", en: "Shop")
    static let done = CheinCopy(zh: "已完成", en: "Completed")
    static let redeem = CheinCopy(zh: "已完成 · 待核销", en: "Completed · ready to redeem")
    static let challenge = CheinCopy(zh: "地点挑战", en: "Place challenge")
}

/// poi-detail without live data outside the review host (a Release build that registered none): the missing state,
/// never the sample place.
struct POIDetailMissingPage: View {
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L03StateBox(symbol: "mappin", title: L03Text.missingNode.text(lang), actionTitle: L03Text.backMap.text(lang)) {
            if isRoot { chrome.go(CheinLink.to("roam-map")) } else { chrome.pop() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle(L03Text.spot.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
    }
}
