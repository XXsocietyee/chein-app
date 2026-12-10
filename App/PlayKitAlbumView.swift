import SwiftUI

/// Mini-program pages/play/components/playkit-album over album-glass: a full-screen ring of photo
/// cards. The centre card faces you and the neighbours turn on their own vertical axis as they
/// leave. Reduce Motion keeps flat paging. The canvas glass lens with RGB dispersion is not drawn.
@MainActor struct PlayKitAlbumView: View {
    let projection: PlayKitAlbumProjection
    var approvedHosts: Set<String> = []
    /// Photo completion (SUBMIT_ALBUM after an upload). Nil hides the completion button.
    /// Cursor: bind to the photo upload + review path once the album write is wired.
    var complete: (() -> Void)? = nil
    var close: () -> Void
    @State private var current: Int?
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        VStack(spacing: CYSpacing.lg) {
            Group { if projection.title.isEmpty { Text("playkit.album.title") } else { Text(verbatim: projection.title) } }
                .cyText(.label).foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("playkit.album.title")
            ring
            let index = current ?? 0
            Text(verbatim: projection.photos.indices.contains(index) ? projection.photos[index].line : " ")
                .cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("playkit.album.line")
            if !projection.photos.isEmpty {
                Text(verbatim: "\(min(index, projection.photos.count - 1) + 1) / \(projection.photos.count)")
                    .cyText(.meta, monospacedDigit: true).foregroundStyle(CYColor.textTertiary)
                    .accessibilityIdentifier("playkit.album.count")
            }
            if projection.completionEnabled && projection.done {
                Text("playkit.album.locked").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .multilineTextAlignment(.center).accessibilityIdentifier("playkit.album.locked")
            }
            if projection.completionEnabled && !projection.done, let complete {
                CYPillButton("playkit.album.complete", action: complete).accessibilityIdentifier("playkit.album.complete")
            }
            CYPillButton("playkit.album.close", style: projection.completionEnabled && !projection.done && complete != nil ? .secondary : .primary,
                         action: close)
                .accessibilityIdentifier("playkit.album.close")
        }
        .padding(.vertical, CYSpacing.lg)
        .frame(maxWidth: .infinity)
        .background(CYNight.glow(radius: 180).opacity(0.18).accessibilityHidden(true))
        .accessibilityIdentifier("playkit.album.view")
        .cyDomainScreen(.game)
    }

    @ViewBuilder private var ring: some View {
        if projection.photos.isEmpty {
            RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).fill(CYColor.bgRaised)
                .aspectRatio(420.0 / 620.0, contentMode: .fit).frame(maxHeight: 360)
                .overlay { Image(systemName: "photo.on.rectangle").font(.largeTitle).foregroundStyle(CYColor.textTertiary) }
                .accessibilityHidden(true)
        } else {
            // Captured as a value: the scroll transition closure is Sendable.
            let flat = reduceMotion
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(projection.photos) { photo in
                        card(photo)
                            .containerRelativeFrame(.horizontal, count: 5, span: 3, spacing: 0)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .rotation3DEffect(.degrees(flat ? 0 : phase.value * -55), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                                    .scaleEffect(flat ? 1 : 1 - abs(phase.value) * 0.12)
                                    .opacity(1 - abs(phase.value) * 0.35)
                            }
                            .id(photo.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 0, for: .scrollContent)
            .safeAreaPadding(.horizontal, 64)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $current)
            .frame(height: 380)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("playkit.album.carousel"))
            .accessibilityAdjustableAction { direction in
                let index = current ?? 0
                switch direction {
                case .increment: current = min(projection.photos.count - 1, index + 1)
                case .decrement: current = max(0, index - 1)
                @unknown default: break
                }
            }
            .accessibilityIdentifier("playkit.album.ring")
        }
    }

    private func card(_ photo: PlayKitAlbumProjection.Photo) -> some View {
        ZStack {
            // native-r3-b: system secondary background; the custom drop shadow is gone (the 3-D scroll transition separates cards).
            RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous).fill(.background.secondary)
            PlayKitArtwork(source: photo.url, approvedHosts: approvedHosts)
        }
        .aspectRatio(420.0 / 620.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(photo.line.isEmpty ? Text("playkit.image") : Text(verbatim: photo.line))
    }
}

// MARK: - V11 Social & Sensory Mini-Games

