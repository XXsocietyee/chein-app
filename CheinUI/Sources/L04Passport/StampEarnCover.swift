import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// stamp-earn 盖章 — type-E full-screen cover (prototype `passport.js`): one-time location at the station, then the
/// station-plate code; the pin presses in (onb-stamp press, `.success` haptic); the merchant colour version flips in.
/// States: locating, normal, scan, earned, merchant, far, already, bad-code, loc-denied.
///
/// There is no stamping endpoint yet (handoff/NATIVE-V4-PASSPORT.md), so this cover never writes to the server:
/// in the Debug review sample it walks the prototype's states locally; without a sample it shows unavailable.
/// It reads no location and uploads nothing.
struct StampEarnCover: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @State private var mode: String
    @State private var pressed = false
    @State private var flipped = false
    @State private var busy = false
    @State private var helpOpen = false
    @State private var settingsAsk = false
    @State private var toast: CheinCopy?
    @State private var successTick = 0
    @State private var earned = false
    let book: L04SeasonBook
    let stamp: L04SeasonStamp
    /// Called with whether a stamp was earned in this cover.
    let close: (Bool) -> Void
    private let sample: Bool

    init(state: String, book: L04SeasonBook, stamp: L04SeasonStamp, close: @escaping (Bool) -> Void) {
        _mode = State(initialValue: state)
        self.book = book
        self.stamp = stamp
        self.close = close
        if case .sample = L04SeasonSource.current { sample = true } else { sample = false }
    }

    private var merchantStamp: L04SeasonStamp { book.stamps.first { $0.merchant != nil } ?? stamp }

    var body: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.settingsGround.ignoresSafeArea()
            if !sample {
                L04SeasonStateBox(symbol: "seal", title: L04SeasonCopy.unavailableNote, detail: L04SeasonCopy.emptyBody)
                    .frame(maxHeight: .infinity)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    stage
                    head
                    Spacer(minLength: CheinSpace.side)
                    actions
                }
            }
            CheinGlassClose { close(earned) }
                .padding(.leading, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
        }
        .overlay(alignment: .bottom) {
            if let toast {
                L04ToastLine(text: toast)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop * 3)
                    .transition(.opacity)
            }
        }
        .cheinHaptic(.success, trigger: successTick)
        .cheinAlert(
            L04EarnCopy.settingsTitle.text(lang),
            message: L04EarnCopy.settingsBody.text(lang),
            isPresented: $settingsAsk,
            actions: [CheinPopupAction(L04EarnCopy.goSettings.text(lang)) {
                #if canImport(UIKit)
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                #endif
            }]
        )
        .sheet(isPresented: $helpOpen) {
            L04PlateHelpSheet { say(L04EarnCopy.reported) }
                .cheinPresentation(.medium)
        }
        .task(id: mode) {
            guard sample, mode == "locating" else { return }
            try? await Task.sleep(for: .milliseconds(1800))
            if mode == "locating" { withAnimation(CheinMotion.push) { mode = "normal" } }
        }
        .onChange(of: mode) { _, next in arrive(next) }
        .onAppear { arrive(mode) }
    }

    private func arrive(_ next: String) {
        if next == "earned" {
            earned = true
            pressed = false
            successTick += 1
            if reduceMotion { pressed = true } else { withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.15)) { pressed = true } }
        }
        if next == "merchant" {
            flipped = false
            successTick += 1
            if reduceMotion { flipped = true } else { withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.3)) { flipped = true } }
        }
    }

    private func say(_ copy: CheinCopy) {
        withAnimation(CheinMotion.glass) { toast = copy }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1600))
            withAnimation(CheinMotion.glass) { if toast == copy { toast = nil } }
        }
    }

    // MARK: top half: map / camera / stage

    @ViewBuilder private var stage: some View {
        switch mode {
        case "scan":
            ZStack {
                CheinPicture("shanghai-slice.jpg")
                L04Viewfinder()
            }
            .frame(height: 440)
            .clipped()
        case "earned", "merchant":
            ZStack {
                RadialGradient(colors: [L04SeasonTone.red.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: 220)
                if mode == "merchant" {
                    ZStack {
                        L04Pin(number: merchantStamp.number, kind: .base, size: 170)
                            .opacity(flipped ? 0 : 1)
                        L04Pin(number: merchantStamp.number, hasMerchant: true, kind: .merchant, size: 170)
                            .opacity(flipped ? 1 : 0)
                    }
                    .rotation3DEffect(.degrees(flipped ? 360 : 180), axis: (x: 0, y: 1, z: 0))
                } else {
                    L04Pin(number: stamp.number, kind: .base, size: 170)
                        .scaleEffect(pressed ? 1 : 1.9)
                        .opacity(pressed ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 420)
        default:
            ZStack {
                CheinPicture("gameplay/map-9914601-dark.jpg")
                LinearGradient(colors: [CheinColor.settingsGround.opacity(0.2), .clear, CheinColor.settingsGround], startPoint: .top, endPoint: .bottom)
                GeometryReader { geo in
                    VStack(spacing: 6) {
                        L04Pin(number: stamp.number, kind: mode == "already" ? .base : .empty, size: 44)
                        Text(stamp.station.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinRadius.xs)
                            .padding(.vertical, 2)
                            .background(CheinColor.settingsGround.opacity(0.6), in: CheinRadius.continuous(CheinRadius.xs))
                    }
                    .position(x: geo.size.width * 0.55, y: geo.size.height * 0.38)
                    L04GeoDot(waiting: mode == "locating")
                        .position(x: geo.size.width * (mode == "far" ? 0.22 : 0.46), y: geo.size.height * (mode == "far" ? 0.78 : 0.56))
                }
                if lang == .zh {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text(L04SeasonCopy.mapApproval.zh)
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                                .padding(CheinRadius.xs)
                        }
                    }
                }
            }
            .frame(height: 420)
            .clipped()
            .accessibilityHidden(true)
        }
    }

    // MARK: words (`.bp-earn-hd`)

    private var lines: (CheinCopy, CheinCopy, CheinCopy?) {
        let near = L04EarnCopy.near(stamp.station, 12)
        switch mode {
        case "locating": return (L04EarnCopy.nth(book.name, stamp.number), L04EarnCopy.checking, L04EarnCopy.oneTime)
        case "normal": return (L04EarnCopy.away(stamp.station, 12), L04EarnCopy.atStation, L04EarnCopy.nextScan)
        case "scan": return (near, L04EarnCopy.pointAt, L04EarnCopy.plateWhere)
        case "far": return (L04EarnCopy.away(stamp.station, 340), L04EarnCopy.closer, L04EarnCopy.within50)
        case "already": return (stamp.station, L04EarnCopy.alreadyToday, L04EarnCopy.onePer)
        case "bad-code": return (near, L04EarnCopy.wrongCode, L04EarnCopy.scanThis(stamp.station))
        case "loc-denied": return (stamp.station, L04EarnCopy.needLocation, L04EarnCopy.onceOnly)
        case "merchant":
            let m = merchantStamp
            return (L04EarnCopy.redeemAt(m.merchant?.name ?? m.name), L04EarnCopy.merchantUnlocked, L04EarnCopy.inBook(m.name, book.name))
        default:
            let after = min(book.got + 1, book.total)
            return (L04EarnCopy.baseOf(stamp.name), L04EarnCopy.done, L04EarnCopy.progress(book.name, after, book.total))
        }
    }

    private var head: some View {
        let (kicker, title, sub) = lines
        return VStack(alignment: .leading, spacing: 6) {
            Text(kicker.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
            Text(title.text(lang))
                .font(.chein(.title1, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap()
            if let sub {
                Text(sub.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap()
            }
            if ["normal", "earned", "merchant"].contains(mode) {
                Text((mode == "merchant" ? L04EarnCopy.keepsake : L04EarnCopy.free).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(L04SeasonTone.redText)
                    .padding(.top, CheinRadius.xs)
            }
        }
        .padding(.horizontal, CheinSpace.titleToContent)
        .padding(.top, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    // MARK: buttons (`.bp-earn-acts`)

    @ViewBuilder private var actions: some View {
        VStack(spacing: CheinPresentationStyle.pillGap) {
            switch mode {
            case "locating":
                CheinButton(L04EarnCopy.locating.text(lang), enabled: false) {}
            case "normal":
                CheinButton(L04EarnCopy.scanPlate.text(lang)) { withAnimation(CheinMotion.push) { mode = "scan" } }
            case "scan":
                CheinButton(busy ? L04EarnCopy.locating.text(lang) : L04EarnCopy.simulateScan.text(lang), enabled: !busy) {
                    busy = true
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(600))
                        busy = false
                        withAnimation(CheinMotion.push) { mode = "earned" }
                    }
                }
                CheinButton(L04EarnCopy.torch.text(lang), kind: .secondary, haptic: .light) { say(L04EarnCopy.torchOn) }
            case "far":
                CheinButton(L04EarnCopy.walk.text(lang)) { say(L04EarnCopy.walkOpened) }
                CheinButton(L04EarnCopy.relocate.text(lang), kind: .secondary, haptic: .light) { withAnimation(CheinMotion.push) { mode = "normal" } }
            case "already":
                CheinButton(L04EarnCopy.viewBook.text(lang)) { close(earned) }
            case "bad-code":
                CheinButton(L04EarnCopy.rescan.text(lang)) { withAnimation(CheinMotion.push) { mode = "scan" } }
                CheinButton(L04EarnCopy.cantFind.text(lang), kind: .secondary, haptic: .light) { helpOpen = true }
            case "loc-denied":
                CheinButton(L04EarnCopy.openSettings.text(lang)) { settingsAsk = true }
            default:
                CheinButton(L04EarnCopy.viewBook.text(lang)) { close(earned) }
                CheinButton(L04EarnCopy.finish.text(lang), kind: .secondary, haptic: .light) { close(earned) }
            }
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.bottom, CheinSpace.side)
    }
}

/// The blue location dot (`.bp-geo`), pulsing while locating.
private struct L04GeoDot: View {
    let waiting: Bool
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(CheinColor.accent)
            .frame(width: 18, height: 18)
            .overlay(Circle().stroke(CheinColor.textPrimary, lineWidth: 3))
            .background(Circle().fill(CheinColor.accent.opacity(pulse ? 0.08 : 0.22)).frame(width: pulse ? 70 : 42, height: pulse ? 70 : 42))
            .onAppear {
                guard waiting, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}

/// Four white corners and a scan line (`.bp-vf`).
private struct L04Viewfinder: View {
    @State private var down = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            L04Corners()
                .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
            Rectangle()
                .fill(CheinColor.textPrimary)
                .frame(height: 2)
                .shadow(color: CheinColor.textPrimary, radius: 6)
                .padding(.horizontal, 12)
                .offset(y: down ? 82 : -82)
        }
        .frame(width: 210, height: 210)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true)) { down = true }
        }
        .accessibilityHidden(true)
    }
}

private struct L04Corners: Shape {
    func path(in rect: CGRect) -> Path {
        let l: CGFloat = 38
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + l)); p.addLine(to: CGPoint(x: rect.minX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.minX + l, y: rect.minY))
        p.move(to: CGPoint(x: rect.maxX - l, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + l))
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY - l)); p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX + l, y: rect.maxY))
        p.move(to: CGPoint(x: rect.maxX - l, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - l))
        return p
    }
}

