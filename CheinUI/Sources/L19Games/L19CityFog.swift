import CheinDesign
import CheinRoute
import CoreLocation
import MapKit
import SwiftUI

// 城市迷雾 (City Fog), native. The owner's finished mist build (proto/games/mist.html; page pages/gameplay/city-fog.js):
// fog covers a dark flat MapKit map, walking clears a band along the path, districts rise through
// 初见 10 · 熟客 35 · 点亮 60 · 通透 90 %, finds wait in the fog, three daily riddles, pocket flip cards, settlement.
// Owner rules: no sparks / confetti / shake — an object spring and one light haptic; never mixed with 大富翁.

struct L19FogFind: Equatable {
    let name: String
    let color: Color
    let look: String
    let story: String
    let x: Double
    let y: Double
}

struct L19FogRiddle: Equatable {
    let number: String
    let text: String
    let hint: String
    let answer: String
    let place: String
}

struct L19FogWalk: Equatable {
    /// mist.html districts (湖南路 · 东平路 · 武康路) and their % walked.
    var districts: [(String, Int)] = [("湖南路", 14), ("东平路", 2), ("武康路", 0)]
    var percent = 1.7
    var streets = 0
    var loops = 0
    var solved: Set<Int> = []
    var hinted: Set<Int> = []
    /// mist.html opens with one find already in the book (图鉴 1).
    var got: [Int] = [0]
    var pocketIndex = 0
    var fog = true
    var hideMe = false
    var flipped = false

    static func == (a: L19FogWalk, b: L19FogWalk) -> Bool {
        a.percent == b.percent && a.streets == b.streets && a.loops == b.loops && a.solved == b.solved && a.got == b.got
            && a.pocketIndex == b.pocketIndex && a.fog == b.fog && a.flipped == b.flipped && a.hinted == b.hinted && a.hideMe == b.hideMe
            && a.districts.map(\.1) == b.districts.map(\.1)
    }

    static let tiers: [(Int, String)] = [(90, "通透"), (60, "点亮"), (35, "熟客"), (10, "初见"), (0, "未到")]
    static func tier(_ p: Int) -> String { tiers.first { p >= $0.0 }?.1 ?? "未到" }

    static let finds: [L19FogFind] = [
        L19FogFind(name: "店猫", color: L19ModeColor.finds[0], look: "趴在收银台上，看了你一眼，又睡了。", story: "它认得常来的人。你还不算。", x: 0.3, y: 0.3),
        L19FogFind(name: "门牌", color: L19ModeColor.finds[1], look: "蓝底白字，边角的漆掉了一块。", story: "这个号码在这条街上住了几十年。", x: 0.62, y: 0.5),
        L19FogFind(name: "梧桐叶", color: L19ModeColor.finds[2], look: "巴掌大，叶柄还是绿的。", story: "这条街的树是一九二几年种下的。", x: 0.4, y: 0.62),
        L19FogFind(name: "邮筒", color: L19ModeColor.finds[3], look: "投信口还开着，下午四点取信。", story: "很久没人往里投东西了。", x: 0.7, y: 0.24),
        L19FogFind(name: "老窗", color: L19ModeColor.finds[4], look: "木框，铁插销，窗台上一盆葱。", story: "傍晚这扇窗会亮灯。", x: 0.25, y: 0.8),
    ]

    static let riddles: [L19FogRiddle] = [
        L19FogRiddle(number: "一", text: "有条路，名字里藏着一个省。把它从头走到尾。", hint: "就在你脚下这一片。地图上找找「湖」字。", answer: "湖南。一个省。就这么简单。", place: "湖南路"),
        L19FogRiddle(number: "二", text: "绕着藏书最多的那栋楼走一整圈。", hint: "圈要闭合：绕回到你走过的路上，圈住的雾会一下子散开。", answer: "一整圈。书都在里面。", place: "上海图书馆"),
        L19FogRiddle(number: "三", text: "找一条没有出口的弄堂，走到底。", hint: "地图上细细的虚线，往往走不通。", answer: "走到底了。回头吧，没别的路。", place: "永嘉路 291 弄"),
    ]