/// 3x3 interactive OLED-dark Bingo grid with line-completion highlight & haptic.
@MainActor struct CYPlayKitBingoView: View {
    let title: String
    let cells: [String]
    let lineReward: String
    var onComplete: ((String) -> Void)?

    @State private var filled: Set<Int> = []
    @State private var previousLines = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let winningLines: [[Int]] = [
        [0, 1, 2], [3, 4, 5], [6, 7, 8],
        [0, 3, 6], [1, 4, 7], [2, 5, 8],
        [0, 4, 8], [2, 4, 6]
    ]

    init(
        title: String = String(localized: "playkit.v11.bingo.title", defaultValue: "City Bingo", comment: "Bingo mini-game default title"),
        cells: [String] = [
            String(localized: "playkit.v11.bingo.cell.cafe", defaultValue: "Corner café aroma", comment: "Bingo default cell"), String(localized: "playkit.v11.bingo.cell.doorplate", defaultValue: "Old building plaque", comment: "Bingo default cell"), String(localized: "playkit.v11.bingo.cell.neon", defaultValue: "Street neon sign", comment: "Bingo default cell"),
            String(localized: "playkit.v11.bingo.cell.chalkboard", defaultValue: "Handwritten chalkboard", comment: "Bingo default cell"), String(localized: "playkit.v11.bingo.cell.light", defaultValue: "Window light", comment: "Bingo default cell"), String(localized: "playkit.v11.bingo.cell.cat", defaultValue: "A street cat", comment: "Bingo default cell"),
            String(localized: "playkit.v11.bingo.cell.sign", defaultValue: "Quirky shop sign", comment: "Bingo default cell"), String(localized: "playkit.v11.bingo.cell.bookshop", defaultValue: "Indie bookshop", comment: "Bingo default cell"), String(localized: "playkit.v11.bingo.cell.photo", defaultValue: "A photo together", comment: "Bingo default cell")
        ],
        lineReward: String = String(localized: "playkit.v11.bingo.lineReward", defaultValue: "Complete a line to check in and unlock", comment: "Bingo default line reward"),
        onComplete: ((String) -> Void)? = nil
    ) {
        self.title = title
        let padded = Array(cells.prefix(9)) + (cells.count < 9 ? (cells.count..<9).map { String(localized: "playkit.v11.bingo.cell \($0 + 1)") } : [])
        self.cells = padded
        self.lineReward = lineReward
        self.onComplete = onComplete
    }

    private var completedLineIndices: Set<Int> {
        var result: Set<Int> = []
        for line in Self.winningLines where line.allSatisfy({ filled.contains($0) }) {
            result.formUnion(line)
        }
        return result
    }

    private var lineCount: Int {
        Self.winningLines.filter { $0.allSatisfy { filled.contains($0) } }.count
    }

    var body: some View {
        let inLine = completedLineIndices
        let lines = lineCount
        VStack(spacing: CYDS.Space.x4) {
            VStack(spacing: CYDS.Space.x1) {
                Text(verbatim: title)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                (lines > 0 ? Text("playkit.v11.bingo.lines \(lines)") + Text(verbatim: " · \(lineReward)") : Text("playkit.v11.bingo.hint"))
                    .cyText(.meta)
                    .foregroundStyle(lines > 0 ? CYDS.Tone.success : CYDS.Tone.text2)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYDS.Space.x2), count: 3), spacing: CYDS.Space.x2) {
                ForEach(0..<9, id: \.self) { index in
                    bingoCell(index: index, isFilled: filled.contains(index), isLine: inLine.contains(index))
                }
            }

            HStack {
                Text("playkit.v11.bingo.progress \(filled.count)")
                    .cyText(.meta, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer()
                if lines > 0 {
                    Label {
                        Text("playkit.v11.bingo.linesBadge \(lines)")
                            .cyText(.caption, weight: .semibold)
                    } icon: {
                        Image(systemName: "sparkles")
                    }
                    .foregroundStyle(CYDS.Tone.success)
                }
            }

            if lines > 0 {
                Button("playkit.v11.bingo.claim") {
                    CYHaptics.success.play()
                    onComplete?("lines:\(lines)")
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("playkit.v11.bingo.complete")
            }
        }
        .padding(CYDS.Space.pageX)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .accessibilityIdentifier("playkit.v11.bingo")
    }

