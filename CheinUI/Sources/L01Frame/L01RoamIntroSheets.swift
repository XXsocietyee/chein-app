import CheinAssets
import CheinDesign
import SwiftUI

/// 漫游 intro pieces from `proto/pages/roam-journey/xcx-roam-root.js` (`banners`, `passport`, `overlayIntro`, the
/// `tasks` overlay) and the R4 护照 segment (`zzzz-r4-1219f.js`, `P.roamPassport` in the 漫游 tab).
enum L01RoamIntroStates {
    /// States drawn on the 漫游护照 segment.
    static let passportTab: Set<String> = ["passport", "passport-loading", "passport-error", "passport-tile", "tasks"]
    /// States drawn on the 开始漫游 segment (band, tickets and the entry sheets over them).
    static let startTab: Set<String> = [
        "city", "fold", "locate", "loc-error", "continue", "teams-live", "card-map", "card-teams",
        "entry-activity", "entry-joined", "entry-team", "entry-place", "entry-sources"
    ]
}

// MARK: - sample data (prototype `CITY`, `RIDDLES`, the R4 seal book)

extension L01Fixtures {
    /// `CITY` in xcx-roam-root.js: 本城推荐 place cards.
    struct IntroPlace: Identifiable {
        let id: String
        let name: CheinCopy
        let category: CheinCopy
        let reason: CheinCopy
        let picture: String
    }

    static let introCity: [IntroPlace] = [
        IntroPlace(id: "shanyin", name: CheinCopy(zh: "山阴路", en: "Shanyin Road"), category: CheinCopy(zh: "宝藏街道", en: "Hidden-gem street"),
                   reason: CheinCopy(zh: "看里弄与老公寓的门窗细节，把阅读上海的起点放在居民日常里。",
                                     en: "Look at the doors and windows of the lanes and old apartments, and start reading Shanghai from daily life."),
                   picture: "shanghai-slice.jpg"),
        IntroPlace(id: "luxun-park", name: CheinCopy(zh: "鲁迅公园", en: "Lu Xun Park"), category: CheinCopy(zh: "公园绿地", en: "Park"),
                   reason: CheinCopy(zh: "在树荫与湖边走一段，听听居民合唱，再接着逛周边的文学街巷。",
                                     en: "Walk under the trees by the lake, listen to the residents' choir, then wander the literary lanes nearby."),
                   picture: "fe-night.jpg"),
        IntroPlace(id: "uchiyama", name: CheinCopy(zh: "1927·鲁迅与内山纪念书局", en: "1927 Lu Xun & Uchiyama Memorial Bookstore"),
                   category: CheinCopy(zh: "推荐店铺", en: "Recommended shop"),
                   reason: CheinCopy(zh: "在老书店延续出的阅读空间里，翻翻海派文化与文学主题的书。",
                                     en: "In a reading room grown from an old bookshop, browse books on Shanghai culture and literature."),
                   picture: "flavor-tour.jpg")
    ]

    /// `RIDDLES`: 今天的信.
    static let introRiddles: [CheinCopy] = [
        CheinCopy(zh: "有条路，名字里藏着一个省。把它从头走到尾。", en: "One road hides a province in its name. Walk it end to end."),
        CheinCopy(zh: "绕着藏书最多的那栋楼走一整圈。", en: "Walk a full loop around the building with the most books."),
        CheinCopy(zh: "找一条没有出口的弄堂，走到底。", en: "Find a lane with no way out and walk to its end.")
    ]

    /// R4 `.r4-book`: 12 places, the first 7 stamped.
    struct IntroSeal: Identifiable {
        let glyph: String
        let name: CheinCopy
        var id: String { glyph }
    }

