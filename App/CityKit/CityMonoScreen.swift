import SwiftUI
import MapKit
#if canImport(UIKit)
import UIKit
#endif
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// 城市大富翁: the City Monopoly game screen, ported from the owner-approved prototype (v26, mono4…mono17).
// Neutral black map; colour means store type only; gold is money only; you are white; ownership is said in words.
// No territory ink or rings on the ground (mono17). Title top-left, settings top-right, one round camera button at
// the bottom. App only. No fog layer: this screen never shows or touches the Mist game.

// MARK: - Zoom tiers and pins (pure, unit-tested)

/// far = photo dots (same-type clusters with a count), mid = awning pins, near = pins with a type sticker.
enum CityMonoZoom: Equatable {
    case far, mid, near
    /// From the MapKit camera distance in metres. Thresholds are a judgement call (the prototype used its own zoom).
    static func of(distance: Double) -> CityMonoZoom { distance > 4_000 ? .far : distance > 1_500 ? .mid : .near }
}

struct CityMonoPinItem: Identifiable, Equatable {
    let shop: CityMonoShop
    /// Shops this dot stands for (1 = itself).
    let count: Int
    var id: String { shop.id }
    var coordinate: CLLocationCoordinate2D { shop.coordinate }
    static func == (a: CityMonoPinItem, b: CityMonoPinItem) -> Bool { a.shop == b.shop && a.count == b.count }
}

enum CityMonoPins {
    /// mono11 `clusterFrame`: zoomed out, same-type shops within 30 pt merge into one dot with a count; yours always
    /// stay visible. Nearer tiers show every shop.
    static func items(_ shops: [CityMonoShop], zoom: CityMonoZoom, longitudeSpan: Double, widthPoints: Double, radiusPoints: Double = 30) -> [CityMonoPinItem] {
        guard zoom == .far, longitudeSpan > 0, widthPoints > 0 else { return shops.map { CityMonoPinItem(shop: $0, count: 1) } }
        let degrees = radiusPoints * longitudeSpan / widthPoints
        var out: [CityMonoPinItem] = shops.filter { $0.owner == .me }.map { CityMonoPinItem(shop: $0, count: 1) }
        var taken = Set<String>()
        let others = shops.filter { $0.owner != .me }.sorted { $0.id < $1.id }
        for lead in others where !taken.contains(lead.id) {
            taken.insert(lead.id)
            let scale = max(0.2, cos(lead.coordinate.latitude * .pi / 180))
            let group = others.filter { other in
                !taken.contains(other.id) && other.type == lead.type && other.isChance == lead.isChance
                    && hypot((other.coordinate.longitude - lead.coordinate.longitude) * scale, other.coordinate.latitude - lead.coordinate.latitude) < degrees
            }
            group.forEach { taken.insert($0.id) }
            out.append(CityMonoPinItem(shop: lead, count: group.count + 1))
        }
        return out
    }
}

/// mono8 `pcPos`: the card stands above its pin, clamped to the screen; the tail shows while the card is unclamped.
enum CityMonoCardLayout {
    struct Frame: Equatable { let left: CGFloat; let top: CGFloat; let tailX: CGFloat; let tail: Bool }
    static func place(pin: CGPoint, card: CGSize, in size: CGSize, topLimit: CGFloat, bottomLimit: CGFloat, pinHeight: CGFloat) -> Frame {
        let left = max(12, min(size.width - card.width - 12, pin.x - card.width / 2))
        let natural = pin.y - pinHeight - card.height - 14
        let tail = natural > topLimit && natural < size.height - bottomLimit - card.height
        let top = max(topLimit, min(size.height - bottomLimit - card.height, natural))
        let tailX = max(28, min(card.width - 28, pin.x - left))
        return Frame(left: left, top: top, tailX: tailX, tail: tail)
    }
}

// MARK: - Pins

struct CityMonoPin: View {
    let item: CityMonoPinItem
    let zoom: CityMonoZoom
    let selected: Bool
    let deedFile: String?
    let label: String
    let action: () -> Void
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale

    private var shop: CityMonoShop { item.shop }

