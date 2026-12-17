import CheinDesign
import SwiftUI

/// Round-2 turn-by-turn. The game stays up; this sheet floats on it.
/// City Fog never uses it. Monopoly draws its own sheet inside the board (`?nav=`).
enum L19NavPhase: String, Equatable {
    case go, arrive, reroute, weak, paused

    /// Bare `paused` is already a game state on orienteering. Only play-nav's `paused` is navigation.
    static func of(pageID: String, state: String) -> L19NavPhase? {
        switch state {
        case "nav", "navigating": return .go
        case "nav-arrive": return .arrive
        case "arrive" where pageID == "play-nav": return .arrive
        case "nav-reroute": return .reroute
        case "reroute" where pageID == "play-nav": return .reroute
        case "nav-weak", "nav-gps": return .weak
        case "weak" where pageID == "play-nav": return .weak
        case "nav-paused": return .paused
        case "paused" where pageID == "play-nav": return .paused
        default: return nil
        }
    }

    var showsSheet: Bool { true }

    /// Monopoly keeps the board's own sheet. Every other nav page draws this one.
    static func showsSheet(pageID: String, state: String) -> Bool {
        guard of(pageID: pageID, state: state) != nil else { return false }
        return pageID != "monopoly" && pageID != "city-fog"
    }
}

struct L19NavLive: Equatable {
    var glyph: String
    var distLabel: String
    var street: String
    var title: String
    var sub: String
    var hint: String
    var phase: String
    var progress: Double

    static func decode(_ body: Any) -> L19NavLive? {
        let raw: [String: Any]
        if let dict = body as? [String: Any] {
            raw = dict
        } else if let dict = body as? NSDictionary {
            var built: [String: Any] = [:]
            for (key, value) in dict {
                if let key = key as? String { built[key] = value }
            }
            raw = built
        } else {
            return nil
        }
        if (raw["clear"] as? Bool) == true { return nil }
        if (raw["clear"] as? NSNumber)?.boolValue == true { return nil }
        func text(_ key: String) -> String {
            if let value = raw[key] as? String { return value }
            if let value = raw[key] as? NSNumber { return value.stringValue }
            return ""
        }
        let glyph = text("glyph")
        let title = text("title")
        let dist = text("distLabel")
        if glyph.isEmpty, title.isEmpty, dist.isEmpty { return nil }
        let progress = (raw["progress"] as? NSNumber)?.doubleValue ?? (raw["progress"] as? Double) ?? 0
        return L19NavLive(
            glyph: glyph.isEmpty ? "↑" : glyph,
            distLabel: dist,
            street: text("street"),
            title: title,
            sub: text("sub"),
            hint: text("hint"),
            phase: text("phase"),
            progress: progress
        )
    }
}

struct L19NavPreset: Equatable {
    var dest: String
    var chapter: String
    var street: String
    var glyph: String
    var turnMeters: Int
    var remainMeters: Int
    var minutes: Int

    static func make(pageID: String, tn: String?, phase: L19NavPhase) -> L19NavPreset {
        let key = tn ?? (pageID == "orienteering" ? "orient" : pageID == "monopoly" ? "shop" : "story")
        var preset: L19NavPreset
        switch key {
        case "orient":
            preset = L19NavPreset(dest: "永嘉路路牌", chapter: "检查点 A", street: "永嘉路", glyph: "↑", turnMeters: 80, remainMeters: 180, minutes: 3)
        case "shop":
            preset = L19NavPreset(dest: "这家店", chapter: "走到店门口", street: "衡山路", glyph: "↱", turnMeters: 120, remainMeters: 400, minutes: 6)
        case "poi":
            preset = L19NavPreset(dest: "步高里牌楼", chapter: "步高里牌楼", street: "建国西路", glyph: "↑", turnMeters: 90, remainMeters: 320, minutes: 5)
        case "fog":
            preset = L19NavPreset(dest: "上海图书馆", chapter: "上海图书馆", street: "淮海中路", glyph: "↑", turnMeters: 140, remainMeters: 540, minutes: 8)
        case "meet":
            preset = L19NavPreset(dest: "外滩源", chapter: "外滩源 · 圆明园路口", street: "圆明园路", glyph: "↱", turnMeters: 160, remainMeters: 700, minutes: 11)
        case "station", "team":
            preset = L19NavPreset(dest: "老码头", chapter: key == "team" ? "外滩夜行小队" : "老码头", street: "中山南路", glyph: "↑", turnMeters: 140, remainMeters: 620, minutes: 9)
        case "roam":
            preset = L19NavPreset(dest: "外滩源", chapter: "外滩源", street: "中山东一路", glyph: "↑", turnMeters: 200, remainMeters: 860, minutes: 14)
        default:
            preset = L19NavPreset(dest: "永嘉路红砖街角", chapter: "第 1 站", street: "永嘉路", glyph: "↱", turnMeters: 120, remainMeters: 480, minutes: 6)
        }
        if phase == .arrive {
            preset.turnMeters = 0
            preset.remainMeters = 0
            preset.minutes = 0
            preset.glyph = "●"
        }
        return preset
    }