    /// The walk so far (screen fractions): the band the fog has already given up.
    static let trail: [CGPoint] = [
        CGPoint(x: 0.5, y: 0.42), CGPoint(x: 0.47, y: 0.45), CGPoint(x: 0.44, y: 0.49), CGPoint(x: 0.42, y: 0.53),
        CGPoint(x: 0.4, y: 0.57), CGPoint(x: 0.41, y: 0.61),
    ]
}

struct L19CityFogPage: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var walk = L19FogWalk()
    @State private var more = false
    @State private var askEnd = false
    @State private var askLocation = false

    private var state: String { model.state }
    private static let walkStates: Set<String> = ["walking", "street-done", "loop", "riddles", "pocket", "place", "paused", "fog-off"]

    var body: some View {
        ZStack(alignment: .top) {
            switch state {
            case "loading":
                VStack(spacing: CheinSpace.cardGap) {
                    L19BlockSkeleton(height: 90)
                    L19BlockSkeleton(height: 140)
                    L19BlockSkeleton(height: 180)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 24)
            case "no-location":
                L19Empty(title: "定位已关闭", detail: "在设置里打开定位，才能点亮你走过的地方。你仍然可以浏览自己选的地点。", actionTitle: CheinCopy(zh: "打开设置", en: "Open Settings").text(lang), icon: "location.slash") {
                    askLocation = true
                }
                .padding(.top, 60)
            case "settle":
                L19FogSettle(walk: walk) { model.show("normal") }
            case "normal", "ledger":
                L19FogPassport(walk: walk, overMap: state == "normal", go: start, book: { model.show("pocket") }, steps: { more = true })
            default:
                L19FogWalkView(walk: $walk, more: $more)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
        .modifier(L19RunClose(running: true, message: L19Copy.localRunLost))
        .sheet(isPresented: $more) {
            L19FogMore(walk: $walk, end: { more = false; askEnd = true }, pocket: { more = false; model.show("pocket") })
                .environmentObject(model)
        }
        .alert(CheinCopy(zh: "结束本次漫游？", en: "End this walk?").text(lang), isPresented: $askEnd) {
            Button(CheinCopy(zh: "结束漫游", en: "End walk").text(lang), role: .destructive) { model.show("settle") }
            Button(L19Copy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "会先确认你点亮的区域，再显示本次结果。", en: "We confirm the areas you lit, then show this walk's result.").text(lang))
        }
        .alert(CheinCopy(zh: "点亮你走过的地方", en: "Light up where you walk").text(lang), isPresented: $askLocation) {
            Button(CheinCopy(zh: "继续", en: "Continue").text(lang)) { model.show("normal") }
            Button(CheinCopy(zh: "以后再说", en: "Not now").text(lang), role: .cancel) {}
        } message: {
            Text(CheinCopy(zh: "仅在使用 App 时 · 不会在后台定位 · 随时可在设置里关闭", en: "Only while using the app · never in the background · turn it off any time in Settings").text(lang))
        }
        .task(id: state) {
            // The slams clear themselves after 2.6 s (city-fog.js animationend).
            guard state == "street-done" || state == "loop" else { return }
            if !walk.got.contains(1) { walk.got.append(1) }
            if state == "street-done" { walk.streets = max(walk.streets, 1) } else { walk.loops = max(walk.loops, 1) }
            model.pulse(.light)
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled, model.state == state else { return }
            model.show("walking")
        }
    }

    private func start() {
        model.pulse(.medium)
        model.show("walking")
    }
}

// MARK: - Passport (normal / ledger)

private struct L19FogPassport: View {
    let walk: L19FogWalk
    var overMap: Bool
    let go: () -> Void
    let book: () -> Void
    let steps: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var numeral: CGFloat = 72
    @State private var halo = false

