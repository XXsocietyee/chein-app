import CheinDesign
import Combine
import SwiftUI

struct OnbHeroPage: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack(alignment: .bottom) {
            L01FogField(showDot: true, hole: true)
                .ignoresSafeArea()
            VStack {
                HStack {
                    Spacer()
                    Button { session.open(CheinLink.to("login")) } label: {
                        Text(CheinCopy(zh: "已有账号", en: "Sign in").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(L01RootMinePressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "已有账号", en: "Sign in").text(lang)))
                }
                .padding(CheinSpace.side)
                Spacer()
            }
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "hexagon.fill").font(.chein(.title2))
                    Text("城瘾").font(.chein(.title2, weight: .bold))
                    Text("CHEIN").font(.chein(.caption, weight: .bold)).foregroundStyle(CheinColor.textSecondary)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("城瘾 CHEIN"))
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "mappin")
                    L01Text(CheinCopy(zh: "上海 · 316 格迷雾，一格都还没拨开", en: "Shanghai · 316 squares of fog, none cleared yet"))
                        .font(.chein(.footnote, weight: .semibold))
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
                L01Text(CheinCopy(zh: "你的城市，\n还在雾里。", en: "Your city is\nstill in the fog."))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(CheinCopy(zh: "出门走走，雾就散了。走到哪里，就在哪里盖下一枚印。", en: "Go for a walk and the fog lifts. Wherever you go, you leave a stamp."))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                L01Button(title: CheinCopy(zh: "开始", en: "Start")) { session.open(CheinLink.to("onb-location")) }
                L01Text(CheinCopy(zh: "不用注册，30 秒盖下第一枚印", en: "No sign-up. Your first stamp in 30 seconds."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(CheinSpace.side)
        }
    }
}

