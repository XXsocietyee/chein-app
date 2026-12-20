import SwiftUI

/// Categorized Liquid Glass gameplay picker matching MP `node-game-catalog.js`.
/// Exposes all 5 MP categories (问答 / 推理 / 互动 / 挑战 / 营销) with horizontal `CYFilterChip`
/// category pills and a 2-column frosted glass game card grid.
struct TemplateGameplayPickerSheet: View {
    enum Category: String, CaseIterable, Identifiable {
        case all = "templateGameplay.category.all"
        case quiz = "templateGameplay.category.quiz"
        case inference = "templateGameplay.category.inference"
        case interact = "templateGameplay.category.interact"
        case challenge = "templateGameplay.category.challenge"
        case marketing = "templateGameplay.category.marketing"
        /// 外部游戏: an imported game (`TemplateExternalGameDraft`), listed only where the card can import one.
        case external = "external"

        var id: String { rawValue }
        /// Catalog key for the chip label (MP names in zh-Hans).
        var labelKey: String {
            self == .external ? "templateExternalGame.category" : rawValue
        }
        /// Chip label for callers that pass plain text.
        var label: String {
            appLocalized(String.LocalizationValue(stringLiteral: labelKey), locale: .current)
        }
        var systemImage: String {
            switch self {
            case .all: return "square.grid.2x2"
            case .quiz: return "questionmark.bubble"
            case .inference: return "puzzlepiece.extension"
            case .interact: return "sparkles"
            case .challenge: return "bolt.fill"
            case .marketing: return "qrcode.viewfinder"
            case .external: return "shippingbox"
            }
        }
    }

    enum Payload: Equatable {
        case method(TemplateAuthoringMethod)
        case advancedGame(TemplateAdvancedGame)
        case d20
        case creatorFamily(TemplateCreatorFamily, mode: String?, method: TemplateAuthoringMethod)
        case infoOnly(reason: String)
        /// 外部游戏: the floating card goes on to 导入游戏 when no game is imported yet.
        case externalGame
        case namedSection(String)
        /// MP `node-game-catalog.js` bingo: `section` is empty. Confirm selects it and opens no node form.
        case themeBingo
    }

    struct CatalogItem: Identifiable, Equatable {
        let id: String
        let title: String
        let summary: String
        let systemImage: String
        let category: Category
        let badge: String?
        let payload: Payload

        var isInfoOnly: Bool {
            if case .infoOnly = payload { return true }
            return false
        }

        var infoReason: String? {
            if case .infoOnly(let reason) = payload { return reason }
            return nil
        }
    }

    let current: TemplateAuthoringMethod
    var locked: Bool = false
    let commit: (TemplateAuthoringMethod) -> Void
    /// Enables a `TemplateAdvancedGame` section (e.g. sort/match/classify/coin/dice/react/shake/quiet/countdown/stopwatch/compass/shout).
    let commitGame: ((TemplateAdvancedGame) -> Void)?
    /// Enables a `TemplateCreatorFamily` section with optional mode (`TYPE`/`PICK`/`SHOT`/`CARD`/etc.) and validationMethod.
    let commitCreatorFamily: ((TemplateCreatorFamily, String?, TemplateAuthoringMethod) -> Void)?
    /// Enables `diceRoll` in `d20` mode.
    let commitD20: (() -> Void)?
    let commitSection: ((String) -> Void)?
    /// Selects 九宫格. The live section is empty, so this does not open a node form.
    let commitBingo: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedCategory: Category = .all
    @State private var selection: String?
    @State private var selectTick = 0