    var body: some View {
        ZStack(alignment: .top) {
            if overMap {
                L19ModeMap(center: L19Geo.wutong, distance: 2400) { L19ModeAnchor.content(L19Geo.wutong) }
                    .overlay(L19ModeColor.veil.opacity(0.84))
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("漫游护照").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(String(format: "%.1f", walk.percent))
                        .font(.system(size: numeral, weight: .heavy).width(.condensed)) // native-ok: display numeral, @ScaledMetric(relativeTo: .largeTitle)
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                    Text("%").font(.chein(.title1, weight: .heavy)).foregroundStyle(CheinColor.textSecondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("全城点亮 \(String(format: "%.1f", walk.percent))%"))
                Text("上海 · 走过的街 · \(walk.streets) 条走完 · 圈住 \(walk.loops) 块")
                    .font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                    .padding(.top, 4)
                VStack(spacing: 10) {
                    ForEach(Array(walk.districts.enumerated()), id: \.offset) { _, d in
                        HStack(spacing: 12) {
                            Text(d.0).font(.chein(.subhead, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                .frame(width: 64, alignment: .leading)
                            Capsule().fill(Color.white.opacity(0.14))
                                .frame(height: 6)
                                .overlay(alignment: .leading) {
                                    Capsule().fill(d.1 >= 60 ? L19ModeColor.go : Color.white)
                                        .frame(width: max(6, 240 * min(1, CGFloat(d.1) / 60)), height: 6)
                                }
                                .clipShape(Capsule())
                            Text(L19FogWalk.tier(d.1)).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                .frame(width: 34, alignment: .trailing)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 18)
                L19FogLetter(walk: walk)
                    .padding(.top, 22)
                Spacer(minLength: 24)
                HStack(alignment: .center) {
                    corner("book", CheinCopy(zh: "图鉴 \(walk.got.count)", en: "Book \(walk.got.count)"), action: book)
                    Spacer()
                    Button(action: go) {
                        ZStack {
                            Circle()
                                .fill(L19ModeColor.go.opacity(0.22))
                                .frame(width: 120, height: 120)
                                .scaleEffect(halo ? 1.06 : 0.96)
                            Circle()
                                .fill(L19ModeColor.go)
                                .frame(width: 96, height: 96)
                            Text(CheinCopy(zh: "出发", en: "Go").text(lang))
                                .font(.chein(.title2, weight: .heavy))
                                .foregroundStyle(Color.white)
                        }
                    }
                    .buttonStyle(L19Press())
                    .accessibilityLabel(Text(CheinCopy(zh: "出发，开始漫游", en: "Go, start walking").text(lang)))
                    Spacer()
                    corner("figure.walk", CheinCopy(zh: "足迹 \(walk.streets)", en: "Steps \(walk.streets)"), action: steps)
                }
                .padding(.bottom, 24)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 8)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { halo = true }
        }
    }

    private func corner(_ system: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: system).font(.chein(.body, weight: .semibold))
                Text(title.text(lang)).font(.chein(.caption, weight: .bold))
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: 86, height: 56)
            .background(L19ModeColor.graphite, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(L19Press())
    }
}

/// 今天的信: three riddles, solve any first.
private struct L19FogLetter: View {
    let walk: L19FogWalk

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "cat.fill")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.black, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("今天的信").font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    Text("三个谜，解哪个都行").font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                }
            }
            ForEach(Array(L19FogWalk.riddles.enumerated()), id: \.offset) { i, r in
                HStack(alignment: .top, spacing: 10) {
                    Text(walk.solved.contains(i) ? "✓" : r.number)
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(walk.solved.contains(i) ? Color.black : CheinColor.textPrimary)
                        .frame(minWidth: 26, minHeight: 26)
                        .background(walk.solved.contains(i) ? L19ModeColor.go : Color.white.opacity(0.14), in: Circle())
                    Text(r.text).font(.chein(.subhead)).foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
                }
                .padding(12)
                .background(L19ModeColor.graphiteInner, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .padding(14)
        .modifier(L19ModeSurface(radius: 28))
    }
}

// MARK: - Walking

private struct L19FogWalkView: View {
    @Binding var walk: L19FogWalk
    @Binding var more: Bool
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    private var state: String { model.state }
    private var paused: Bool { state == "paused" }