    static let introBook: [IntroSeal] = [
        IntroSeal(glyph: "源", name: CheinCopy(zh: "外滩源", en: "Rockbund")),
        IntroSeal(glyph: "邮", name: CheinCopy(zh: "邮政大楼", en: "Post Office Building")),
        IntroSeal(glyph: "湾", name: CheinCopy(zh: "苏河湾", en: "Suhe Bay")),
        IntroSeal(glyph: "渡", name: CheinCopy(zh: "外白渡桥", en: "Garden Bridge")),
        IntroSeal(glyph: "仓", name: CheinCopy(zh: "四行仓库", en: "Sihang Warehouse")),
        IntroSeal(glyph: "园", name: CheinCopy(zh: "豫园", en: "Yu Garden")),
        IntroSeal(glyph: "庙", name: CheinCopy(zh: "城隍庙", en: "City God Temple")),
        IntroSeal(glyph: "书", name: CheinCopy(zh: "苏州河书店", en: "Suzhou Creek Bookshop")),
        IntroSeal(glyph: "门", name: CheinCopy(zh: "老门柱", en: "Old gate post")),
        IntroSeal(glyph: "楼", name: CheinCopy(zh: "和平饭店", en: "Peace Hotel")),
        IntroSeal(glyph: "乍", name: CheinCopy(zh: "乍浦路桥", en: "Zhapu Road Bridge")),
        IntroSeal(glyph: "香", name: CheinCopy(zh: "香港路", en: "Hong Kong Road"))
    ]

    static let introBookEarned = 7
}

enum L01RoamIntroMetric {
    /// `.xcx-fogh.sk`: the skeleton figure and line.
    static let fogFigureWidth: CGFloat = 150
    static let fogFigureHeight: CGFloat = 68
    static let fogLineWidth: CGFloat = 250
    static let fogLineHeight: CGFloat = 14
    /// `.xcx-letter .cat` 36 pt, `.rd i` 22 pt.
    static let letterCat: CGFloat = 36
    static let letterIndex: CGFloat = 22
    /// `.r4-book` seals.
    static let seal: CGFloat = 42
    /// `.r4-pptrips` stamp card, picture inside a 7 pt paper border.
    static let tripWidth: CGFloat = 200
    static let tripPictureWidth: CGFloat = 186
    static let tripPictureHeight: CGFloat = 136
    /// `.r4-ppl .r4-li.img` 44 pt well.
    static let rowWell: CGFloat = 44
    static let rowMin: CGFloat = 60
    /// `.xcx-sum img` 72 pt.
    static let summaryThumb: CGFloat = 72
    /// `.xcx-empty` heights: 72 pt in the activity sheet, 180 pt in 官方活动任务.
    static let liveEmpty: CGFloat = 72
    static let tasksEmpty: CGFloat = 180
    /// `.xcx-open`: min-height 320, picture 52 % of the 370 pt card.
    static let openMin: CGFloat = 320
    static let openArt: CGFloat = 192
    /// Place sheet pin disc.
    static let pinDisc: CGFloat = 32
}

// MARK: - banners

/// `.xcx-note`: a dark card with a bold title, one grey line and one white capsule action.
struct L01RoamIntroNote: View {
    let title: CheinCopy
    let detail: CheinCopy
    let action: CheinCopy
    let perform: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            L01Text(title)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(detail)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            CheinButton(action.text(lang), action: perform)
                .padding(.top, CheinRadius.s)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

// MARK: - passport (xcx `passport()`)

/// `.xcx-fogh`: 0.0 % of streets walked, or its skeleton while the passport reads.
struct L01RoamIntroFogHead: View {
    let skeleton: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if skeleton {
                CheinRadius.continuous(CheinRadius.xs)
                    .fill(CheinColor.secondaryFill)
                    .frame(width: L01RoamIntroMetric.fogFigureWidth, height: L01RoamIntroMetric.fogFigureHeight)
                CheinRadius.continuous(CheinRadius.xs)
                    .fill(CheinColor.secondaryFill)
                    .frame(width: L01RoamIntroMetric.fogLineWidth, height: L01RoamIntroMetric.fogLineHeight)
                    .padding(.top, 4)
            } else {
                (Text(verbatim: "0.0")
                    .font(.cheinFigure(68, weight: .heavy, relativeTo: .largeTitle))
                 + Text(verbatim: "%")
                    .font(.cheinFigure(30, weight: .heavy, relativeTo: .title)))
                    .foregroundStyle(CheinColor.textPrimary)
                    .monospacedDigit()
                L01Text(CheinCopy(zh: "走过的街 · 0 条走完 · 圈住 0 块", en: "Streets walked · 0 finished · 0 blocks enclosed"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side + 9)
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(skeleton)
    }
}

/// `.xcx-letter`: 今天的信 — the cat, three riddles.
struct L01RoamIntroLetter: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Text(verbatim: "🐈")
                    .font(.chein(.body))
                    .frame(width: L01RoamIntroMetric.letterCat, height: L01RoamIntroMetric.letterCat)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    L01Text(CheinCopy(zh: "今天的信", en: "Today's letter"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "三个谜，解哪个都行", en: "Three riddles, solve any one"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            ForEach(Array(L01Fixtures.introRiddles.enumerated()), id: \.offset) { index, riddle in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: lang == .en ? "\(index + 1)" : ["一", "二", "三"][index])
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: L01RoamIntroMetric.letterIndex, height: L01RoamIntroMetric.letterIndex)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .accessibilityHidden(true)
                    L01Text(riddle)
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, CheinRadius.s)
                .overlay(alignment: .top) {
                    Rectangle().fill(CheinColor.textPrimary.opacity(0.08)).frame(height: 0.5)
                }
                .padding(.top, 10)
            }
        }
        .padding(.horizontal, 15)
        .padding(.top, 15)
        .padding(.bottom, 4)
        .background(CheinColor.surface, in: CheinRadius.continuous(19))
        .padding(.horizontal, 17)
        .padding(.top, 15)
        .padding(.bottom, 4)
        .accessibilityElement(children: .contain)
    }
}