struct OnbLocationPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    private var bodyState: String { state == "loc-precise" ? "loc-reduced" : state }

    var body: some View {
        ZStack {
            L01Scroll {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    topBar(step: 2)
                    content
                }
            }
            if state == "loc-alert" || state == "loc-precise" { systemAlert }
        }
        .onAppear { maybeAdvance() }
        .onChange(of: state) { _, _ in maybeAdvance() }
    }

    @ViewBuilder
    private var content: some View {
        switch bodyState {
        case "loc-allowed":
            heading(
                CheinCopy(zh: "雾，开始散了", en: "The fog is lifting"),
                CheinCopy(zh: "定位已开启。现在，在你站的地方盖下第一枚印。", en: "Location is on. Now stamp your first seal right where you're standing.")
            )
            preview(CheinCopy(zh: "定位已开启", en: "Location on"), mode: "walk", ok: true)
            allowedStatus
            L01Button(title: CheinCopy(zh: "盖第一枚印", en: "Stamp your first seal")) { session.open(CheinLink.to("onb-stamp")) }
                .padding(.horizontal, CheinSpace.side)
        case "loc-reduced":
            heading(
                CheinCopy(zh: "你开启的是大致位置", en: "You chose approximate location"),
                CheinCopy(zh: "没关系，照样能玩。只是有几件事，需要知道你在哪条街上。", en: "That's fine, you can still play. A few things just need to know which street you're on.")
            )
            preview(CheinCopy(zh: "大致位置 · 约 1.6 公里范围", en: "Approximate · within about 1.6 km"), mode: "reduced", ok: false)
            capabilityList(yes: [
                CheinCopy(zh: "盖下你所在街区的印章", en: "Stamp the neighbourhood you're in"),
                CheinCopy(zh: "按街区粗略点亮迷雾", en: "Clear the fog roughly, block by block"),
                CheinCopy(zh: "浏览附近的主题和活动", en: "Browse themes and events nearby")
            ], no: [
                CheinCopy(zh: "沿着你走过的街道点亮迷雾", en: "Light up the exact streets you walk"),
                CheinCopy(zh: "到站打卡（要知道你走到了门口）", en: "Check in at stops (needs to know you've reached the door)")
            ])
            L01Button(title: CheinCopy(zh: "打开精确位置", en: "Turn On Precise Location")) {
                session.setState("onb-location", "loc-precise")
            }
            .padding(.horizontal, CheinSpace.side)
            L01Button(title: CheinCopy(zh: "先用大致位置继续", en: "Continue with approximate location"), kind: .secondary) {
                session.setState("onb-stamp", "stamp-approx")
                session.open(CheinLink.to("onb-stamp"))
            }
            .padding(.horizontal, CheinSpace.side)
        case "loc-denied":
            heading(
                CheinCopy(zh: "不开定位，也能玩", en: "You can play without location"),
                CheinCopy(zh: "想好了随时可以在「设置 › 城瘾 › 位置」里打开。在那之前：", en: "Whenever you're ready, turn it on in Settings › Chein › Location. Until then:")
            )
            preview(CheinCopy(zh: "未开启定位", en: "Location off"), mode: "denied", ok: false)
            capabilityList(yes: [
                CheinCopy(zh: "选一座城市，在地图上自由漫游", en: "Pick a city and roam the map freely"),
                CheinCopy(zh: "浏览主题、活动和俱乐部", en: "Browse themes, events and clubs"),
                CheinCopy(zh: "选你现在所在的区，盖一枚起点印", en: "Choose the district you're in and stamp a starter seal")
            ], no: [
                CheinCopy(zh: "边走边点亮迷雾、到站打卡", en: "Clear fog as you walk, or check in at stops")
            ])
            L01Button(title: CheinCopy(zh: "选择所在区域", en: "Choose your district")) {
                session.setState("onb-stamp", "stamp-manual")
                session.open(CheinLink.to("onb-stamp"))
            }
            .padding(.horizontal, CheinSpace.side)
            L01Button(title: CheinCopy(zh: "去设置开启", en: "Turn On in Settings"), kind: .secondary) {
                session.toast(CheinCopy(zh: "演示：将打开「设置 › 城瘾 › 位置」", en: "Demo: this would open Settings › Chein › Location"))
            }
            .padding(.horizontal, CheinSpace.side)
        default:
            heading(
                CheinCopy(zh: "让雾跟着你散开", en: "Let the fog follow you"),
                CheinCopy(zh: "城瘾用你的位置点亮走过的街道。只在你打开 App 时需要。", en: "Chein uses your location to light up the streets you walk, and only while the app is open.")
            )
            preview(CheinCopy(zh: "预览：边走边散的雾", en: "Preview: the fog lifts as you walk"), mode: "walk", ok: false)
            why
            L01Button(title: CheinCopy(zh: "继续", en: "Continue")) { session.setState("onb-location", "loc-alert") }
                .padding(.horizontal, CheinSpace.side)
            L01Button(title: CheinCopy(zh: "先不开定位", en: "Not now"), kind: .secondary) {
                session.setState("onb-location", "loc-denied")
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var allowedStatus: some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: "checkmark")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.success)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            VStack(alignment: .leading, spacing: 0) {
                L01Text(session.locationOnce
                    ? CheinCopy(zh: "已允许 · 仅这一次", en: "Allowed · just this once")
                    : CheinCopy(zh: "已允许 · 使用 App 期间", en: "Allowed · while using the app"))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.success)
                L01Text(session.locationOnce
                    ? CheinCopy(zh: "下次打开城瘾时，系统会再问你一次。", en: "iOS will ask again the next time you open Chein.")
                    : CheinCopy(zh: "精确位置已开启，街道会沿着你的脚步亮起来。", en: "Precise location is on, so streets light up right along your footsteps."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.success.opacity(0.16), in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private func heading(_ title: CheinCopy, _ sub: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L01Text(title).font(.chein(.largeTitle, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            L01Text(sub).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func preview(_ tag: CheinCopy, mode: String, ok: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            L01FogField(showDot: mode != "denied", hole: mode != "denied")
            if mode == "reduced" {
                Circle()
                    .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    .frame(width: CheinSpace.rowHeight + CheinSpace.cta, height: CheinSpace.rowHeight + CheinSpace.cta)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack(spacing: CheinSpace.cardGap) {
                Image(systemName: ok ? "checkmark" : (mode == "denied" ? "lock" : "mappin"))
                L01Text(tag).font(.chein(.caption, weight: .semibold))
            }
            .foregroundStyle(ok ? CheinColor.success : CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(CheinSpace.side)
        }
        .frame(height: CheinSpace.rowHeight * 3)
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text((mode == "denied"
            ? CheinCopy(zh: "地图仍在雾中", en: "The map is still under fog")
            : CheinCopy(zh: "预览：你走过的街道上，雾慢慢散开", en: "Preview: the fog slowly lifts from the streets you walk")
        ).text(lang)))
    }

    private var why: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            whyRow("location.fill", CheinCopy(zh: "使用 App 期间", en: "While Using the App"), CheinCopy(zh: "推荐", en: "Recommended"), CheinCopy(zh: "打开城瘾时点亮街道、到站盖印。关掉 App，定位就停。", en: "Lights up streets and stamps stops while Chein is open. Close the app and location stops."), tint: true)
            whyRow("arrow.triangle.turn.up.right.circle", CheinCopy(zh: "始终", en: "Always"), CheinCopy(zh: "可选", en: "Optional"), CheinCopy(zh: "只有你打开「后台漫游记录」时才会再问。不开，一样能玩。", en: "We only ask if you turn on Background Roam Log. Without it, everything still works."), tint: false)
            whyRow("lock.fill", CheinCopy(zh: "只用来玩", en: "Only for play"), nil, CheinCopy(zh: "位置不出售、不做广告。你的足迹默认只有你自己看得到。", en: "Your location is never sold or used for ads. By default, only you can see your trail."), tint: false)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func whyRow(_ symbol: String, _ title: CheinCopy, _ badge: CheinCopy?, _ detail: CheinCopy, tint: Bool) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tint ? CheinColor.accent : CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(tint ? CheinColor.accent.opacity(0.2) : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: CheinSpace.cardGap) {
                    L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    if let badge {
                        L01Text(badge)
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(tint ? CheinColor.primaryText : CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.cardGap)
                            .padding(.vertical, CheinRadius.xs / 2)
                            .background(tint ? CheinColor.accent : CheinColor.secondaryFill, in: Capsule())
                    }
                }
                L01Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
        }
    }

    private func capabilityList(yes: [CheinCopy], no: [CheinCopy]) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            ForEach(yes.indices, id: \.self) { i in
                labelRow(true, yes[i])
            }
            ForEach(no.indices, id: \.self) { i in
                labelRow(false, no[i])
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func labelRow(_ ok: Bool, _ text: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            Image(systemName: ok ? "checkmark" : "xmark")
                .foregroundStyle(ok ? CheinColor.success : CheinColor.textSecondary)
                .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                .accessibilityHidden(true)
            L01Text(text)
                .font(.chein(.body))
                .foregroundStyle(ok ? CheinColor.textPrimary : CheinColor.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(CheinCopy(
            zh: (ok ? "可以：" : "暂时不行：") + text.zh,
            en: (ok ? "Works: " : "Not yet: ") + text.en
        ).text(lang)))
    }

    private var systemAlert: some View {
        ZStack {
            CheinColor.ground.opacity(0.55).ignoresSafeArea()
            VStack(spacing: CheinSpace.side) {
                if state == "loc-precise" {
                    L01Text(CheinCopy(zh: "“城瘾”想使用你的精确位置", en: "“Chein” Would Like to Use Your Precise Location"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                    L01Text(CheinCopy(zh: "到站打卡需要知道你已经走到了门口。仅在这次使用 App 期间有效。", en: "Checking in at a stop needs to know you've reached the door. This only applies while you're using the app this time."))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                    L01Button(title: CheinCopy(zh: "允许一次", en: "Allow Once"), kind: .secondary) { grant("precise-once") }
                    L01Button(title: CheinCopy(zh: "不允许", en: "Don't Allow"), kind: .secondary) { grant("precise-no") }
                } else {
                    L01Text(CheinCopy(zh: "允许“城瘾”使用你的位置吗？", en: "Allow “Chein” to use your location?"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                    L01Text(CheinCopy(zh: "打开城瘾时，用于点亮你走过的街道，并在你到站时盖印。", en: "While you're using Chein, your location lights up the streets you walk and stamps your passport when you reach a stop."))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                    ZStack(alignment: .topTrailing) {
                        ZStack {
                            L01FogField(showDot: false, hole: session.preciseOn)
                            if session.preciseOn {
                                Circle()
                                    .fill(CheinColor.accent)
                                    .frame(width: CheinRadius.s, height: CheinRadius.s)
                                    .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 3))
                                    .shadow(color: CheinColor.accent.opacity(0.45), radius: CheinRadius.s)
                            } else {
                                Circle()
                                    .stroke(CheinColor.warning, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                                    .background(Circle().fill(CheinColor.warning.opacity(0.2)))
                                    .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
                            }
                        }
                        Button {
                            session.preciseOn.toggle()
                        } label: {
                            Text((session.preciseOn ? CheinCopy(zh: "精确：开", en: "Precise: On") : CheinCopy(zh: "精确：关", en: "Precise: Off")).text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .buttonStyle(L01RootMinePressStyle())
                        .padding(CheinSpace.cardGap)
                        .accessibilityAddTraits(session.preciseOn ? .isSelected : [])
                    }
                    .frame(height: CheinSpace.rowHeight * 2)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    L01Button(title: CheinCopy(zh: "允许一次", en: "Allow Once"), kind: .secondary) { grant("once") }
                    L01Button(title: CheinCopy(zh: "使用 App 时允许", en: "Allow While Using App")) { grant("app") }
                    L01Button(title: CheinCopy(zh: "不允许", en: "Don't Allow"), kind: .secondary) { grant("deny") }
                }
            }
            .padding(CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(CheinSpace.side)
        }
        .accessibilityAddTraits(.isModal)
    }

    private func grant(_ key: String) {
        switch key {
        case "deny":
            session.setState("onb-location", "loc-denied")
        case "precise-no":
            session.setState("onb-location", "loc-reduced")
        case "precise-once":
            session.preciseOn = true
            session.locationOnce = true
            session.autoAdvance = true
            session.setState("onb-location", "loc-allowed")
        case "once":
            session.locationOnce = true
            session.autoAdvance = true
            session.setState("onb-location", session.preciseOn ? "loc-allowed" : "loc-reduced")
        default:
            session.locationOnce = false
            session.autoAdvance = true
            session.setState("onb-location", session.preciseOn ? "loc-allowed" : "loc-reduced")
        }
    }

    private func maybeAdvance() {
        guard state == "loc-allowed", session.autoAdvance else { return }
        session.autoAdvance = false
        let delay = reduceMotion ? L01Time.allowAdvanceReduced : L01Time.allowAdvance
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak session] in
            session?.open("onb-stamp")
        }
    }

    private func topBar(step: Int) -> some View {
        HStack {
            CheinBackButton { session.back() }
            Spacer()
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(1...3, id: \.self) { i in
                    Capsule()
                        .fill(i <= step ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .frame(width: CheinSpace.side, height: CheinRadius.xs)
                }
            }
            .accessibilityLabel(Text(CheinCopy(zh: "第 \(step) 步，共 3 步", en: "Step \(step) of 3").text(lang)))
            Spacer()
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

struct OnbStampPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ceremony = false
    @State private var sealTick = 0
    @State private var landed = 0
    @State private var inkIn = false

    var body: some View {
        Group {
            if state == "stamp-done" { done } else { hold }
        }
        .cheinHaptic(.heavy, trigger: sealTick)
        .cheinHaptic(.success, trigger: landed)
        .onChange(of: state) { _, new in
            if new == "stamp-done" {
                ceremony = false
                landed += 1
            }
        }
    }

    private var hold: some View {
        let d = session.district
        return ZStack {
            L01FogField(showDot: state != "stamp-manual", hole: state != "stamp-manual")
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                top
                location
                L01Text(state == "stamp-manual"
                    ? CheinCopy(zh: "从这里开始，\n盖下第一枚印", en: "Start here:\nstamp your first seal.")
                    : CheinCopy(zh: "在你站的地方，\n盖下第一枚印", en: "Where you stand,\nstamp your first seal."))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                L01Text(sub)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                Spacer()
                VStack(spacing: CheinSpace.side) {
                    L01HoldSeal(
                        glyph: d.glyph,
                        label: CheinCopy(zh: "按住盖印：\(d.name.zh)", en: "Hold to stamp: \(d.name.en)")
                    ) {
                        beginCeremony()
                    } onShort: {
                        session.holdHint = CheinCopy(zh: "再按久一点", en: "Hold a little longer")
                    }
                    L01Text(session.holdHint ?? CheinCopy(zh: "按住 1 秒，盖下这一枚", en: "Hold for 1 second to stamp"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(maxWidth: .infinity)
            }
            if ceremony { sealOverlay }
        }
    }

    private var sealOverlay: some View {
        let d = session.district
        let sub = state == "stamp-manual"
            ? CheinCopy(zh: "\(d.name.zh) · 起点印", en: "\(d.name.en) · starter stamp")
            : CheinCopy(zh: "\(d.name.zh) · \(d.area.zh)", en: "\(d.name.en) · \(d.area.en)")
        return ZStack {
            CheinColor.ground.opacity(0.62).ignoresSafeArea()
            VStack(spacing: CheinSpace.side) {
                ZStack {
                    RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                        .fill(CheinColor.primaryFill)
                        .padding(-CheinSpace.titleToContent)
                    RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
                        .fill(CheinColor.sealInk)
                    VStack(spacing: CheinSpace.cardGap) {
                        Text(d.glyph)
                            .font(.chein(.largeTitle, weight: .black))
                            .foregroundStyle(CheinColor.primaryFill)
                        Text("城瘾")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryFill.opacity(0.9))
                    }
                }
                .frame(width: CheinSpace.rowHeight * 2 + CheinSpace.cta, height: CheinSpace.rowHeight * 2 + CheinSpace.cta)
                .scaleEffect(inkIn ? 1 : 1.7)
                .rotationEffect(.degrees(inkIn ? -4 : -14))
                .opacity(inkIn ? 1 : 0)
                .animation(reduceMotion ? nil : CheinMotion.pop, value: inkIn)
                L01Text(CheinCopy(zh: "第一枚印", en: "First stamp"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                L01Text(sub)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                HStack(spacing: CheinSpace.cardGap) {
                    RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                        .fill(CheinColor.sealInk)
                        .frame(width: CheinSpace.side, height: CheinSpace.side)
                    L01Text(CheinCopy(zh: "漫游护照 1 枚", en: "Roam Passport 1"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinSpace.sectionTop)
                .background(CheinColor.surface, in: Capsule())
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(Text(CheinCopy(zh: "第一枚印，\(sub.zh)", en: "First stamp, \(sub.en)").text(lang)))
    }

    private func beginCeremony() {
        guard !ceremony else { return }
        inkIn = false
        ceremony = true
        sealTick += 1
        DispatchQueue.main.async { inkIn = true }
        let wait = reduceMotion ? 0.35 : 1.5
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak session] in
            inkIn = false
            session?.setState("onb-stamp", "stamp-done")
            DispatchQueue.main.async { inkIn = true }
        }
    }

    private var sub: CheinCopy {
        switch state {
        case "stamp-manual":
            CheinCopy(zh: "这是一枚起点印，不需要定位。开启定位后，走过的街道会自己亮起来。", en: "This is a starter stamp, no location needed. Turn on location and the streets you walk will light up by themselves.")
        case "stamp-approx":
            CheinCopy(zh: "大致位置就够了：这一枚属于你所在的整个街区。", en: "Approximate is enough: this stamp covers your whole neighbourhood.")
        default:
            CheinCopy(zh: "不用走路。这一枚，属于你此刻所在的街区。", en: "No walking needed. This one belongs to the neighbourhood you're in right now.")
        }
    }

    @ViewBuilder
    private var location: some View {
        let d = session.district
        if state == "stamp-manual" {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                locChip(
                    CheinCopy(zh: "\(d.name.zh) · \(d.area.zh)", en: "\(d.name.en) · \(d.area.en)"),
                    CheinCopy(zh: "手动选择", en: "Chosen manually"),
                    CheinColor.textTertiary
                )
                L01Segments(titles: L01Fixtures.districts.map(\.name), index: $session.districtIndex)
                    .padding(.horizontal, -CheinSpace.side)
                    .accessibilityLabel(Text(CheinCopy(zh: "选择你现在所在的区", en: "Choose the district you're in now").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
        } else if state == "stamp-approx" {
            locChip(
                CheinCopy(zh: "\(d.name.zh)区附近", en: "Near \(d.name.en)"),
                CheinCopy(zh: "大致位置 · 约 1.6 公里", en: "Approximate · about 1.6 km"),
                CheinColor.warning
            )
            .padding(.horizontal, CheinSpace.side)
        } else {
            locChip(
                CheinCopy(zh: "\(d.name.zh) · \(d.area.zh)", en: "\(d.name.en) · \(d.area.en)"),
                CheinCopy(zh: "精确定位 · ±12 米", en: "Precise · ±12 m"),
                CheinColor.success
            )
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func locChip(_ title: CheinCopy, _ detail: CheinCopy, _ color: Color) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Circle().fill(color).frame(width: CheinRadius.s, height: CheinRadius.s)
            VStack(alignment: .leading, spacing: 0) {
                L01Text(title).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                L01Text(detail).font(.chein(.caption)).foregroundStyle(color)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .background(.ultraThinMaterial, in: Capsule())
    }

    private var top: some View {
        HStack {
            CheinBackButton { session.back() }
            Spacer()
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(1...3, id: \.self) { i in
                    Capsule().fill(CheinColor.textPrimary).frame(width: CheinSpace.side, height: CheinRadius.xs)
                }
            }
            .accessibilityLabel(Text(CheinCopy(zh: "第 3 步，共 3 步", en: "Step 3 of 3").text(lang)))
            Spacer()
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var done: some View {
        let d = session.district
        let rest = ["黄浦", "静安", "长宁", "虹口", "普陀", "杨浦", "浦东"].filter { $0 != d.name.zh }
        return ZStack {
            L01FogField(showDot: false, hole: true).ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Spacer()
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        L01Text(CheinCopy(zh: "漫游护照", en: "Roam Passport"))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                        Spacer()
                        Text("SHANGHAI · No.0001")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: CheinSpace.cardGap) {
                        Text(d.glyph)
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinColor.primaryFill)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.s))
                            .scaleEffect(inkIn ? 1 : 1.7)
                            .rotationEffect(.degrees(inkIn ? -4 : -14))
                            .opacity(inkIn ? 1 : 0)
                            .animation(reduceMotion ? nil : CheinMotion.pop, value: inkIn)
                            .onAppear { inkIn = true }
                            .rotationEffect(.degrees(-6))
                        ForEach(rest, id: \.self) { name in
                            Text(name)
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .frame(minHeight: CheinHit.minimum)
                        }
                    }
                    HStack {
                        L01Text(CheinCopy(zh: "1 枚印章", en: "1 stamp"))
                        Spacer()
                        L01Text(CheinCopy(zh: "上海 1 / 16 区", en: "Shanghai 1 / 16 districts"))
                    }
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(CheinCopy(
                    zh: "漫游护照：1 枚印章，\(d.name.zh)",
                    en: "Roam passport: 1 stamp, \(d.name.en)"
                ).text(lang)))
                L01Text(CheinCopy(zh: "第一枚，盖好了。", en: "Your first stamp is down."))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(
                    zh: "\(d.name.zh)的雾散开了一小块。出门走几步，整条街都会亮起来。",
                    en: "A little of \(d.name.en)'s fog has lifted. Walk a few blocks and whole streets will light up."
                ))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "去漫游", en: "Go Roam")) {
                    session.roamTab = 1
                    session.open(CheinLink.to("roam"))
                }
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "保存到账号", en: "Save to account"), kind: .secondary) {
                    session.open(CheinLink.to("onb-account"))
                }
                .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "印章先存在这台手机上。稍后注册也可以，换手机不会丢。", en: "Your stamps are saved on this phone for now. Sign up later and they'll follow you to a new phone."))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }
}

struct L01HoldSeal: View {
    let glyph: String
    let label: CheinCopy
    let onDone: () -> Void
    let onShort: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var progress: CGFloat = 0
    @State private var pressing = false
    @State private var done = false
    @State private var started: Date?

    var body: some View {
        ZStack {
            Circle().stroke(CheinColor.textTertiary, lineWidth: CheinRadius.xs / 2)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(CheinColor.sealInk, style: StrokeStyle(lineWidth: CheinRadius.xs, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .stroke(CheinColor.sealInk.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .padding(CheinSpace.side)
                .opacity(0.35 + (0.65 * progress))
            Text(glyph)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.sealInk.opacity(0.35 + (0.65 * progress)))
        }
        .frame(width: CheinSpace.rowHeight * 2 + CheinSpace.cta, height: CheinSpace.rowHeight * 2 + CheinSpace.cta)
        .scaleEffect(pressing ? 0.94 : 1)
        .animation(CheinMotion.press, value: pressing)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in begin() }
                .onEnded { _ in end() }
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityAction { finish() }
        .onReceive(Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()) { _ in
            guard pressing, let started, !done else { return }
            let value = min(1, Date().timeIntervalSince(started) / L01Time.stampHold)
            progress = value
            if value >= 1 { finish() }
        }
        .cheinHaptic(.light, trigger: pressing)
    }

    private func begin() {
        guard !done, !pressing else { return }
        pressing = true
        started = Date()
    }

    private func end() {
        guard !done else { return }
        let held = progress
        pressing = false
        if held < 1 {
            if held > 0.04 { onShort() }
            withAnimation(CheinMotion.swipeBackCancel) { progress = 0 }
        }
    }

    private func finish() {
        guard !done else { return }
        done = true
        pressing = false
        progress = 1
        onDone()
    }
}

struct OnbAccountPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @StateObject private var deck = L01Deck()

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L01PushedHeader(title: CheinCopy(zh: "保存你的印章", en: "Save your stamps"))
                L01Text(CheinCopy(zh: "印章先存在这台手机上。登录后会存进账号，换手机也不会丢。", en: "Your stamps are on this phone for now. Sign in to save them to your account so a new phone won't lose them."))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "登录并保存", en: "Sign in and save")) {
                    deck.present(AccountSheet(trigger: "save"))
                }
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "以后再说", en: "Not now"), kind: .secondary) { session.back() }
                    .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "审阅：其他需要登录的时刻", en: "Review: other moments that need sign-in"))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.cardGap) {
                    review(CheinCopy(zh: "发布帖文", en: "publish your post"), "post")
                    review(CheinCopy(zh: "购买门票", en: "buy your tickets"), "buy")
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .task(id: state) {
            let key = state == "normal" ? "save" : String(state.replacingOccurrences(of: "acct-", with: ""))
            guard ["save", "post", "buy"].contains(key) else { return }
            try? await Task.sleep(nanoseconds: UInt64(L01Time.statusHold * 1_000_000_000))
            if Task.isCancelled { return }
            deck.present(AccountSheet(trigger: key))
        }
        .overlay { L01DeckHost(deck: deck) }
    }

    private func review(_ title: CheinCopy, _ key: String) -> some View {
        Button {
            deck.present(AccountSheet(trigger: key))
        } label: {
            Text(title.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.cardGap)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L01RootMinePressStyle())
    }
}

struct AccountSheet: View {
    let trigger: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.l01Dismiss) private var l01Dismiss

    private var actionName: CheinCopy {
        switch trigger {
        case "post": CheinCopy(zh: "发布帖文", en: "publish your post")
        case "buy": CheinCopy(zh: "购买门票", en: "buy your tickets")
        default: CheinCopy(zh: "保存印章", en: "save your stamps")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                Text(session.district.glyph)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.primaryFill)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.sealInk, in: CheinRadius.continuous(CheinRadius.s))
                L01Text(CheinCopy(zh: "这台手机上有 1 枚印章\n还没有备份", en: "1 stamp on this phone\nNot backed up yet"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            L01Text(CheinCopy(zh: "保存你的印章", en: "Save your stamps"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(
                zh: "登录后，会接着帮你\(actionName.zh)。你的印章和点亮的街道会一起存进账号，换手机也不丢。",
                en: "Sign in and we'll \(actionName.en) right after. Your stamps and lit streets move to your account, so a new phone won't lose them."
            ))
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textSecondary)
            L01Button(title: CheinCopy(zh: "通过 Apple 继续", en: "Continue with Apple"), haptic: .success) {
                signed(CheinCopy(zh: "已通过 Apple 登录 · 印章已保存", en: "Signed in with Apple · stamps saved"))
            }
            L01Button(title: CheinCopy(zh: "微信登录", en: "Sign in with WeChat"), kind: .secondary, haptic: .success) {
                signed(CheinCopy(zh: "已通过微信登录 · 印章已保存", en: "Signed in with WeChat · stamps saved"))
            }
            L01Button(title: CheinCopy(zh: "手机号登录", en: "Sign in with phone number"), kind: .secondary) {
                l01Dismiss()
                session.sheet = nil
                session.open(CheinLink.to("login"))
            }
            L01Button(title: CheinCopy(zh: "以后再说", en: "Not now"), kind: .secondary, haptic: .light) {
                l01Dismiss()
                session.sheet = nil
            }
            L01Text(CheinCopy(zh: "继续即表示同意城瘾的用户协议和隐私政策", en: "By continuing you agree to Chein's Terms of Service and Privacy Policy"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
        }
    }

    private func signed(_ login: CheinCopy) {
        let pending = followUp
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak session] in
            session?.sheet = nil
            session?.toast(login)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak session] in
                session?.toast(pending)
            }
        }
    }

    private var followUp: CheinCopy {
        switch trigger {
        case "post": CheinCopy(zh: "帖文已发布", en: "Post published")
        case "buy": CheinCopy(zh: "已进入下单", en: "On to checkout")
        default: CheinCopy(zh: "印章已保存到账号", en: "Stamps saved to your account")
        }
    }
}

struct L01FogField: View {
    var showDot: Bool = true
    var hole: Bool = true

    var body: some View {
        GeometryReader { geo in
            let cols = 12
            let rows = 16
            let w = geo.size.width / CGFloat(cols)
            let h = geo.size.height / CGFloat(rows)
            ZStack {
                CheinColor.ground
                ForEach(0..<rows, id: \.self) { r in
                    ForEach(0..<cols, id: \.self) { c in
                        let near = hole && abs(c - 6) <= 1 && abs(r - 6) <= 1
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(near ? CheinColor.accent.opacity(0.05) : CheinColor.accent.opacity(0.22))
                            .frame(width: max(1, w - 3), height: max(1, h - 3))
                            .position(x: w * (CGFloat(c) + 0.5), y: h * (CGFloat(r) + 0.5))
                    }
                }
                if showDot {
                    Circle()
                        .fill(CheinColor.accent)
                        .frame(width: CheinRadius.s, height: CheinRadius.s)
                        .overlay(Circle().stroke(CheinColor.primaryFill, lineWidth: 3))
                        .shadow(color: CheinColor.accent.opacity(0.45), radius: CheinRadius.s)
                        .position(x: geo.size.width * 0.52, y: geo.size.height * 0.4)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