    var body: some View {
        ZStack(alignment: .top) {
            L19ModeMap(center: L19Geo.wutong, distance: 1200) { L19ModeAnchor.content(L19Geo.wutong) }
                .ignoresSafeArea()
            if walk.fog && state != "fog-off" {
                L19FogVeil(trail: L19FogWalk.trail)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityLabel(Text(CheinCopy(zh: "迷雾地图，走过的街会散开", en: "Fog map; streets you walk clear").text(lang)))
            }
            VStack(spacing: 8) {
                topCard
                if paused { banner("clock", CheinCopy(zh: "已暂停 · 雾不会跑", en: "Paused · the fog won't go anywhere")) }
                if state == "fog-off" || !walk.fog { banner("cloud", CheinCopy(zh: "迷雾已关闭 · 足迹照常记录", en: "Fog off · your steps are still recorded")) }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            VStack(spacing: 12) {
                stats
                controls
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 26)
            .frame(maxHeight: .infinity, alignment: .bottom)
            overlay
        }
    }

    @ViewBuilder private var topCard: some View {
        if state == "walking", walk.streets == 0, walk.loops == 0, walk.got.isEmpty {
            HStack(spacing: 10) {
                Image(systemName: "cat.fill").font(.chein(.title3)).foregroundStyle(Color.black)
                VStack(alignment: .leading, spacing: 2) {
                    Text("信上三个谜，随便先解哪个。").font(.chein(.footnote, weight: .bold)).foregroundStyle(Color.black)
                    Text("雾不会跑。走起来，走过的街会亮。").font(.chein(.caption)).foregroundStyle(Color.black.opacity(0.6))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .transition(.move(edge: .top).combined(with: .opacity))
        } else {
            let top = walk.districts.max { $0.1 < $1.1 } ?? ("湖南路", 0)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(top.0) · \(L19FogWalk.tier(top.1))").font(.chein(.subhead, weight: .bold)).foregroundStyle(Color.black)
                    Spacer()
                    Text("\(top.1)%").font(.chein(.footnote)).foregroundStyle(Color.black.opacity(0.55))
                }
                Capsule().fill(Color.black.opacity(0.1)).frame(height: 6)
                    .overlay(alignment: .leading) {
                        Capsule().fill(top.1 >= 60 ? L19ModeColor.go : Color.black)
                            .frame(width: max(6, 300 * min(1, CGFloat(top.1) / 60)), height: 6)
                    }
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func banner(_ system: String, _ text: CheinCopy) -> some View {
        Label(text.text(lang), systemImage: system)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            .background(L19ModeColor.graphite.opacity(0.92), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var stats: some View {
        VStack(spacing: 8) {
            HStack {
                Text(walk.solved.count >= 3 ? "三个谜都解开了" : "还有 \(3 - walk.solved.count) 个谜").font(.chein(.footnote, weight: .bold)).foregroundStyle(Color.black)
                Spacer()
                Button { model.show("riddles") } label: {
                    Label("\(walk.solved.count)/3", systemImage: "cat.fill")
                        .font(.chein(.caption, weight: .bold)).foregroundStyle(Color.white)
                        .padding(.horizontal, 10).frame(minHeight: 26)
                        .background(Color.black, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L19Press())
                .accessibilityLabel(Text("今天的信 \(walk.solved.count)/3"))
            }
            HStack(alignment: .center) {
                stat(String(format: "%.1f%%", walk.percent), "全城的街")
                Button { model.show("pocket") } label: {
                    VStack(spacing: 2) {
                        Text("\(walk.got.count)").font(.chein(.title3, weight: .heavy)).monospacedDigit().foregroundStyle(Color.black)
                        Text("口袋 · 点开看").font(.chein(.caption)).foregroundStyle(Color.black.opacity(0.55))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 4)
                    .background(Color.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(L19Press())
                .frame(maxWidth: .infinity)
                stat("\(walk.loops)", "圈住的街块")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.chein(.title3, weight: .heavy)).monospacedDigit().foregroundStyle(Color.black)
            Text(label).font(.chein(.caption)).foregroundStyle(Color.black.opacity(0.55))
        }
        .frame(maxWidth: .infinity)
    }

    private var controls: some View {
        HStack {
            round("ellipsis", CheinCopy(zh: "更多", en: "More"), size: 56, fill: nil, ink: CheinColor.textPrimary) { more = true }
            Spacer()
            round(paused ? "play.fill" : "pause.fill", paused ? CheinCopy(zh: "继续", en: "Resume") : CheinCopy(zh: "暂停", en: "Pause"), size: 66, fill: L19ModeColor.pause, ink: Color.black) {
                model.pulse(.light)
                model.show(paused ? "walking" : "paused")
            }
            Spacer()
            round("camera.fill", CheinCopy(zh: "打卡", en: "Check in"), size: 56, fill: Color.white, ink: Color.black) { model.show("place") }
        }
        .padding(.horizontal, 24)
    }

    private func round(_ system: String, _ label: CheinCopy, size: CGFloat, fill: Color?, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(ink)
                .frame(width: size, height: size)
                .background {
                    if let fill { Circle().fill(fill) } else { Circle().fill(.ultraThinMaterial) }
                }
                .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(label.text(lang)))
    }

    @ViewBuilder private var overlay: some View {
        switch state {
        case "street-done", "loop":
            let street = state == "street-done"
            VStack(spacing: 10) {
                L19FogSticker(find: L19FogWalk.finds[1], size: 130)
                Text(street ? "湖南路 · 走完了" : "圈住了一块").font(.chein(.title2, weight: .heavy)).foregroundStyle(Color.white)
                Text(street ? "路牌进了口袋" : "里面有 2 样东西露出来了").font(.chein(.body)).foregroundStyle(Color.white.opacity(0.85))
            }
            .shadow(color: .black, radius: 12, y: 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.35).ignoresSafeArea())
            .transition(.scale(scale: 0.8).combined(with: .opacity))
        case "riddles":
            L19FogRiddles(walk: $walk)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, 10).padding(.bottom, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        case "pocket":
            L19FogPocket(walk: $walk)
        case "place":
            L19FogPlace()
                .padding(.horizontal, 20)
                .frame(maxHeight: .infinity, alignment: .center)
                .background(Color.black.opacity(0.4).ignoresSafeArea())
                .transition(.scale(scale: 0.92).combined(with: .opacity))
        default:
            EmptyView()
        }
    }
}

/// The fog: a veil over the map with lighter drifts, cut away along the walk, a soft glow where finds wait.
private struct L19FogVeil: View {
    let trail: [CGPoint]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(L19ModeColor.veil.opacity(0.84)))
            for (x, y, r) in [(0.2, 0.2, 140.0), (0.7, 0.35, 170.0), (0.4, 0.7, 160.0), (0.85, 0.8, 120.0)] {
                let c = CGPoint(x: x * w, y: y * h)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                         with: .radialGradient(Gradient(colors: [Color.white.opacity(0.1), Color.white.opacity(0)]), center: c, startRadius: 0, endRadius: r))
            }
            var clear = ctx
            clear.blendMode = .destinationOut
            for p in trail {
                let c = CGPoint(x: p.x * w, y: p.y * h)
                clear.fill(Path(ellipseIn: CGRect(x: c.x - 34, y: c.y - 34, width: 68, height: 68)),
                           with: .radialGradient(Gradient(colors: [Color.black, Color.black.opacity(0)]), center: c, startRadius: 6, endRadius: 34))
            }
            for f in [L19FogWalk.finds[1], L19FogWalk.finds[3]] {
                let c = CGPoint(x: f.x * w, y: f.y * h)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 40, y: c.y - 40, width: 80, height: 80)),
                         with: .radialGradient(Gradient(colors: [L19ModeColor.glow.opacity(0.35), L19ModeColor.glow.opacity(0)]), center: c, startRadius: 0, endRadius: 40))
            }
            if let last = trail.last {
                let c = CGPoint(x: last.x * w, y: last.y * h)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 16, y: c.y - 16, width: 32, height: 32)), with: .color(L19ModeColor.navBlue.opacity(0.35)))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 9, y: c.y - 9, width: 18, height: 18)), with: .color(Color.white))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6.5, y: c.y - 6.5, width: 13, height: 13)), with: .color(L19ModeColor.navBlue))
            }
        }
        .compositingGroup()
    }
}