/// `passport('passport-loading')`: skeleton fog header, the letter, dashes for the four totals.
struct L01RoamIntroPassportLoading: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01RoamIntroFogHead(skeleton: true)
            L01RoamIntroLetter()
            HStack(alignment: .top, spacing: 0) {
                ForEach(L01Fixtures.passportStats) { stat in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "—")
                            .font(.chein(.largeTitle, weight: .heavy).italic())
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(stat.label)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .padding(.top, CheinRadius.s)
            .accessibilityElement()
            .accessibilityLabel(Text(CheinCopy(zh: "正在读取漫游护照", en: "Loading Roam Passport").text(lang)))
        }
        .padding(.bottom, CheinSpace.rowHeight + CheinSpace.titleToContent)
    }
}

/// `.xcx-open` (`passport('passport-tile')`): the light 漫游记录 card, art centred, bold title and count under it.
struct L01RoamIntroOpenCard: View {
    var body: some View {
        VStack(spacing: 0) {
            CheinPicture(L01Pictures.aPassportIcon("history"), mode: .fit)
                .frame(width: L01RoamIntroMetric.openArt, height: L01RoamIntroMetric.openArt)
                .padding(.bottom, CheinSpace.side)
            L01Text(CheinCopy(zh: "漫游记录", en: "Roam history"))
                .font(.chein(.title2, weight: .heavy))
                .foregroundStyle(CheinColor.ground)
            L01Text(CheinCopy(zh: "3 次已完成旅程", en: "3 journeys completed"))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.ground.opacity(0.62))
                .padding(.top, 6)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: L01RoamIntroMetric.openMin)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.l)
        .background(CheinPaper.stampPaper, in: CheinRadius.continuous(CheinRadius.l))
        .accessibilityHidden(true)
    }
}

// MARK: - passport (R4 `P.roamPassport` in the 漫游 tab)

