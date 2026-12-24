import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 漫游 · settle page after a roam (`xcx-roam-root.js` `settle`): 自由漫游 header with a close, the big 处到达 count,
/// the six-figure grid, the arrive-err note / arrive-incomplete line, the route map thumbnail and the 分享 /
/// 漫游记录 dock. `share` presents 分享足迹 as a system sheet over the page (close → arrive). The dock is hidden.
struct L01RoamSettleScreen: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .footnote) private var pillGlyph: CGFloat = 15
    @State private var resubmitting = false
    @State private var taps = 0

    /// The prototype's figures for this run (`.xcx-grid`); no live settle read exists yet.
    private static let grid: [(String, CheinCopy)] = [
        ("0.0", CheinCopy(zh: "公里", en: "km")),
        ("00:00", CheinCopy(zh: "用时", en: "Time")),
        ("0%", CheinCopy(zh: "探索度", en: "Explored")),
        ("0", CheinCopy(zh: "邮票", en: "Stamps")),
        ("0", CheinCopy(zh: "探索值", en: "Exploration points")),
        ("0", CheinCopy(zh: "勋章（枚）", en: "Badges"))
    ]

    private var shareShown: Binding<Bool> {
        Binding(
            get: { state == "share" },
            set: { shown in
                guard !shown, session.state(for: "roam") == "share" else { return }
                session.setState("roam", "arrive")
            }
        )
    }

    private func go(_ next: String) {
        taps += 1
        session.setState("roam", next)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Rectangle()
                    .fill(CheinColor.separator)
                    .frame(height: 1)
                    .accessibilityHidden(true)
                arrivals
                grid
                if state == "arrive-err" { errorNote }
                if state == "arrive-incomplete" {
                    L01Text(CheinCopy(zh: "已确认本次探索值；历史记录不完整，无法显示当次勋章与回顾", en: "This roam's points are confirmed; the history is incomplete, so its badges and recap can't be shown"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.bottom, CheinSpace.side)
                }
                mapThumb
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        .background { CheinColor.ground.ignoresSafeArea() }
        .cheinHidesDockWhileVisible()
        .cheinHaptic(.selection, trigger: taps)
        .sheet(isPresented: shareShown) {
            L01RoamShareSheet()
                .environmentObject(session)
                .environment(\.cheinLang, lang)
                .cheinOwnsNavigation()
        }
    }

    // MARK: header — `.xcx-sh`: 自由漫游 + the round close (→ normal)

    private var header: some View {
        HStack {
            L01Text(CheinCopy(zh: "自由漫游", en: "Free roam"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            CheinGlassClose { go("normal") }
        }
        .padding(.top, CheinRadius.xs / 2)
        .padding(.bottom, CheinRadius.s)
    }

    // MARK: `.xcx-big` + `.xcx-unit`

    private var arrivals: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: "0")
                .font(.cheinFigure(L01RoamSettleMetric.big, weight: .heavy, relativeTo: .largeTitle))
                .italic()
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "处到达", en: "places reached"))
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textPrimary)
        }
        .padding(.top, CheinRadius.s)
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    // MARK: `.xcx-grid` — four columns

    private var grid: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs, alignment: .leading), count: 4),
            alignment: .leading,
            spacing: CheinRadius.s + 2
        ) {
            ForEach(Self.grid.indices, id: \.self) { index in
                let item = Self.grid[index]
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.0)
                        .font(.cheinFigure(L01RoamSettleMetric.figure, weight: .heavy, relativeTo: .title))
                        .italic()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(CheinColor.textPrimary)
                    L01Text(item.1)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.top, CheinRadius.xs)
        .padding(.bottom, CheinSpace.side)
    }

    // MARK: arrive-err — `.xcx-note` with 重新提交 (busy → arrive)

    private var errorNote: some View {
        VStack(alignment: .leading, spacing: 4) {
            L01Text(CheinCopy(zh: "漫游结果需要确认", en: "Confirm this roam's result"))
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "结果未保存，请重试", en: "The result wasn't saved. Try again."))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            L01Button(
                title: resubmitting ? CheinCopy(zh: "提交中…", en: "Submitting…") : CheinCopy(zh: "重新提交", en: "Submit again"),
                enabled: !resubmitting
            ) {
                resubmitting = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    resubmitting = false
                    guard session.state(for: "roam") == "arrive-err" else { return }
                    session.setState("roam", "arrive")
                }
            }
            .padding(.top, CheinRadius.s)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .padding(.bottom, CheinRadius.s)
    }

    // MARK: `.xcx-smap` — route thumbnail with 查看漫游数据 (→ passport)

    private var mapThumb: some View {
        ZStack(alignment: .bottomTrailing) {
            CheinPicture("gameplay/map-9914601-dark.jpg")
                .accessibilityHidden(true)
            Button {
                session.roamTab = 1
                go("passport")
            } label: {
                HStack(spacing: 6) {
                    L01RouteGlyph()
                        .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: pillGlyph / 12, lineCap: .round, lineJoin: .round))
                        .frame(width: pillGlyph, height: pillGlyph)
                        .accessibilityHidden(true)
                    L01Text(CheinCopy(zh: "查看漫游数据", en: "View roam data"))
                        .font(.chein(.footnote, weight: .bold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s + 2)
                .frame(minHeight: CheinSpace.hit)
                .background(CheinColor.ground.opacity(0.92), in: Capsule())
                .overlay { Capsule().stroke(CheinColor.separator, lineWidth: 1) }
                .contentShape(Capsule())
            }
            .buttonStyle(.cheinPill)
            .padding(CheinRadius.s)
        }
        .frame(maxWidth: .infinity)
        .frame(height: L01RoamSettleMetric.map)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .padding(.bottom, CheinSpace.side)
    }

    // MARK: `.xcx-cta` — 分享 (→ share) + 漫游记录

    private var dock: some View {
        VStack(spacing: CheinRadius.xs) {
            L01Button(title: CheinCopy(zh: "分享", en: "Share")) { go("share") }
            Button {
                taps += 1
                session.open("roam-history")
            } label: {
                L01Text(CheinCopy(zh: "漫游记录", en: "Roam history"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.cheinRow)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        // The kit fade (`.cta`) instead of a flat cut.
        .cheinBottomFade(overlapping: CheinRadius.s)
    }
}

private enum L01RoamSettleMetric {
    /// `.xcx-big` 138 rpx.
    static let big: CGFloat = 74
    /// `.xcx-grid b` 44 rpx.
    static let figure: CGFloat = 24
    /// `.xcx-smap` 430 rpx.
    static let map: CGFloat = 230
    /// `.xcx-share` card map 140.
    static let shareMap: CGFloat = 140
    /// Colour dots 22.
    static let dot: CGFloat = 22
    /// `.xcx-pact i` 108 rpx.
    static let target: CGFloat = 58
}

// MARK: - 分享足迹

/// `share`: 分享足迹 sheet — card preview in the picked tone, 城瘾 · CityFog, four tone dots, 谁能看到 chips and the
/// share targets. 微信好友 / 朋友圈 / 小红书 / 更多 hand the text to the system share sheet; 保存图片 saves the card.
private struct L01RoamShareSheet: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var tone = 0
    @State private var audience = 0
    @State private var taps = 0

    /// `#121317 / #20283A / #3A2A1E / #2E2A6B` mapped onto the palette.
    private static let tones: [Color] = [
        CheinColor.sheet, CheinPaper.categoryTints[2], CheinPaper.categoryTints[3], CheinColor.swipeMute.opacity(0.45)
    ]
    private static let audiences = [
        CheinCopy(zh: "公开", en: "Public"), CheinCopy(zh: "仅好友", en: "Friends"), CheinCopy(zh: "仅自己", en: "Only me")
    ]

    private var shareText: String {
        CheinCopy(zh: "我在城瘾完成了一次自由漫游 · 0 处到达 · 0 km · 探索度 0%", en: "I finished a free roam on Chein · 0 places · 0 km · 0% explored").text(lang)
    }

    private var card: some View {
        VStack(spacing: CheinRadius.s) {
            CheinRadius.continuous(CheinRadius.m - 2)
                .fill(CheinColor.textPrimary.opacity(0.05))
                .frame(height: L01RoamSettleMetric.shareMap)
            L01RoamStats3(items: [
                ("0", CheinCopy(zh: "处到达", en: "places")),
                ("0", CheinCopy(zh: "km", en: "km")),
                ("0%", CheinCopy(zh: "探索度", en: "explored"))
            ])
        }
        .padding(CheinRadius.m - 2)
        .background(Self.tones[tone], in: CheinRadius.continuous(CheinRadius.m))
        .overlay { CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.separator, lineWidth: 1) }
        .environment(\.cheinLang, lang)
    }

    private func target(_ symbol: String, _ title: CheinCopy) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .frame(width: L01RoamSettleMetric.target, height: L01RoamSettleMetric.target)
                .background(CheinColor.primaryFill, in: Circle())
            L01Text(title)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private func shareTarget(_ symbol: String, _ title: CheinCopy) -> some View {
        ShareLink(item: shareText) { target(symbol, title) }
            .buttonStyle(.cheinPill)
    }

    var body: some View {
        L01RoamSheetFrame(title: CheinCopy(zh: "分享足迹", en: "Share footprints"), close: { session.setState("roam", "arrive") }) {
            VStack(alignment: .leading, spacing: 0) {
                card
                    .padding(.top, CheinRadius.xs)
                L01Text(CheinCopy(zh: "城瘾 · CityFog", en: "Chein · City Fog"))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side)
                HStack(spacing: 6) {
                    ForEach(Self.tones.indices, id: \.self) { index in
                        Button {
                            taps += 1
                            tone = index
                        } label: {
                            Circle()
                                .fill(Self.tones[index])
                                .frame(width: L01RoamSettleMetric.dot, height: L01RoamSettleMetric.dot)
                                .overlay { Circle().stroke(CheinColor.textPrimary, lineWidth: tone == index ? 2 : 0) }
                                .padding(4)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.cheinPill)
                        .accessibilityLabel(Text(CheinCopy(zh: "卡片颜色 \(index + 1)", en: "Card color \(index + 1)").text(lang)))
                        .accessibilityAddTraits(tone == index ? [.isSelected] : [])
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinRadius.xs)
                HStack {
                    L01Text(CheinCopy(zh: "谁能看到", en: "Who can see"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Spacer(minLength: CheinRadius.xs)
                    HStack(spacing: 6) {
                        ForEach(Self.audiences.indices, id: \.self) { index in
                            L01RoamChip(title: Self.audiences[index], isOn: audience == index) { audience = index }
                        }
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        shareTarget("square.and.arrow.up", CheinCopy(zh: "微信好友", en: "WeChat"))
                        shareTarget("camera.fill", CheinCopy(zh: "朋友圈", en: "Moments"))
                        shareTarget("pencil", CheinCopy(zh: "小红书", en: "RedNote"))
                        Button {
                            taps += 1
                            let snapshot = card
                            Task { @MainActor in
                                let saved = await CheinPhotoSave.save(snapshot)
                                session.toast(saved ? CheinPhotoSave.saved : CheinPhotoSave.denied)
                            }
                        } label: {
                            target("square.and.arrow.down", CheinCopy(zh: "保存图片", en: "Save image"))
                        }
                        .buttonStyle(.cheinPill)
                        shareTarget("ellipsis", CheinCopy(zh: "更多", en: "More"))
                    }
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .padding(.top, CheinRadius.s)
            }
        }
        .cheinHaptic(.selection, trigger: taps)
    }
}

#if DEBUG
#Preview("漫游 · 结算") {
    L01FrameShell(page: "roam", state: "arrive")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}

#Preview("漫游 · 分享足迹") {
    L01FrameShell(page: "roam", state: "share")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}
#endif
