import SwiftUI
import UIKit

// 圣诞寻树 conclusion (prototype `xmBaubles` → `xmCard` → `xmDone`): the story's last line → a short bauble moment
// with the garland of the night's trees → ONE card (the only souvenir: tiles, serial, 领取码, earned badges;
// 保存到相册 / 发给朋友 / 收好了) → a quiet done sheet with 我的圣诞卡. No sound (haptics only), no score, no
// confetti. Images load by URL (tree photos and the player's own shots live on OSS / the upload host).

/// The whole close, one stage after the other. The card is stored in 我的圣诞卡 (this account, this device) once.
struct XmasFinaleFlow: View {
    let tiles: [XmasCardTile]
    let cityName: String
    let routeName: String
    var ending: String?
    /// Nil: the standard prize in the reader's language.
    var prize: XmasPrize? = nil
    let store: XmasCardStore
    var onAnotherRoute: (() -> Void)?
    let onHome: () -> Void
    @Environment(\.locale) private var locale
    private var shownPrize: XmasPrize { prize ?? .standard(locale: locale) }

    enum Stage { case garland, card, done }
    @State private var stage: Stage = .garland
    @State private var record: XmasCardRecord?
    @State private var showsCards = false

    var body: some View {
        ZStack {
            CYKnitTexture(yoke: true).ignoresSafeArea()
            switch stage {
            case .garland:
                XmasGarlandView(tiles: tiles) { advance(.card) }
                    .transition(.opacity)
            case .card:
                if let record {
                    XmasCardView(record: record, prize: shownPrize) { advance(.done) }
                        .transition(.opacity)
                }
            case .done:
                XmasDoneSheet(cardCount: store.all().count, ending: ending, onMyCards: { showsCards = true },
                              onAnotherRoute: onAnotherRoute, onHome: onHome)
                    .transition(.opacity)
            }
        }
        .cyThemePlay(CYThemeLook(style: .stardust, palette: .xmas))
        .onAppear(perform: makeRecord)
        .sheet(isPresented: $showsCards) {
            // v3 §7 tier 2: native sheet with grabber + toolbar Done (no ✕).
            NavigationStack {
                XmasMyCardsView(cards: store.all())
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("action.done") { showsCards = false } } }
            }
            .cySheet()
        }
    }

    private func advance(_ next: Stage) {
        withAnimation(CYMotion.fade) { stage = next }
    }

    private func makeRecord() {
        guard record == nil else { return }
        let card = XmasCardRecord(serial: .make(), city: cityName, route: routeName, date: XmasCardRecord.dateText(Date()),
                                  ending: ending, tiles: tiles, prize: shownPrize.title)
        store.add(card)
        record = card
    }
}

/// The prize the card can be exchanged for (prototype `XM_PRIZE`). Server copy can replace it later.
struct XmasPrize: Equatable {
    let title: String
    let place: String
    let until: String
    /// 圣诞限定明信片一套 at the partner stores until 12月31日 / Christmas postcard set at partner stores until Dec 31.
    static func standard(locale: Locale) -> XmasPrize {
        XmasPrize(title: appLocalized("xmasHunt.prize.title", locale: locale),
                  place: appLocalized("xmasHunt.prize.place", locale: locale),
                  until: LocaleDisplay.monthDay(month: 12, day: 31, locale: locale) ?? "12/31")
    }
}

/// A bauble pulls back to its size (soft spring), the greeting holds, then the night's trees hang on the garland one
/// after another. Any tap skips ahead; Reduce Motion shows the end state at once.
struct XmasGarlandView: View {
    let tiles: [XmasCardTile]
    let onMakeCard: () -> Void
    @QuestifyReduceMotion private var reduceMotion
    @State private var pulled = false
    @State private var shown = 0
    @State private var ready = false