private struct L19FogSticker: View {
    let find: L19FogFind
    var size: CGFloat = 48

    var body: some View {
        ZStack {
            Circle().fill(Color.white)
            Circle().fill(find.color).padding(size * 0.1)
            Image(systemName: "face.smiling")
                .font(.chein(size > 80 ? .largeTitle : .body, weight: .bold))
                .foregroundStyle(Color.white)
        }
        .frame(width: size, height: size)
        .accessibilityLabel(Text(find.name))
    }
}

private struct L19FogRiddles: View {
    @Binding var walk: L19FogWalk
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("今天的信").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Button(L19Copy.close.text(lang)) { model.show("walking") }
                    .font(.chein(.subhead, weight: .semibold))
                    .tint(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum)
            }
            Text("三个谜，先解哪个都行。想不出来，可以要一个提示。").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            ForEach(Array(L19FogWalk.riddles.enumerated()), id: \.offset) { i, r in
                HStack(alignment: .top, spacing: 10) {
                    Text(walk.solved.contains(i) ? "✓" : r.number)
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(walk.solved.contains(i) ? Color.black : CheinColor.textPrimary)
                        .frame(minWidth: 30, minHeight: 30)
                        .background(walk.solved.contains(i) ? L19ModeColor.go : Color.white.opacity(0.14), in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(r.text).font(.chein(.subhead)).foregroundStyle(CheinColor.textPrimary)
                        if walk.hinted.contains(i), !walk.solved.contains(i) {
                            Label(r.hint, systemImage: "lightbulb").font(.chein(.caption)).foregroundStyle(L19ModeColor.glow)
                        }
                        if walk.solved.contains(i) {
                            Text("解开了 · \(r.place)").font(.chein(.caption, weight: .semibold)).foregroundStyle(L19ModeColor.go)
                        }
                    }
                    Spacer(minLength: 0)
                    if !walk.solved.contains(i) {
                        VStack(spacing: 4) {
                            small(CheinCopy(zh: "提示", en: "Hint")) { walk.hinted.insert(i) }
                            small(CheinCopy(zh: "解开", en: "Solve")) {
                                walk.solved.insert(i)
                                model.report(CheinCopy(zh: "答对了。信上划掉一条。", en: "Right. One crossed off the letter."), haptic: .success)
                            }
                        }
                    }
                }
                .padding(12)
                .background(L19ModeColor.graphiteInner, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .padding(16)
        .modifier(L19ModeSurface(radius: 28))
    }

    private func small(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang)).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 12).frame(minHeight: 32)
                .background(Color.white.opacity(0.12), in: Capsule())
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19Press())
    }
}