/// The R4 护照 segment: the 城市护照 seal book, four totals, 我的 rows and the 去走走 stamp cards (sample data).
struct L01RoamIntroCityPassport: View {
    /// 官方活动 (`{ state: 'tasks' }` on the roam root).
    let onTasks: () -> Void
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            book
                .padding(.top, 8)
            CheinPaperStats([
                CheinPaperStat(CheinCopy(zh: "次漫游", en: "roams").text(lang), value: "4") { session.open("roam-history") },
                CheinPaperStat(CheinCopy(zh: "公里", en: "km").text(lang), value: "12.6", unit: "km") { session.open("roam-history") },
                CheinPaperStat(CheinCopy(zh: "家店", en: "shops").text(lang), value: "7") { session.open("roam-nearby") },
                CheinPaperStat(CheinCopy(zh: "活跃日", en: "active days").text(lang), value: "5") { session.open("tools-monthly-recap") }
            ], size: 26)
            .padding(.horizontal, CheinSpace.side - CheinPaper.side)
            .padding(.top, 26)
            CheinPaperGroupTitle(CheinCopy(zh: "我的", en: "Mine").text(lang))
            CheinPaperList(radius: 26, side: CheinSpace.side) {
                row("roam-journey/passport/history.png", CheinCopy(zh: "漫游记录", en: "Roam history"), "4 " + CheinCopy(zh: "次", en: "times").text(lang)) {
                    session.open("roam-history", fromCard: true)
                }
                row("roam-journey/passport/stamp.png", CheinCopy(zh: "集邮册", en: "Stamp album"), "7 " + CheinCopy(zh: "张", en: "stamps").text(lang), divider: true) {
                    session.open("p3-stamp-album", fromCard: true)
                }
                row("roam-journey/passport/goals.png", CheinCopy(zh: "探索目标", en: "Exploration goals"), "2 / 5", divider: true) {
                    session.open("tools-goals", fromCard: true)
                }
            }
            CheinPaperSection(CheinCopy(zh: "去走走", en: "Go explore").text(lang), top: 32, side: CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    trip(0, CheinCopy(zh: "官方活动", en: "Official event"), CheinCopy(zh: "限时任务与奖励", en: "Timed tasks and rewards"),
                         "roam-journey/passport/event.webp", action: onTasks)
                    trip(1, CheinCopy(zh: "官方路线", en: "Official route"), CheinCopy(zh: "6 条路线", en: "6 routes"),
                         "roam-journey/passport/routes.webp") { session.open("official-routes", fromCard: true) }
                    trip(2, CheinCopy(zh: "发现附近店铺", en: "Discover nearby shops"), CheinCopy(zh: "现在能去哪", en: "Where you can go now"),
                         "roam-journey/passport/discover.webp") { session.open("roam-nearby", fromCard: true) }
                }
                .scrollTargetLayout()
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 8)
            }
            .scrollTargetBehavior(.viewAligned)
        }
        .padding(.bottom, CheinSpace.rowHeight + CheinSpace.titleToContent)
    }

    /// `.r4-book`: kicker + serif title + `7 / 12`, a 6-column grid of seals with names, then 下一枚 ›.
    private var book: some View {
        let places = L01Fixtures.introBook
        let earned = L01Fixtures.introBookEarned
        let next = places[min(earned, places.count - 1)]
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    L01Text(CheinCopy(zh: "上海 · 探索者", en: "Shanghai · explorer"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.accent)
                    L01Text(CheinCopy(zh: "城市护照", en: "City Passport"))
                        .font(.cheinSerif(28, relativeTo: .title))
                        .foregroundStyle(CheinPaper.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                (Text(verbatim: "\(earned)")
                    .font(.chein(.title2, weight: .bold))
                    .foregroundColor(CheinPaper.accent)
                 + Text(verbatim: " / \(places.count)")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundColor(CheinPaper.ink2))
                    .monospacedDigit()
                    .accessibilityLabel(Text(CheinCopy(zh: "已盖 \(earned) 枚，共 \(places.count) 枚", en: "\(earned) of \(places.count) stamped").text(lang)))
            }
            .padding(.bottom, 16)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 14) {
                ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                    seal(place, index: index, earned: earned)
                }
            }
            Button {
                session.open("roam-start")
            } label: {
                HStack(spacing: 12) {
                    L01Text(CheinCopy(zh: "下一枚 · " + next.name.zh, en: "Next · " + next.name.en))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    HStack(spacing: 4) {
                        Text(verbatim: "1.2 km")
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                }
                .padding(.top, 14)
                .padding(.bottom, 12)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(CheinSealPressStyle(fade: true))
            .overlay(alignment: .top) { CheinPaper.line.frame(height: 0.5).accessibilityHidden(true) }
            .padding(.top, 16)
        }
        .padding(.top, 20)
        .padding(.horizontal, 18)
        .padding(.bottom, 6)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .padding(.horizontal, CheinSpace.side)
    }

    private func seal(_ place: L01Fixtures.IntroSeal, index: Int, earned: Int) -> some View {
        let stamped = index < earned
        let isNext = index == earned
        return Button {
            if stamped {
                session.toast(CheinCopy(zh: place.name.zh + " · 已盖印", en: place.name.en + " · stamped"))
            } else if isNext {
                session.open("roam-start")
            } else {
                session.toast(CheinCopy(zh: place.name.zh + " · 还没去过", en: place.name.en + " · not visited yet"))
            }
        } label: {
            VStack(spacing: 6) {
                L01RoamIntroSeal(glyph: place.glyph, stamped: stamped, next: isNext)
                L01Text(place.name)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityLabel(Text(place.name.text(lang) + " · " + (stamped
            ? CheinCopy(zh: "已盖印", en: "stamped")
            : (isNext ? CheinCopy(zh: "下一枚", en: "next") : CheinCopy(zh: "还没去过", en: "not visited yet"))).text(lang)))
    }

    /// `.r4-ppl` row: 44 pt cream well with the 3D picture, 17 pt title, trailing value, chevron.
    private func row(_ picture: String, _ title: CheinCopy, _ value: String, divider: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                CheinPicture(picture, mode: .fit)
                    .padding(5)
                    .frame(width: L01RoamIntroMetric.rowWell, height: L01RoamIntroMetric.rowWell)
                    .background(CheinPaper.cream, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                L01Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(verbatim: value)
                    .font(.chein(.subhead))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: L01RoamIntroMetric.rowMin, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperA1RowPress())
        .overlay(alignment: .top) {
            if divider {
                Rectangle()
                    .fill(CheinPaper.line)
                    .frame(height: 0.5)
                    .padding(.leading, 68)
                    .accessibilityHidden(true)
            }
        }
    }

    /// `.r4-pptrips`: perforated stamp card (±1° tilt), 17 pt semibold title, one 14 pt line.
    private func trip(_ index: Int, _ title: CheinCopy, _ sub: CheinCopy, _ cover: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                CheinPaperStamp(border: 7, hole: 4, pitch: 12) {
                    CheinPicture(cover)
                        .frame(width: L01RoamIntroMetric.tripPictureWidth, height: L01RoamIntroMetric.tripPictureHeight)
                }
                .rotationEffect(.degrees(index % 2 == 0 ? -1 : 1))
                L01Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(1)
                    .padding(.top, 10)
                L01Text(sub)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(1)
            }
            .frame(width: L01RoamIntroMetric.tripWidth, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinSealPressStyle())
        .accessibilityLabel(Text(title.text(lang) + " " + sub.text(lang)))
    }
}

