import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// ui-1 roam-tab · A2 (design/ui1-1222 `ui1-roam/index.html`, `.pct` `.let` `.st4` `.sea` `.tl3`): the mini-program
// passport — percent of streets walked, today's letter, four totals, the season strip, three picture tiles.
// Live values only: a total the server does not send is left out (never 0, never a dash); the percent has no server
// source yet, so it shows only on sample data (previews / CheinHost). The old red seal book is not drawn on this tab.

struct RoamPassportPane: View {
    /// A live provider is registered (false in previews, CheinHost and tests: sample data, Debug only).
    let live: Bool
    /// Server totals; nil until read or when the read failed.
    let passport: L01LivePassport?
    var loading = false
    /// `passport-no-stamps`: the prototype state without a season book.
    var noStamps = false
    /// Signed out (`xcx-roam-root.js` `passport('signed-out')`): today's letter and the three tiles only; every tile
    /// opens 登录. No percent, no totals, no season strip.
    var guest = false
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var book: L01LiveStampBook?
    @State private var taps = 0

    private struct Total: Identifiable {
        let id: String
        let value: String
        let label: CheinCopy
    }

    private var totals: [Total] {
        let labels = Dictionary(uniqueKeysWithValues: L01Fixtures.passportStats.map { ($0.id, $0.label) })
        func make(_ id: String, _ value: String?) -> Total? {
            guard let value, let label = labels[id] else { return nil }
            return Total(id: id, value: value, label: label)
        }
        if live {
            guard let passport else { return [] }
            return [
                make("trips", passport.trips.map { "\($0)" }),
                make("shops", passport.shops.map { "\($0)" }),
                make("days", passport.days.map { "\($0)" }),
                make("km", passport.kilometers.map { String(format: "%.1f", $0) })
            ].compactMap { $0 }
        }
        #if DEBUG
        // A2 sample: 14 漫游 · 9 探店 · 11 活跃日 · 38.2 公里.
        return [make("trips", "14"), make("shops", "9"), make("days", "11"), make("km", "38.2")].compactMap { $0 }
        #else
        return []
        #endif
    }