private struct L19FogPocket: View {
    @Binding var walk: L19FogWalk
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            if walk.got.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "cat.fill").font(.chein(.largeTitle)).foregroundStyle(CheinColor.textPrimary)
                    Text("口袋是空的。").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    Text("朝有光的地方走。").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                    CheinButton(L19Copy.close.text(lang), kind: .secondary) { model.show("walking") }
                        .padding(.top, 6)
                }
                .padding(24)
                .modifier(L19ModeSurface(radius: 34))
                .padding(.horizontal, 30)
            } else {
                let index = walk.got[walk.pocketIndex % walk.got.count]
                let find = L19FogWalk.finds[index]
                VStack(spacing: 14) {
                    Button {
                        withAnimation(CheinMotion.pop) { walk.flipped.toggle() }
                        model.pulse(.light)
                    } label: {
                        ZStack {
                            if walk.flipped {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(find.name).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    Text(find.look).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                                    Text(find.story).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                                    Spacer()
                                    Text("湖南路 · 收进图鉴").font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                                }
                                .padding(26)
                                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                            } else {
                                VStack(spacing: 8) {
                                    Text("\(walk.pocketIndex % walk.got.count + 1) / \(walk.got.count)").font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                                    L19FogSticker(find: find, size: 150)
                                    Text(find.name).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    Text("轻点翻面").font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary)
                                }
                            }
                        }
                        .frame(width: 270, height: 340)
                        .modifier(L19ModeSurface(radius: 34))
                        .rotation3DEffect(.degrees(walk.flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                    }
                    .buttonStyle(L19Press())
                    .accessibilityHint(Text("轻点翻面"))
                    CheinButton(walk.pocketIndex % walk.got.count + 1 < walk.got.count ? "下一样" : "都收好") {
                        walk.flipped = false
                        walk.pocketIndex += 1
                        if walk.pocketIndex % walk.got.count == 0 {
                            walk.pocketIndex = 0
                            model.show("walking")
                        }
                    }
                    .frame(width: 270)
                }
            }
        }
        .transition(.opacity)
    }
}