/// R4 `.r4-seal`: stamped cinnabar square, the next one dashed in the accent, the rest a faint outline.
private struct L01RoamIntroSeal: View {
    let glyph: String
    let stamped: Bool
    let next: Bool

    var body: some View {
        let size = L01RoamIntroMetric.seal
        let shape = RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
        Text(verbatim: glyph)
            .font(.cheinSerif(size * 0.56, relativeTo: .body))
            .dynamicTypeSize(.large)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(stamped ? CheinPaper.onSeal : (next ? CheinPaper.accent : CheinPaper.ink3))
            .frame(width: size, height: size)
            .background {
                if stamped {
                    shape.fill(CheinPaper.seal)
                } else if next {
                    shape.strokeBorder(CheinPaper.accent, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                } else {
                    shape.strokeBorder(CheinPaper.line, lineWidth: 1.5)
                }
            }
            .overlay {
                if stamped {
                    RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                        .strokeBorder(CheinPaper.onSeal.opacity(0.55), lineWidth: max(1, size * 0.035))
                        .padding(size * 0.07)
                }
            }
            .rotationEffect(.degrees(stamped ? -2 : 0))
            .accessibilityHidden(true)
    }
}

// MARK: - entry sheets (`overlayIntro`)

/// Which `overlayIntro` sheet a state shows; `entry-place` and `entry-sources` are one sheet (sources open or not).
struct L01RoamIntroEntry: Identifiable {
    let state: String

    init?(state: String) {
        guard ["entry-activity", "entry-joined", "entry-team", "entry-place", "entry-sources"].contains(state) else { return nil }
        self.state = state
    }

    var id: String { state == "entry-sources" ? "entry-place" : state }

    /// The prototype's close target (`sheet(title, body, close)`).
    var parent: String {
        switch state {
        case "entry-team": return "entry-activity"
        case "entry-place", "entry-sources": return "city"
        default: return "normal"
        }
    }
}

struct L01RoamIntroEntrySheet: View {
    let entry: L01RoamIntroEntry
    let sourcesOpen: Bool
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    private var detents: Set<PresentationDetent> {
        switch entry.state {
        case "entry-team": return [.fraction(0.36)]
        case "entry-place", "entry-sources": return [.fraction(0.46), .large]
        default: return [.fraction(0.76), .large]
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch entry.state {
                    case "entry-team": team
                    case "entry-place", "entry-sources": place
                    default: activity(joined: entry.state == "entry-joined")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(CheinColor.sheet)
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang)) {
                session.setState("roam", entry.parent)
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.sheet)
    }

    private func heading(_ title: CheinCopy) -> some View {
        L01Text(title)
            .font(.chein(.title3, weight: .heavy))
            .foregroundStyle(CheinColor.textPrimary)
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, CheinRadius.xs)
    }