    private func bingoCell(index: Int, isFilled: Bool, isLine: Bool) -> some View {
        let fillTone = isLine ? CYDS.Tone.success.opacity(0.22) : isFilled ? CYDS.Tone.link.opacity(0.22) : CYDS.Tone.card
        let strokeTone = isLine ? CYDS.Tone.success : isFilled ? CYDS.Tone.link : CYDS.Tone.hairline
        let iconName = isLine ? "star.fill" : isFilled ? "checkmark.circle.fill" : "circle.dashed"
        return Button { toggle(index) } label: {
            VStack(spacing: CYDS.Space.x1) {
                Image(systemName: iconName)
                    .cyText(.label)
                    .foregroundStyle(isLine ? CYDS.Tone.success : isFilled ? CYDS.Tone.link : CYDS.Tone.text3)
                Text(verbatim: cells[index])
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .padding(CYDS.Space.x2)
            .background(fillTone, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    .strokeBorder(strokeTone, lineWidth: isFilled ? 1.5 : 0.5)
            )
        }
        .buttonStyle(.plain)
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: isFilled)
        .accessibilityIdentifier("playkit.v11.bingo.cell.\(index)")
    }

    private func toggle(_ index: Int) {
        CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
            if filled.contains(index) {
                filled.remove(index)
                CYHaptics.selection.play()
            } else {
                filled.insert(index)
                let newLines = lineCount
                if newLines > previousLines {
                    CYHaptics.success.play()
                } else {
                    CYHaptics.impactLight.play()
                }
            }
            previousLines = lineCount
        }
    }
}

/// Collectible OLED-dark holographic sticker board with tap-to-place & progress counter.
@MainActor struct CYPlayKitStickerBookView: View {
    struct StickerItem: Identifiable, Equatable {
        let id: String
        let title: String
        let symbol: String
        let subtitle: String
    }

    let title: String
    let stickers: [StickerItem]
    var onComplete: ((String) -> Void)?

    @State private var placed: Set<String> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let defaultStickers: [StickerItem] = [
        .init(id: "cafe", title: String(localized: "playkit.v11.sticker.cafe.title", defaultValue: "Afternoon latte", comment: "Sticker book default sticker"), symbol: "cup.and.saucer.fill", subtitle: String(localized: "playkit.v11.sticker.cafe.subtitle", defaultValue: "Corner coffee stand", comment: "Sticker book default sticker subtitle")),
        .init(id: "vinyl", title: String(localized: "playkit.v11.sticker.vinyl.title", defaultValue: "Vinyl record", comment: "Sticker book default sticker"), symbol: "opticaldisc.fill", subtitle: String(localized: "playkit.v11.sticker.vinyl.subtitle", defaultValue: "Indie record shop", comment: "Sticker book default sticker subtitle")),
        .init(id: "neon", title: String(localized: "playkit.v11.sticker.neon.title", defaultValue: "Night neon", comment: "Sticker book default sticker"), symbol: "moon.stars.fill", subtitle: String(localized: "playkit.v11.sticker.neon.subtitle", defaultValue: "Old-street signs", comment: "Sticker book default sticker subtitle")),
        .init(id: "camera", title: String(localized: "playkit.v11.sticker.camera.title", defaultValue: "Film shutter", comment: "Sticker book default sticker"), symbol: "camera.aperture", subtitle: String(localized: "playkit.v11.sticker.camera.subtitle", defaultValue: "Light and shadow keepsake", comment: "Sticker book default sticker subtitle")),
        .init(id: "book", title: String(localized: "playkit.v11.sticker.book.title", defaultValue: "Pocket bookmark", comment: "Sticker book default sticker"), symbol: "book.closed.fill", subtitle: String(localized: "playkit.v11.sticker.book.subtitle", defaultValue: "Quiet bookshop", comment: "Sticker book default sticker subtitle")),
        .init(id: "tram", title: String(localized: "playkit.v11.sticker.tram.title", defaultValue: "City roam", comment: "Sticker book default sticker"), symbol: "tram.fill", subtitle: String(localized: "playkit.v11.sticker.tram.subtitle", defaultValue: "Memories along the line", comment: "Sticker book default sticker subtitle"))
    ]

    private static let tilts: [Double] = [-3, 2, -2, 2.5, -1.5, 3]

    init(
        title: String = String(localized: "playkit.v11.stickerBook.title", defaultValue: "My City Stickers", comment: "Sticker book default title"),
        stickers: [StickerItem] = Self.defaultStickers,
        onComplete: ((String) -> Void)? = nil
    ) {
        self.title = title
        self.stickers = stickers.isEmpty ? Self.defaultStickers : stickers
        self.onComplete = onComplete
    }