private struct L19FogPlace: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L19Photo(name: "cover-9913601")
                .frame(height: 170)
                .overlay(alignment: .topLeading) {
                    Text("● 地标").font(.chein(.caption, weight: .bold)).foregroundStyle(Color.white)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(L19ModeColor.me, in: Capsule())
                        .padding(12)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("上海图书馆").font(.chein(.title2, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                Text("淮海中路 · 47 米").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                CheinButton(busy ? CheinCopy(zh: "打卡中…", en: "Checking in…").text(lang) : CheinCopy(zh: "拍照打卡", en: "Photo check-in").text(lang), enabled: !busy, haptic: .success) {
                    busy = true
                    Task {
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        busy = false
                        model.report(CheinCopy(zh: "已打卡 · 盖了一枚片区邮票", en: "Checked in · district stamp added"))
                        model.show("walking")
                    }
                }
                .padding(.top, 10)
                CheinButton(L19Copy.close.text(lang), kind: .secondary) { model.show("walking") }
            }
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .modifier(L19ModeSurface(radius: 28))
    }
}

private struct L19FogMore: View {
    @Binding var walk: L19FogWalk
    let end: () -> Void
    let pocket: () -> Void
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var runners = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: CheinSpace.cardGap) {
                    VStack(spacing: 0) {
                        Toggle(isOn: Binding(get: { walk.fog }, set: { on in
                            walk.fog = on
                            model.show(on ? "walking" : "fog-off")
                            model.report(on ? CheinCopy(zh: "迷雾，已开启", en: "Fog on") : CheinCopy(zh: "迷雾，已关闭", en: "Fog off"))
                        })) {
                            line("cloud.fog", "迷雾", walk.fog ? "迷雾，已开启" : "迷雾，已关闭 · 足迹照常记录")
                        }
                        .toggleStyle(.chein)
                        .padding(CheinSpace.side)
                        Toggle(isOn: $walk.hideMe) { line("person", "隐藏我", "附近的人看不到你在走") }
                            .toggleStyle(.chein)
                            .padding(CheinSpace.side)
                    }
                    .modifier(L19ModeSurface(radius: 20))
                    VStack(spacing: 0) {
                        Button(action: pocket) { row("book", "图鉴", "\(walk.got.count) 样 · 3 条街") }
                            .buttonStyle(L19Press())
                        Button { withAnimation(CheinMotion.sheet) { runners.toggle() } } label: { row("person.2", "附近正在走的人", "这片街区有 3 个人在点亮") }
                            .buttonStyle(L19Press())
                        if runners {
                            ForEach(Array([("林野", "12 分钟", "武康路"), ("阿青", "30 分钟", "安福路"), ("Mika", "5 分钟", "湖南路")].enumerated()), id: \.offset) { _, r in
                                HStack {
                                    Text(r.0).font(.chein(.subhead, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                    Spacer()
                                    Text("正在附近漫游 · \(r.1) · \(r.2)").font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
                                }
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinSpace.rowHeight)
                            }
                        }
                    }
                    .modifier(L19ModeSurface(radius: 20))
                    Button(role: .destructive, action: end) {
                        Text(CheinCopy(zh: "结束漫游", en: "End walk").text(lang))
                            .font(.chein(.body, weight: .bold)).foregroundStyle(L19ModeColor.end)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(L19ModeColor.endFill, in: Capsule())
                    }
                    .buttonStyle(L19Press())
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, 24)
            }
            .navigationTitle(CheinCopy(zh: "更多", en: "More").text(lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L19Copy.close.text(lang)) { dismiss() }.tint(CheinColor.textPrimary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(L19ModeColor.graphite)
        .preferredColorScheme(.dark)
    }

    private func line(_ system: String, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: system).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(sub).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
        }
    }

    private func row(_ system: String, _ title: String, _ sub: String) -> some View {
        HStack {
            line(system, title, sub)
            Spacer()
            Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
        }
        .padding(CheinSpace.side)
        .contentShape(Rectangle())
    }
}

