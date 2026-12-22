import SwiftUI

/// 圣诞寻树 / 圣诞颂歌 finale (mini-program `components/xmas-finale`: garland → card → done), drawn natively:
/// the stops hang as a row of photo baubles that light up one by one, then settle into one Christmas card
/// (photo grid, badges, date, city · route, and for the tree hunt the card number and claim code).
/// Reduce Motion: the card appears in its final state. No sound, no score, no share step (roadmap #3).
@MainActor struct NR2XmasFinaleView: View {
    let finale: PlayXmasFinale
    var elapsedText: String? = nil
    var replay: AnyView? = nil
    let onClose: () -> Void
    @State private var lit = 0
    @State private var showsCard = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var look: CYThemeLook { CYThemeLook(style: .stardust, palette: .xmas) }
    private var columns: Int { finale.tiles.count <= 4 ? 2 : 3 }

    var body: some View {
        let colors = look.colors
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Text("play.xmas.merry")
                        .font(.largeTitle.weight(.semibold)).fontDesign(.serif)
                        .foregroundStyle(colors.a.swiftUIColor)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("play.xmas.title")
                    if showsCard { card } else { garland }
                }
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .background(colors.bg.swiftUIColor.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("play.xmas.done", action: onClose).accessibilityIdentifier("play.xmas.close")
                }
            }
        }
        .cyThemeLook(look)
        .task { await reveal() }
        .accessibilityIdentifier("play.xmas.finale")
    }

    private var garland: some View {
        let colors = look.colors
        return VStack(spacing: 16) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(Array(finale.tiles.enumerated()), id: \.element.id) { index, tile in
                        VStack(spacing: 0) {
                            Rectangle().fill(colors.mute.swiftUIColor.opacity(0.6))
                                .frame(width: 1, height: CGFloat(20 + (index * 7) % 28))
                            photo(tile).frame(width: 64, height: 64).clipShape(Circle())
                                .overlay(Circle().stroke(colors.a.swiftUIColor.opacity(index < lit ? 1 : 0.2), lineWidth: 2))
                                .opacity(index < lit ? 1 : 0.35)
                        }
                        .accessibilityLabel(Text(verbatim: tile.name))
                    }
                }
                .padding(.horizontal, 4)
            }
            Button("play.xmas.makeCard") { withAnimation(.smooth) { showsCard = true } }
                .buttonStyle(CYLookButtonStyle(kind: .accent))
                .accessibilityIdentifier("play.xmas.makeCard")
        }
    }

    private var card: some View {
        let colors = look.colors
        return VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
                ForEach(finale.tiles) { tile in
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { photo(tile) }
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(alignment: .bottomLeading) {
                            if tile.earned, let badge = tile.badge {
                                Label(badge, systemImage: "seal.fill").font(.caption.weight(.semibold)).labelStyle(.titleAndIcon)
                                    .padding(4).background(.ultraThinMaterial, in: Capsule()).padding(4)
                            }
                        }
                        .accessibilityLabel(Text(verbatim: tile.name))
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: [finale.city, finale.route].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.headline)
                Text(verbatim: finale.date).font(.subheadline).foregroundStyle(colors.mute.swiftUIColor)
            }
            HStack(spacing: 20) {
                stat("\(finale.stops)", "play.xmas.stat.stops")
                if finale.shot > 0 { stat("\(finale.shot)", "play.xmas.stat.photos") }
                if !finale.badges.isEmpty { stat("\(finale.badges.count)", "play.xmas.stat.badges") }
                if let elapsedText { stat(elapsedText, "play.xmas.stat.time") }
            }
            if let serial = finale.serial, let code = finale.code {
                LabeledContent {
                    Text(verbatim: code).font(.body.monospaced().weight(.semibold)).textSelection(.enabled)
                } label: {
                    Text(verbatim: serial).font(.body.monospacedDigit())
                }
                .accessibilityIdentifier("play.xmas.code")
            }
            if let replay { replay }
        }
        .cyLookCard()
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("play.xmas.card")
    }

    private func stat(_ value: String, _ key: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.title3.bold()).monospacedDigit()
            Text(key).font(.caption).foregroundStyle(look.colors.mute.swiftUIColor)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func photo(_ tile: PlayXmasFinale.Tile) -> some View {
        if let raw = tile.imageURL, let url = PlayThemeServerFacts.coverURL(raw) {
            AsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { plate }
            }
        } else {
            plate
        }
    }
    private var plate: some View {
        ZStack {
            look.colors.card.swiftUIColor
            Image(systemName: "tree.fill").foregroundStyle(look.colors.b.swiftUIColor).accessibilityHidden(true)
        }
    }

    /// Baubles light every 110 ms (prototype `STEP_MS`), then the card; Reduce Motion skips to the card.
    private func reveal() async {
        guard !reduceMotion else { lit = finale.tiles.count; showsCard = true; return }
        for index in finale.tiles.indices {
            guard !Task.isCancelled else { return }
            try? await Task.sleep(for: .milliseconds(110))
            withAnimation(.easeOut(duration: 0.2)) { lit = index + 1 }
        }
    }
}

/// 我的圣诞卡 on this device (mini-program `xmas-cards.js`): one card per run, so reopening the finale keeps
/// the same number and claim code.
enum NR2XmasCardMemory {
    private static let key = "cy_xmas_cards_v1"
    static func card(runKey: String) -> (no: String, code: String, date: String)? {
        guard let rows = UserDefaults.standard.array(forKey: key) as? [[String: String]],
              let row = rows.first(where: { $0["runKey"] == runKey }),
              let no = row["no"], let code = row["code"], let date = row["date"] else { return nil }
        return (no, code, date)
    }
    static func save(runKey: String, finale: PlayXmasFinale) {
        guard let no = finale.serial, let code = finale.code, card(runKey: runKey) == nil else { return }
        var rows = (UserDefaults.standard.array(forKey: key) as? [[String: String]]) ?? []
        rows.append(["runKey": runKey, "no": no, "code": code, "date": finale.date])
        UserDefaults.standard.set(Array(rows.suffix(50)), forKey: key)
    }
}