    var body: some View {
        VStack(spacing: CYDS.Space.x5) {
            Spacer(minLength: 0)
            if !ready {
                bauble(size: 160)
                    .scaleEffect(pulled || reduceMotion ? 1 : 4.5)
                    .opacity(pulled || reduceMotion ? 1 : 0)
                Text("xmasHunt.finale.greeting").cyText(.display).cyLookTitle()
            } else {
                garland
                Text("xmasHunt.finale.walked \(tiles.count) \(tiles.filter(\.own).count)")
                    .cyText(.sectionTitle).multilineTextAlignment(.center)
                Text("xmasHunt.finale.wish").cyText(.body).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button(action: onMakeCard) { Text("xmasHunt.finale.makeCard") }
                .buttonStyle(.cy(.primary))
                .opacity(ready ? 1 : 0)
                .disabled(!ready)
                .accessibilityIdentifier("xmasHunt.finale.makeCard")
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.bottom, CYDS.Space.x5)
        .contentShape(Rectangle())
        .onTapGesture { showGarland() }
        .cyFeedback(.success, trigger: ready)
        .task { await run() }
        .accessibilityElement(children: .contain)
    }

    private func bauble(size: CGFloat) -> some View {
        ZStack(alignment: .top) {
            Circle()
                .fill(RadialGradient(colors: [CYXmasTone.berry.swiftUIColor, CYXmasTone.berryDeep.swiftUIColor],
                                     center: UnitPoint(x: 0.35, y: 0.3), startRadius: 2, endRadius: size * 0.7))
                .frame(width: size, height: size)
                .overlay(alignment: .topLeading) {
                    Ellipse().fill(Color.white.opacity(0.35)).frame(width: size * 0.22, height: size * 0.12)
                        .rotationEffect(.degrees(-30)).offset(x: size * 0.2, y: size * 0.18)
                }
            Capsule().fill(CYXmasTone.gold.swiftUIColor)
                .frame(width: size * 0.22, height: size * 0.12).offset(y: -size * 0.08)
        }
        .accessibilityHidden(true)
    }

    private var garland: some View {
        let columns = [GridItem(.adaptive(minimum: 84), spacing: CYDS.Space.x3)]
        return LazyVGrid(columns: columns, spacing: CYDS.Space.x4) {
            ForEach(Array(tiles.enumerated()), id: \.element.id) { index, tile in
                VStack(spacing: CYDS.Space.x1) {
                    XmasTileImage(url: tile.imageURL)
                        .frame(width: 72, height: 72)
                        .clipShape(Circle())
                    Text(verbatim: tile.name).cyText(.caption).lineLimit(1)
                }
                .opacity(index < shown ? 1 : 0)
                .offset(y: index < shown || reduceMotion ? 0 : -14)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func run() async {
        if reduceMotion { showGarland(); return }
        withAnimation(CYMotion.springSoft) { pulled = true }
        try? await Task.sleep(for: .milliseconds(2000))
        showGarland()
    }

    private func showGarland() {
        guard !ready else { return }
        ready = true
        if reduceMotion { shown = tiles.count; return }
        Task { @MainActor in
            for index in tiles.indices {
                try? await Task.sleep(for: .milliseconds(110))
                withAnimation(CYMotion.springBouncy) { shown = index + 1 }
            }
        }
    }
}

/// A tile picture by URL; the knit-blue placeholder while it loads or when there is none.
struct XmasTileImage: View {
    let url: String?
    var body: some View {
        if let url, let parsed = URL(string: url) {
            CYAsyncImage(url: parsed) { image in image.resizable().scaledToFill() } placeholder: { placeholder }
        } else {
            placeholder
        }
    }
    private var placeholder: some View {
        ZStack {
            CYXmasTone.wool.swiftUIColor
            Image(systemName: "tree").foregroundStyle(CYXmasTone.frost.swiftUIColor)
        }
        .accessibilityHidden(true)
    }
}

/// The one card: 圣诞快乐 header, the trees in a grid, city · route, date · serial; earned badges; the prize with its
/// 领取码; 保存到相册 / 发给朋友 / 收好了.
struct XmasCardView: View {
    let record: XmasCardRecord
    /// Nil: the standard prize in the reader's language.
    var prize: XmasPrize? = nil
    let onKeep: () -> Void
    @Environment(\.locale) private var locale
    private var shownPrize: XmasPrize { prize ?? .standard(locale: locale) }
    @QuestifyReduceMotion private var reduceMotion
    @State private var whole = false
    @State private var saveState: SaveState = .idle
    @State private var shareImage: Image?

    enum SaveState: Equatable { case idle, saving, saved, failed }

    var body: some View {
        ScrollView {
            VStack(spacing: CYDS.Space.x4) {
                face
                    .scaleEffect(whole || reduceMotion ? 1 : 0.94)
                    .opacity(whole || reduceMotion ? 1 : 0)
                if !record.earnedBadges.isEmpty {
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(record.earnedBadges, id: \.self) { badge in
                            Label(badge, systemImage: "sparkle").cyText(.caption, weight: .semibold)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("xmasHunt.card.badges")
                }
                prizeBlock
                actions
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x5)
        }
        .cyFeedback(.success, trigger: whole)
        .onAppear {
            if reduceMotion { whole = true } else {
                withAnimation(CYMotion.springSoftLate) { whole = true }
            }
            shareImage = rendered().map { Image(uiImage: $0) }
        }
        .task {
            // Re-render once the tile pictures are in the image cache, so the shared card carries them.
            try? await Task.sleep(for: .seconds(1.5))
            shareImage = rendered().map { Image(uiImage: $0) }
        }
    }

    /// The card face (also what is saved and shared).
    var face: some View { XmasCardFace(record: record) }

    private var prizeBlock: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text("xmasHunt.card.prizeKicker").cyText(.caption).foregroundStyle(.secondary)
            Text(verbatim: shownPrize.title).cyText(.cardTitle)
            HStack(spacing: CYDS.Space.x1) {
                Text("xmasHunt.card.prizeWhere \(shownPrize.place) \(shownPrize.until)").cyText(.meta)
                Text(verbatim: record.serial.code).cyText(.meta, weight: .bold, monospacedDigit: true)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("xmasHunt.card.code")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .cyPopSurface(.modal)
    }

    private var actions: some View {
        VStack(spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x3) {
                Button(action: save) {
                    Text(LocalizedStringKey(saveState == .saved ? "xmasHunt.card.saved" : saveState == .failed ? "xmasHunt.card.saveFailed" : "xmasHunt.card.save"))
                }
                .buttonStyle(.cy(.primary, busy: saveState == .saving))
                .disabled(saveState == .saving || saveState == .saved)
                .accessibilityIdentifier("xmasHunt.card.save")
                if let shareImage {
                    ShareLink(item: shareImage, preview: SharePreview(Text("xmasHunt.card.shareTitle"), image: shareImage)) {
                        Text("xmasHunt.card.share")
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("xmasHunt.card.share")
                }
            }
            Button(action: onKeep) { Text("xmasHunt.card.keep") }
                .buttonStyle(.cy(.text))
                .accessibilityIdentifier("xmasHunt.card.keep")
        }
        .cyFeedback(.success, trigger: saveState == .saved)
    }

    @MainActor private func rendered() -> UIImage? {
        let renderer = ImageRenderer(content: XmasCardFace(record: record).frame(width: 360))
        renderer.scale = 3
        return renderer.uiImage
    }

    private func save() {
        guard let image = rendered() else { saveState = .failed; return }
        saveState = .saving
        Task { @MainActor in
            let writer = RoamSharePhotoLibraryWriter()
            var status = writer.authorizationStatus()
            if status == .notDetermined { status = await writer.requestAuthorization() }
            do {
                try await writer.add(image)
                saveState = .saved
            } catch {
                saveState = .failed
            }
        }
    }
}

/// The printed face of the card: warm paper, the knitted 圣诞快乐 band, the tile grid, the footer line.
struct XmasCardFace: View {
    let record: XmasCardRecord

    var body: some View {
        let ink = CYXmasTone.cardInk.swiftUIColor
        let rows = XmasCardLayout.rows(record.tiles.count)
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ZStack(alignment: .bottomLeading) {
                CYKnitTexture(yoke: true, readingWash: false)
                LinearGradient(colors: [.clear, CYXmasTone.shade.swiftUIColor.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                Text("xmasHunt.finale.greeting").cyText(.pageTitle, weight: .bold)
                    .foregroundStyle(CYDS.Tone.onMedia)
                    .padding(CYDS.Space.x4)
            }
            .frame(height: 110)
            .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            VStack(spacing: CYDS.Space.x2) {
                ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, count in
                    let start = rows.prefix(rowIndex).reduce(0, +)
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(record.tiles[start..<min(start + count, record.tiles.count)]) { tile in
                            XmasTileImage(url: tile.imageURL)
                                .frame(maxWidth: .infinity)
                                .frame(height: rows.count > 2 ? 86 : 120)
                                .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                                .accessibilityLabel(Text(verbatim: tile.name))
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: record.city + " · " + record.route).cyText(.bodyMedium).foregroundStyle(ink)
                Text(verbatim: record.date + " · " + record.serial.number).cyText(.caption, monospacedDigit: true)
                    .foregroundStyle(CYXmasTone.cardSub.swiftUIColor)
                    .accessibilityIdentifier("xmasHunt.card.serial")
            }
        }
        .padding(CYDS.Space.x3)
        .background(CYXmasTone.cardPaper.swiftUIColor, in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("xmasHunt.card.face")
    }
}

/// 今晚的圣诞树都收好了: the card count, which ending was seen, 再走一条 / 回到首页.
struct XmasDoneSheet: View {
    let cardCount: Int
    var ending: String?
    let onMyCards: () -> Void
    var onAnotherRoute: (() -> Void)?
    let onHome: () -> Void

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("xmasHunt.done.title").cyText(.sectionTitle).cyLookTitle().accessibilityAddTraits(.isHeader)
                Text("xmasHunt.done.kept").cyText(.body).foregroundStyle(.secondary)
                Button(action: onMyCards) {
                    HStack {
                        Text("xmasHunt.cards.mine").cyText(.bodyMedium)
                        Spacer()
                        Text("xmasHunt.cards.count \(cardCount)").cyText(.meta)
                        Image(systemName: "chevron.forward").cyText(.caption)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(minHeight: 44)
                .accessibilityIdentifier("xmasHunt.done.myCards")
                if let ending, !ending.isEmpty {
                    Text("xmasHunt.done.ending \(ending)").cyText(.meta).foregroundStyle(.secondary)
                }
                if let onAnotherRoute {
                    Button(action: onAnotherRoute) { Text("xmasHunt.done.another") }
                        .buttonStyle(.cy(.primary))
                        .accessibilityIdentifier("xmasHunt.done.another")
                }
                Button(action: onHome) { Text("xmasHunt.done.home") }
                    .buttonStyle(.cy(onAnotherRoute == nil ? .primary : .text))
                    .accessibilityIdentifier("xmasHunt.done.home")
            }
            .padding(CYDS.Space.x5)
            .cyPopSurface(.sheet)
            .padding(CYDS.Space.x3)
        }
    }
}

/// 我的圣诞卡: every card kept on this device for this account, newest first.
struct XmasMyCardsView: View {
    let cards: [XmasCardRecord]
    var body: some View {
        Group {
            if cards.isEmpty {
                ContentUnavailableView("xmasHunt.cards.empty", systemImage: "gift")
            } else {
                ScrollView {
                    LazyVStack(spacing: CYDS.Space.x4) {
                        ForEach(cards) { card in
                            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                                XmasCardFace(record: card)
                                Text("xmasHunt.cards.code \(card.serial.code)").cyText(.meta, monospacedDigit: true)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.vertical, CYDS.Space.x4)
                }
            }
        }
        .cyPageTitle("xmasHunt.cards.mine")
    }
}