    /// `.pct` + `.sub2`: only where a value exists (sample data); the server sends no percent yet.
    private var percent: (value: String, line: CheinCopy)? {
        #if DEBUG
        if !live {
            return ("12.4", CheinCopy(zh: "走过的街 · 6 条走完 · 圈住 2 块", en: "Streets walked · 6 finished · 2 enclosed"))
        }
        #endif
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if loading {
                loadingHead
            } else if !guest, let percent {
                percentHead(percent.value, percent.line)
            }
            // 今天的信 has no live source: its three riddles are fixed sample lines (Shanghai streets), so a live pane leaves it out.
            if !live {
                RoamPassportLetter()
                    .padding(.top, 14)
            }
            if loading {
                // `tot(['—', '—', '—', '—'])`.
                totalsRow(L01Fixtures.passportStats.map { Total(id: $0.id, value: "—", label: $0.label) })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "正在读取漫游护照", en: "Loading roam passport").text(lang)))
            } else {
                if !guest, !totals.isEmpty { totalsRow(totals) }
                if !guest, let book, !noStamps, !book.seals.isEmpty {
                    RoamSeasonStrip(book: book) {
                        taps += 1
                        session.open("stamp-set")
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 16)
                }
                tiles
            }
        }
        // The tabs' 44 pt target stands 13 pt under their line at the usual sizes (`margin:-13px 0`).
        .padding(.top, typeSize.isAccessibilitySize ? 0 : -RoamTabTokens.tabOverhang)
        .padding(.bottom, CheinSpace.rowHeight + CheinSpace.titleToContent)
        .task { await loadBook() }
        .cheinHaptic(.light, trigger: taps)
    }

    private func loadBook() async {
        guard !guest else { return }
        guard live else {
            #if DEBUG
            book = RoamSeasonSample.book
            #endif
            return
        }
        guard let provider = L01Live.provider, provider.l01IsSignedIn else { return }
        if case .loaded(let profile) = await provider.l01Profile() {
            book = profile.stampBook
        }
    }

    /// From xxxLarge on "Exploration" (95 pt) is wider than a third of a 320 pt screen (89 pt) and "1234.5" than a
    /// quarter, so the tiles scroll and the totals stand under each other, as at the accessibility sizes.
    private var largeWords: Bool { typeSize >= .xxxLarge }

    private func percentHead(_ value: String, _ line: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: value)
                    .font(.cheinFigure(RoamTabTokens.percent, weight: .bold, relativeTo: .largeTitle).monospacedDigit())
                    .tracking(-1.5)
                Text(verbatim: "%")
                    .font(.cheinFigure(RoamTabTokens.percentSign, weight: .bold, relativeTo: .title))
            }
            .foregroundStyle(RoamTabTokens.ink)
            L01Text(line)
                .font(.chein(.footnote))
                .foregroundStyle(RoamTabTokens.mute)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 14)
        .accessibilityElement(children: .combine)
    }

    private var loadingHead: some View {
        percentHead("00.0", CheinCopy(zh: "走过的街", en: "Streets walked"))
            .redacted(reason: .placeholder)
            .accessibilityHidden(true)
    }

    /// `.st4`: four equal columns, 20 pt bold figures, 11 pt labels. With large words one total under the
    /// other: a quarter of the width breaks a figure.
    private func totalsRow(_ items: [Total]) -> some View {
        let layout = largeWords
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        return layout {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: item.value)
                        .font(.chein(.title3, weight: .bold).monospacedDigit())
                        .foregroundStyle(RoamTabTokens.ink)
                    L01Text(item.label)
                        .font(.chein(.caption))
                        .foregroundStyle(RoamTabTokens.mute)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 16)
    }

    /// `.u1-tl3`: 漫游记录 / 集邮册 / 探索目标, three picture tiles across the width with the name under each, so the
    /// third is never cut at the edge. With large words a row that scrolls, for the names.
    @ViewBuilder private var tiles: some View {
        if largeWords {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(L01Fixtures.passportTiles) { tile in
                        tileButton(tile) {
                            CheinPicture(Self.picture(tile.id))
                                .frame(width: RoamTabTokens.tile, height: RoamTabTokens.tile)
                        }
                    }
                }
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .padding(.top, 16)
        } else {
            HStack(alignment: .top, spacing: 10) {
                ForEach(L01Fixtures.passportTiles) { tile in
                    tileButton(tile) {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { CheinPicture(Self.picture(tile.id)) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 16)
        }
    }

    private func tileButton<Art: View>(_ tile: L01Fixtures.PassTile, @ViewBuilder art: () -> Art) -> some View {
        let picture = art()
        return Button {
            taps += 1
            session.open(Self.tilePage(tile.page, guest: guest))
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                picture
                    .background(RoamTabTokens.tileGround)
                    .clipShape(RoundedRectangle(cornerRadius: RoamTabTokens.cardRadius, style: .continuous))
                tileName(tile.title)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(RoamTabTokens.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(tile.title.text(lang)))
    }

    /// The name under a tile. With large words the tile's width breaks its words, so it stands on one line and
    /// the row scrolls further.
    @ViewBuilder private func tileName(_ title: CheinCopy) -> some View {
        if largeWords {
            L01Text(title)
                .fixedSize()
                .frame(minWidth: RoamTabTokens.tile, alignment: .leading)
        } else {
            L01Text(title)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Where a tile goes: its page, or 登录 while signed out (`tileOn` in xcx-roam-root.js).
    static func tilePage(_ page: String, guest: Bool) -> String {
        guest ? "login" : page
    }

    static func picture(_ id: String) -> String {
        switch id {
        case "history": return "roam-journey/ui1/tile-log.jpg"
        case "stamp": return "roam-journey/ui1/tile-album.jpg"
        default: return "roam-journey/ui1/tile-goals.jpg"
        }
    }
}

/// `.let`: 今天的信 — badge, title, three riddles numbered 一 二 三 on hairlines.
struct RoamPassportLetter: View {
    @ScaledMetric(relativeTo: .subheadline) private var badge: CGFloat = RoamTabTokens.letterBadge

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "cat.fill")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(RoamTabTokens.ink)
                    .frame(width: badge, height: badge)
                    .background(RoamTabTokens.badge, in: Circle())
                    .accessibilityHidden(true)
                L01Text(CheinCopy(zh: "今天的信", en: "Today's letter"))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(RoamTabTokens.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(Array(L01Fixtures.introRiddles.enumerated()), id: \.offset) { index, riddle in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: ["一", "二", "三"][index])
                        .font(.chein(.footnote))
                        .foregroundStyle(RoamTabTokens.mute)
                        .frame(minWidth: 14, alignment: .leading)
                        .accessibilityHidden(true)
                    L01Text(riddle)
                        .font(.chein(.footnote))
                        .foregroundStyle(RoamTabTokens.ink)
                        .lineSpacing(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, 9)
                .overlay(alignment: .top) {
                    Rectangle().fill(RoamTabTokens.rule).frame(height: 1)
                }
                .padding(.top, 9)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoamTabTokens.panel, in: RoundedRectangle(cornerRadius: RoamTabTokens.panelRadius, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .contain)
    }
}

#if DEBUG
#Preview("漫游护照 · 小程序护照") {
    ScrollView {
        RoamPassportPane(live: false, passport: nil)
    }
    .environmentObject(L01Session())
    .background(RoamTabTokens.ground)
    .preferredColorScheme(.dark)
}

#Preview("漫游护照 · 读取中") {
    ScrollView {
        RoamPassportPane(live: false, passport: nil, loading: true)
    }
    .environmentObject(L01Session())
    .background(RoamTabTokens.ground)
    .preferredColorScheme(.dark)
}
#endif