    private var progress: Double {
        Double(placed.count) / Double(max(1, stickers.count))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: title)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
                    Text(verbatim: "\(placed.count) / \(stickers.count)")
                        .cyText(.numericTitle, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                    Text("playkit.v11.stickerBook.hint")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
            }

            ProgressView(value: progress)
                .tint(CYDS.Tone.success)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CYDS.Space.x2), count: 3), spacing: CYDS.Space.x3) {
                ForEach(Array(stickers.enumerated()), id: \.element.id) { index, item in
                    stickerSlot(item, tilt: Self.tilts[index % Self.tilts.count])
                }
            }

            if placed.count == stickers.count {
                Button("playkit.v11.stickerBook.collect") {
                    CYHaptics.success.play()
                    onComplete?("stickers:\(placed.count)")
                }
                .buttonStyle(.cy(.primary))
                .accessibilityIdentifier("playkit.v11.stickerBook.complete")
            }
        }
        .padding(CYDS.Space.pageX)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .accessibilityIdentifier("playkit.v11.stickerBook")
    }

    private func stickerSlot(_ item: StickerItem, tilt: Double) -> some View {
        let isPlaced = placed.contains(item.id)
        let shape = RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
        return Button { place(item) } label: {
            VStack(spacing: CYDS.Space.x2) {
                Image(systemName: isPlaced ? item.symbol : "plus.circle.dashed")
                    .cyText(.pageTitle)
                    .foregroundStyle(isPlaced ? CYDS.Tone.text : CYDS.Tone.text3)
                (isPlaced ? Text(verbatim: item.title) : Text("playkit.v11.stickerBook.empty"))
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(isPlaced ? CYDS.Tone.text : CYDS.Tone.text3)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 108)
            .background(
                ZStack {
                    shape.fill(isPlaced ? CYDS.Tone.card : CYDS.Tone.bg)
                    if isPlaced {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    CYDS.Tone.link.opacity(0.24),
                                    CYDS.Tone.success.opacity(0.18),
                                    Color.white.opacity(0.10)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
            )
            .overlay(
                shape.strokeBorder(
                    isPlaced ? Color.white.opacity(0.28) : CYDS.Tone.hairline,
                    style: StrokeStyle(lineWidth: isPlaced ? 1.2 : 1, dash: isPlaced ? [] : [4, 4])
                )
            )
            .rotationEffect(.degrees(isPlaced && !reduceMotion ? tilt : 0))
            .scaleEffect(isPlaced ? 1 : 0.96)
        }
        .buttonStyle(.plain)
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: isPlaced)
        .accessibilityIdentifier("playkit.v11.sticker.\(item.id)")
    }

    private func place(_ item: StickerItem) {
        guard !placed.contains(item.id) else {
            CYHaptics.selection.play()
            return
        }
        CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
            placed.insert(item.id)
        }
        if placed.count == stickers.count {
            CYHaptics.success.play()
        } else {
            CYHaptics.impactLight.play()
        }
    }
}

/// High-contrast OLED-dark silent ordering / gesture display card for café/bar gameplay.
@MainActor struct CYPlayKitSilentOrderView: View {
    let eyebrow: String
    let orderDetail: String
    let presetOrders: [String]
    var onComplete: ((String) -> Void)?

    @State private var selectedOrder: String
    @State private var elapsedSeconds = 0
    @State private var gaveUp = false
    @State private var timerTask: Task<Void, Never>?

    init(
        eyebrow: String = String(localized: "playkit.v11.silentOrder.eyebrow", defaultValue: "Silent order · Staff witness", comment: "Silent order default eyebrow"),
        orderTitle: String = String(localized: "playkit.v11.silentOrder.orderTitle", defaultValue: "An iced Americano, please · Light ice", comment: "Silent order default order card"),
        orderDetail: String = String(localized: "playkit.v11.silentOrder.orderDetail", defaultValue: "No talking! Hold this high-contrast card up to the staff and order with gestures.", comment: "Silent order default rule"),
        presetOrders: [String] = [
            String(localized: "playkit.v11.silentOrder.preset.icedAmericano", defaultValue: "Iced Americano · Light ice", comment: "Silent order preset"),
            String(localized: "playkit.v11.silentOrder.preset.oatLatte", defaultValue: "Hot latte · Oat milk", comment: "Silent order preset"),
            String(localized: "playkit.v11.silentOrder.preset.sparkling", defaultValue: "Sparkling Americano · Add lemon", comment: "Silent order preset"),
            String(localized: "playkit.v11.silentOrder.preset.pourOver", defaultValue: "Pour-over · Staff pick", comment: "Silent order preset")
        ],
        onComplete: ((String) -> Void)? = nil
    ) {
        self.eyebrow = eyebrow
        self.orderDetail = orderDetail
        self.presetOrders = presetOrders.isEmpty ? [orderTitle] : presetOrders
        self._selectedOrder = State(initialValue: orderTitle)
        self.onComplete = onComplete
    }