/// 找不到站牌码 — C sheet (`bp-plate-help`).
private struct L04PlateHelpSheet: View {
    let report: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Text(L04EarnCopy.cantFind.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.side + 4)
            Text(L04EarnCopy.plateHelp.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            // No report endpoint: this only thanks the player (see handoff).
            CheinButton(L04EarnCopy.reportPlate.text(lang)) {
                dismiss()
                report()
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side + 4)
    }
}

enum L04EarnCopy {
    static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

    static let checking = c("正在确认你在不在站点", "Checking you're at the station")
    static let oneTime = c("只用这一次定位，不记录轨迹", "One-time location, no track recorded")
    static let atStation = c("你已经在站点了", "You're at the station")
    static let nextScan = c("下一步：扫站牌上的码", "Next: scan the plate code")
    static let pointAt = c("对准站牌上的码", "Point at the code on the plate")
    static let plateWhere = c("码在站牌右下角，晚上会亮", "It's at the bottom right of the plate and lights up at night")
    static let closer = c("再走近一点", "Get a little closer")
    static let within50 = c("进入站点 50 米内才能盖章", "Stamping works within 50 m of the station")
    static let alreadyToday = c("今天已经盖过了", "Already stamped today")
    static let onePer = c("每一站的基础印章，一人一枚", "One base stamp per station per person")
    static let wrongCode = c("这个码不是这一站的", "This code isn't for this station")
    static let needLocation = c("需要定位才能盖章", "Stamping needs your location")
    static let onceOnly = c("只在盖章这一刻用一次定位", "Used once, only at the moment you stamp")
    static let merchantUnlocked = c("商家彩色版已解锁", "Merchant colour unlocked")
    static let done = c("盖好了", "Stamped")
    static let free = c("基础印章永远免费 · 不用买东西", "Base stamps are always free · no purchase needed")
    static let keepsake = c("彩色版只是纪念，不影响集齐", "Colour versions are keepsakes and don't affect the set")
    static let locating = c("定位中…", "Locating…")
    static let scanPlate = c("扫站牌码", "Scan plate code")
    static let simulateScan = c("模拟扫到站牌码", "Simulate a plate scan")
    static let torch = c("打开手电筒", "Turn on flashlight")
    static let torchOn = c("已打开手电筒", "Flashlight on")
    static let walk = c("步行导航", "Walking directions")
    static let walkOpened = c("已打开步行导航", "Walking directions opened")
    static let relocate = c("重新定位", "Locate me")
    static let viewBook = c("查看印章册", "View stamp book")
    static let finish = c("完成", "Done")
    static let rescan = c("重新扫码", "Scan again")
    static let cantFind = c("找不到站牌码", "Can't find the plate code")
    static let openSettings = c("去设置开启", "Turn On in Settings")
    static let settingsTitle = c("去设置里开启定位？", "Turn on location in Settings?")
    static let settingsBody = c("选择“使用 App 期间”即可。", "Choose “While Using the App”.")
    static let goSettings = c("去设置", "Go to settings")
    static let plateHelp = c("站牌码在每个站点牌子的右下角，夜里会亮。站牌坏了或被挡住时，可以在定位范围内让附近的合作商家帮你盖。", "The code is at the bottom right of every station plate and lights up at night. If a plate is broken or blocked, a nearby partner merchant can stamp for you while you're in range.")
    static let reportPlate = c("报告站牌问题", "Report a plate problem")
    static let reported = c("已通知站点维护，谢谢反馈", "Station upkeep notified — thanks")

