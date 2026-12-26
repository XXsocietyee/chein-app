import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 漫游 · walking map (`proto/pages/roam-journey/xcx-roam-root.js` `mapScreen`): the light street map, the address
/// pill, state tips / top cards, the fog progress card (`.xcx-pcard`), and the bar 更多 / 继续·暂停 / 拍照
/// (long-press the main button 3 s to end the roam). The pace place card is a non-dimming system sheet, 输入地址 a
/// system sheet, 取景 the system camera. The other sheets and the pin place card come from `L01RoamMapOverlays`.
struct L01RoamMapScreen: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @State private var holding = false
    @State private var suppressTap = false
    @State private var holdTask: Task<Void, Never>?
    @State private var holdTicks = 0
    @State private var taps = 0
    @State private var recoverBusy = false

    /// `const running = state === 'idle' || state === 'hold'`.
    private var running: Bool { state == "idle" || state == "hold" }
    private var holdShown: Bool { state == "hold" || holding }
    private var shops: Bool { state == "shops" || state == "shops-error" }

    private func go(_ next: String) {
        taps += 1
        session.setState("roam", next)
    }

    var body: some View {
        ZStack {
            L01RoamMapArt()
                .ignoresSafeArea()
                .modifier(L01RoamCamCover(isPresented: camShown) { took in camDone(took) })
            if state == "shops" {
                // Reference roam@shops-error keeps the map undimmed. `.xcx-dim[data-state=map]`: tap the dimmed map to put the shop strip away.
                Button { go("map") } label: {
                    L01RoamWalkTone.dim
                        .ignoresSafeArea()
                }
                .buttonStyle(L01PressStyle(scale: 1))
                .accessibilityLabel(Text(CheinCopy(zh: "收起附近商家", en: "Hide nearby shops").text(lang)))
                .transition(.opacity)
            }
            VStack(spacing: 0) {
                searchPill
                if camFallback {
                    // `.xcx-cam` without a camera: the viewfinder card over the map, between the pill and the bar.
                    L01RoamCamFallback(close: { camDone(false) }, shoot: { camDone(true) })
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                        .transition(.opacity)
                    bar
                } else {
                    topArea
                    Spacer(minLength: CheinSpace.side)
                    bottomArea
                }
            }
        }
        .animation(CheinMotion.glass, value: state)
        .cheinHidesDockWhileVisible()
        .cheinHaptic(.light, trigger: taps)
        .cheinHaptic(.medium, trigger: holdTicks)
        .onDisappear {
            holdTask?.cancel()
            holdTask = nil
            holding = false
        }
        .modifier(L01RoamMapOverlays(state: state))
    }

    // MARK: presentation bindings

    /// The system camera opens only when this device has one; otherwise `L01RoamCamFallback` is drawn over the map.
    private var hasCamera: Bool { OnbStampCameraAccess.current == .allowed }
    private var camFallback: Bool { state == "cam" && !hasCamera }

    private func camDone(_ took: Bool) {
        session.setState("roam", "map")
        if took { session.toast(CheinCopy(zh: "已拍摄", en: "Photo taken")) }
    }

    private var camShown: Binding<Bool> {
        Binding(
            get: { state == "cam" && hasCamera },
            set: { on in if !on && state == "cam" { session.setState("roam", "map") } }
        )
    }

    private var searchShown: Binding<Bool> {
        Binding(
            get: { state == "search" },
            set: { on in if !on && state == "search" { session.setState("roam", "map") } }
        )
    }

    private var paceShown: Binding<Bool> {
        Binding(
            get: { L01RoamPaceSheet.states.contains(state) },
            set: { on in if !on && L01RoamPaceSheet.states.contains(state) { session.setState("roam", "map") } }
        )
    }

    // MARK: 输入地址

    /// `.xcx-search`: white 44 pt pill, 🔍 输入地址 … filter.
    private var searchPill: some View {
        Button { go("search") } label: {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(L01RoamWalkTone.ink)
                L01Text(CheinCopy(zh: "输入地址", en: "Enter an address"))
                    .font(.chein(.subhead, weight: .semibold))
                    // The pill is white, so the prompt takes the light side's placeholder ink.
                    .foregroundStyle(CheinPalette.merchant.placeholder)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(L01RoamWalkTone.ink)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: L01RoamWalkMetric.search)
            .background(L01RoamWalkTone.paper, in: CheinRadius.continuous(L01RoamWalkMetric.searchRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.98))
        .accessibilityLabel(Text(CheinCopy(zh: "输入地址", en: "Enter an address").text(lang)))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.xs)
        .sheet(isPresented: searchShown) {
            L01RoamSearchSheet { session.setState("roam", "map") }
        }
    }

    // MARK: tips, pin count, top cards

    @ViewBuilder
    private var topArea: some View {
        switch state {
        case "map-slow":
            // `.xcx-tip[data-state=map]`: 地图没加载出来 · 重试.
            Button { go("map") } label: {
                tip(nil, CheinCopy(zh: "地图加载失败 · 重试", en: "Couldn't load the map · Retry"))
            }
            .buttonStyle(L01PressStyle())
            .padding(.top, L01RoamWalkMetric.tipGap)
        case "idle":
            tip("mappin", CheinCopy(zh: "原地停留中", en: "Staying in place"))
                .padding(.top, L01RoamWalkMetric.tipGap)
        case "map-recover":
            // `data-busy data-busy-then='{"state":"map"}'`: confirm the unconfirmed cells, then back to the map.
            Button {
                guard !recoverBusy else { return }
                taps += 1
                recoverBusy = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    recoverBusy = false
                    session.setState("roam", "map")
                }
            } label: {
                tip(recoverBusy ? nil : "exclamationmark.triangle.fill", CheinCopy(zh: "点亮的格子还没确认 · 确认", en: "Lit cells aren't confirmed yet · Confirm"), busy: recoverBusy)
            }
            .buttonStyle(L01PressStyle())
            .padding(.top, L01RoamWalkMetric.tipGap)
        case "offline":
            tip("exclamationmark.triangle.fill", CheinCopy(zh: "网络不稳定，足迹先记在这台手机上", en: "Unstable network. Your footprints are kept on this phone for now."))
                .padding(.top, L01RoamWalkMetric.tipGap)
        case "pin-count":
            // `.xcx-pin[data-toast=已回到这一带]`.
            Button {
                taps += 1
                session.toast(CheinCopy(zh: "已回到这一带", en: "Back to this area"))
            } label: {
                L01Text(CheinCopy(zh: "附近 12 个地点", en: "12 places nearby"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: L01RoamWalkMetric.pinHeight)
                    .background(L01RoamWalkTone.pin, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L01PressStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, L01RoamWalkMetric.topGap - (CheinHit.minimum - L01RoamWalkMetric.pinHeight) / 2)
        default:
            if L01RoamTopCard.states.contains(state) {
                L01RoamTopCard(state: state)
                    .padding(.horizontal, L01RoamWalkMetric.topSide)
                    .padding(.top, L01RoamWalkMetric.topGap)
                    .transition(.opacity)
            }
        }
    }

    /// `.xcx-tip`: centred dark capsule with an optional glyph.
    private func tip(_ symbol: String?, _ copy: CheinCopy, busy: Bool = false) -> some View {
        HStack(spacing: 6) {
            if busy {
                ProgressView()
                    .controlSize(.mini)
                    .tint(CheinColor.textPrimary)
            } else if symbol == "mappin" {
                L01APin(style: .caption)
            } else if let symbol {
                Image(systemName: symbol)
                    .font(.chein(.caption))
                    .accessibilityHidden(true)
            }
            L01Text(copy)
                .lineLimit(2)
        }
        .font(.chein(.footnote))
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(L01RoamWalkTone.tip, in: Capsule())
        .overlay(Capsule().strokeBorder(L01RoamWalkTone.tipLine, lineWidth: 1))
        .padding(.horizontal, CheinSpace.side * 2)
        .frame(maxWidth: .infinity)
    }

    // MARK: bottom: live card, shop strip, fog card, bar

    private var bottomArea: some View {
        VStack(spacing: 0) {
            if state == "live" {
                liveCard
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side + 8)
                    .padding(.bottom, CheinRadius.xs)
                    .transition(.opacity)
            }
            if state == "shops" {
                shopCard
            } else if state == "shops-error" {
                shopError
            } else {
                fogCard
            }
            bar
        }
    }

    /// `.xcx-live`: the 圣诞颂歌 activity card on the map (pushes activity-detail).
    private var liveCard: some View {
        Button {
            taps += 1
            session.open("activity-detail")
        } label: {
            ZStack(alignment: .bottomLeading) {
                CheinPicture("gameplay/xm-xa.jpg")
                LinearGradient(
                    stops: [.init(color: Color.black.opacity(0), location: 0.3), .init(color: Color.black.opacity(0.8), location: 1)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                VStack(alignment: .leading, spacing: 4) {
                    L01Text(CheinCopy(zh: "城市定向", en: "City Orienteering"))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(L01RoamWalkTone.ink)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(L01RoamWalkTone.tag, in: CheinRadius.continuous(6))
                    L01Text(CheinCopy(zh: "圣诞颂歌", en: "Christmas Carol"))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(1)
                    L01Text(CheinCopy(zh: "西安市碑林区·德福巷出发", en: "Starts at Defu Lane, Beilin, Xi'an"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.7))
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
            .frame(width: L01RoamWalkMetric.liveWidth, height: L01RoamWalkMetric.liveHeight)
            // A card of one size over the map: its three lines stop growing where they still fit.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .clipShape(CheinRadius.continuous(L01RoamWalkMetric.acRadius))
            .contentShape(CheinRadius.continuous(L01RoamWalkMetric.acRadius))
        }
        .buttonStyle(L01PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    /// `.xcx-shop`: 外滩源 1 号 · 180 米 · 去这儿, photo on the right.
    private var shopCard: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                L01Text(CheinCopy(zh: "外滩源 1 号", en: "No. 1 Waitanyuan"))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(L01RoamWalkTone.ink)
                Text(verbatim: lang == .en ? "180 m" : "180 米")
                    .font(.chein(.footnote))
                    .foregroundStyle(L01RoamWalkTone.ink.opacity(0.6))
                Button {
                    taps += 1
                    session.toast(CheinCopy(zh: "去这儿", en: "Go here"))
                } label: {
                    L01Text(CheinCopy(zh: "去这儿", en: "Go here"))
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(L01RoamWalkTone.paper)
                        .padding(.horizontal, 14)
                        .frame(minHeight: L01RoamWalkMetric.round)
                        .background(L01RoamWalkTone.ink, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle())
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
            CheinPicture("flavor-tour.jpg")
                .frame(width: L01RoamWalkMetric.shopPhoto, height: L01RoamWalkMetric.shopPhoto)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
        }
        .padding(14)
        .background(L01RoamWalkTone.paper, in: CheinRadius.continuous(L01RoamWalkMetric.shopRadius))
        .padding(.horizontal, CheinSpace.side)
        .transition(.opacity)
    }

    /// `shops-error`: 加载失败 · 商家没有读出来 · 重试 (back to shops).
    private var shopError: some View {
        VStack(alignment: .leading, spacing: 4) {
            L01Text(CheinCopy(zh: "加载失败", en: "Couldn't load"))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            L01Text(CheinCopy(zh: "商家没有读出来", en: "The shops didn't load"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            CheinCapsuleButton(CheinCopy(zh: "重试", en: "Retry").text(lang), haptic: .light) {
                session.setState("roam", "shops")
            }
            .padding(.top, CheinRadius.xs)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(L01RoamWalkMetric.shopRadius))
        .padding(.horizontal, CheinSpace.side)
        .transition(.opacity)
    }

    /// `.xcx-pcard.fog`: track + ⓘ 0/3 (玩法说明), then 0.0% 走过的街 / 0 条走完 / 0 圈住.
    private var fogCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Capsule()
                    .fill(L01RoamWalkTone.track)
                    .frame(maxWidth: .infinity)
                    .frame(height: L01RoamWalkMetric.track)
                    .accessibilityHidden(true)
                Button { go("rules") } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "info.circle")
                        Text(verbatim: "0/3")
                    }
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(L01RoamWalkTone.ink)
                    .padding(.horizontal, 10)
                    .frame(minHeight: L01RoamWalkMetric.pill)
                    .background(L01RoamWalkTone.paper, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "查看玩法说明", en: "How to play").text(lang)))
                .accessibilityValue(Text(verbatim: "0/3"))
            }
            HStack(alignment: .bottom, spacing: 0) {
                fogStat("0.0%", CheinCopy(zh: "走过的街", en: "Streets walked"), alignment: .leading)
                fogStat("0", CheinCopy(zh: "条走完", en: "Finished"), alignment: .center)
                fogStat("0", CheinCopy(zh: "圈住", en: "Enclosed"), alignment: .trailing)
            }
            // Three labels in one row: up to here 走过的街 and 条走完 are whole.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 17)
        .background {
            CheinRadius.continuous(L01RoamWalkMetric.fogRadius).fill(.ultraThinMaterial)
            CheinRadius.continuous(L01RoamWalkMetric.fogRadius).fill(L01RoamWalkTone.fogCard)
        }
        .overlay(CheinRadius.continuous(L01RoamWalkMetric.fogRadius).strokeBorder(L01RoamWalkTone.cardLine, lineWidth: 1))
        .padding(.horizontal, L01RoamWalkMetric.fogSide)
        .transition(.opacity)
    }

    private func fogStat(_ value: String, _ label: CheinCopy, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 7) {
            Text(verbatim: value)
                .font(.chein(.largeTitle, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(L01RoamWalkTone.paper)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            // White like the figures, not the grey of the HTML: grey on the grey card could not be read (review, pictures 34).
            L01Text(label)
                .font(.chein(.caption))
                .foregroundStyle(L01RoamWalkTone.paper)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .bottom))
        .accessibilityElement(children: .combine)
    }

    /// `.xcx-pbar`: 更多 · main (继续 / 暂停, 松开取消 while held; a black disc) · 拍照 (打卡 after a check-in).
    private var bar: some View {
        HStack(alignment: .top, spacing: L01RoamWalkMetric.barGap) {
            barButton(
                symbol: "ellipsis",
                title: CheinCopy(zh: "更多", en: "More"),
                label: CheinCopy(zh: "更多，打开工具抽屉", en: "More, opens the tools drawer")
            ) { go("more") }
            mainButton
            barButton(
                symbol: "camera.fill",
                title: state == "visit-ok" ? CheinCopy(zh: "打卡", en: "Check in") : CheinCopy(zh: "拍照", en: "Photo"),
                label: state == "visit-ok" ? CheinCopy(zh: "完成探店打卡", en: "Finish the shop check-in") : CheinCopy(zh: "拍摄探索照片", en: "Take an exploration photo")
            ) { go(state == "visit-ok" ? "checkin" : "cam") }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.side + 8)
        .padding(.bottom, CheinRadius.xs)
        .sheet(isPresented: paceShown) {
            L01RoamPaceSheet(
                state: state,
                setState: { next in session.setState("roam", next) },
                navigate: openMaps,
                toast: { copy in session.toast(copy) }
            )
        }
    }

    private func barButton(symbol: String, title: CheinCopy, label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(L01RoamWalkTone.ink)
                    .frame(width: L01RoamWalkMetric.disc, height: L01RoamWalkMetric.disc)
                    .background(L01RoamWalkTone.paper, in: Circle())
                L01Text(title)
                    .font(.chein(.caption, weight: .medium))
                    .foregroundStyle(L01RoamWalkTone.barLabel)
            }
            .padding(.top, (L01RoamWalkMetric.mainDisc - L01RoamWalkMetric.disc) / 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(L01PressStyle(scale: 0.92))
        .accessibilityLabel(Text(label.text(lang)))
    }

    /// Tap: 继续 → idle, 暂停 → map. Hold 3 s: ends the roam (→ arrive); after a short hold it shows 松开取消.
    private var mainButton: some View {
        let tone = L01RoamWalkTone.main
        let title: CheinCopy = holdShown
            ? CheinCopy(zh: "松开取消", en: "Release to cancel")
            : (running ? CheinCopy(zh: "暂停", en: "Pause") : CheinCopy(zh: "继续", en: "Resume"))
        let label: CheinCopy = running
            ? CheinCopy(zh: "暂停漫游，长按 3 秒结束本次漫游", en: "Pause roaming. Hold for 3 seconds to end this roam.")
            : CheinCopy(zh: "继续漫游，长按 3 秒结束本次漫游", en: "Resume roaming. Hold for 3 seconds to end this roam.")
        return Button {
            if holding || suppressTap {
                holding = false
                suppressTap = false
                return
            }
            go(running ? "map" : "idle")
        } label: {
            VStack(spacing: 7) {
                Image(systemName: (running || holdShown) ? "pause.fill" : "play.fill")
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: L01RoamWalkMetric.mainDisc, height: L01RoamWalkMetric.mainDisc)
                    .background(tone, in: Circle())
                L01Text(title)
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(tone)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(L01RoamHoldStyle(onPress: pressChanged))
        .accessibilityLabel(Text(label.text(lang)))
        .accessibilityAction(named: Text(CheinCopy(zh: "结束本次漫游", en: "End this roam").text(lang))) {
            go("arrive")
        }
        .accessibilityIdentifier("roam.map.main")
    }

    private func pressChanged(_ pressed: Bool) {
        holdTask?.cancel()
        holdTask = nil
        guard pressed else {
            if holding {
                suppressTap = true
                holding = false
            }
            return
        }
        suppressTap = false
        holdTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: L01RoamWalkMetric.holdShow)
            guard !Task.isCancelled else { return }
            holding = true
            holdTicks += 1
            try? await Task.sleep(nanoseconds: L01RoamWalkMetric.holdRest)
            guard !Task.isCancelled else { return }
            holding = false
            suppressTap = true
            holdTicks += 1
            session.setState("roam", "arrive")
        }
    }

    /// 导航: Apple Maps to 山阴路 (`data-toast="已打开地图导航"`).
    private func openMaps() {
        let query = "上海市虹口区山阴路".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "https://maps.apple.com/?q=\(query)") else { return }
        openURL(url)
        session.toast(CheinCopy(zh: "已打开地图导航", en: "Opened directions in Maps"))
    }
}

#if DEBUG
#Preview("漫游 · 地图") {
    L01FrameShell(page: "roam", state: "map")
        .environment(\.cheinLoginHost, .preview)
        .preferredColorScheme(.dark)
}
#endif