    private var clockText: String {
        let mins = elapsedSeconds / 60
        let secs = elapsedSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var body: some View {
        VStack(spacing: CYDS.Space.x5) {
            VStack(spacing: CYDS.Space.x1) {
                Text(verbatim: eyebrow)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: orderDetail)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text3)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: CYDS.Space.x3) {
                Image(systemName: "hand.raised.fingers.spread.fill")
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: selectedOrder)
                    .cyText(.dataXL)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                (gaveUp ? Text("playkit.v11.silentOrder.spoke") : Text("playkit.v11.silentOrder.silent"))
                    .cyText(.meta)
                    .foregroundStyle(gaveUp ? CYDS.Tone.danger : CYDS.Tone.success)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CYDS.Space.x5)
            .padding(.vertical, CYDS.Space.x8)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
            )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(presetOrders, id: \.self) { item in
                        let isSelected = item == selectedOrder
                        Button {
                            CYHaptics.selection.play()
                            selectedOrder = item
                        } label: {
                            Text(verbatim: item)
                                .cyText(.caption, weight: .semibold)
                                .foregroundStyle(isSelected ? CYDS.Tone.onAccent : CYDS.Tone.text)
                                .padding(.horizontal, CYDS.Space.x3)
                                .frame(height: CYDS.Size.chip)
                                .background(isSelected ? CYDS.Tone.accent : CYDS.Tone.raised, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                Label {
                    Text("playkit.v11.silentOrder.elapsed \(clockText)")
                        .cyText(.meta, monospacedDigit: true)
                } icon: {
                    Image(systemName: "clock")
                }
                .foregroundStyle(CYDS.Tone.text2)
                Spacer()
            }

            HStack(spacing: CYDS.Space.x3) {
                Button("playkit.v11.silentOrder.giveUp") {
                    gaveUp = true
                    timerTask?.cancel()
                    CYHaptics.impactMedium.play()
                    onComplete?("giveup")
                }
                .buttonStyle(.cy(.secondary))
                .disabled(gaveUp)

                Button("playkit.v11.silentOrder.witnessed") {
                    timerTask?.cancel()
                    CYHaptics.success.play()
                    onComplete?(selectedOrder)
                }
                .buttonStyle(.cy(.primary))
            }
        }
        .padding(CYDS.Space.pageX)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .onAppear { startClock() }
        .onDisappear { timerTask?.cancel() }
        .accessibilityIdentifier("playkit.v11.silentOrder")
    }

    private func startClock() {
        timerTask?.cancel()
        timerTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                elapsedSeconds += 1
            }
        }
    }
}

/// OLED-dark sensory tasting note tag picker + mystery reveal card.
@MainActor struct CYPlayKitBlindTasteView: View {
    let eyebrow: String
    let title: String
    let notes: [String]
    let mysteryAnswer: String
    var onComplete: ((String) -> Void)?

    @State private var selectedNotes: Set<String> = []
    @State private var revealed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    /// Default notes stay Chinese tokens: the joined summary is matched (and, without server options,
    /// submitted) as is. Only their display goes through the catalog.
    private static let noteKeys: [String: String] = [
        "柑橘果酸": "playkit.v11.blindTaste.note.citrus", "焦糖坚果": "playkit.v11.blindTaste.note.caramel",
        "白花清香": "playkit.v11.blindTaste.note.floral", "黑巧尾韵": "playkit.v11.blindTaste.note.chocolate",
        "烟熏木质": "playkit.v11.blindTaste.note.smoky", "清甜茶感": "playkit.v11.blindTaste.note.tea"
    ]