    var body: some View {
        Button(action: action) {
            Group {
                switch zoom {
                case .far: dot
                case .mid: awning(sticker: false)
                case .near: awning(sticker: true)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .scaleEffect(selected && !reduceMotion ? CYMotion.Scale.pinSelected : 1, anchor: .bottom)
        .cyMotion(.snappy, value: selected)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    /// Far: a photo dot ringed in the type colour, a count when it stands for several.
    private var dot: some View {
        CityMonoPhoto(shop: shop, deedFile: deedFile)
            .frame(width: 18, height: 18)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(shop.tint, lineWidth: 2.5))
            .overlay(Circle().strokeBorder(shop.owner == .me ? CYCityPalette.monoText : Color.clear, lineWidth: 1).padding(-3))
            .overlay(alignment: .topTrailing) {
                if item.count > 1 {
                    Text(verbatim: "\(item.count)").cyText(.micro, weight: .heavy, monospacedDigit: true).foregroundStyle(shop.ink)
                        .padding(.horizontal, 4).frame(minWidth: 16, minHeight: 16)
                        .background(shop.tint, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.black, lineWidth: 1.5))
                        .offset(x: 10, y: -10)
                }
            }
    }

    /// Mid: an awning pin in the type colour. Near: the same with a type sticker and the name.
    private func awning(sticker: Bool) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(shop.tint).frame(width: 34, height: 32)
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { index in
                        UnevenRoundedRectangle(bottomLeadingRadius: 4, bottomTrailingRadius: 4, style: .continuous)
                            .fill(index.isMultiple(of: 2) ? Color.white.opacity(0.9) : shop.tint)
                            .frame(width: 8.5, height: 8)
                    }
                }
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .continuous))
                Image(systemName: shop.type.symbol).font(.caption.weight(.bold)).foregroundStyle(shop.ink).padding(.top, 11).accessibilityHidden(true)
            }
            .overlay(alignment: .topTrailing) { ownerBadge.offset(x: 8, y: -8) }
            .overlay(alignment: .topLeading) {
                if sticker {
                    Image(systemName: shop.type.symbol).font(.caption.weight(.bold)).foregroundStyle(shop.tint)
                        .frame(width: 22, height: 22).background(CYCityPalette.monoText, in: Circle())
                        .rotationEffect(.degrees(-12)).offset(x: -12, y: -10).accessibilityHidden(true)
                }
            }
            CityMonoTail().fill(shop.tint).frame(width: 10, height: 7)
            if sticker {
                Text(verbatim: shop.place.title ?? "").cyText(.micro, weight: .semibold).foregroundStyle(CYCityPalette.monoText)
                    .lineLimit(1).frame(maxWidth: 96).padding(.horizontal, 4)
                    .background(Color.black.opacity(0.6), in: Capsule())
                    .padding(.top, 2)
            }
        }
    }

    /// Ownership on the pin badge: you are white, other owners neutral grey, nobody = no badge.
    @ViewBuilder private var ownerBadge: some View {
        switch shop.owner {
        case .me:
            Text(verbatim: CityCopy(locale: locale)("我", "Me")).cyText(.micro, weight: .heavy).foregroundStyle(Color.black)
                .frame(width: 18, height: 18).background(CYCityPalette.monoText, in: Circle())
                .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.5))
        case .player(let name):
            Text(verbatim: String(name.prefix(1))).cyText(.micro, weight: .heavy).foregroundStyle(CYDS.Tone.onMedia)
                .frame(width: 18, height: 18).background(CYCityPalette.monoOther, in: Circle())
                .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.5))
        case .none:
            EmptyView()
        }
    }
}