    init(
        current: TemplateAuthoringMethod,
        locked: Bool = false,
        commit: @escaping (TemplateAuthoringMethod) -> Void,
        commitGame: ((TemplateAdvancedGame) -> Void)? = nil,
        commitCreatorFamily: ((TemplateCreatorFamily, String?, TemplateAuthoringMethod) -> Void)? = nil,
        commitD20: (() -> Void)? = nil,
        commitSection: ((String) -> Void)? = nil,
        commitBingo: (() -> Void)? = nil,
        activeKey: String? = nil
    ) {
        self.current = current
        self.locked = locked
        self.commit = commit
        self.commitGame = commitGame
        self.commitCreatorFamily = commitCreatorFamily
        self.commitD20 = commitD20
        self.commitSection = commitSection
        self.commitBingo = commitBingo
        _selection = State(initialValue: activeKey ?? Self.defaultSelectionID(for: current))
    }

    private static func defaultSelectionID(for method: TemplateAuthoringMethod) -> String {
        switch method {
        case .text: return "qaText"
        case .choice: return "qaPick"
        case .photo: return "qaShot"
        case .scan: return "scan"
        case .gps: return "method.gps"
        case .sensor: return "method.sensor"
        case .preference: return "method.preference"
        case .manual: return "method.manual"
        }
    }

    private var allItems: [CatalogItem] {
        Self.catalogItems(current: current, includeAdvanced: commitGame != nil, includeCreator: commitCreatorFamily != nil,
                          includeExternal: false)
    }

    private var visibleItems: [CatalogItem] {
        if selectedCategory == .all { return allItems }
        return allItems.filter { $0.category == selectedCategory }
    }

    private var selectedItem: CatalogItem? {
        allItems.first { $0.id == selection }
    }