    init(
        eyebrow: String = String(localized: "playkit.v11.blindTaste.eyebrow", defaultValue: "Eyes-closed taster · Blind tasting challenge", comment: "Blind taste default eyebrow"),
        title: String = String(localized: "playkit.v11.blindTaste.title", defaultValue: "Trust your first sip: pick the flavors you taste", comment: "Blind taste default title"),
        notes: [String] = ["柑橘果酸", "焦糖坚果", "白花清香", "黑巧尾韵", "烟熏木质", "清甜茶感"],
        mysteryAnswer: String = String(localized: "playkit.v11.blindTaste.mysteryAnswer", defaultValue: "Ethiopia · Washed, white florals and citrus", comment: "Blind taste default answer"),
        onComplete: ((String) -> Void)? = nil
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.notes = notes.isEmpty ? ["柑橘果酸", "焦糖坚果"] : notes
        self.mysteryAnswer = mysteryAnswer
        self.onComplete = onComplete
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: eyebrow)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: title)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
            }

            HStack(spacing: CYDS.Space.x2) {
                stepBadge(icon: "eye.slash.fill", label: "playkit.v11.blindTaste.step.closeEyes")
                stepBadge(icon: "cup.and.saucer.fill", label: "playkit.v11.blindTaste.step.sip")
                stepBadge(icon: "sparkles", label: "playkit.v11.blindTaste.step.pick")
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: CYDS.Space.x2), GridItem(.flexible(), spacing: CYDS.Space.x2)], spacing: CYDS.Space.x2) {
                ForEach(notes, id: \.self) { note in
                    let on = selectedNotes.contains(note)
                    Button { toggle(note) } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Image(systemName: on ? "checkmark.circle.fill" : "leaf")
                                .foregroundStyle(on ? CYDS.Tone.success : CYDS.Tone.text2)
                            Text(verbatim: noteLabel(note))
                                .cyText(.label, weight: .semibold)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(minHeight: 48)
                        .background(
                            (on ? CYDS.Tone.success.opacity(0.16) : CYDS.Tone.card),
                            in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                                .strokeBorder(on ? CYDS.Tone.success : CYDS.Tone.hairline, lineWidth: on ? 1.2 : 0.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(revealed)
                }
            }

            if revealed {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    Label {
                        Text("playkit.v11.blindTaste.answer")
                            .cyText(.caption, weight: .semibold)
                    } icon: {
                        Image(systemName: "sparkles")
                    }
                    .foregroundStyle(CYDS.Tone.success)

                    Text(verbatim: mysteryAnswer)
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)

                    Text("playkit.v11.blindTaste.record \(LocaleDisplay.list(selectedNotes.sorted().map(noteLabel), locale: locale))")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
                .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .accessibilityIdentifier("playkit.v11.blindTaste.reveal")
            }

            Button(revealed ? LocalizedStringKey("playkit.v11.blindTaste.submit") : LocalizedStringKey("playkit.v11.blindTaste.reveal")) {
                if revealed {
                    // Wire summary: PlayKitNewGameForms splits it on U+3001 to match the first pick.
                    onComplete?(selectedNotes.sorted().joined(separator: "\u{3001}"))
                } else {
                    CYHaptics.success.play()
                    CYMotion.animate(.morph, reduceMotion: reduceMotion) {
                        revealed = true
                    }
                }
            }
            .buttonStyle(.cy(.primary))
            .disabled(selectedNotes.isEmpty)
        }
        .padding(CYDS.Space.pageX)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .accessibilityIdentifier("playkit.v11.blindTaste")
    }

    private func noteLabel(_ note: String) -> String {
        Self.noteKeys[note].map { appLocalized(String.LocalizationValue($0), locale: locale) } ?? note
    }

    private func stepBadge(icon: String, label: LocalizedStringKey) -> some View {
        HStack(spacing: CYDS.Space.x1) {
            Image(systemName: icon)
            Text(label)
        }
        .cyText(.caption, weight: .medium)
        .foregroundStyle(CYDS.Tone.text2)
        .padding(.horizontal, CYDS.Space.x3)
        .frame(height: CYDS.Size.chip)
        .background(CYDS.Tone.raised, in: Capsule())
    }

    private func toggle(_ note: String) {
        CYHaptics.selection.play()
        CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
            if selectedNotes.contains(note) {
                selectedNotes.remove(note)
            } else {
                selectedNotes.insert(note)
            }
        }
    }
}

