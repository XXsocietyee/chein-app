import SwiftUI
import CheinDesign
import CheinRoute
#if canImport(MapKit)
import MapKit
#endif

/// poi-detail with the real node (std-roam-1223): the R4 page of the approved HTML (`zzzz-r4-1219f.js` poi-detail)
/// filled only with what `api/city/nodes/{id}` sends. Rows the server has no value for are left out; the parts that
/// have no live call yet (photos, 投一张, 评价, the challenge flow, the shop list) are not shown.
struct POIDetailLivePage: View {
    let data: L03PlaceDetailData
    /// The page param (`id` / `poiId`); nil when the caller sent none.
    let poiParam: String?
    var isRoot: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var read: L03PlaceRead?
    @State private var attempt = 0
    @State private var saved = false
    @State private var saving = false
    @State private var saveTaps = 0

    private var loadedPlace: L03LivePlaceDetail? {
        if case .loaded(let place)? = read { return place }
        return nil
    }

    private var favourite: PlaceCardFavouriteData? {
        guard let live = CheinData.resolve(PlaceCardFavouriteData.self), live.isAvailable else { return nil }
        return live
    }

    var body: some View {
        Group {
            if poiParam == nil {
                L03StateBox(symbol: "mappin", title: L03Text.missingNode.text(lang), actionTitle: L03Text.backMap.text(lang)) { back() }
            } else {
                switch read {
                case nil:
                    L03Skeleton(kind: .detail)
                case .loaded(let place)?:
                    page(place)
                case .notFound?:
                    L03StateBox(symbol: "mappin", title: L03Text.missingNode.text(lang), actionTitle: L03Text.backMap.text(lang)) { back() }
                case .unavailable?:
                    L03StateBox(symbol: "lock", title: L03Text.offlineStop.text(lang), actionTitle: L03Text.backMap.text(lang)) { back() }
                case .signedOut?:
                    L03StateBox(symbol: "person", title: L03Text.signInTitle.text(lang), actionTitle: L03Text.signIn.text(lang)) {
                        chrome.go(CheinLink.to("login"))
                    }
                case .failed?:
                    L03StateBox(symbol: "exclamationmark.triangle", title: L03Text.cantOpen.text(lang), detail: L03Text.cantOpenDetail.text(lang), actionTitle: L03Text.retry.text(lang), icon: false) {
                        read = nil
                        attempt += 1
                    }
                    .padding(.top, CheinSpace.rowHeight * 2)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(L03Ambient())
        .navigationTitle(L03Text.spot.text(lang))
        .l03LargeNav()
        .l03Back(isRoot: isRoot)
        .safeAreaInset(edge: .bottom) {
            if let place = loadedPlace, place.located {
                L03R4Dock {
                    CheinButton(L03Text.navigate.text(lang)) { directions(place) }
                }
            }
        }
        .task(id: attempt) { await load() }
        .cheinHaptic(.selection, trigger: saveTaps)
    }

    private func load() async {
        guard let poiParam else { return }
        let result = await data.place(id: poiParam)
        guard !Task.isCancelled else { return }
        if case .loaded(let place) = result { saved = place.favourited }
        read = result
    }

    private func back() {
        if isRoot { chrome.go(CheinLink.to("roam-map")) } else { chrome.pop() }
    }

    private func page(_ place: L03LivePlaceDetail) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header(place)
                    .padding(.top, CheinSpace.titleToContent)
                actions(place)
                    .padding(.top, 22)
                if let title = place.challengeTitle {
                    challengeCard(title, place: place)
                        .padding(.top, 14)
                }
                if let text = place.description {
                    L03R4Section(title: L03Text.placeDetails.text(lang))
                    Text(text)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .padding(.horizontal, CheinSpace.side)
                }
                if place.merchantName != nil || place.address != nil {
                    L03R4Header(text: L03POICopy.shop.text(lang))
                    L03R4Group {
                        if let merchant = place.merchantName {
                            L03R4Row(title: L03POILiveCopy.merchant.text(lang), value: merchant, chevron: false)
                                .accessibilityElement(children: .combine)
                        }
                        if let address = place.address {
                            if place.located {
                                Button { directions(place) } label: {
                                    L03R4Row(title: L03Text.address.text(lang), value: address, divider: place.merchantName != nil)
                                }
                                .buttonStyle(L03R4RowStyle())
                            } else {
                                L03R4Row(title: L03Text.address.text(lang), value: address, chevron: false, divider: place.merchantName != nil)
                                    .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    /// `.r4-poihd` without the hero: name, kind line, the place seal (on once stamped).
    private func header(_ place: L03LivePlaceDetail) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(place.name)
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .accessibilityAddTraits(.isHeader)
                Text(kindLine(place))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L03R4Seal(glyph: String(place.name.prefix(1)), size: 56, state: place.completed ? .on : .todo)
                .overlay {
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel((place.completed ? L03POICopy.stamped : L03POICopy.stampHint).text(lang))
                }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func kindLine(_ place: L03LivePlaceDetail) -> String {
        var parts: [String] = Array(place.tags.prefix(2))
        parts.append(L03POILiveCopy.cityNode.text(lang))
        if let rating = place.rating { parts.append("★ " + rating) }
        return parts.joined(separator: " · ")
    }

    /// `.r4-acts`: only the tiles with a live action (收藏 when the write is available, 导航 when the node has a point).
    @ViewBuilder private func actions(_ place: L03LivePlaceDetail) -> some View {
        let canSave = favourite != nil
        if canSave || place.located {
            HStack(spacing: L03Measure.tight) {
                if canSave {
                    tile(saved ? L03Text.saved.text(lang) : L03Text.save.text(lang), symbol: saved ? "heart.fill" : "heart") {
                        toggleSave(place)
                    }
                    .disabled(saving)
                    .accessibilityValue(saved ? L03Text.saved.text(lang) : "")
                }
                if place.located {
                    tile(L03Text.navigate.text(lang), symbol: "mappin") { directions(place) }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func tile(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.accent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.chein(.footnote, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, L03Measure.tight)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L03L03MapPressStyle())
    }

    /// `.r4-chal` as a status card: the node's challenge and where the player stands. The challenge itself is not
    /// started here yet (no live flow in this page), so the card is not a button.
    private func challengeCard(_ title: String, place: L03LivePlaceDetail) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            L03R4Kick(text: L03POICopy.challengeKick.text(lang))
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l03Fit()
            Group {
                if place.completed && !place.pendingRedeem {
                    L03R4Dot(word: L03POILiveCopy.done.text(lang), tone: CheinColor.success)
                } else if place.pendingRedeem {
                    L03R4Dot(word: L03POILiveCopy.redeem.text(lang), tone: CheinColor.warning)
                } else {
                    L03R4Dot(word: L03POICopy.notDone.text(lang), tone: CheinColor.accent)
                }
            }
            .padding(.top, L03Measure.tight)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(22))
        .accessibilityElement(children: .combine)
        .padding(.horizontal, CheinSpace.side)
    }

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

    /// 导航: Apple Maps, walking, to the node's point (the same hand-over as the place card's 路线).
    private func directions(_ place: L03LivePlaceDetail) {
        #if canImport(MapKit)
        guard let latitude = place.latitude, let longitude = place.longitude else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
        item.name = place.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
        #endif
    }
}

enum L03POILiveCopy {
    static let cityNode = CheinCopy(zh: "城市据点", en: "City spot")
    static let merchant = CheinCopy(zh: "商家", en: "Merchant")
    static let done = CheinCopy(zh: "已完成", en: "Done")
    static let redeem = CheinCopy(zh: "已完成 · 待核销", en: "Done · to redeem")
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