    static func nth(_ book: CheinCopy, _ n: Int) -> CheinCopy { c("\(book.zh) · 第 \(n) 枚", "\(book.en) · No. \(n)") }
    static func away(_ station: CheinCopy, _ m: Int) -> CheinCopy { c("\(station.zh) · 距离 \(m) 米", "\(station.en) · \(m) m away") }
    static func near(_ station: CheinCopy, _ m: Int) -> CheinCopy { c("\(station.zh) · \(m) 米", "\(station.en) · \(m) m") }
    static func scanThis(_ station: CheinCopy) -> CheinCopy { c("请扫\(station.zh)站牌上的码", "Scan the plate at \(station.en)") }
    static func redeemAt(_ shop: CheinCopy) -> CheinCopy { c("\(shop.zh) · 到店核销", "\(shop.en) · in-store redemption") }
    static func inBook(_ stamp: CheinCopy, _ book: CheinCopy) -> CheinCopy { c("\(stamp.zh) · \(book.zh)", "\(stamp.en) · \(book.en)") }
    static func baseOf(_ stamp: CheinCopy) -> CheinCopy { c("\(stamp.zh) · 基础印章", "\(stamp.en) · base stamp") }
    static func progress(_ book: CheinCopy, _ got: Int, _ total: Int) -> CheinCopy {
        total - got > 0
            ? c("\(book.zh) \(got) / \(total) · 还差 \(total - got) 枚", "\(book.en) \(got) / \(total) · \(total - got) to go")
            : c("\(book.zh) \(got) / \(total) · 已集齐", "\(book.en) \(got) / \(total) · complete")
    }
}

/// stamp-earn opened as its own page id (review links): the cover content on the sample stop 露香园.
struct StampEarnPage: View {
    let state: String
    @EnvironmentObject private var session: L04Session

    var body: some View {
        let book = L04SeasonSample.book
        let stamp = book.stamps.first { !$0.earned } ?? book.stamps[0]
        StampEarnCover(state: state, book: book, stamp: stamp) { _ in session.pop() }
    }
}
