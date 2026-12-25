import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// stamp-earn — full-screen cover (type E, the kit's glass Close leading): the metro-station counter → be at the stop
// (one location reading, no track) → scan the plate code → the seal presses in (onb-stamp press, success haptic);
// at a partner shop the merchant colour version flips in. Base stamps are always free. Proto passport.js `stamp-earn`.
// The prototype's 1.8 s "locating" hand-off is the real location result here, never a timer.

struct L04StampEarnPage: View {
    @State var state: String
    let close: () -> Void
    @State var plateHelp = false
    @State var settings = false
    @State var pressed = false
    @State var flipped = false
    @State var earnTick = 0
    @State var toast: String?
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    init(initial: String, close: @escaping () -> Void) {
        _state = State(initialValue: initial)
        self.close = close
    }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L04SeasonLive.samples("stamp-earn") }
    private var stop: L04SeasonStamp? { L04SeasonSample.next }

    var body: some View {
        ZStack(alignment: .top) {
            CheinColor.ground.ignoresSafeArea()
            if samples, let stop {
                VStack(alignment: .leading, spacing: 0) {
                    top(stop)
                    heading(stop)
                    if state == "normal" {
                        Text(t("基础印章永远免费 · 不用买东西", "Base stamps are always free · no purchase"))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.accent)
                            .padding(.horizontal, 24)
                            .padding(.top, 14)
                    }
                    if state == "earned" {
                        L04SeasonSeals(glyphs: L04SeasonSample.glyphs, got: 10)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 18)
                    }
                    Spacer(minLength: 16)
                    actions
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, 40)
                }
            } else {
                VStack {
                    Spacer().frame(height: 60)
                    CheinUnavailable()
                    Spacer()
                }
            }
        }
        .preferredColorScheme(.dark)
        .cheinHaptic(.success, trigger: earnTick)
        .cheinSheet(isPresented: $plateHelp) { L04PlateHelpSheet { toast = t("已通知站点维护，谢谢反馈", "Reported to the stop's maintainers — thanks") } }
        .cheinAlert(t("去设置里开启定位？", "Turn on location in Settings?"), message: t("选择“使用 App 期间”即可。", "Choose “While Using the App”."),
                    isPresented: $settings,
                    actions: [CheinPopupAction(t("去设置", "Settings")) { openSettings() }])
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 130)
                    .transition(.opacity)
            }
        }
        .animation(CheinMotion.pop, value: toast)
        .task(id: toast) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .milliseconds(1600))
            toast = nil
        }
        .onAppear(perform: land)
        .onChange(of: state) { _, _ in land() }
    }

    private func land() {
        pressed = false
        flipped = false
        guard state == "earned" || state == "merchant" else { return }
        earnTick += 1
        if reduceMotion {
            pressed = true
            flipped = true
        } else {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.62).delay(0.15)) { pressed = true }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.3)) { flipped = true }
        }
    }

    /// Closes the cover (whoever presented it hears it through `close`).
    private func finish() {
        close()
        dismiss()
    }

    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        #endif
        state = "normal"
    }

    // MARK: top area: map / camera / stage

    @ViewBuilder private func top(_ stop: L04SeasonStamp) -> some View {
        switch state {
        case "scan": camera
        case "earned", "merchant": stage(stop)
        default: map(stop)
        }
    }

    private func map(_ stop: L04SeasonStamp) -> some View {
        CheinPicture("gameplay/map-9914601-dark.jpg")
            .overlay {
                LinearGradient(stops: [
                    .init(color: CheinColor.ground.opacity(0.2), location: 0), .init(color: CheinColor.ground.opacity(0), location: 0.4),
                    .init(color: CheinColor.ground, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
            .overlay {
                ZStack {
                    VStack(spacing: 6) {
                        L04SeasonBadge(stamp: stop, got: state == "already", size: 44)
                        Text(stop.station)
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .offset(x: 20, y: -40)
                    L04LocationDot(waiting: state == "locating")
                        .offset(x: state == "far" ? -110 : -10, y: state == "far" ? 110 : 30)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if lang == .zh {
                    Text(verbatim: "审图号：GS(2025)1508号")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(10)
                }
            }
            .frame(height: 420)
            .frame(maxWidth: .infinity)
            .clipped()
            .ignoresSafeArea(edges: .top)
            .accessibilityElement()
            .accessibilityLabel(Text(t("地图：\(stop.station)", "Map: \(stop.station)")))
    }

    private var camera: some View {
        CheinPicture("shanghai-slice.jpg")
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [44, 140]))
                    .frame(width: 230, height: 230)
                    .accessibilityHidden(true)
            }
            .frame(height: 440)
            .frame(maxWidth: .infinity)
            .clipped()
            .ignoresSafeArea(edges: .top)
            .accessibilityElement()
            .accessibilityLabel(Text(t("相机取景：对准站牌码", "Camera: aim at the stop sign code")))
    }

    @ViewBuilder private func stage(_ stop: L04SeasonStamp) -> some View {
        let merchant = state == "merchant"
        ZStack {
            RadialGradient(colors: [CheinColor.collectionInk.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: 200)
            if merchant, let first = L04SeasonSample.stamps.first {
                ZStack {
                    L04SeasonBadge(glyph: first.glyph, kind: .base, index: first.index, size: 170)
                        .opacity(flipped ? 0 : 1)
                    L04SeasonBadge(glyph: first.glyph, kind: .merchant, index: first.index, hasMerchant: true, size: 170)
                        .rotationEffect(.degrees(-4))
                        .rotation3DEffect(.degrees(flipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
                        .opacity(flipped ? 1 : 0)
                }
                .rotation3DEffect(.degrees(flipped ? 0 : 180), axis: (x: 0, y: 1, z: 0))
            } else {
                L04SeasonBadge(stamp: stop, got: true, size: 170, preferMerchant: false)
                    .scaleEffect(pressed ? 1 : 1.9)
                    .opacity(pressed ? 1 : 0)
            }
        }
        .frame(height: 420)
        .frame(maxWidth: .infinity)
        .ignoresSafeArea(edges: .top)
    }

    // MARK: heading and actions

    private func heading(_ stop: L04SeasonStamp) -> some View {
        let distance = state == "far" ? "340 米" : "12 米"
        let copy: (String, String, String?) = {
            switch state {
            case "locating": return (t("冬季·老城 · 第 10 枚", "Winter · Old Town · stamp 10"), t("正在定位", "Locating"), t("只用这一次，不记录轨迹", "Used once — no track is kept"))
            case "scan": return (t("\(stop.station) · 12 米", "\(stop.station) · 12 m"), t("对准站牌码", "Aim at the stop sign code"), t("站牌右下角", "Bottom right of the stop sign"))
            case "earned": return (t("\(stop.name) · 基础印章", "\(stop.name) · base stamp"), t("盖好了", "Stamped"), t("冬季·老城 10 / 12", "Winter · Old Town 10 / 12"))
            case "merchant": return (t("绿波廊 · 到店核销", "Lübolang · redeemed in the shop"), t("商家彩色版已解锁", "Merchant color version unlocked"), t("豫园 · 冬季·老城", "Yuyuan · Winter · Old Town"))
            case "far": return (t("\(stop.station) · \(distance)", "\(stop.station) · 340 m"), t("再走近一点", "Get a little closer"), t("50 米内可盖章", "Stamp within 50 m"))
            case "already": return (stop.station, t("已经盖过了", "Already stamped"), t("每站一人一枚", "One per person per stop"))
            case "bad-code": return (t("\(stop.station) · 12 米", "\(stop.station) · 12 m"), t("不是这一站的码", "That code is for another stop"), t("请扫\(stop.station)站牌", "Scan the stop sign at \(stop.station)"))
            case "loc-denied": return (stop.station, t("需要定位", "Location needed"), t("只在盖章时用一次", "Used once, only to stamp"))
            default: return (t("\(stop.station) · 12 米", "\(stop.station) · 12 m"), t("你到站了", "You're at the stop"), t("扫站牌码盖章", "Scan the stop sign code to stamp"))
            }
        }()
        return VStack(alignment: .leading, spacing: 6) {
            Text(copy.0).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            Text(copy.1).font(.chein(.title1, weight: .heavy)).foregroundStyle(CheinColor.textPrimary).accessibilityAddTraits(.isHeader)
            if let sub = copy.2 {
                Text(sub).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: 10) {
            switch state {
            case "locating":
                CheinCapsuleButton(t("定位中…", "Locating…"), isLoading: true) {}
                    .disabled(true)
            case "scan":
                CheinCapsuleButton(t("扫站牌码", "Scan stop sign code")) { state = "earned" }
                CheinCapsuleButton(t("打开手电筒", "Turn on the flashlight"), kind: .secondary, haptic: .light) { toast = t("已打开手电筒", "Flashlight on") }
            case "earned", "merchant":
                CheinCapsuleButton(t("查看印章册", "Open the stamp book")) { openBook() }
                CheinCapsuleButton(t("完成", "Done"), kind: .secondary, haptic: .light) { finish() }
            case "far":
                CheinCapsuleButton(t("步行导航", "Walking directions")) { toast = t("已打开步行导航", "Walking directions opened") }
                CheinCapsuleButton(t("重新定位", "Locate again"), kind: .secondary, haptic: .light) { state = "normal" }
            case "already":
                CheinCapsuleButton(t("查看印章册", "Open the stamp book")) { openBook() }
            case "bad-code":
                CheinCapsuleButton(t("重新扫码", "Scan again")) { state = "scan" }
                CheinCapsuleButton(t("找不到站牌码", "Can't find the stop sign code"), kind: .secondary, haptic: .light) { plateHelp = true }
            case "loc-denied":
                CheinCapsuleButton(t("去设置开启", "Turn on in Settings")) { settings = true }
            default:
                CheinCapsuleButton(t("扫站牌码", "Scan stop sign code")) { state = "scan" }
            }
        }
    }

    /// 查看印章册: the cover closes; opened from the book it returns there, otherwise the book is pushed.
    private func openBook() {
        let fromBook = session.path.last?.pageID == "stamp-set"
        finish()
        if !fromBook { session.open("stamp-set") }
    }
}

/// The location dot (accent, never system blue), pulsing while locating unless Reduce Motion is on.
struct L04LocationDot: View {
    let waiting: Bool
    @State var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(CheinPaper.location)
            .frame(width: 18, height: 18)
            .overlay(Circle().strokeBorder(CheinColor.textPrimary, lineWidth: 3))
            .background {
                Circle()
                    .fill(CheinPaper.location.opacity(pulse ? 0.08 : 0.22))
                    .frame(width: pulse ? 70 : 42, height: pulse ? 70 : 42)
            }
            .accessibilityHidden(true)
            .onAppear {
                guard waiting, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}

/// `bp-plate-help`: where the plate is, and reporting a broken one.
struct L04PlateHelpSheet: View {
    let report: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(t("找不到站牌码", "Can't find the stop sign code"))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                row(t("位置", "Where"), t("站牌右下角 · 夜里会亮", "Bottom right of the stop sign · lit at night"))
                Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 16)
                row(t("站牌损坏", "Stop sign damaged"), t("附近合作商家可代盖", "A partner shop nearby can stamp for you"))
            }
            .background(CheinColor.raised, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            CheinCapsuleButton(t("报告站牌问题", "Report a stop sign problem")) {
                dismiss()
                report()
            }
            .padding(.top, 6)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 28)
        .padding(.bottom, 14)
        .cheinSheetBody()
        .background(CheinColor.sheet.ignoresSafeArea())
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).foregroundStyle(CheinColor.textSecondary)
            Spacer(minLength: 12)
            Text(value).foregroundStyle(CheinColor.textPrimary).multilineTextAlignment(.trailing).l04SeasonWrap()
        }
        .font(.chein(.subhead))
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
private struct L04EarnPreview: View {
    let state: String
    @StateObject var session = L04Session()
    var body: some View { L04StampEarnPage(initial: state) {}.environmentObject(session) }
}

#Preview("stamp-earn locating") { L04EarnPreview(state: "locating") }
#Preview("stamp-earn normal") { L04EarnPreview(state: "normal") }
#Preview("stamp-earn scan") { L04EarnPreview(state: "scan") }
#Preview("stamp-earn earned") { L04EarnPreview(state: "earned") }
#Preview("stamp-earn merchant") { L04EarnPreview(state: "merchant") }
#Preview("stamp-earn far") { L04EarnPreview(state: "far") }
#Preview("stamp-earn already") { L04EarnPreview(state: "already") }
#Preview("stamp-earn bad-code") { L04EarnPreview(state: "bad-code") }
#Preview("stamp-earn loc-denied") { L04EarnPreview(state: "loc-denied") }
#endif
