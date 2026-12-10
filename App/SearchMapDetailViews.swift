import SwiftUI

/// Place a player opens from map search. Live page: `scene-roam-poi-detail` (searchmap marker → `roam-poi-detail`).
@MainActor struct SearchMapCityDetailView<Destination: View>: View {
    let id: Int
    let reader: any SearchMapReading
    var origin: RoamCoordinate? = nil
    let destination: (SearchMapDestination) -> Destination
    @State private var detail: SearchMapCityNode?
    @State private var shop: RoamMerchantDetail?
    @State private var shopLoading = false
    @State private var shopFailed = false
    @State private var shopToken = 0
    @State private var originatingReadKey: String
    @State private var fault: CityFault?
    @State private var readOwner = ManualMapReadTaskOwner()
    @State private var loading = false
    @State private var gate = SearchMapQueryGate()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    private var readKey: String { "\(id):\(reader.scope):\(reader.manualAreaRevision)" }
    init(id: Int, reader: any SearchMapReading, origin: RoamCoordinate? = nil,
         destination: @escaping (SearchMapDestination) -> Destination) {
        self.id = id; self.reader = reader; self.origin = origin; self.destination = destination
        _originatingReadKey = State(initialValue: "\(id):\(reader.scope):\(reader.manualAreaRevision)")
    }
    var body: some View {
        Group {
            if originatingReadKey != readKey { SearchMapIssue(key: "searchMap.notConfigured") }
            else if loading {
                CYSkeleton(variant: .detail, label: "roam.place.loading")
                    .padding(.horizontal, CYSpacing.md)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("searchMap.loading")
            }
            else if let fault { faultView(fault) }
            else if let detail { place(detail) }
            else { Color.clear }
        }
        .navigationTitle(Text(verbatim: detail?.name ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: readKey) {
            guard !Task.isCancelled else { return }
            readOwner.activate(); await load()
        }
        .onAppear { readOwner.activate() }
        .onDisappear { readOwner.deactivate(); gate.invalidate(); loading = false; shopToken += 1 }
        .cyDomainScreen(.player)
    }
    @ViewBuilder private func faultView(_ fault: CityFault) -> some View {
        switch fault {
        case .signIn:
            SearchMapIssue(key: "searchMap.unauthorized") { startLoad() }
        case .unavailable:
            RoamPOIUnavailableView { dismiss() }
        case .missing:
            RoamPOIMissingView { dismiss() }
        case .failed:
            CYErrorState("roam.place.openFailed", retryTitle: "searchMap.retry") { startLoad() }
        }
    }
    private func place(_ detail: SearchMapCityNode) -> some View {
        List {
            Section {
                if detail.merchantID == nil || detail.merchantID == 0 {
                    G8JS.text("g8js.poi.role").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                }
                if detail.status == 0 {
                    G8JS.text("g8js.poi.offline").cyText(.body).foregroundStyle(CYColor.textSecondary)
                }
                Text("roamSub.w208.poi.badge").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                Text(verbatim: detail.templateTitle?.isEmpty == false ? detail.templateTitle! : detail.name)
                    .cyText(.cardTitle)
                if let method = detail.validationMethod {
                    Text(LocalizedStringKey((0...7).contains(method) ? "roamSub.w208.poi.method.\(method)" : "roamSub.w208.poi.method.unknown"))
                        .cyText(.body)
                }
                Label {
                    Text(LocalizedStringKey(detail.favorited ? "roamSub.w208.poi.favorited" : "i18nR3.favorite"))
                } icon: {
                    Image(systemName: detail.favorited ? "heart.fill" : "heart")
                }
                .cyText(.body).foregroundStyle(CYColor.textSecondary)
                if detail.coordinate == nil {
                    Label("roamSub.w208.poi.noNavigation", systemImage: "location.slash")
                        .cyText(.body).foregroundStyle(CYColor.textSecondary)
                }
                if let tags = detail.tags, !tags.isEmpty {
                    Text(verbatim: tags).foregroundStyle(CYColor.textSecondary)
                }
                if let merchantID = detail.merchantID, merchantID > 0 {
                    NavigationLink { destination(.merchant(merchantID)) } label: {
                        Label {
                            if let name = detail.merchantName, !name.isEmpty { Text(verbatim: name) }
                            else { Text("searchMap.kind.merchant") }
                        } icon: { Image(systemName: "storefront") }
                    }
                    .accessibilityIdentifier("searchMap.node.merchant")
                }
            }
            Section {
                if let description = detail.description, !description.isEmpty {
                    Text(verbatim: description).textSelection(.enabled)
                }
            } header: {
                Text("searchMap.nodeDetail")
            }
            if let image = detail.imageURL, !image.isEmpty {
                Section {
                    NativeMediaGalleryEntry(sources: [image], titleKey: "media.destination.poiGallery")
                } header: {
                    Text(verbatim: ChannelCopy.text("地点相册", "Place photos", locale: locale))
                }
            }
            if shopLoading {
                CYSkeleton(variant: .row, label: "roam.merchant.loading")
                    .accessibilityIdentifier("searchMap.merchant.loading")
            }
            if shopFailed, let merchantID = detail.merchantID, merchantID > 0 {
                Section {
                    CYErrorState("roam.merchantFailed", retryTitle: "searchMap.retry") {
                        shopToken += 1
                        let token = shopToken
                        Task { await loadShop(merchantID, token: token) }
                    }
                }
            }
            if let shop {
                SearchMapShopFacts(merchant: shop.merchant)
                if let featured = shop.featured {
                    Section {
                        Text(verbatim: featured.name)
                    } header: {
                        Text("roam.featured")
                    }
                }
            }
            if let origin, let coordinate = detail.coordinate {
                NavigationLink {
                    SearchRoutePreviewView(origin: origin, destination: coordinate, name: detail.name, scope: reader.scope, navigationReference: try? WalkingTargetReference(kind: .cityNode, id: detail.id), offline: reader.isOfflineExample)
                } label: {
                    Label("searchMap.routePreview", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                }
                .accessibilityIdentifier("searchMap.openRoute")
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("searchMap.city.detail")
    }
    private func startLoad() {
        readOwner.start { await performLoad() }
    }
    private func load() async {
        await readOwner.run { await performLoad() }
    }
    private func performLoad() async {
        guard originatingReadKey == readKey else { detail = nil; loading = false; return }
        let ticket = gate.begin(scope: reader.scope), areaRevision = reader.manualAreaRevision
        loading = true; detail = nil; fault = nil; shop = nil; shopFailed = false; shopLoading = false; shopToken += 1
        defer { if gate.accepts(ticket, scope: reader.scope) && reader.manualAreaRevision == areaRevision { loading = false } }
        do {
            let value = try await reader.cityNode(id: id)
            guard gate.accepts(ticket, scope: reader.scope) && reader.manualAreaRevision == areaRevision else { return }
            detail = value
            if let merchantID = value.merchantID, merchantID > 0 {
                shopToken += 1
                let token = shopToken
                Task { await loadShop(merchantID, token: token) }
            }
        } catch {
            guard gate.accepts(ticket, scope: reader.scope) && reader.manualAreaRevision == areaRevision else { return }
            fault = CityFault(error)
        }
    }
    private func loadShop(_ merchantID: Int, token: Int) async {
        guard token == shopToken else { return }
        shopLoading = true; shop = nil; shopFailed = false
        defer { if token == shopToken { shopLoading = false } }
        do {
            let value = try await reader.merchant(id: merchantID)
            guard token == shopToken else { return }
            shop = value
        } catch {
            guard token == shopToken else { return }
            shopFailed = true
        }
    }
}

private enum CityFault {
    case signIn, unavailable, missing, failed
    init(_ error: Error) {
        switch error as? APIError {
        case .unauthorized: self = .signIn
        case .httpStatus(404), .businessCode(404), .invalidRequest: self = .missing
        case .httpStatus(410), .businessCode(410): self = .unavailable
        default: self = .failed
        }
    }
}

/// Merchant block on the place page and the merchant row a search result opens.
/// Live copy: `scene-roam-poi-detail` 基本信息 / 品牌故事 / 招牌主推, and 商家信息无法打开.
@MainActor struct SearchMapMerchantDetailView: View {
    let id: Int
    let reader: any SearchMapReading
    @State private var detail: RoamMerchantDetail?
    @State private var issue: String?
    @State private var loading = false
    @State private var gate = SearchMapQueryGate()
    var body: some View {
        Group {
            if loading {
                CYSkeleton(variant: .detail, label: "roam.merchant.loading")
                    .padding(.horizontal, CYSpacing.md)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .accessibilityIdentifier("searchMap.loading")
            }
            else if issue == "searchMap.unauthorized" {
                SearchMapIssue(key: "searchMap.unauthorized") { Task { await load() } }
            }
            else if issue != nil {
                CYErrorState("roam.merchantFailed", retryTitle: "searchMap.retry") { Task { await load() } }
            }
            else if let detail {
                List {
                    SearchMapShopFacts(merchant: detail.merchant)
                    if let featured = detail.featured {
                        Section {
                            Text(verbatim: featured.name)
                        } header: {
                            Text("roam.featured")
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .accessibilityIdentifier("searchMap.merchant.detail")
            } else { Color.clear }
        }
        .navigationTitle(Text(verbatim: detail?.merchant.name ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .task(id: reader.scope) { await load() }
        .onDisappear { gate.invalidate(); loading = false }
        .cyDomainScreen(.player)
    }
    private func load() async {
        let ticket = gate.begin(scope: reader.scope)
        loading = true; detail = nil; issue = nil
        defer { if gate.accepts(ticket, scope: reader.scope) { loading = false } }
        do {
            let value = try await reader.merchant(id: id)
            guard gate.accepts(ticket, scope: reader.scope) else { return }
            detail = value
        } catch {
            guard gate.accepts(ticket, scope: reader.scope) else { return }
            issue = (error as? APIError) == .unauthorized ? "searchMap.unauthorized" : "roam.merchantFailed"
        }
    }
}

/// `scene-roam-poi-detail` merchant blocks: 品牌故事, 店铺相册, 基本信息.
private struct SearchMapShopFacts: View {
    let merchant: RoamPublicMerchant
    @Environment(\.locale) private var locale
    var body: some View {
        if let role = merchant.cityRole, !role.isEmpty {
            Section {
                Text(verbatim: role).cyText(.body).foregroundStyle(CYColor.textSecondary)
                if !merchant.tags.isEmpty {
                    Text(verbatim: merchant.tags.joined(separator: " · ")).foregroundStyle(CYColor.textSecondary)
                }
            }
        } else if !merchant.tags.isEmpty {
            Section {
                Text(verbatim: merchant.tags.joined(separator: " · ")).foregroundStyle(CYColor.textSecondary)
            }
        }
        if !merchant.gallery.isEmpty {
            Section {
                NativeMediaGalleryEntry(sources: merchant.gallery, titleKey: "media.destination.poiGallery")
            } header: {
                Text(verbatim: ChannelCopy.text("店铺相册", "Shop photos", locale: locale))
            }
        }
        if merchant.storyTitle != nil || merchant.description != nil {
            Section {
                if let text = merchant.description, !text.isEmpty {
                    Text(verbatim: text).textSelection(.enabled)
                }
            } header: {
                if let title = merchant.storyTitle, !title.isEmpty {
                    Text(verbatim: title)
                } else {
                    G8JS.text("g8js.poi.brandStory")
                }
            }
        }
        Section {
            if let name = merchant.name, !name.isEmpty {
                LabeledContent { Text(verbatim: name) } label: { G8JS.text("g8js.poi.merchantName") }
            }
            if !merchant.categories.isEmpty {
                LabeledContent("discovery.category", value: merchant.categories.joined(separator: " · "))
            }
            LabeledContent("roamSub.w208.poi.chargeLabel") {
                Text(LocalizedStringKey(RoamPOINodePresentation.chargeKey(merchant.chargeType)))
            }
            LabeledContent("merchant.operations.businessStatus") {
                Text(LocalizedStringKey(statusKey(merchant.businessState)))
            }
            if let address = merchant.address, !address.isEmpty {
                LabeledContent("merchant.operations.mapPointAddress", value: address)
            }
        } header: {
            G8JS.text("g8js.poi.basicInfo")
        }
    }
    private func statusKey(_ state: RoamMerchantBusinessState) -> String {
        switch state {
        case .open: "roam.open"
        case .closed: "roam.closed"
        case .unknown: "roam.merchantBusinessUnknown"
        }
    }
}