    /// Leave the sheet, then open a page (the sheet would otherwise stay over the pushed page).
    private func leave(to page: String, params: [String: String] = [:]) {
        session.setState("roam", "normal")
        session.open(page, params: params)
    }

    // MARK: entry-activity / entry-joined

    private func activity(joined: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(CheinCopy(zh: "山阴路城市散步", en: "Shanyin Road city walk"))
            // `.xcx-sum`: map thumbnail, title, when · where.
            HStack(spacing: 10) {
                CheinPicture(L01Pictures.darkMap)
                    .frame(width: L01RoamIntroMetric.summaryThumb, height: L01RoamIntroMetric.summaryThumb)
                    .clipShape(CheinRadius.continuous(10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    L01Text(CheinCopy(zh: "山阴路城市散步", en: "Shanyin Road city walk"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "周六 14:00 · 虹口", en: "Sat 14:00 · Hongkou"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(CheinColor.raised, in: CheinRadius.continuous(14))
            .accessibilityElement(children: .combine)
            .padding(.top, 4)
            if !joined {
                CheinButton(CheinCopy(zh: "去报名", en: "Sign up").text(lang)) {
                    leave(to: "activity-detail", params: ["id": "shanyin"])
                }
                .padding(.top, CheinSpace.side)
            }
            L01Text(CheinCopy(zh: "12 人参加", en: "12 going"))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.top, 10)
            section(CheinCopy(zh: "一起参加 · 1 队正在招募", en: "Join together · 1 team recruiting"))
            Button {
                session.setState("roam", "entry-team")
            } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        L01Text(CheinCopy(zh: "周末小队", en: "Weekend squad"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(CheinCopy(zh: "2/6人 · 队长审核", en: "2/6 · captain approves"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    L01Text(joined ? CheinCopy(zh: "申请加入", en: "Ask to join") : CheinCopy(zh: "报名后申请", en: "Sign up first"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .multilineTextAlignment(.leading)
                .padding(CheinRadius.s)
                .background(CheinColor.raised, in: CheinRadius.continuous(14))
                .contentShape(CheinRadius.continuous(14))
            }
            .buttonStyle(L01CardTap())
            .accessibilityLabel(Text(CheinCopy(zh: "查看队伍 周末小队", en: "View team Weekend squad").text(lang)))
            if joined {
                CheinButton(CheinCopy(zh: "发起组队", en: "Start a team").text(lang)) {
                    leave(to: "activity-detail")
                }
                .padding(.top, CheinSpace.side)
            }
            section(CheinCopy(zh: "现场动态", en: "Live updates"))
            emptyBox(CheinCopy(zh: "还没有现场动态", en: "No live updates yet"), height: L01RoamIntroMetric.liveEmpty)
        }
    }

    /// `.xcx-sec`: a hairline, then the 15 pt bold section head.
    private func section(_ title: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.1))
                .frame(height: 0.5)
                .accessibilityHidden(true)
            L01Text(title)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, CheinSpace.side)
                .padding(.bottom, 10)
        }
        .padding(.top, CheinSpace.side)
    }

    private func emptyBox(_ title: CheinCopy, height: CGFloat) -> some View {
        L01Text(title)
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(
                LinearGradient(colors: [CheinColor.surface, CheinColor.settingsGround], startPoint: .top, endPoint: .bottom),
                in: CheinRadius.continuous(CheinRadius.m)
            )
    }

    // MARK: entry-team

    private var team: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(CheinCopy(zh: "周末小队", en: "Weekend squad"))
            L01Text(CheinCopy(zh: "2/6人", en: "2/6"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.vertical, CheinRadius.xs)
            CheinButton(CheinCopy(zh: "申请加入", en: "Ask to join").text(lang)) {
                leave(to: "activity-detail")
            }
            .padding(.top, CheinSpace.side)
        }
    }

    // MARK: entry-place / entry-sources

    private var place: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(CheinCopy(zh: "山阴路", en: "Shanyin Road"))
            HStack(spacing: 10) {
                Image(systemName: "mappin")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: L01RoamIntroMetric.pinDisc, height: L01RoamIntroMetric.pinDisc)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    L01Text(CheinCopy(zh: "宝藏街道", en: "Hidden-gem street"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(CheinCopy(zh: "上海市虹口区山阴路", en: "Shanyin Road, Hongkou, Shanghai"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(.vertical, CheinRadius.xs)
            .accessibilityElement(children: .combine)
            L01Text(CheinCopy(zh: "看里弄与老公寓的门窗细节，把阅读上海的起点放在居民日常里。",
                              en: "Look at the doors and windows of the lanes and old apartments, and start reading Shanghai from daily life."))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineSpacing(3)
                .padding(.top, 10)
            // `.xcx-src`: 资料来源 with 展开 / 收起 (entry-sources is this sheet with the sources open).
            Button {
                withAnimation(CheinMotion.sheet) {
                    session.setState("roam", sourcesOpen ? "entry-place" : "entry-sources")
                }
            } label: {
                HStack {
                    L01Text(CheinCopy(zh: "资料来源", en: "Sources"))
                    Spacer(minLength: 0)
                    L01Text(sourcesOpen ? CheinCopy(zh: "收起", en: "Hide") : CheinCopy(zh: "展开", en: "Show"))
                }
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01HomeFadeStyle())
            .accessibilityValue(Text(sourcesOpen ? CheinCopy(zh: "已展开", en: "Expanded").text(lang) : CheinCopy(zh: "已收起", en: "Collapsed").text(lang)))
            .padding(.top, 4)
            if sourcesOpen {
                VStack(alignment: .leading, spacing: 4) {
                    L01Text(CheinCopy(zh: "来源 1", en: "Source 1"))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(L01RoamIntroTone.link)
                    L01Text(CheinCopy(zh: "城瘾地点目录", en: "Chein place directory"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            }
        }
    }
}

private enum L01RoamIntroTone {
    /// `.xcx-link` / `.xcx-locate` blue (#5A90D6, the roam tag).
    static let link = CheinPaper.roamTag
}

// MARK: - tasks (官方活动任务)

/// `intro('tasks')`: 官方活动任务 — search, 进行中 / 即将上线 / 已结束 / 我的, the count and the empty box.
struct L01RoamIntroTasksSheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @State private var filter = 0

    private static let filterTitles: [CheinCopy] = [
        CheinCopy(zh: "进行中", en: "Ongoing"),
        CheinCopy(zh: "即将上线", en: "Coming soon"),
        CheinCopy(zh: "已结束", en: "Ended"),
        CheinCopy(zh: "我的", en: "Mine")
    ]

    private var filters: [CheinCopy] { Self.filterTitles }

    private var emptyTitle: CheinCopy {
        switch filter {
        case 1: return CheinCopy(zh: "暂无即将上线的活动", en: "No upcoming events")
        case 2: return CheinCopy(zh: "暂无已结束的活动", en: "No ended events")
        case 3: return CheinCopy(zh: "你还没有参加活动", en: "You haven't joined any events")
        default: return CheinCopy(zh: "暂无进行中的活动", en: "No ongoing events")
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // `.xcx-search2`: a capsule field (FORMS-REVOLUT), magnifier leading.
                    HStack(spacing: CheinRadius.xs) {
                        Image(systemName: "magnifyingglass")
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                        TextField(
                            "",
                            text: $query,
                            prompt: Text(CheinCopy(zh: "搜索活动名称或城市", en: "Search event name or city").text(lang))
                                .foregroundColor(CheinColor.textTertiary)
                        )
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .tint(CheinColor.textPrimary)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                    }
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinRadius.xs) {
                            ForEach(filters.indices, id: \.self) { index in
                                CheinPaperChip(filters[index].text(lang), isOn: filter == index) {
                                    withAnimation(CheinMotion.glass) { filter = index }
                                }
                            }
                        }
                    }
                    .padding(.top, CheinRadius.s)
                    .cheinHaptic(.selection, trigger: filter)
                    L01Text(CheinCopy(zh: filters[filter].zh + " · 共 0 个活动", en: filters[filter].en + " · 0 events"))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.top, 4)
                        .padding(.bottom, 18)
                    L01Text(emptyTitle)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: L01RoamIntroMetric.tasksEmpty)
                        .background(
                            LinearGradient(colors: [CheinColor.surface, CheinColor.settingsGround], startPoint: .top, endPoint: .bottom),
                            in: CheinRadius.continuous(CheinRadius.m)
                        )
                        .padding(.horizontal, CheinSpace.titleToContent)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CheinColor.settingsGround)
            .navigationTitle(CheinCopy(zh: "官方活动任务", en: "Official event tasks").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang)) {
                session.setState("roam", "passport")
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.settingsGround)
    }
}