/// You: a white dot; hidden status adds a dashed ring (mono14).
struct CityMonoMeDot: View {
    let hidden: Bool
    var body: some View {
        ZStack {
            Circle().fill(CYCityPalette.monoText.opacity(0.22)).frame(width: 30, height: 30)
            Circle().fill(CYCityPalette.monoText).frame(width: 14, height: 14).overlay(Circle().strokeBorder(Color.black, lineWidth: 2))
            if hidden {
                Circle().strokeBorder(CYCityPalette.monoText.opacity(0.75), style: StrokeStyle(lineWidth: 1.6, dash: [4, 4])).frame(width: 34, height: 34)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Liquid Glass on floating controls only

extension View {
    /// iOS 26 Liquid Glass (through `cyGlass`) on floating controls; opaque graphite before iOS 26 (plan §5.2).
    @ViewBuilder func cityMonoGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.cyGlass(in: shape)
        } else {
            self.background(CYCityPalette.monoPopMid, in: shape)
        }
    }
}

struct CityMonoCameraTarget: Identifiable { let id: String }

// MARK: - Screen

struct CityMonoScreen: View {
    @ObservedObject var store: CityBoardStore
    let captureFix: (@MainActor () async throws -> RoamDeviceFix)?
    let photoUploader: CityClaimPhotoUploading?
    let onClose: () -> Void

    @StateObject private var game: CityMonoGame
    @ObservedObject private var feed: CityMonoIslandFeed

    @State private var position: MapCameraPosition = .automatic
    @State private var lastCamera: MapCamera?
    @State private var zoom: CityMonoZoom = .mid
    @State private var span: Double = 0
    @State private var mapWidth: Double = 393
    @State private var revision = 0
    @State private var cardID: String?
    @State private var flipped = false
    @State private var cardHeight: CGFloat = 380
    @State private var modal: CityMonoModal?
    @State private var sheet: CityMonoSheet?
    @State private var menuOpen = false
    @State private var cameraTarget: CityMonoCameraTarget?
    @State private var moment: CityMomentRoute?
    @State private var inviteID: String?
    @State private var routeLine: [CLLocationCoordinate2D] = []
    @State private var dived = false
    /// Sends routes, steps, tips and alerts to the Dynamic Island while this screen is up.
    @State private var islandBridge: CityMonoIslandBridge?
    /// The screen's real safe-area insets (the map ignores the safe area, so its overlay reads zero).
    @State private var screenInsets = EdgeInsets()
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale

    init(store: CityBoardStore, captureFix: (@MainActor () async throws -> RoamDeviceFix)?, photoUploader: CityClaimPhotoUploading?,
         onClose: @escaping () -> Void) {
        self._store = ObservedObject(wrappedValue: store)
        self.captureFix = captureFix
        self.photoUploader = photoUploader
        self.onClose = onClose
        self._game = StateObject(wrappedValue: CityMonoGame(store: store))
        self._feed = ObservedObject(wrappedValue: CityMonoIslandFeed.shared)
    }

    private var copy: CityCopy { CityCopy(locale: locale) }
    /// The game modal is a tier-1 floating dialog (std-refs §7): `.cyFloatingDialog` blurs and dims the map.
    private var modalShown: Binding<Bool> {
        Binding(get: { modal != nil }, set: { if !$0 { modal = nil } })
    }
    private var cameraShown: Binding<Bool> {
        Binding(get: { cameraTarget != nil }, set: { if !$0 { cameraTarget = nil } })
    }

    var body: some View {
        ZStack {
            mapLayer
            // Top scrim (mono12): pins and street names stay out from under the clock and title.
            LinearGradient(stops: [.init(color: Color.black.opacity(0.97), location: 0), .init(color: Color.black.opacity(0.72), location: 0.5),
                                   .init(color: Color.black.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 170).frame(maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea().allowsHitTesting(false)
            chrome
                .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { screenInsets = $0 }
            if menuOpen {
                // The Today menu is an anchored menu (tier 4): no scrim, a tap anywhere else closes it.
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .onTapGesture { dismissPopups() }
                    .accessibilityHidden(true)
            }
            if menuOpen {
                CityMonoTodayMenu(game: game) { item in pickMenu(item) }
                    .padding(.top, 104).padding(.horizontal, 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .transition(.cyModal(reduceMotion: reduceMotion))
            }
            if let reveal = game.deedReveal, let shop = game.shop(id: reveal.shopID), let deed = game.local.deeds[shop.id] {
                VStack(spacing: 12) {
                    CityMonoDeedView(shop: shop, deed: deed, area: game.area(shop), big: true).frame(width: 260)
                    Text(verbatim: copy("已收进地契册 · \(reveal.total) 张", "Added to your deeds · \(reveal.total)")).cyText(.label, weight: .semibold)
                        .foregroundStyle(CYCityPalette.monoText).padding(.horizontal, 14).frame(minHeight: 32).background(CYCityPalette.monoPopMid, in: Capsule())
                }
                .id(reveal.id)
                .transition(.cyModal(reduceMotion: reduceMotion))
                .allowsHitTesting(false)
                .accessibilityElement(children: .combine)
            }
        }
        .cyFloatingDialog(isPresented: modalShown) {
            if let modal {
                CityMonoModalView(modal: modal) { closeModal() }
            }
        }
        .cyMotion(.celebrate, value: game.deedReveal?.id)
        .sheet(item: $sheet) { route in sheetView(route) }
        .cyFullScreenGlassCover(isPresented: cameraShown) {
            if let target = cameraTarget {
                CityCameraCapture(onCapture: { image in
                    cameraTarget = nil
                    if let shop = game.shop(id: target.id) { finishCheckIn(shop, photo: image) }
                }, onCancel: { cameraTarget = nil })
                .ignoresSafeArea()
            }
        }
        .background {
            Color.clear.cyFullScreenCover(item: $moment) { next in
                CityMomentHost(route: next, store: store, onDone: { moment = nil }, onMine: { moment = nil; sheet = .places })
            }
        }
        .task { await run() }
        .onDisappear { islandBridge?.detach(); islandBridge = nil }
        .onChange(of: store.lost) { _, lost in lost.forEach { game.recordLapse($0) } }
        .onChange(of: game.coach) { _, coach in
            if let coach, coach.step == 1, cardID == nil, sheet == nil, modal == nil { open(coach.shopID) }
        }
        .cyHaptic(.impactLight, trigger: game.hapticTick)
        .cyDarkOnlyScreen()
        .background(Color.black.ignoresSafeArea())
        .accessibilityIdentifier("city.mono.screen")
    }

    // MARK: Map

    private var mapLayer: some View {
        MapReader { proxy in
            Map(position: $position, interactionModes: .all) {
                if let me = game.me {
                    Annotation("", coordinate: CLLocationCoordinate2D(latitude: me.latitude, longitude: me.longitude), anchor: .center) {
                        CityMonoMeDot(hidden: !game.local.showStatus)
                    }
                    .annotationTitles(.hidden)
                }
                if routeLine.count > 1 {
                    MapPolyline(coordinates: routeLine)
                        .stroke(CYCityPalette.monoText.opacity(0.55), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [1, 8]))
                }
                ForEach(pins) { item in
                    Annotation("", coordinate: item.coordinate, anchor: zoom == .far ? .center : .bottom) {
                        CityMonoPin(item: item, zoom: zoom, selected: cardID == item.shop.id, deedFile: game.local.deeds[item.shop.id]?.file,
                                    label: pinLabel(item)) { tapPin(item) }
                    }
                    .annotationTitles(.hidden)
                }
            }
            .mapStyle(.standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
            .onMapCameraChange(frequency: .continuous) { context in
                revision &+= 1
                let next = CityMonoZoom.of(distance: context.camera.distance)
                if next != zoom { zoom = next }
            }
            .onMapCameraChange(frequency: .onEnd) { context in
                lastCamera = context.camera
                span = context.region.span.longitudeDelta
            }
            .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { mapWidth = $0 }
            .onTapGesture { if cardID != nil { closeCard() } }
            .overlay { GeometryReader { geometry in cardOverlay(proxy: proxy, size: geometry.size, safe: geometry.safeAreaInsets) } }
            .ignoresSafeArea()
            .accessibilityIdentifier("city.mono.map")
        }
    }

    private var pins: [CityMonoPinItem] { CityMonoPins.items(game.shops, zoom: zoom, longitudeSpan: span, widthPoints: mapWidth) }

    @ViewBuilder private func cardOverlay(proxy: MapProxy, size: CGSize, safe: EdgeInsets) -> some View {
        let _ = revision
        if let id = cardID, let shop = game.shop(id: id), let point = proxy.convert(shop.coordinate, to: .local) {
            let frame = CityMonoCardLayout.place(pin: point, card: CGSize(width: CityMonoCard.width, height: cardHeight), in: size,
                                                 topLimit: max(safe.top, screenInsets.top) + 96, bottomLimit: max(safe.bottom, screenInsets.bottom) + Self.bottomBarClearance, pinHeight: zoom == .far ? 10 : 46)
            VStack(spacing: 0) {
                CityMonoCard(shop: shop, game: game, flipped: $flipped) { action in cardAction(action, shop) }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
                CityMonoTail().fill(CYCityPalette.monoPopBottom).frame(width: 22, height: 12)
                    .offset(x: frame.tailX - CityMonoCard.width / 2)
                    .opacity(frame.tail ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(width: CityMonoCard.width)
            .position(x: frame.left + CityMonoCard.width / 2, y: frame.top + (cardHeight + 12) / 2)
            .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.scale(scale: 0.3, anchor: .bottom).combined(with: .opacity))
            .id(id)
        }
    }

    // MARK: Chrome: HUD, settings, rail, camera, fallbacks

    private var chrome: some View {
        VStack(spacing: 0) {
            hud
            fallbacks.padding(.top, 8)
            Spacer(minLength: 0)
            if let inviteID, let shop = game.shop(id: inviteID) {
                CityMonoInviteCard(shop: shop, game: game, onFriends: { sheet = .friends },
                                   onEnd: { CYMotion.animate(.exit, reduceMotion: reduceMotion) { self.inviteID = nil } })
                    .padding(.horizontal, 16).padding(.bottom, 8)
                    .transition(.cyEnter(reduceMotion: reduceMotion))
            }
            if let toast = game.toast {
                Text(verbatim: toast.text).cyText(.label).foregroundStyle(CYCityPalette.monoText).multilineTextAlignment(.center)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(CYCityPalette.monoPopMid, in: Capsule())
                    .padding(.horizontal, 24).padding(.bottom, 8)
                    .id(toast.id)
                    .transition(.cyEnter(reduceMotion: reduceMotion))
                    .accessibilityAddTraits(.updatesFrequently)
            }
            bottomBar
        }
        .cyMotion(.smooth, value: game.toast?.id)
        .cyMotion(.smooth, value: inviteID)
    }

    private var hud: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                glassCircle("xmark", copy("关闭城市大富翁", "Close City Monopoly"), action: onClose)
                Text(verbatim: copy("城市大富翁", "City Monopoly")).cyText(.pageTitle).foregroundStyle(CYCityPalette.monoText)
                    .lineLimit(1).minimumScaleFactor(0.8).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                todayButton
                glassCircle("gearshape", game.local.showStatus ? copy("设置", "Settings") : copy("设置，已隐身", "Settings, hidden")) { sheet = .settings }
                    .overlay(alignment: .bottomTrailing) {
                        if !game.local.showStatus {
                            Image(systemName: "eye.slash.fill").font(.caption.weight(.bold)).foregroundStyle(Color.black)
                                .frame(width: 18, height: 18).background(CYCityPalette.monoText, in: Circle()).offset(x: 2, y: 2)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityIdentifier("city.mono.settings")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip(label: copy("城币", "Coins"), action: { sheet = .ledger }) {
                        Image(systemName: "dollarsign.circle.fill").foregroundStyle(CYCityPalette.monoGold).accessibilityHidden(true)
                        Text(verbatim: store.points?.balance.map { "\($0)" } ?? "—").cyText(.numericBody).foregroundStyle(CYCityPalette.monoGold)
                        if let pending = store.points?.pending, pending > 0 {
                            Text(verbatim: "+\(pending)").cyText(.caption, monospacedDigit: true).foregroundStyle(CYCityPalette.monoGold.opacity(0.8))
                        }
                    }
                    chip(label: copy("我的地盘", "My places"), action: { sheet = .places }) {
                        Image(systemName: "house.fill").foregroundStyle(CYCityPalette.monoText).accessibilityHidden(true)
                        Text(verbatim: "\(game.mine.count)/\(CityMonoRules.shopCap)").cyText(.numericBody).foregroundStyle(CYCityPalette.monoText)
                        if game.mine.contains(where: \.weathered) { Circle().fill(CYCityPalette.monoNegative).frame(width: 7, height: 7).accessibilityHidden(true) }
                    }
                    chip(label: copy("声望", "Reputation"), action: { sheet = .goals }) {
                        Image(systemName: "star.fill").foregroundStyle(CYCityPalette.monoText).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: "Lv\(game.repLevel)").cyText(.numericBody).foregroundStyle(CYCityPalette.monoText)
                            CityMonoBar(progress: game.repNext().progress, height: 3).frame(width: 34)
                        }
                    }
                    .accessibilityValue(Text(verbatim: copy("离下一级还差 \(game.repNext().left) 声望", "\(game.repNext().left) to the next level")))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    /// Today's route, season goals and deeds: a progress ring beside settings, so the chip row keeps the prototype's three
    /// chips (coins, places, level).
    private var todayButton: some View {
        let total = game.todayList().count
        return Button(action: toggleMenu) {
            ZStack {
                Circle().stroke(CYCityPalette.monoSecondary, lineWidth: 3)
                Circle().trim(from: 0, to: Double(game.todaySeen) / Double(max(1, total)))
                    .stroke(CYCityPalette.monoText, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                Text(verbatim: "\(game.todaySeen)/\(total)").cyText(.micro, weight: .bold, monospacedDigit: true)
                    .foregroundStyle(CYCityPalette.monoText).minimumScaleFactor(0.7)
            }
            .frame(width: 30, height: 30)
            .frame(width: 44, height: 44).cityMonoGlass(in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: copy("今日路线、本季目标和地契册", "Today's route, season goals and deeds")))
        .accessibilityValue(Text(verbatim: "\(game.todaySeen)/\(total)"))
        .accessibilityIdentifier("city.mono.today")
    }

    private func chip<Content: View>(label: String, action: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        Button(action: action) {
            HStack(spacing: 6) { content() }
                .padding(.horizontal, 12).frame(minHeight: 40)
                .cityMonoGlass(in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(CYLiquidPressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: label))
    }

    private func glassCircle(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(CYCityPalette.monoText)
                .frame(width: 44, height: 44).cityMonoGlass(in: Circle()).contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: label))
    }

    /// Room the card leaves above the bottom bar: 8 pt bar padding + 78 pt camera + a 12 pt gap (prototype: the card floats
    /// clear of the camera).
    static let bottomBarClearance: CGFloat = 98

    private var bottomBar: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: cameraButton) {
                Image(systemName: "camera.fill").font(.title2.weight(.semibold)).foregroundStyle(Color.black)
                    .frame(width: 68, height: 68).background(CYCityPalette.monoText, in: Circle())
                    .padding(5).cityMonoGlass(in: Circle())
            }
            .buttonStyle(CYLiquidPressStyle())
            .accessibilityLabel(Text(verbatim: copy("拍照打卡", "Photo check-in")))
            .accessibilityIdentifier("city.mono.camera")
            .frame(maxWidth: .infinity)
            VStack(spacing: 8) {
                glassCircle("magnifyingglass", copy("搜索店名、街区或玩家", "Search shops, districts or players")) { sheet = .search }
                glassCircle("location", copy("回到我的位置", "Back to my location")) { Task { await locate(recenter: true, asks: true) } }
            }
            .padding(.trailing, 16)
            // While a card is open only the camera stays at the bottom (prototype); search and locate step aside.
            .opacity(cardID == nil ? 1 : 0)
            .allowsHitTesting(cardID == nil)
            .accessibilityHidden(cardID != nil)
            .cyMotion(.smooth, value: cardID == nil)
        }
        .padding(.bottom, 8)
    }

    /// While no Dynamic Island presenter is attached, alerts and hints show here (the island lane owns the real one).
    @ViewBuilder private var fallbacks: some View {
        if !feed.islandAttached {
            VStack(spacing: 8) {
                if let alert = feed.alert {
                    HStack(spacing: 12) {
                        Image(systemName: alert.symbol).font(.body.weight(.bold)).foregroundStyle(alertInk(alert.tintKey))
                            .frame(width: 36, height: 36).background(alertTint(alert.tintKey), in: Circle()).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: alert.title).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText).lineLimit(2)
                            Text(verbatim: alert.sub).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary).lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        if let amount = alert.amount {
                            Text(verbatim: amount).cyText(.numericBody).foregroundStyle(alert.tintKey == "gold" ? CYCityPalette.monoGold : CYCityPalette.monoText)
                        }
                    }
                    .padding(12)
                    .background(CityMonoGraphite(radius: 24))
                    .id(alert.id)
                    .transition(.cyEnter(distance: -12, reduceMotion: reduceMotion))
                    .onTapGesture { feed.dismissAlert() }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.updatesFrequently)
                }
                if let hint = feed.hint { hintCard(hint) }
            }
            .padding(.horizontal, 16)
            .cyMotion(.smooth, value: feed.alert?.id)
            .cyMotion(.smooth, value: feed.hint)
        }
    }