/// OLED-dark ambient audio / vinyl mood card with interactive equalizer bars & lyric prompt.
@MainActor struct CYPlayKitMusicCornerView: View {
    let eyebrow: String
    let trackTitle: String
    let artistLine: String
    let lyricPrompt: String
    let durationSeconds: Int
    var onComplete: ((String) -> Void)?

    @State private var isPlaying = false
    @State private var elapsedSeconds = 0
    @State private var eqPhase = 0
    @State private var playTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    private static let baseHeights: [CGFloat] = [12, 22, 30, 18, 36, 26, 40, 24, 34, 20, 28, 16, 12]

    init(
        eyebrow: String = String(localized: "playkit.v11.musicCorner.eyebrow", defaultValue: "Feel-good music corner", comment: "Music corner default eyebrow"),
        trackTitle: String = String(localized: "playkit.v11.musicCorner.trackTitle", defaultValue: "Rainy Night Corner Radio", comment: "Music corner default track"),
        artistLine: String = String(localized: "playkit.v11.musicCorner.artistLine", defaultValue: "The owner's secret playlist", comment: "Music corner default artist line"),
        lyricPrompt: String = String(localized: "playkit.v11.musicCorner.lyricPrompt", defaultValue: "Put on your headphones and listen to this melody by the window", comment: "Music corner default prompt"),
        durationSeconds: Int = 168,
        onComplete: ((String) -> Void)? = nil
    ) {
        self.eyebrow = eyebrow
        self.trackTitle = trackTitle
        self.artistLine = artistLine
        self.lyricPrompt = lyricPrompt
        self.durationSeconds = max(15, durationSeconds)
        self.onComplete = onComplete
    }

    private var progress: Double {
        min(1, Double(elapsedSeconds) / Double(durationSeconds))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: eyebrow)
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: trackTitle)
                    .cyText(.pageTitle)
                    .foregroundStyle(CYDS.Tone.text)
            }

            HStack(spacing: CYDS.Space.x4) {
                Button(action: togglePlayback) {
                    ZStack {
                        Circle()
                            .fill(CYDS.Tone.raised)
                            .frame(width: 64, height: 64)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                            )
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPlaying ? Text("playkit.v11.musicCorner.pause") : Text("playkit.v11.musicCorner.play"))

                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    equalizerRow
                    Text(verbatim: "\(artistLine) · \(formatTime(elapsedSeconds)) / \(formatTime(durationSeconds))")
                        .cyText(.caption, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                }
            }
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(CYDS.Tone.hairline, lineWidth: 0.5)
            )

            Text(verbatim: appQuoted(lyricPrompt, locale: locale))
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)

            ProgressView(value: progress)
                .tint(CYDS.Tone.link)

            Button("playkit.v11.musicCorner.checkIn") {
                stopPlayback()
                CYHaptics.success.play()
                onComplete?(trackTitle)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("playkit.v11.musicCorner.complete")
        }
        .padding(CYDS.Space.pageX)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .onDisappear { stopPlayback() }
        .accessibilityIdentifier("playkit.v11.musicCorner")
    }

    private var equalizerRow: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(0..<Self.baseHeights.count, id: \.self) { idx in
                let activeBar = Double(idx) / Double(Self.baseHeights.count) <= progress || isPlaying
                let height = barHeight(index: idx)
                Capsule()
                    .fill(activeBar ? CYDS.Tone.text : CYDS.Tone.raised)
                    .frame(width: 4, height: height)
            }
        }
        .frame(height: 40)
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: eqPhase)
    }

    private func barHeight(index: Int) -> CGFloat {
        guard isPlaying && !reduceMotion else {
            return Self.baseHeights[index] * 0.55
        }
        let shifted = (index + eqPhase) % Self.baseHeights.count
        return Self.baseHeights[shifted]
    }

    private func togglePlayback() {
        CYHaptics.impactLight.play()
        if isPlaying {
            stopPlayback()
        } else {
            isPlaying = true
            playTask?.cancel()
            playTask = Task {
                var ticks = 0
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    ticks += 1
                    eqPhase = ticks
                    if ticks.isMultiple(of: 4) {
                        elapsedSeconds = min(durationSeconds, elapsedSeconds + 1)
                        if elapsedSeconds >= durationSeconds {
                            isPlaying = false
                            return
                        }
                    }
                }
            }
        }
    }

    private func stopPlayback() {
        isPlaying = false
        playTask?.cancel()
        playTask = nil
    }

    private func formatTime(_ total: Int) -> String {
        String(format: "%d:%02d", total / 60, total % 60)
    }
}
