import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

/// poi-detail copy as the R4 rebuild words it.
enum L03POICopy {
    static let hours = CheinCopy(zh: "营业中 · 10:00–22:00", en: "Open · 10:00–22:00")
    static let kindSuffix = CheinCopy(zh: " · 城市据点 · 第 12 号", en: " · City spot · No. 12")
    static let stamped = CheinCopy(zh: "已盖印", en: "Stamped")
    static let stampHint = CheinCopy(zh: "完成挑战盖印", en: "Finish the challenge to stamp")
    static let review = CheinCopy(zh: "评价", en: "Review")
    static let challengeKick = CheinCopy(zh: "地点挑战 · 到店互动", en: "Place challenge · in store")
    static let challengeTitle = CheinCopy(zh: "河边的那杯咖啡", en: "The coffee by the river")
    static let challengeLine = CheinCopy(zh: "拍照 · 观察题 · 领 5 元券", en: "Photo · observation · ¥5 coupon")
    static let doneLine = CheinCopy(zh: "已完成 · 勋章已收进收藏", en: "Done · badge collected")
    static let notDone = CheinCopy(zh: "未完成", en: "Not done")
    static let pending = CheinCopy(zh: "结果待确认", en: "Result pending")
    static let challengeDoneToast = CheinCopy(zh: "地点挑战已完成", en: "Place challenge done")
    static let shop = CheinCopy(zh: "店铺", en: "Shop")
    static let signature = CheinCopy(zh: "招牌 · 手冲苏州河拼配", en: "Signature · Suzhou Creek pour-over")
    static let address = CheinCopy(zh: "南苏州路 1295 号", en: "1295 S Suzhou Rd")
    static let reviewCount = CheinCopy(zh: "4.8 · 12 条", en: "4.8 · 12")
    static let allReviews = CheinCopy(zh: "全部评价", en: "All reviews")
    static let deleteMine = CheinCopy(zh: "删除我的评价", en: "Delete my review")
    static let reviewFail = CheinCopy(zh: "评价没有发出去 · 请重试", en: "Review not sent · try again")
    static let merchantFail = CheinCopy(zh: "商家信息加载失败 · 轻点重试", en: "Couldn't load shop info · Tap to retry")

    /// `PLACE_G`: the seal carved for each place.
    static func glyph(_ poi: L03POI) -> String {
        let carved = ["p1": "咖", "p2": "源", "p3": "门", "p4": "豆", "p5": "书", "p6": "照"]
        return carved[poi.id] ?? String(poi.name.zh.prefix(1))
    }
}

enum POISheet: Identifiable, Equatable {
    case featured, challenge, review, share
    var id: String { String(describing: self) }
    var tall: Bool { self == .challenge || self == .review }
}

struct POIDetailPage: View {
    var state: String
    var isRoot: Bool
    /// Prototype `RJ.poi(params.id || 'p1')`.
    var poiID: String = "p1"
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var mode: String?
    @State private var photo = 0
    @State private var photoShown = false
    @State private var saved = false
    @State private var saving = false
    @State private var credit = false
    @State private var reviews: [L03Review] = L03Data.reviews
    @State private var removed: L03Review?
    @State private var stars = 0
    @State private var reviewText = ""
    @State private var answer: Int?
    @State private var sending = false
    @State private var checking = false
    @State private var sheet: POISheet?
    @State private var menu: L03Menu?
    @State private var confirm: L03Confirm?
    @State private var starTaps = 0
    @State private var photoTaps = 0
    @State private var camTaps = 0