    func live(phase: L19NavPhase) -> L19NavLive {
        let glyph: String
        let hint: String
        switch phase {
        case .reroute:
            glyph = "!"
            hint = "已偏离路线，正在重新规划"
        case .weak:
            glyph = "!"
            hint = "GPS 信号弱"
        case .paused:
            glyph = "Ⅱ"
            hint = "导航已暂停"
        case .arrive:
            glyph = "●"
            hint = "步行结束，就在这里"
        case .go:
            glyph = self.glyph
            hint = "沿" + street
        }
        let sub = phase == .go ? "\(glyph == "↱" ? "右转" : "直行") · \(street) · 剩余 \(remainMeters) 米" : hint
        let progress: Double
        switch phase {
        case .go: progress = 0.15
        case .arrive: progress = 1
        case .reroute: progress = 0.36
        case .weak: progress = 0.22
        case .paused: progress = 0.5
        }
        return L19NavLive(
            glyph: glyph,
            distLabel: "\(phase == .arrive ? 0 : turnMeters) m",
            street: street,
            title: dest,
            sub: sub,
            hint: hint,
            phase: phase.rawValue,
            progress: progress
        )
    }
}

/// Document-start bridge. The games assign `parent.Proto.gp.turnNav.live`; the setter posts here.
enum L19GameNav {
    static let channel = "cheinNav"

    static let shim = """
    (function(){var w=window.webkit,h=w&&w.messageHandlers&&w.messageHandlers.cheinNav;if(!h)return;\
    window.Proto=window.Proto||{};window.Proto.gp=window.Proto.gp||{};\
    if(window.Proto.gp.turnNav&&window.Proto.gp.turnNav.__chein)return;\
    var current=null;var box={__chein:true,_iframeOpen:false,_iframePause:null};\
    Object.defineProperty(box,'live',{configurable:true,enumerable:true,get:function(){return current;},\
    set:function(v){current=v;try{h.postMessage(v==null?{clear:true}:v);}catch(e){}}});\
    window.Proto.gp.turnNav=box;\
    window.Proto.haptic=function(kind){try{var n=window.webkit.messageHandlers.cheinHaptic;\
    var p=kind==='success'?[12,30,18]:kind==='warning'?[40]:kind==='error'?[80]:[8];n.postMessage(p);}catch(e){}};\
    })();
    """

    static let pauseScript = """
    (function(){var tn=window.Proto&&window.Proto.gp&&window.Proto.gp.turnNav;\
    if(tn&&typeof tn._iframePause==='function')tn._iframePause();})();
    """

    static func phaseScript(_ phase: String) -> String {
        let safe = String(phase.filter { $0.isLetter })
        return """
        (function(){try{var u=new URL(location.href);if(u.searchParams.get('nav')==='\(safe)')return;\
        u.searchParams.set('nav','\(safe)');history.replaceState(null,'',u.pathname+u.search+u.hash);\
        }catch(e){try{history.replaceState(null,'','?nav=\(safe)');}catch(e2){}}})();
        """
    }
}