// MARK: - Settle

private struct L19FogSettle: View {
    let walk: L19FogWalk
    let done: () -> Void
    @Environment(\.cheinLang) private var lang

    private var path: [CLLocationCoordinate2D] {
        [(30.0, 25.0), (40.0, 30.0), (50.0, 60.0), (70.0, 40.0)].map { L19Geo.display(L19Geo.board($0.0, $0.1)) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L19ModeMap(center: L19Geo.board(50, 42), distance: 1400) {
                    MapPolyline(coordinates: path).stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                }
                .frame(height: 300)
                .allowsHitTesting(false)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text("湖南路 · 自由漫游").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                    HStack {
                        L19ModeMetric(value: "\(max(walk.streets, 1))", label: CheinCopy(zh: "走完的街", en: "Streets walked"), alignment: .center).frame(maxWidth: .infinity)
                        L19ModeMetric(value: String(format: "%.1f%%", walk.percent), label: CheinCopy(zh: "全城的街", en: "Of the city"), alignment: .center).frame(maxWidth: .infinity)
                        L19ModeMetric(value: "\(walk.loops)", label: CheinCopy(zh: "圈住的街块", en: "Blocks circled"), alignment: .center).frame(maxWidth: .infinity)
                    }
                    Label(walk.solved.isEmpty ? "信上的谜还没解开，留到明天" : "解开了 \(walk.solved.count) 个谜 · 湖南路", systemImage: "cat.fill")
                        .font(.chein(.subhead)).foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CheinSpace.side)
                        .modifier(L19ModeSurface(radius: 20))
                    HStack(spacing: 6) {
                        if walk.got.isEmpty {
                            Text("这次没捡到东西。雾散了也算数。").font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                        } else {
                            ForEach(walk.got, id: \.self) { i in L19FogSticker(find: L19FogWalk.finds[i], size: 40) }
                        }
                    }
                    CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang), haptic: .success, action: done)
                        .padding(.top, 8)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, 30)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