    private var shown: String { mode ?? state }
    private var poi: L03POI { L03Data.poi(poiID) }
    /// Prototype `gal = RJ.covers.slice(0, 4)`.
    private let plates: [String] = Array(L03Data.covers.prefix(4))
    private var interactive: Bool {
        shown != "loading" && shown != "error" && shown != "unavailable" && shown != "missing-param" && shown != "catalog"
    }
    private var reviewReady: Bool {
        stars > 0 && !reviewText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    /// `review-fail` is the completed page plus the send-failed banner.
    private var placeDone: Bool { shown == "completed" || shown == "review-fail" }

    var body: some View {
        Group {
            switch shown {
            case "loading":
                L03Skeleton(kind: .detail)
            case "error":
                L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.cantOpen.text(lang), detail: L03Text.cantOpenDetail.text(lang), actionTitle: L03Text.retry.text(lang), icon: false) {
                    mode = "loading"
                    Task {
                        try? await Task.sleep(for: .milliseconds(700))
                        mode = "normal"
                    }
                }
                // Reference poi-detail@error: the box is centred on the page.
                .padding(.top, CheinSpace.rowHeight * 2)
            case "unavailable":
                L03StateBox(symbol: "lock", title: L03Text.offlineStop.text(lang), actionTitle: L03Text.backMap.text(lang)) { chrome.pop() }
            case "missing-param":
                L03StateBox(symbol: "mappin", title: L03Text.missingNode.text(lang), actionTitle: L03Text.backMap.text(lang)) { chrome.pop() }
            case "catalog":
                catalog
            default:
                main
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle(shown == "catalog" ? poi.name.text(lang) : shown == "error" ? L03Text.nodeDetail.text(lang) : L03Text.spot.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot, enabled: sheet == nil)
        .toolbar {
            // Pictures 27 (poi-detail@error): nothing to share while no place is loaded.
            if sheet == nil && !["loading", "error", "unavailable", "missing-param"].contains(shown) {
                ToolbarItem(placement: .l03Trail) {
                    if CheinData.samplesAllowed {
                        Button { sheet = .share } label: {
                            Image(systemName: "square.and.arrow.up")
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .accessibilityLabel(L03Text.share.text(lang))
                    } else {
                        // `L03ShareSheet` would hold only 分享到… and 复制链接: the system share sheet at once.
                        CheinShareNow(title: L03Text.brand.text(lang), text: L03Text.brand.text(lang), link: CheinShareLink.link()) {
                            Image(systemName: "square.and.arrow.up")
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .foregroundStyle(CheinColor.textPrimary)
                        }
                        .accessibilityLabel(L03Text.share.text(lang))
                    }
                }
            }
        }
        // Rows end at the bar: no gap beside or under the buttons; the bar's kit fade covers what scrolls under it.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if interactive {
                cta
                    .accessibilityHidden(sheet != nil)
                    .allowsHitTesting(sheet == nil)
            }
        }
        .allowsHitTesting(sheet == nil)
        .accessibilityHidden(sheet != nil)
        .overlay {
            L03SheetStack(items: sheet.map { [$0] } ?? [], tall: { $0.tall }, onPop: { sheet = nil }) { item in
                sheetBody(item)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
            } above: {
                if let menu {
                    L03PopMenuBox(menu: menu) { self.menu = nil }
                }
                if let confirm {
                    L03ConfirmBox(confirm: confirm) { self.confirm = nil }
                }
            }
        }
        .overlay(alignment: .bottom) { L03UndoBar().padding(.bottom, CheinSpace.cta) }
        .cheinCover(isPresented: $photoShown) { photoViewer }
        .cheinHaptic(.selection, trigger: starTaps)
        .cheinHaptic(.selection, trigger: photoTaps)
        .cheinHaptic(.medium, trigger: camTaps)
    }

    private var catalog: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.titleToContent - 4) {
                VStack(alignment: .leading, spacing: L03Measure.tight) {
                    Text(L03Text.catalogAddress.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                    Button { maps(L03Text.navigate, tencent: false, address: L03Text.catalogAddress) } label: {
                        pill(L03Text.navigate.text(lang), symbol: "mappin", on: false)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .cheinMenuSource()
                    tagRow([L03Text.historic, L03Text.free, L03Text.photogenic])
                }
                .padding(.horizontal, CheinSpace.side)
                section(L03Text.placeAlbum.text(lang)) {
                    L03Photo(path: plates[1])
                }
                section(L03Text.placeDetails.text(lang)) {
                    Text(L03Text.catalogBody.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                    creditButton(L03Text.catalogSource.text(lang))
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    /// R4 rebuild (zzzz-r4-1219f.js `poi-detail`): hero, name + seal, four action tiles, challenge card,
    /// 店铺相册 grid, 店铺 list, 玩家评价, then the 导航 / 开始挑战 dock.
    private var main: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if shown == "review-fail" {
                    L03Banner(text: L03POICopy.reviewFail.text(lang), symbol: "exclamationmark.triangle", tone: .error)
                        .padding(.vertical, L03Measure.tight)
                }
                if shown == "merchant-error" {
                    Color.clear.frame(height: CheinSpace.sectionTop)
                } else {
                    hero
                }
                header
                actions
                    .padding(.top, 22)
                challengeCard
                    .padding(.top, 14)
                if shown == "pending" { pending.padding(.top, CheinRadius.s) }
                L03R4Section(title: L03Text.album.text(lang))
                gallery
                if shown == "merchant-error" {
                    merchantBanner
                        .padding(.top, CheinSpace.titleToContent)
                } else {
                    L03R4Header(text: L03POICopy.shop.text(lang))
                    shopList
                }
                L03R4Section(title: L03Text.reviews.text(lang), more: L03POICopy.reviewCount.text(lang)) {
                    chrome.say(L03POICopy.allReviews, lang)
                }
                reviewList
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    /// `.r4-hero`: 280 high cover, fading into the ground over its last 90 pt; tap opens the photo.
    private var hero: some View {
        Button {
            photo = 0
            photoShown = true
        } label: {
            CheinPicture(L03Data.covers[0])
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

    /// `.r4-poihd`: name (28 bold), open-hours dot, kind line; the place seal on the right (on once stamped).
    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(poi.name.text(lang))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .accessibilityAddTraits(.isHeader)
                L03R4Dot(word: L03POICopy.hours.text(lang), tone: CheinColor.success)
                Text(poi.kind.text(lang) + L03POICopy.kindSuffix.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L03R4Seal(glyph: L03POICopy.glyph(poi), size: 56, state: placeDone ? .on : .todo)
                .overlay {
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel((placeDone ? L03POICopy.stamped : L03POICopy.stampHint).text(lang))
                }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, shown == "merchant-error" ? 0 : -26)
    }

    /// `.r4-acts`: four 60 pt tiles, accent glyph over a 13 pt label.
    private var actions: some View {
        HStack(spacing: L03Measure.tight) {
            actionTile(saved ? L03Text.saved.text(lang) : L03Text.save.text(lang), symbol: "heart.fill") { toggleSave() }
                .disabled(saving)
            actionTile(L03Text.navigate.text(lang), symbol: "mappin") {
                maps(CheinCopy(zh: "导航到\(poi.name.zh)", en: "Directions to \(poi.name.en)"), tencent: true)
            }
            .cheinMenuSource()
            if CheinCityStampGate.isOpen {
                actionTile(L03Text.drop.text(lang), symbol: "camera.fill") {
                    camTaps += 1
                    chrome.go(CheinLink.to("city-stamp"), state: "cam")
                }
            }
            actionTile(L03POICopy.review.text(lang), symbol: "star.fill") { sheet = .review }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func actionTile(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                // `.r4-act i`: a 14 pt filled accent glyph.
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                Text(title)
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L03L03MapPressStyle())
    }

    /// `.r4-chal`: kicker, 20 bold title, the task line and the status dot; opens the challenge sheet.
    private var challengeCard: some View {
        Button {
            if placeDone { chrome.say(L03POICopy.challengeDoneToast, lang) }
            else if shown == "pending" { chrome.say(L03POICopy.pending, lang) }
            else { sheet = .challenge }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                L03R4Kick(text: L03POICopy.challengeKick.text(lang))
                Text(L03POICopy.challengeTitle.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Text(L03POICopy.challengeLine.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                Group {
                    if placeDone {
                        L03R4Dot(word: L03POICopy.doneLine.text(lang), tone: CheinColor.success)
                    } else if shown == "pending" {
                        L03R4Dot(word: L03POICopy.pending.text(lang), tone: CheinColor.warning)
                    } else {
                        L03R4Dot(word: L03POICopy.notDone.text(lang), tone: CheinColor.accent)
                    }
                }
                .padding(.top, L03Measure.tight)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(22))
            .contentShape(CheinRadius.continuous(22))
        }
        .buttonStyle(L03L03MapPressStyle())
        .padding(.horizontal, CheinSpace.side)
    }

    /// `.r4-gal`: 2fr | 1fr 1fr grid, two 84 pt rows, 6 pt gaps; the first plate spans both rows, the fourth two columns.
    private var gallery: some View {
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
        .frame(height: 84 * 2 + 6)
        .padding(.horizontal, CheinSpace.side)
    }

    private func plate(_ index: Int, radius: CGFloat) -> some View {
        Button {
            photo = index
            photoTaps += 1
            photoShown = true
        } label: {
            CheinPicture(plates[index])
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(CheinRadius.continuous(radius))
                .contentShape(CheinRadius.continuous(radius))
        }
        .buttonStyle(L03L03MapPressStyle())
        .accessibilityLabel(photoLabel(index))
    }

    /// `R4.list(…, { h: '店铺' })`: 招牌 (opens the dish), 品类, 收费, 地址 (opens maps).
    private var shopList: some View {
        L03R4Group {
            Button { sheet = .featured } label: {
                L03R4Row(lead: .image(L03Data.covers[2]), title: L03POICopy.signature.text(lang), subtitle: L03Text.limited.text(lang))
            }
            .buttonStyle(L03R4RowStyle())
            L03R4Row(title: L03Text.category.text(lang), value: CheinCopy(zh: "咖啡 · 轻食", en: "Coffee · Light bites").text(lang), chevron: false, divider: true)
                .accessibilityElement(children: .combine)
            L03R4Row(title: L03Text.fee.text(lang), value: L03Text.inStore.text(lang), chevron: false, divider: true)
                .accessibilityElement(children: .combine)
            Button { maps(CheinCopy(zh: "导航到\(poi.name.zh)", en: "Directions to \(poi.name.en)"), tencent: true) } label: {
                L03R4Row(title: L03Text.address.text(lang), value: L03POICopy.address.text(lang), divider: true)
            }
            .buttonStyle(L03R4RowStyle())
            .cheinMenuSource()
        }
    }

    private var reviewList: some View {
        L03R4Group {
            ForEach(Array(reviews.enumerated()), id: \.element.id) { index, review in
                HStack(alignment: .top, spacing: 14) {
                    L03Face(path: L03Data.memoji[review.mine ? 1 : 0], size: 36, fill: CheinColor.primaryFill)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(review.name.text(lang))
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l03Fit()
                        // `.r4-stars`: gold filled stars, the rest in the hairline colour.
                        HStack(spacing: 1) {
                            ForEach(0..<5, id: \.self) { star in
                                Text(verbatim: "★")
                                    .font(.chein(.caption))
                                    .foregroundStyle(star < review.stars ? CheinColor.warning : CheinColor.separator)
                            }
                        }
                        .accessibilityHidden(true)
                        Text(review.body.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l03Fit()
                            .padding(.top, 1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(review.name.text(lang) + "，" + starsText(review.stars) + "，" + review.body.text(lang))
                    if review.mine {
                        Button { confirmDelete(review) } label: {
                            Image(systemName: "trash")
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L03PressStyle())
                        .accessibilityLabel(L03POICopy.deleteMine.text(lang))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) {
                    if index > 0 {
                        CheinColor.separator.frame(height: 0.5).padding(.leading, 68)
                    }
                }
                .contextMenu {
                    if review.mine {
                        Button(role: .destructive) { confirmDelete(review) } label: {
                            Label(L03Text.delete.text(lang), systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    /// Pending: 查询状态 / 重新核验 side by side, 44 pt secondary pills.
    private var pending: some View {
        HStack(spacing: 10) {
            CheinButton(L03Text.checkStatus.text(lang), kind: .secondary, enabled: !checking) {
                checking = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    checking = false
                    chrome.say(L03Text.stillChecking, lang)
                }
            }
            CheinButton(L03Text.recheck.text(lang), kind: .secondary, enabled: !checking) {
                checking = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    checking = false
                    mode = "normal"
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    /// `.banner.err` (tappable): 商家信息没读到 · 轻点重试.
    private var merchantBanner: some View {
        Button { mode = "normal" } label: {
            L03Banner(text: L03POICopy.merchantFail.text(lang), symbol: "exclamationmark.triangle", tone: .error)
        }
        .buttonStyle(L03PressStyle())
        .accessibilityHint(L03Text.retry.text(lang))
    }

    /// `.r4-cta`: 导航 (flex 1) and the primary (flex 1.4); stacked at accessibility sizes.
    private var cta: some View {
        L03R4Dock {
            if typeSize.isAccessibilitySize {
                VStack(spacing: L03Measure.tight) {
                    ctaActions(unit: nil)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    ctaActions(unit: 1)
                }
            }
        }
    }

    /// `unit` nil stacks full width; otherwise the two share the row 1 : 1.4.
    @ViewBuilder private func ctaActions(unit: CGFloat?) -> some View {
        CheinButton(L03Text.navigate.text(lang), kind: .secondary) {
            maps(CheinCopy(zh: "导航到\(poi.name.zh)", en: "Directions to \(poi.name.en)"), tencent: true)
        }
        .cheinMenuSource()
        .containerRelativeFrame(.horizontal) { width, _ in
            unit == nil ? width - 2 * CheinSpace.side : (width - 2 * CheinSpace.side - CheinRadius.s) / 2.4
        }
        CheinButton(primaryTitle, enabled: !placeDone && shown != "pending") {
            sheet = .challenge
        }
        .containerRelativeFrame(.horizontal) { width, _ in
            unit == nil ? width - 2 * CheinSpace.side : (width - 2 * CheinSpace.side - CheinRadius.s) / 2.4 * 1.4
        }
    }

    private var primaryTitle: String {
        if placeDone { return L03Text.challengeDone.text(lang) }
        if shown == "pending" { return L03Text.pending.text(lang) }
        return L03Text.startChallenge.text(lang)
    }

    /// `photo` (`cover: true`): the photo on a full screen, under the kit's round ✕.
    private var photoViewer: some View {
        L03Photo(path: plates[min(photo, plates.count - 1)], radius: CheinRadius.m)
            .accessibilityLabel(L03Text.fullPhoto.text(lang))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinHit.minimum + CheinRadius.s)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(CheinColor.ground.ignoresSafeArea())
    }

    @ViewBuilder private func sheetBody(_ item: POISheet) -> some View {
        switch item {
        case .share:
            L03ShareSheet { sheet = nil }
        case .featured:
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L03Photo(path: L03Data.covers[2])
                Text(L03Text.limited.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                CheinButton(L03Text.ok.text(lang)) { sheet = nil }
            }
            .padding(CheinSpace.side)
            .l03SheetBody(L03Text.blend.text(lang)) { sheet = nil }
        case .challenge:
            challengeSheet
        case .review:
            reviewSheet
        }
    }

    private var challengeSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            VStack(alignment: .leading, spacing: L03Measure.tight) {
                Text(CheinCopy(zh: "① 拍一张窗边那盆龟背竹", en: "① Photograph the monstera by the window").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                Button {
                    camTaps += 1
                    sheet = nil
                    chrome.go(CheinLink.to("p3-stamp-camera"))
                } label: {
                    HStack(spacing: L03Measure.tight) {
                        Image(systemName: "camera")
                        Text(L03Text.takePhoto.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .l03Fit()
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L03L03MapPressStyle())
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
            VStack(alignment: .leading, spacing: L03Measure.tight) {
                Text(CheinCopy(zh: "② 观察题：吧台上方挂着几盏灯？", en: "② Observation question: how many lamps hang above the bar?").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                ForEach(Array(L03Data.answers.enumerated()), id: \.offset) { index, choice in
                    Button {
                        answer = index
                        photoTaps += 1
                    } label: {
                        // Prototype data-pickgroup: the picked answer turns into the white pill.
                        Text(choice.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(answer == index ? CheinColor.primaryText : CheinColor.textPrimary)
                            .l03Fit()
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(answer == index ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                            .animation(CheinMotion.glass, value: answer)
                    }
                    .accessibilityAddTraits(answer == index ? .isSelected : [])
                    .buttonStyle(L03L03MapPressStyle())
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
            CheinButton(L03Text.submit.text(lang), enabled: !sending) {
                sending = true
                Task {
                    try? await Task.sleep(for: .milliseconds(900))
                    sending = false
                    sheet = nil
                    mode = "completed"
                }
            }
        }
        .padding(CheinSpace.side)
        .l03SheetBody(L03Text.coffeeTitle.text(lang)) { sheet = nil }
    }

    private var reviewSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                ForEach(1...5, id: \.self) { index in
                    Button {
                        stars = index
                        starTaps += 1
                    } label: {
                        Image(systemName: index <= stars ? "star.fill" : "star")
                            .font(.chein(.title2))
                            .foregroundStyle(index <= stars ? CheinColor.warning : CheinColor.textTertiary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .accessibilityLabel(lang == .en ? "\(index) Star" : "\(index)星")
                }
            }
            TextField(L03Text.reviewHint.text(lang), text: $reviewText, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(3...8)
                .padding(CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight, alignment: .topLeading)
                .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
                .onChange(of: reviewText) { _, next in
                    if next.count > 500 { reviewText = String(next.prefix(500)) }
                }
            CheinButton(L03Text.submitReview.text(lang), enabled: !sending) {
                guard reviewReady else {
                    chrome.say(stars == 0 ? L03Text.needStars : L03Text.needWords, lang)
                    return
                }
                submitReview()
            }
            .opacity(reviewReady ? 1 : 0.35)
        }
        .padding(CheinSpace.side)
        .l03SheetBody(L03Text.rate.text(lang)) { sheet = nil }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight * 1.25) {
            Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            content()
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tagRow(_ tags: [CheinCopy]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L03Measure.tight) {
                ForEach(tags, id: \.zh) { tag in
                    // Prototype `.chip`: 12 pt medium label, 9 × 3 padding, static.
                    Text(tag.text(lang))
                        .font(.chein(.caption, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                        .padding(.horizontal, L03Measure.tight + 1)
                        .padding(.vertical, L03Measure.tight / 2)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
        }
    }

    private func pill(_ title: String, symbol: String?, on: Bool) -> some View {
        HStack(spacing: L03Measure.tight) {
            if let symbol {
                Image(systemName: symbol)
            }
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .l03Fit()
        }
        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
    }

    private func creditButton(_ source: String) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Button { credit.toggle() } label: {
                Text(credit ? CheinCopy(zh: "资料来源 收起", en: "Source Collapse").text(lang) : L03Text.sourceMore.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L03L03MapPressStyle())
            if credit {
                Text(source)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
        }
    }

    private func starsText(_ count: Int) -> String {
        String(repeating: "★", count: count) + String(repeating: "☆", count: 5 - count) + " \(count) / 5"
    }

    private func reviewHead(_ review: L03Review) -> String {
        if lang == .en { return review.name.en + "· " + L03Text.didChallenge.en }
        return review.name.zh + " · 已完成挑战"
    }

    private func photoLabel(_ index: Int) -> String {
        lang == .en ? "Switch to # \(index + 1) photos" : "切换第\(index + 1)张照片"
    }

    /// The HTML's map sheet with the kit's `CheinMapApp` rows (#1030): each row opens the app with the place; a refusal
    /// says so. No row only shows a message.
    private func maps(_ title: CheinCopy, tencent: Bool, address: CheinCopy = L03POICopy.address) {
        let apps: [CheinMapApp] = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed()
        let shown = tencent ? apps : apps.filter { $0 != .tencent }
        let name = poi.name.text(lang)
        let place = address.text(lang)
        menu = L03Menu(title: title, items: shown.map { app in
            L03MenuItem(title: app.title, destructive: false) {
                Task { @MainActor in
                    guard await !app.open(name: name, address: place) else { return }
                    chrome.say(app.failure, lang)
                }
            }
        })
    }

    private func toggleSave() {
        saving = true
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            saving = false
            saved.toggle()
            chrome.say(saved ? L03Text.saved : L03Text.unsaved, lang)
        }
    }

    private func submitReview() {
        sending = true
        let failed = shown == "review-fail"
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            sending = false
            if failed {
                chrome.say(L03Text.reviewFail, lang)
                return
            }
            sheet = nil
            chrome.say(L03Text.submitted, lang)
        }
    }

    private func confirmDelete(_ review: L03Review) {
        confirm = L03Confirm(title: L03Text.deleteReview, message: nil, confirm: L03Text.delete, destructive: true) {
            reviews.removeAll { $0.id == review.id }
            chrome.say(L03Text.deleted, lang)
        }
    }

    private func swipeDelete(_ review: L03Review) {
        reviews.removeAll { $0.id == review.id }
        removed = review
        chrome.offerUndo(L03UndoBox(message: L03Text.deleted, undo: {
            if let removed, !reviews.contains(where: { $0.id == removed.id }) {
                reviews.append(removed)
            }
        }, commit: {
            removed = nil
        }))
    }
}