struct L19TurnSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var model: L19Session

    let phase: L19NavPhase
    let preset: L19NavPreset
    let onEnd: () -> Void
    let onBegin: () -> Void
    let onResume: () -> Void

    @State private var follow = true
    @State private var heading = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onEnd)
                .accessibilityLabel(Text(CheinCopy(zh: "结束导航", en: "End navigation").text(lang)))
            sheet
                .padding(.horizontal, 8)
                .padding(.top, 100)
                .padding(.bottom, 8)
        }
        .onAppear { haptic(phase) }
        .onChange(of: phase) { _, next in haptic(next) }
        .onChange(of: preset.glyph) { _, _ in
            if phase == .go { model.pulse(.medium) }
        }
    }

    private var sheet: some View {
        ZStack(alignment: .top) {
            map
            VStack(spacing: 0) {
                banner
                Spacer(minLength: 0)
                if phase == .arrive {
                    arrived
                } else {
                    metrics
                }
            }
            .padding(12)
            sideButtons
        }
        .background(CheinColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .shadow(color: .black.opacity(0.5), radius: 30, y: 16)
    }

    private var map: some View {
        ZStack {
            L19Photo(name: L19Media.map)
            L19NavRoute(follow: follow, phase: phase)
            Text(CheinCopy(zh: follow ? "跟随" : "回到当前位置", en: follow ? "跟随" : "Recenter").text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .padding(16)
        }
        .contentShape(Rectangle())
        .onTapGesture { follow.toggle() }
        .accessibilityLabel(Text(CheinCopy(zh: follow ? "跟随" : "回到当前位置", en: follow ? "跟随" : "Recenter").text(lang)))
    }

    @ViewBuilder private var banner: some View {
        if phase == .arrive {
            EmptyView()
        } else if phase == .go {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(preset.glyph)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 64, height: 64)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(preset.turnMeters) 米")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Text(preset.street)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                Text(CheinCopy(zh: "然后前往", en: "然后前往").text(lang) + " · " + preset.dest)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(.leading, 8)
            .padding(.trailing, 16)
            .padding(.vertical, 8)
            .background(Color(red: 12 / 255, green: 18 / 255, blue: 28 / 255).opacity(0.82), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text(statusTitle.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(phase == .weak ? CheinColor.warning : CheinColor.textPrimary)
                if phase == .weak {
                    Text(CheinCopy(zh: "到开阔处等几秒", en: "Move to an open area and wait a few seconds").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 12 / 255, green: 18 / 255, blue: 28 / 255).opacity(0.82), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
    }

    private var statusTitle: CheinCopy {
        switch phase {
        case .reroute: return CheinCopy(zh: "已偏离路线，正在重新规划", en: "Off the route. Recalculating…")
        case .weak: return CheinCopy(zh: "GPS 信号弱", en: "Weak GPS")
        case .paused: return CheinCopy(zh: "导航已暂停", en: "Navigation paused")
        default: return CheinCopy(zh: "", en: "")
        }
    }

    private var metrics: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                metric(clock, CheinCopy(zh: "预计到达", en: "ETA"))
                metric(CheinCopy(zh: "\(preset.minutes) 分钟", en: "\(preset.minutes) min").text(lang), CheinCopy(zh: "剩余时间", en: "Time left"))
                metric(CheinCopy(zh: "\(preset.remainMeters) 米", en: "\(preset.remainMeters) m").text(lang), CheinCopy(zh: "剩余距离", en: "Distance left"))
            }
            if phase == .paused {
                pill(CheinCopy(zh: "继续导航", en: "Resume navigation"), fill: CheinColor.accent, ink: .white, action: onResume)
            }
            pill(CheinCopy(zh: "结束导航", en: "End navigation"), fill: CheinColor.destructive.opacity(0.2), ink: CheinColor.destructive, action: onEnd)
        }
        .padding(14)
        .background(Color(red: 16 / 255, green: 20 / 255, blue: 28 / 255).opacity(0.82), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var arrived: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(CheinCopy(zh: "到达", en: "到达").text(lang))
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(CheinColor.success)
                .tracking(0.8)
            Text(preset.dest)
                .font(.system(size: 26, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
            Text(CheinCopy(zh: "步行结束，就在这里", en: "You're here").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.bottom, 4)
            CheinButton(CheinCopy(zh: "开始这一关", en: "Start this stop").text(lang), haptic: .success, action: onBegin)
            pill(CheinCopy(zh: "结束导航", en: "End navigation"), fill: CheinColor.destructive.opacity(0.2), ink: CheinColor.destructive, action: onEnd)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 16 / 255, green: 20 / 255, blue: 28 / 255).opacity(0.82), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var sideButtons: some View {
        VStack(spacing: 8) {
            glassButton("square.3.layers.3d", label: CheinCopy(zh: "全览路线", en: "Overview")) { follow = false }
            glassButton("location.north.line", label: CheinCopy(zh: "朝向", en: "Heading")) { heading.toggle() }
            glassButton(follow ? "location.fill" : "location", label: CheinCopy(zh: "回到当前位置", en: "Recenter"), on: follow) { follow = true }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, 12)
        .padding(.bottom, phase == .arrive ? 230 : 210)
        .accessibilityElement(children: .contain)
    }

    private func metric(_ value: String, _ caption: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(caption.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pill(_ title: CheinCopy, fill: Color, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(ink)
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(L19Press())
        .background(fill, in: Capsule())
        .accessibilityLabel(Text(title.text(lang)))
    }

    private func glassButton(_ system: String, label: CheinCopy, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(on ? CheinColor.accent : CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
                .rotationEffect(.degrees(heading && system == "location.north.line" ? 40 : 0))
        }
        .buttonStyle(L19Press())
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var clock: String {
        let date = Date().addingTimeInterval(TimeInterval(preset.minutes * 60))
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    private func haptic(_ phase: L19NavPhase) {
        switch phase {
        case .arrive: model.pulse(.success)
        case .reroute, .weak: model.pulse(.warning)
        default: break
        }
    }
}

private struct L19NavRoute: View {
    var follow: Bool
    var phase: L19NavPhase

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let points = [
                CGPoint(x: w * 0.18, y: h * 0.78),
                CGPoint(x: w * 0.32, y: h * 0.62),
                CGPoint(x: w * 0.46, y: h * 0.5),
                CGPoint(x: w * 0.6, y: h * 0.36),
                CGPoint(x: w * 0.72, y: h * 0.24),
            ]
            Path { path in
                guard let first = points.first else { return }
                path.move(to: first)
                for point in points.dropFirst() { path.addLine(to: point) }
            }
            .stroke(CheinColor.accent, style: StrokeStyle(lineWidth: follow ? 5 : 3.5, lineCap: .round, lineJoin: .round))
            Circle()
                .fill(Color.white)
                .frame(width: 18, height: 18)
                .overlay(Circle().fill(CheinColor.accent).padding(4))
                .position(puck(in: points))
        }
        .scaleEffect(follow ? 1.08 : 0.82, anchor: .center)
        .animation(CheinMotion.glass, value: follow)
        .allowsHitTesting(false)
    }

    private func puck(in points: [CGPoint]) -> CGPoint {
        let index = phase == .arrive ? points.count - 1 : 2
        var point = points[index]
        if phase == .reroute { point.x += 16 }
        return point
    }
}

struct L19NavIsland: View {
    @Environment(\.cheinLang) private var lang
    let live: L19NavLive
    var onPause: () -> Void
    var onHint: () -> Void
    var onOpen: () -> Void

    @State private var expanded = false

    var body: some View {
        VStack(spacing: 8) {
            Button {
                expanded.toggle()
            } label: {
                HStack(spacing: 8) {
                    Text(live.glyph)
                        .font(.system(size: 16, weight: .bold))
                    Text(live.distLabel)
                        .font(.system(size: 15, weight: .bold))
                    Text(live.street)
                        .font(.chein(.footnote, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(Color.black, in: Capsule())
            }
            .buttonStyle(L19Press())
            .accessibilityLabel(Text("\(live.glyph) \(live.distLabel) \(live.street)"))
            if expanded {
                VStack(alignment: .leading, spacing: 8) {
                    Text(live.title)
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(live.sub)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        islandButton(live.phase == "paused" ? CheinCopy(zh: "继续", en: "Continue") : CheinCopy(zh: "暂停", en: "Pause"), primary: false, action: onPause)
                        islandButton(CheinCopy(zh: "提示", en: "Hint"), primary: false, action: onHint)
                        islandButton(CheinCopy(zh: "打开", en: "Open"), primary: true, action: onOpen)
                    }
                }
                .padding(12)
                .frame(maxWidth: 280)
                .background(Color.black, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    private func islandButton(_ title: CheinCopy, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(primary ? CheinColor.primaryFill : Color.white.opacity(0.12), in: Capsule())
        }
        .buttonStyle(L19Press())
    }
}

struct L19PlayNavPage: View {
    @EnvironmentObject private var model: L19Session

    private var phase: L19NavPhase {
        L19NavPhase.of(pageID: "play-nav", state: model.state) ?? .go
    }

    private var preset: L19NavPreset {
        L19NavPreset.make(pageID: "play-nav", tn: model.routeParams["tn"], phase: phase)
    }

    var body: some View {
        ZStack(alignment: .top) {
            L19Photo(name: L19Media.map).ignoresSafeArea()
            L19TurnSheet(phase: phase, preset: preset, onEnd: end, onBegin: begin, onResume: resume)
            L19NavIsland(live: preset.live(phase: phase), onPause: pause, onHint: hint, onOpen: {})
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.surface)
    }

    private func end() {
        model.back(quietly: true)
        model.report(CheinCopy(zh: "导航已结束", en: "Navigation ended"))
    }

    private func begin() {
        model.pulse(.success)
        model.back(quietly: true)
    }

    private func resume() {
        model.show("navigating")
    }

    private func pause() {
        if phase == .paused {
            model.show("navigating")
            model.report(CheinCopy(zh: "继续导航", en: "Resume navigation"))
        } else if phase != .arrive {
            model.show("paused")
            model.report(CheinCopy(zh: "导航已暂停", en: "Navigation paused"), haptic: .warning)
        }
    }

    private func hint() {
        model.report(CheinCopy(zh: preset.live(phase: phase).hint, en: preset.live(phase: phase).hint))
    }
}