    private var canConfirm: Bool {
        guard !locked, let item = selectedItem else { return false }
        return !item.isInfoOnly
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                categoryRail
                ScrollView {
                    VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                        if locked {
                            lockedBanner
                        }
                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: CYDS.Space.x3),
                                GridItem(.flexible(), spacing: CYDS.Space.x3)
                            ],
                            spacing: CYDS.Space.x3
                        ) {
                            ForEach(visibleItems) { item in
                                gameCard(item)
                            }
                        }
                        .accessibilityIdentifier("config.gameplay.grid")
                    }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.top, CYDS.Space.x3)
                    .padding(.bottom, CYDS.Space.x8)
                }
            }
            .background(CYDS.Tone.bg.ignoresSafeArea())
            .cyTransparentEdgeNav()
            .navigationTitle(ConfigR4Text.text("config.gameplay.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Text("templateAuthor.cancel")
                            .cyText(.body)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        applySelection()
                        dismiss()
                    } label: {
                        Text("common.done")
                            .cyText(.bodyMedium, weight: .semibold)
                            .foregroundStyle(canConfirm ? CYDS.Tone.link : CYDS.Tone.text3)
                    }
                    .disabled(!canConfirm)
                }
            }
            .sensoryFeedback(.selection, trigger: selectTick)
        }
        .cyCreatorAuthoringRoot()
    }

    private var categoryRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(Category.allCases.filter { category in allItems.contains { $0.category == category } || category == .all }) { category in
                    let count = category == .all
                        ? allItems.count
                        : allItems.filter { $0.category == category }.count
                    CYFilterChip(
                        LocalizedStringKey(category.labelKey),
                        systemImage: category.systemImage,
                        count: count,
                        isSelected: selectedCategory == category
                    ) {
                        withAnimation(reduceMotion ? nil : CYMotion.snappy) {
                            selectedCategory = category
                        }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x2)
        }
    }

    private var lockedBanner: some View {
        HStack(spacing: CYDS.Space.x2) {
            Image(systemName: "lock.fill")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            Text(verbatim: ConfigR4Text.string("config.gameplay.locked", locale: locale))
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .strokeBorder(CYDS.Tone.hairline.opacity(0.35), lineWidth: CYDS.Size.hairline)
        )
    }

    private func gameCard(_ item: CatalogItem) -> some View {
        TemplateGameplayCatalogCard(item: item, isSelected: selection == item.id, locked: locked) {
            selection = item.id
            selectTick += 1
        }
    }

    private func infoReason(_ item: CatalogItem) -> String? {
        if case .infoOnly(let reason) = item.payload { return reason }
        return nil
    }

    private func applySelection() {
        guard !locked, let item = selectedItem else { return }
        switch item.payload {
        case .method(let method):
            commit(method)
        case .advancedGame(let game):
            if let commitGame {
                commitGame(game)
            } else {
                commit(.manual)
            }
        case .d20:
            if let commitD20 {
                commitD20()
            } else if let commitGame {
                commitGame(.dice)
            } else {
                commit(.manual)
            }
        case .creatorFamily(let family, let mode, let method):
            if let commitCreatorFamily {
                commitCreatorFamily(family, mode, method)
            } else {
                commit(method)
            }
        case .infoOnly, .externalGame:
            break
        case .namedSection(let section):
            commitSection?(section)
        case .themeBingo:
            commitBingo?()
        }
    }

    // MARK: - Complete MP Game Catalog

    static func catalogItems(
        current: TemplateAuthoringMethod,
        includeAdvanced: Bool = true,
        includeCreator: Bool = true,
        includeExternal: Bool = true,
        nativeGames: Bool = NativeR2Flags.games
    ) -> [CatalogItem] {
        var items: [CatalogItem] = []

        // 1. 问答类
        if includeCreator {
            items += [
                CatalogItem(id: "qaText", title: "templateGameplay.item.qaText.title", summary: "templateGameplay.item.qaText.summary", systemImage: "character.cursor.ibeam", category: .quiz, badge: nil, payload: .creatorFamily(.qa, mode: "TYPE", method: .text)),
                CatalogItem(id: "qaPick", title: "templateGameplay.item.qaPick.title", summary: "templateGameplay.item.qaPick.summary", systemImage: "list.bullet", category: .quiz, badge: nil, payload: .creatorFamily(.qa, mode: "PICK", method: .choice)),
                CatalogItem(id: "qaShot", title: "templateGameplay.item.qaShot.title", summary: "templateGameplay.item.qaShot.summary", systemImage: "camera", category: .quiz, badge: nil, payload: .creatorFamily(.qa, mode: "SHOT", method: .photo)),
                CatalogItem(id: "pricePair", title: "templateGameplay.item.pricePair.title", summary: "templateGameplay.item.pricePair.summary", systemImage: "photo.on.rectangle.angled", category: .quiz, badge: nil, payload: .creatorFamily(.pricePair, mode: nil, method: .manual)),
                CatalogItem(id: "blindTaste", title: "templateGameplay.item.blindTaste.title", summary: "templateGameplay.item.blindTaste.summary", systemImage: "eye.slash", category: .quiz, badge: nil, payload: .creatorFamily(.blindTaste, mode: nil, method: .manual)),
                CatalogItem(id: "predict", title: "templateGameplay.item.predict.title", summary: "templateGameplay.item.predict.summary", systemImage: "flag", category: .quiz, badge: nil, payload: .creatorFamily(.predict, mode: nil, method: .manual)),
                CatalogItem(id: "photoCheck", title: "templateGameplay.item.photoCheck.title", summary: "templateGameplay.item.photoCheck.summary", systemImage: "camera.viewfinder", category: .quiz, badge: "AI", payload: .creatorFamily(.photoCheck, mode: nil, method: .manual)),
                CatalogItem(id: "objectCard", title: "templateGameplay.item.objectCard.title", summary: "templateGameplay.item.objectCard.summary", systemImage: "rectangle.stack.badge.plus", category: .quiz, badge: nil, payload: .creatorFamily(.photoCheck, mode: "CARD", method: .manual)),
                CatalogItem(id: "branch", title: "templateGameplay.item.branch.title", summary: "templateGameplay.item.branch.summary", systemImage: "arrow.triangle.branch", category: .quiz, badge: nil, payload: .creatorFamily(.branch, mode: nil, method: .manual)),
            ]
        } else {
            items += [
                CatalogItem(id: "qaText", title: "templateGameplay.item.qaText.title", summary: "templateGameplay.item.qaText.summary", systemImage: "character.cursor.ibeam", category: .quiz, badge: nil, payload: .method(.text)),
                CatalogItem(id: "qaPick", title: "templateGameplay.item.qaPick.title", summary: "templateGameplay.item.qaPick.summary", systemImage: "list.bullet", category: .quiz, badge: nil, payload: .method(.choice)),
                CatalogItem(id: "qaShot", title: "templateGameplay.item.qaShot.title", summary: "templateGameplay.item.qaShot.summary", systemImage: "camera", category: .quiz, badge: nil, payload: .method(.photo)),
            ]
        }

        // 2. 推理类
        if includeAdvanced {
            items += [
                CatalogItem(id: "sort", title: "templateGameplay.item.sort.title", summary: "templateGameplay.item.sort.summary", systemImage: "arrow.up.arrow.down", category: .inference, badge: nil, payload: .advancedGame(.sort)),
                CatalogItem(id: "match", title: "templateGameplay.item.match.title", summary: "templateGameplay.item.match.summary", systemImage: "point.3.connected.trianglepath.dotted", category: .inference, badge: nil, payload: .advancedGame(.match)),
                CatalogItem(id: "classify", title: "templateGameplay.item.classify.title", summary: "templateGameplay.item.classify.summary", systemImage: "square.grid.2x2", category: .inference, badge: nil, payload: .advancedGame(.classify)),
            ]
        }

        // 3. 互动类
        if includeCreator {
            items += [
                CatalogItem(id: "estimate", title: "templateGameplay.item.estimate.title", summary: "templateGameplay.item.estimate.summary", systemImage: "number.circle", category: .interact, badge: nil, payload: .creatorFamily(.estimate, mode: nil, method: .manual)),
                CatalogItem(id: "hiddenObject", title: "templateGameplay.item.hiddenObject.title", summary: "templateGameplay.item.hiddenObject.summary", systemImage: "magnifyingglass", category: .interact, badge: nil, payload: .creatorFamily(.hiddenObject, mode: nil, method: .manual)),
                CatalogItem(id: "random", title: "templateGameplay.item.random.title", summary: "templateGameplay.item.random.summary", systemImage: "gift", category: .interact, badge: nil, payload: .creatorFamily(.random, mode: nil, method: .manual)),
            ]
        }
        if includeAdvanced {
            items += [
                CatalogItem(id: "coin", title: "templateGameplay.item.coin.title", summary: "templateGameplay.item.coin.summary", systemImage: "dollarsign.circle", category: .interact, badge: nil, payload: .advancedGame(.coin)),
                CatalogItem(id: "dice", title: "templateGameplay.item.dice.title", summary: "templateGameplay.item.dice.summary", systemImage: "die.face.5", category: .interact, badge: nil, payload: .advancedGame(.dice)),
            ]
        }
        if includeCreator {
            items += [
                CatalogItem(id: "profile", title: "templateGameplay.item.profile.title", summary: "templateGameplay.item.profile.summary", systemImage: "person.text.rectangle", category: .interact, badge: nil, payload: .creatorFamily(.profile, mode: nil, method: .manual)),
                CatalogItem(id: "note", title: "templateGameplay.item.note.title", summary: "templateGameplay.item.note.summary", systemImage: "quote.bubble", category: .interact, badge: nil, payload: .creatorFamily(.note, mode: nil, method: .manual)),
                CatalogItem(id: "dailySign", title: "templateGameplay.item.dailySign.title", summary: "templateGameplay.item.dailySign.summary", systemImage: "scroll", category: .interact, badge: nil, payload: .creatorFamily(.dailySign, mode: nil, method: .manual)),
                CatalogItem(id: "album", title: "templateGameplay.item.album.title", summary: "templateGameplay.item.album.summary", systemImage: "photo.stack", category: .interact, badge: nil, payload: .creatorFamily(.album, mode: nil, method: .manual)),
            ]
        }
        items.append(
            CatalogItem(id: "method.manual", title: "templateGameplay.item.method.manual.title", summary: "templateGameplay.item.method.manual.summary", systemImage: "checkmark.seal", category: .interact, badge: nil, payload: .method(.manual))
        )
        if isListed(.preference, current: current) {
            items.append(
                CatalogItem(id: "method.preference", title: "templateGameplay.item.method.preference.title", summary: "templateGameplay.item.method.preference.summary", systemImage: "slider.horizontal.3", category: .interact, badge: "templateGameplay.badge.official", payload: .method(.preference))
            )
        }
        items += [
            CatalogItem(id: "bingo", title: "templateAuthor.bingo.title", summary: "templateAuthor.bingo.summary", systemImage: "square.grid.3x3", category: .interact, badge: "templateAuthor.bingo.badge", payload: .themeBingo),
            CatalogItem(id: "barter", title: "templateAuthor.barter.title", summary: "templateAuthor.barter.summary", systemImage: "arrow.left.arrow.right", category: .interact, badge: nil, payload: .namedSection("barter")),
            CatalogItem(id: "mixer", title: "templateAuthor.mixer.title", summary: "templateAuthor.mixer.summary", systemImage: "slider.horizontal.3", category: .interact, badge: nil, payload: .namedSection("mixer")),
        ]

        // 4. 挑战类
        if includeCreator {
            items += [
                CatalogItem(id: "check", title: "templateGameplay.item.check.title", summary: "templateGameplay.item.check.summary", systemImage: "star.circle", category: .challenge, badge: nil, payload: .creatorFamily(.check, mode: nil, method: .manual)),
                CatalogItem(id: "steps", title: "templateGameplay.item.steps.title", summary: "templateGameplay.item.steps.summary", systemImage: "figure.walk", category: .challenge, badge: nil, payload: .creatorFamily(.steps, mode: nil, method: .manual)),
                CatalogItem(id: "typeIn", title: "templateGameplay.item.typeIn.title", summary: "templateGameplay.item.typeIn.summary", systemImage: "keyboard", category: .challenge, badge: nil, payload: .creatorFamily(.typeIn, mode: nil, method: .manual)),
            ]
        }
        if includeAdvanced {
            items += [
                CatalogItem(id: "d20", title: "templateGameplay.item.d20.title", summary: "templateGameplay.item.d20.summary", systemImage: "hexagon", category: .challenge, badge: "D20", payload: .d20),
                CatalogItem(id: "react", title: "templateGameplay.item.react.title", summary: "templateGameplay.item.react.summary", systemImage: "hand.tap", category: .challenge, badge: nil, payload: .advancedGame(.react)),
                CatalogItem(id: "shake", title: "templateGameplay.item.shake.title", summary: "templateGameplay.item.shake.summary", systemImage: "iphone.radiowaves.left.and.right", category: .challenge, badge: nil, payload: .advancedGame(.shake)),
                CatalogItem(id: "quiet", title: "templateGameplay.item.quiet.title", summary: "templateGameplay.item.quiet.summary", systemImage: "ear.trianglebadge.exclamationmark", category: .challenge, badge: nil, payload: .advancedGame(.quiet)),
                CatalogItem(id: "compass", title: "templateGameplay.item.compass.title", summary: "templateGameplay.item.compass.summary", systemImage: "safari", category: .challenge, badge: nil, payload: .advancedGame(.compass)),
                CatalogItem(id: "shout", title: "templateGameplay.item.shout.title", summary: "templateGameplay.item.shout.summary", systemImage: "waveform", category: .challenge, badge: nil, payload: .advancedGame(.shout)),
                CatalogItem(id: "countdown", title: "templateGameplay.item.countdown.title", summary: "templateGameplay.item.countdown.summary", systemImage: "timer", category: .challenge, badge: nil, payload: .advancedGame(.countdown)),
                CatalogItem(id: "stopwatch", title: "templateGameplay.item.stopwatch.title", summary: "templateGameplay.item.stopwatch.summary", systemImage: "stopwatch", category: .challenge, badge: nil, payload: .advancedGame(.stopwatch)),
            ]
        }
        items += [
            CatalogItem(id: "method.gps", title: "templateGameplay.item.method.gps.title", summary: "templateGameplay.item.method.gps.summary", systemImage: "location", category: .challenge, badge: nil, payload: .method(.gps)),
            CatalogItem(id: "method.sensor", title: "templateGameplay.item.method.sensor.title", summary: "templateGameplay.item.method.sensor.summary", systemImage: "gyroscope", category: .challenge, badge: nil, payload: .method(.sensor)),
        ]

        // 5. 营销类
        if includeCreator {
            items.append(
                CatalogItem(id: "scan", title: "templateGameplay.item.scan.title", summary: "templateGameplay.item.scan.summary", systemImage: "qrcode.viewfinder", category: .marketing, badge: nil, payload: .creatorFamily(.scan, mode: nil, method: .scan))
            )
        } else {
            items.append(
                CatalogItem(id: "scan", title: "templateGameplay.item.scan.title", summary: "templateGameplay.item.scan.summary", systemImage: "qrcode.viewfinder", category: .marketing, badge: nil, payload: .method(.scan))
            )
        }

        // 6. 外部游戏
        if includeExternal {
            items.append(externalItem)
        }

        return items.map { item in
            guard case .namedSection(let section) = item.payload,
                  let kind = PlayKitScreenKind(rawValue: section),
                  !PlayClientCapabilities.supports(kind, nativeGames: nativeGames) else { return item }
            // Keep the identity of an existing draft, but don't offer an unplayable selection.
            return CatalogItem(id: item.id, title: item.title, summary: item.summary, systemImage: item.systemImage,
                               category: item.category, badge: item.badge, payload: .infoOnly(reason: "playkit.unavailable"))
        }
    }

    /// Detects the active catalog item for a draft so the editor header & picker stay in sync.
    static var externalItem: CatalogItem {
        CatalogItem(id: TemplateExternalGameImportMachine.externalItemID,
                    title: "templateExternalGame.item.title",
                    summary: "templateExternalGame.item.summary",
                    systemImage: "shippingbox", category: .external,
                    badge: "templateExternalGame.item.badge", payload: .externalGame)
    }

    static func activeItem(for draft: TemplateAuthoringDraft) -> CatalogItem {
        if draft.externalGame != nil { return externalItem }
        let items = catalogItems(current: draft.validationMethod, includeAdvanced: true, includeCreator: true)
        if draft.advanced.enabled("diceRoll"), draft.advanced.diceMode == "d20",
           let d20 = items.first(where: { $0.id == "d20" }) {
            return d20
        }
        if let game = draft.advanced.enabledGames.first,
           let match = items.first(where: { $0.payload == .advancedGame(game) }) {
            return match
        }
        if draft.advanced.enabled("photoCheck") {
            let mode = draft.advanced.text("photoCheck", "mode")
            let targetID = mode == "CARD" ? "objectCard" : "photoCheck"
            if let match = items.first(where: { $0.id == targetID }) { return match }
        }
        if draft.advanced.enabled("qa") {
            let mode = draft.advanced.text("qa", "mode")
            let targetID = mode == "PICK" ? "qaPick" : (mode == "SHOT" ? "qaShot" : "qaText")
            if let match = items.first(where: { $0.id == targetID }) { return match }
        }
        for section in ["barter", "mixer"] where draft.advanced.enabled(section) {
            if let match = items.first(where: { $0.id == section }) { return match }
        }
        for family in draft.advanced.enabledCreatorFamilies where family != .qa && family != .photoCheck {
            if let match = items.first(where: { $0.id == family.rawValue }) { return match }
        }
        let fallbackID = defaultSelectionID(for: draft.validationMethod)
        return items.first(where: { $0.id == fallbackID }) ?? items[0]
    }

    // MARK: - Preserved Legacy Static Helpers

    /// MP `publish/temp/index.js:117-119` (owner decision F, 11-22): 偏好题组 is official-template only.
    static func isListed(_ method: TemplateAuthoringMethod, current: TemplateAuthoringMethod) -> Bool {
        method != .preference || current == .preference
    }

    static func inferenceSymbol(_ game: TemplateAdvancedGame) -> String {
        switch game {
        case .sort: return "arrow.up.arrow.down"
        case .match: return "point.3.connected.trianglepath.dotted"
        case .classify: return "square.grid.2x2"
        default: return "gamecontroller"
        }
    }

    /// One monochrome SF Symbol per gameplay (CF-56: gameplay identity is always the same glyph).
    static func symbol(_ method: TemplateAuthoringMethod) -> String {
        switch method {
        case .manual: return "checkmark.seal"
        case .text: return "character.cursor.ibeam"
        case .photo: return "camera"
        case .choice: return "list.bullet"
        case .scan: return "qrcode.viewfinder"
        case .gps: return "location"
        case .preference: return "slider.horizontal.3"
        case .sensor: return "gyroscope"
        }
    }

    static func categoryKey(_ method: TemplateAuthoringMethod) -> String {
        switch method {
        case .text, .choice, .photo: return "config.gameplay.category.quiz"
        case .manual, .preference: return "config.gameplay.category.interact"
        case .scan, .gps, .sensor: return "config.gameplay.category.challenge"
        }
    }
}