    private func hintCard(_ hint: CityMonoIslandFeed.Hint) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if let step = hint.step {
                Text(verbatim: step).cyText(.caption, weight: .bold, monospacedDigit: true).foregroundStyle(Color.black)
                    .padding(.horizontal, 8).frame(minHeight: 24).background(CYCityPalette.monoGold, in: Capsule())
            } else {
                Image(systemName: "lightbulb").font(.title3).foregroundStyle(CYCityPalette.monoGold).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: hint.title).cyText(.bodyMedium).foregroundStyle(CYCityPalette.monoText)
                Text(verbatim: hint.sub).cyText(.caption).foregroundStyle(CYCityPalette.monoTextSecondary)
                if hint.step != nil, let coach = game.coach {
                    HStack(spacing: 8) {
                        if coach.step == 0 {
                            smallPill(copy("带我过去", "Take me there"), primary: true) { if let shop = game.shop(id: coach.shopID) { startRoute(shop, walking: true) } }
                        }
                        if coach.step == 2 {
                            smallPill(copy("知道了", "Got it"), primary: true) { game.coachEnd(save: true) }
                        } else {
                            smallPill(copy("跳过", "Skip"), primary: false) { game.coachEnd(save: true) }
                        }
                    }
                    .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
            if hint.isTip {
                Button { feed.clearHint() } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(CYCityPalette.monoTextSecondary).frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: copy("关闭", "Close")))
            }
        }
        .padding(12)
        .background(CityMonoGraphite(radius: 24))
        .transition(.cyEnter(distance: -12, reduceMotion: reduceMotion))
        .accessibilityElement(children: .contain)
    }

    private func smallPill(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title).cyText(.label, weight: .semibold).foregroundStyle(primary ? Color.black : CYCityPalette.monoText)
                .padding(.horizontal, 14).frame(minHeight: 36)
                .background(primary ? CYCityPalette.monoText : CYCityPalette.monoSecondary, in: Capsule())
                .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func alertTint(_ key: String?) -> Color {
        guard let key else { return CYCityPalette.monoSecondary }
        return key == "gold" ? CYCityPalette.monoGold : CYCityPalette.monoType(key)
    }
    private func alertInk(_ key: String?) -> Color {
        guard let key else { return CYCityPalette.monoText }
        return key == "gold" ? Color.black : CYCityPalette.monoInk(key)
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ route: CityMonoSheet) -> some View {
        switch route {
        case .today:
            CityMonoTodaySheet(game: game) { go($0) }.cityMonoSheetChrome()
        case .goals:
            CityMonoGoalsSheet(game: game).cityMonoSheetChrome(detents: [.large])
        case .deeds:
            CityMonoDeedsSheet(game: game) { go($0) }.cityMonoSheetChrome(detents: [.large])
        case .places:
            CityMonoPlacesSheet(game: game, onGo: { go($0) }, onFriends: { sheet = .friends }).cityMonoSheetChrome(detents: [.large])
        case .friends:
            CityMonoFriendsSheet(game: game).cityMonoSheetChrome(detents: [.large])
        case .settings:
            CityMonoSettingsSheet(game: game, onIntro: { sheet = .intro }, onCoach: { sheet = nil; game.coachStart() }).cityMonoSheetChrome()
        case .search:
            CityMonoSearchSheet(game: game) { go($0) }.cityMonoSheetChrome(detents: [.large])
        case .intro:
            CityMonoIntroSheet { sheet = nil }.cityMonoSheetChrome(detents: [.large])
        case .ledger:
            CityMonoLedgerSheet(store: store).cityMonoFittedSheetChrome()
        case .dwell(let id):
            if let shop = game.shop(id: id) {
                CityMonoDwellSheet(shop: shop, game: game, onNext: { sheet = .server(.claim(id)) }, onCancel: { sheet = nil })
                    .cityMonoSheetChrome(detents: [.medium])
            }
        case .challenge(let id):
            if let shop = game.shop(id: id) {
                CityMonoChallengeSheet(shop: shop, game: game) { raise in
                    if raise { game.show(copy("加注已记下 · 服务器报价为准", "Raise noted · the server quote decides")) }
                    sheet = .server(.challenge(id))
                }
                .cityMonoSheetChrome(detents: [.large])
            }
        case .server(let route):
            CitySheetHost(route: route, store: store, captureFix: captureFix, photoUploader: photoUploader,
                          onRoute: { sheet = .server($0) },
                          onMoment: { next in sheet = nil; moment = next },
                          onMine: { sheet = .places },
                          onDismiss: { sheet = nil })
        }
    }

    // MARK: Actions

    private func run() async {
        game.setLanguage(chinese: copy.chinese)
        feed.onEndRoute = { endRoute() }
        if islandBridge == nil {
            let bridge = CityMonoIslandBridge(game: game, feed: feed)
            bridge.onTakeMe = { shop in startRoute(shop, walking: true) }
            bridge.attach()
            islandBridge = bridge
        }
        feed.onStartWalking = { if let id = feed.route?.shopID { let name = game.shop(id: id)?.name ?? ""; game.show(copy("开始走 · 跟着路线去 \(name)", "Walking to \(name)")) } }
        await locate(recenter: true)
        if game.needsCoach {
            try? await Task.sleep(for: .milliseconds(5200))
            if cardID == nil, sheet == nil, modal == nil, feed.route == nil { game.coachStart() }
        }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(5))
            await locate(recenter: false)
        }
    }

    /// `asks`: the locate button may show the agreement. Opening the map and the 5 s follow never do.
    private func locate(recenter: Bool, asks: Bool = false) async {
        if asks || UsageConsentLocationGate.allows, let captureFix, let fix = try? await captureFix() { game.updateLocation(fix.coordinate) }
        let center = game.me ?? store.center
        if let center, store.places.isEmpty { await store.load(center: center) }
        game.refreshToday()
        if let center, recenter {
            let target = CLLocationCoordinate2D(latitude: center.latitude, longitude: center.longitude)
            if !dived && !reduceMotion {
                // Opening: a flat overview dives in to the resting view on you (mono5), all flat.
                position = .camera(MapCamera(centerCoordinate: target, distance: 6_000, heading: 0, pitch: 0))
                dived = true
            }
            CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
                position = .camera(MapCamera(centerCoordinate: target, distance: 1_800, heading: 0, pitch: 0))
            }
        }
        if let route = feed.route, route.arrived, let shop = game.shop(id: route.shopID) {
            endRoute()
            open(shop.id)
        }
    }

    private func tapPin(_ item: CityMonoPinItem) {
        if item.count > 1, zoom == .far {
            // A cluster zooms in on its shops.
            CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
                position = .camera(MapCamera(centerCoordinate: item.coordinate, distance: 1_400, heading: 0, pitch: 0))
            }
            return
        }
        if cardID == item.shop.id { closeCard() } else { open(item.shop.id) }
    }

    private func open(_ id: String) {
        guard let shop = game.shop(id: id) else { return }
        menuOpen = false
        flipped = false
        CYMotion.animate(.morph, reduceMotion: reduceMotion) { cardID = id }
        CYHaptics.selection.play()
        // The camera stays on the opened shop: framed low so the card stands on its pin, tilted while focused (mono8).
        let distance = min(lastCamera?.distance ?? 1_200, 900)
        let shift = distance * 0.32 / 111_320
        let center = CLLocationCoordinate2D(latitude: shop.coordinate.latitude + shift, longitude: shop.coordinate.longitude)
        CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
            position = .camera(MapCamera(centerCoordinate: center, distance: distance, heading: lastCamera?.heading ?? 0, pitch: reduceMotion ? 0 : 40))
        }
        if shop.owner == .none, !shop.isChance, !game.isLapsed(shop) {
            game.tipOnce("claim", title: copy("这是一家空店", "This shop is empty"), sub: copy("先免费拍照打卡，再在门口待 60 秒，它就是你的", "Check in for free, stay 60 s at the door, and it's yours"))
        }
    }

    private func closeCard() {
        CYMotion.animate(.exit, reduceMotion: reduceMotion) { cardID = nil }
        // Back to the flat resting view.
        if let camera = lastCamera, camera.pitch > 1 {
            CYMotion.animate(.smooth, reduceMotion: reduceMotion) {
                position = .camera(MapCamera(centerCoordinate: camera.centerCoordinate, distance: camera.distance, heading: camera.heading, pitch: 0))
            }
        }
    }

    private func go(_ id: String) {
        sheet = nil
        open(id)
    }

    private func toggleMenu() {
        CYHaptics.selection.play()
        CYMotion.animate(menuOpen ? .exit : .enter, reduceMotion: reduceMotion) { menuOpen.toggle() }
    }

    private func pickMenu(_ item: CityMonoMenuItem) {
        CYMotion.animate(.exit, reduceMotion: reduceMotion) { menuOpen = false }
        switch item {
        case .today: sheet = .today
        case .goals: sheet = .goals
        case .deeds: sheet = .deeds
        case .friends: sheet = .friends
        }
    }

    private func dismissPopups() {
        CYMotion.animate(.exit, reduceMotion: reduceMotion) { menuOpen = false; modal = nil }
    }

    private func present(_ next: CityMonoModal) {
        CYHaptics.impactLight.play()
        CYMotion.animate(.enter, reduceMotion: reduceMotion) { modal = next }
    }
    private func closeModal() { CYMotion.animate(.exit, reduceMotion: reduceMotion) { modal = nil } }

    private func cardAction(_ action: CityMonoCardAction, _ shop: CityMonoShop) {
        switch action {
        case .close: closeCard()
        case .main: mainAction(shop)
        case .details: sheet = .server(.property(shop.id))
        case .challenge:
            guard game.inRange(shop) else { game.show(copy("要在店门口 40 m 内", "You need to be within 40 m of the door")); return }
            sheet = .challenge(shop.id)
        case .invite:
            closeCard()
            CYMotion.animate(.enter, reduceMotion: reduceMotion) { inviteID = shop.id }
        }
    }

    /// The one white button: route when far; otherwise check in, claim, reclaim, go in or read the wall.
    private func mainAction(_ shop: CityMonoShop) {
        guard game.inRange(shop) else { startRoute(shop, walking: false); return }
        switch shop.owner {
        case .me:
            sheet = .server(.property(shop.id))
        case .none:
            if game.isLapsed(shop) { reclaim(shop) }
            else if game.checkedToday(shop) { sheet = .dwell(shop.id) }
            else { openCamera(shop) }
        case .player(let name):
            if game.checkedToday(shop) { sheet = .server(.property(shop.id)); return }
            let price = game.visitPrice(shop)
            present(CityMonoModal(symbol: "camera.fill", title: copy("在\(name)的店打卡", "Check in at \(name)'s shop"),
                                  rows: [.init(symbol: "dollarsign.circle", label: copy("你付", "You pay"), value: copy("−\(price) 城币", "−\(price) coins"), tone: .negative),
                                         .init(symbol: "star", label: copy("你得", "You get"), value: copy("+3 声望", "+3 reputation"), tone: .positive),
                                         .init(symbol: "text.bubble", label: copy("解锁", "Unlocks"), value: copy("留言墙", "The wall"))],
                                  ok: copy("拍照打卡", "Photo check-in")) { openCamera(shop) })
        }
    }

    /// Softer loss (mono12): buy a faded shop back at half price within 7 days; the server claim flow quotes it.
    private func reclaim(_ shop: CityMonoShop) {
        let price = CityMonoRules.reclaimPrice(shop.type), level = game.lapsedLevel(shop)
        present(CityMonoModal(symbol: "flag.fill", title: copy("赎回\(shop.name)", "Reclaim \(shop.name)"),
                              body: copy("它褪色还不到 7 天，可以半价拿回来，等级也保留。", "It faded less than 7 days ago: get it back at half price and keep its level."),
                              rows: [.init(symbol: "dollarsign.circle", label: copy("花费", "Cost"), value: copy("−\(price) 城币", "−\(price) coins"), tone: .negative),
                                     .init(symbol: "house", label: copy("等级", "Level"), value: "\(CityMonoRules.levelName(level, chinese: copy.chinese)) Lv\(level)"),
                                     .init(symbol: "hourglass", label: copy("保有期", "Held for"), value: copy("重新 15 天", "15 days again"))],
                              ok: copy("赎回", "Reclaim")) { sheet = .server(.claim(shop.id)) })
    }

    private func openCamera(_ shop: CityMonoShop) {
        if CityCameraCapture.isAvailable { cameraTarget = CityMonoCameraTarget(id: shop.id) } else { finishCheckIn(shop, photo: nil) }
    }

    private func finishCheckIn(_ shop: CityMonoShop, photo: UIImage?) {
        CYMotion.animate(.celebrate, reduceMotion: reduceMotion) { game.checkIn(shop, photo: photo) }
    }

    /// The bottom camera: check in at the shop you stand at (mono4 `onCam`).
    private func cameraButton() {
        let here = game.shops.filter { game.inRange($0) }.min { (game.distance($0) ?? .infinity) < (game.distance($1) ?? .infinity) }
        guard let shop = here else { game.show(copy("走到 40 m 内才能拍照打卡", "Walk within 40 m to check in with a photo")); return }
        if shop.owner == .me || game.checkedToday(shop) { open(shop.id); return }
        mainAction(shop)
    }

    // MARK: Route (navigation lives on the shop card; the island lane presents it)

    private func startRoute(_ shop: CityMonoShop, walking: Bool) {
        closeCard()
        let metres = game.distance(shop) ?? 0
        let owner: String, arrival: String
        switch shop.owner {
        case .me: owner = copy("你的店", "Your shop"); arrival = copy("回去看看，顺便保住它", "Drop by and keep it")
        case .none: owner = copy("无人持有", "Unclaimed"); arrival = copy("到了可以圈下", "Claim it when you arrive")
        case .player(let name): owner = copy("\(name)的店", "\(name)'s shop"); arrival = copy("到了打卡付 \(game.visitPrice(shop)) 城币", "Check in for \(game.visitPrice(shop)) coins")
        }
        feed.startRoute(.init(shopID: shop.id, shopName: shop.place.title ?? "", typeKey: shop.isChance ? "chance" : shop.type.rawValue,
                              typeName: copy("导航 · \(shop.typeName(chinese: true))", "Route · \(shop.typeName(chinese: false))"),
                              latitude: shop.coordinate.latitude, longitude: shop.coordinate.longitude,
                              ownerLine: owner, arrivalLine: shop.isChance ? copy("到了能抽一张机会卡", "Draw a chance card when you arrive") : arrival,
                              totalMetres: max(CityMonoRules.checkinRange, metres), remainingMetres: metres, walking: walking))
        game.show(copy("路线 · \(CityMonoRules.walkMinutes(metres)) 分钟 · \(CityMonoRules.distanceText(metres))", "Route · \(CityMonoRules.walkMinutes(metres)) min · \(CityMonoRules.distanceText(metres))"))
        Task { await loadRoute(to: shop) }
    }

    private func endRoute() {
        feed.endRoute()
        routeLine = []
    }

    private func loadRoute(to shop: CityMonoShop) async {
        guard let me = game.me else { return }
        let from = CLLocationCoordinate2D(latitude: me.latitude, longitude: me.longitude)
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: shop.coordinate))
        request.transportType = .walking
        if let route = try? await MKDirections(request: request).calculate().routes.first {
            let points = route.polyline.points()
            routeLine = (0..<route.polyline.pointCount).map { points[$0].coordinate }
        } else {
            routeLine = [from, shop.coordinate]
        }
        if feed.route?.shopID == shop.id { islandBridge?.setPath(routeLine) }
    }

    // MARK: VoiceOver

    /// "转角奶茶，咖啡，小周的店，36 米，打卡付 7 城币" (plan §9.1).
    private func pinLabel(_ item: CityMonoPinItem) -> String {
        let shop = item.shop
        if item.count > 1 { return copy("\(item.count) 家\(shop.typeName(chinese: true))，放大查看", "\(item.count) \(shop.typeName(chinese: false)) shops, zoom in") }
        let owner: String, cost: String
        switch shop.owner {
        case .me: owner = copy("我的店", "my shop"); cost = ""
        case .none: owner = copy("无人持有", "unclaimed"); cost = copy("，圈下价 \(CityMonoRules.claimPrice(shop.type)) 城币", ", claim \(CityMonoRules.claimPrice(shop.type)) coins")
        case .player(let name): owner = copy("\(name)的店", "\(name)'s shop"); cost = copy("，打卡付 \(game.visitPrice(shop)) 城币", ", check-in \(game.visitPrice(shop)) coins")
        }
        return [shop.place.title ?? "", shop.typeName(chinese: copy.chinese), owner, game.distanceText(shop)].joined(separator: copy.chinese ? "\u{FF0C}" : ", ") + cost
    }
}