/// One gameplay in the picker grid: icon, title, two-line summary, selected ring. Shared by the picker sheet and
/// the floating card's 选择玩法 page.
struct TemplateGameplayCatalogCard: View {
    let item: TemplateGameplayPickerSheet.CatalogItem
    let isSelected: Bool
    let locked: Bool
    let select: () -> Void

    var body: some View {
        let isMuted = locked || item.isInfoOnly
        let isDisabled = locked
        let cardShape = RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)

        return Button {
            guard !isDisabled else { return }
            select()
        } label: {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                HStack(alignment: .top) {
                    Image(systemName: item.systemImage)
                        .cyText(.cardTitle, weight: .semibold)
                        .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                        .frame(width: 36, height: 36)
                        .background(isSelected ? CYDS.Tone.accent : CYDS.Tone.raised, in: Circle())
                        .accessibilityHidden(true)

                    Spacer(minLength: 4)

                    if let badge = item.badge, item.id == "bingo" || !isSelected {
                        Text(LocalizedStringKey(badge))
                            .cyText(.micro, weight: .medium)
                            .foregroundStyle(CYDS.Tone.text2)
                            .padding(.horizontal, CYDS.Space.x2)
                            .padding(.vertical, CYDS.Space.x1)
                            .background(CYDS.Tone.raised, in: Capsule())
                    }
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                }

                Text(LocalizedStringKey(item.title))
                    .cyText(.cardTitle)
                    .foregroundStyle(isMuted ? CYDS.Tone.text2 : CYDS.Tone.text)
                    .lineLimit(2)

                Text(LocalizedStringKey(item.isInfoOnly ? (item.infoReason ?? item.summary) : item.summary))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 0)
            }
            .padding(CYDS.Space.x3)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
            .background(CYDS.Tone.card, in: cardShape)
            .overlay(
                cardShape.strokeBorder(
                    isSelected ? CYDS.Tone.accent : CYDS.Tone.hairline.opacity(0.35),
                    lineWidth: isSelected ? 1.5 : CYDS.Size.hairline
                )
            )
            .opacity(isMuted ? 0.55 : 1)
            .contentShape(cardShape)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("config.gameplay.item." + item.id)
    }
}
