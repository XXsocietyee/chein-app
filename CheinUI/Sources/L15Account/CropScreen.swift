import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// The geometry of a picked photo under the crop window: what the window shows is what is cut.
enum CropWindow {
    /// The photo's drawn width: 520 pt, or as wide as it takes to fill the window's height.
    static func width(of photo: CGSize, window: CGFloat) -> CGFloat {
        guard photo.width > 0, photo.height > 0 else { return AccountMetrics.cropImage }
        return max(AccountMetrics.cropImage, window * photo.width / photo.height)
    }

    /// The distance to the photo's edges on each axis.
    static func pan(drawn: CGSize, scale: CGFloat, window: CGFloat) -> CGSize {
        CGSize(width: max(0, (drawn.width * scale - window) / 2), height: max(0, (drawn.height * scale - window) / 2))
    }

    /// The scale at which the window is a quarter of the photo's shorter side, the smallest cut the upload makes.
    static func largestScale(drawn: CGSize, window: CGFloat) -> CGFloat {
        let shorter = min(drawn.width, drawn.height)
        guard shorter > 0 else { return AccountMetrics.cropMax }
        return max(AccountMetrics.cropMin, min(AccountMetrics.cropMax, 4 * window / shorter))
    }
}

struct CropScreen: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var offsetX: CGFloat = 0
    @State private var offsetY: CGFloat = 0
    @State private var baseX: CGFloat = 0
    @State private var baseY: CGFloat = 0
    @State private var panning = false
    @State private var limitArmed = false
    @State private var scale: CGFloat = AccountMetrics.cropMin
    @State private var pinchBase: CGFloat = AccountMetrics.cropMin
    /// Live: the crop window's side on screen, so 选取 can map the window onto the picked photo's pixels.
    @State private var windowSide: CGFloat = AccountMetrics.cropSide
    /// Live upload failure text for the failed banner (nil = prototype copy).
    @State private var liveFailure: CheinCopy?

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
    }

    /// Live avatar crop: the photo 个人资料 picked. Without one (or without a provider) the page uses its sample.
    private var livePhoto: L15APickedPhoto? {
        guard L15ALive.data != nil, !hero, let id = params["photo"] else { return nil }
        return L15APhotoCache.picked[id]
    }

    /// Live, but nothing was picked for this crop (opened by link or after the photo was dropped).
    /// A live `from=hero` link has no cover to crop either (the cover is not part of the profile).
    private var liveMissing: Bool { L15ALive.data != nil && livePhoto == nil }

    /// The picked photo is on its way to the server.
    private var sendingLive: Bool { L15ALive.data != nil && phase == "submitting" }

    /// Drawn width of the source: 520 pt, more for a picked photo so wide that it would not fill the window's height.
    private var drawnWidth: CGFloat {
        guard let photo = livePhoto, photo.height > 0 else { return AccountMetrics.cropImage }
        return CropWindow.width(of: CGSize(width: photo.width, height: photo.height), window: windowSide)
    }

    /// Drawn height of the source, keeping its own aspect.
    private var drawnHeight: CGFloat {
        if let photo = livePhoto, photo.width > 0 {
            return drawnWidth * CGFloat(photo.height) / CGFloat(photo.width)
        }
        return hero ? AccountMetrics.cropImage * 386 / 520 : AccountMetrics.cropImage
    }

    private var offset: CGSize { CGSize(width: offsetX, height: offsetY) }
    private var hero: Bool { params["from"] == "hero" }
    private var round: Bool { params["round"] == "1" }
    private var source: String { hero ? "home-bg.jpg" : "avatar.jpg" }
    private var title: CheinCopy {
        if phase == "queue" { return C("裁剪 2/3", "Crop 2/3") }
        if hero { return C("裁剪背景", "Crop background") }
        return C("裁剪头像", "Crop avatar")
    }

    var body: some View {
        GeometryReader { geo in
            AccountScreen(ground: .settings) {
                VStack(spacing: 0) {
                // proto .member-crop .title: 600 17 pt, 62 pt from the top, 10 pt above the stage.
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    // Full-screen editor like the system photo crop: no bar; 取消 / 选取 at the bottom leave it.
                    .accountBarHidden()
                    // The bar is hidden, so the kit gives the edge swipe back; not while the crop is being sent.
                    .cheinSystemSwipeBack(phase != "submitting")
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.top, max(0, CheinSpace.rowHeight - geo.frame(in: .global).minY))
                    .padding(.bottom, CheinRadius.s - 2)
                stage
                bar(safeBottom: geo.safeAreaInsets.bottom)
                }
                // proto `.member-crop`: the photo editor sits on black, like the system crop.
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Color.black.ignoresSafeArea())
            }
        }
        .onAppear {
            if liveMissing, phase == "normal" { phase = "missing-param" }
        }
        .task(id: phase) {
            guard phase == "submitting" else { return }
            if livePhoto != nil {
                await liveUpload(crop: liveCrop)
                return
            }
            let revision = CheinRoute.exitRevision
            let stack = hub.stack
            // proto crop bind: the 处理中 pass finishes after one second.
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, phase == "submitting" else { return }
            guard revision == CheinRoute.exitRevision, stack == hub.stack else {
                phase = "normal"
                return
            }
            finish()
        }
    }

    @ViewBuilder private var stage: some View {
        ZStack {
            switch phase {
            case "normal", "submitting", "failed", "queue":
                cropper
            case "missing-param":
                AccountStatus(systemImage: "photo", title: C("没有可裁剪的图片", "No image to crop"))
            case "error":
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("图片没能打开", "Couldn't open image"),
                    detail: C("这张图片暂时无法读取，请重试或使用原图", "This image can't be read right now — retry or use the original"),
                    actionTitle: C("重试", "Retry")
                ) {
                    withAnimation(CheinMotion.glass) { phase = "normal" }
                }
            case "loading":
                VStack(spacing: AccountMetrics.tight) {
                    AccountSpinner(color: CheinColor.textSecondary, size: CheinRadius.card + 2)
                    Text(hub.text(C("正在准备图片", "Preparing image")))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            default:
                cropper
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var cropper: some View {
        GeometryReader { geo in
            let side = min(AccountMetrics.cropSide, min(geo.size.width, geo.size.height) - CheinSpace.side * 2)
            ZStack {
                // proto crop src: 背景 home-bg.jpg, 头像 avatar.jpg, drawn 520 pt wide under the frame.
                cropSource
                    // home-bg.jpg is 520 × 386, avatar.jpg is square: keep each source's own aspect at 520 pt wide.
                    .frame(width: drawnWidth, height: drawnHeight)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(hub.text(C("待裁剪图片", "Image to crop"))))
                    // VoiceOver: the drag as four named actions (the zoom buttons stay below).
                    .accessibilityAction(named: Text(hub.text(C("上移", "Move up")))) { nudge(0, -1) }
                    .accessibilityAction(named: Text(hub.text(C("下移", "Move down")))) { nudge(0, 1) }
                    .accessibilityAction(named: Text(hub.text(C("左移", "Move left")))) { nudge(-1, 0) }
                    .accessibilityAction(named: Text(hub.text(C("右移", "Move right")))) { nudge(1, 0) }
                    .allowsHitTesting(false)
                    .scaleEffect(scale)
                    .offset(offset)
                    // Keep the 520 pt picture from widening the stage, so scrim and frame stay centred on it.
                    .frame(width: geo.size.width, height: geo.size.height)
                scrim(side: side)
                cropWindow(side: side)
                if phase == "failed" {
                    AccountBanner(
                        tone: .failure,
                        text: liveFailure.map { C("头像没有上传：" + $0.zh, "Avatar not uploaded: " + $0.en) } ?? C("裁剪没有完成", "Cropping wasn’t completed"),
                        detail: liveFailure == nil ? C("裁剪结果没有生成，请重试或使用原图", "The crop wasn't created — retry or use the original") : nil,
                        actionTitle: livePhoto != nil ? C("重试上传", "Retry upload") : C("使用原图", "Use original")
                    ) {
                        if livePhoto != nil {
                            withAnimation(CheinMotion.glass) { phase = "submitting" }
                        } else {
                            finish()
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, CheinSpace.cta + CheinSpace.side)
                }
                zoomStepper
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    // `.zoom`: the 32 pt stepper ends 12 pt above the bar; its touch area is 6 pt larger.
                    .padding(.bottom, Self.stepperBottom - Self.stepperTouch)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear { windowSide = side }
            .onChange(of: side) { _, value in windowSide = value }
            .contentShape(Rectangle())
            .gesture(drag.simultaneously(with: pinch))
            .clipped()
        }
    }

    /// proto .frame box-shadow 0 0 0 2000px rgba(0,0,0,.6): everything outside the centred window is dimmed.
    private func scrim(side: CGFloat) -> some View {
        Rectangle()
            .fill(Color.black.opacity(AccountMetrics.cropScrim))
            .mask {
                ZStack {
                    Rectangle()
                    Group {
                        if round {
                            Circle()
                        } else {
                            Rectangle()
                        }
                    }
                    .frame(width: side, height: side)
                    .blendMode(.destinationOut)
                }
                .compositingGroup()
            }
            .allowsHitTesting(false)
    }

    private func cropWindow(side: CGFloat) -> some View {
        ZStack {
            if round {
                Circle().stroke(CheinColor.textPrimary.opacity(AccountMetrics.cropEdge), lineWidth: AccountMetrics.rule)
            } else {
                Rectangle().stroke(CheinColor.textPrimary.opacity(AccountMetrics.cropEdge), lineWidth: AccountMetrics.rule)
                thirds(side: side)
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
    }

    private func thirds(side: CGFloat) -> some View {
        let step = side / 3
        return Path { path in
            path.move(to: CGPoint(x: step, y: 0))
            path.addLine(to: CGPoint(x: step, y: side))
            path.move(to: CGPoint(x: step * 2, y: 0))
            path.addLine(to: CGPoint(x: step * 2, y: side))
            path.move(to: CGPoint(x: 0, y: step))
            path.addLine(to: CGPoint(x: side, y: step))
            path.move(to: CGPoint(x: 0, y: step * 2))
            path.addLine(to: CGPoint(x: side, y: step * 2))
        }
        .stroke(CheinColor.textPrimary.opacity(AccountMetrics.cropGrid), lineWidth: AccountMetrics.rule)
    }

    /// How far the source can move: a picked photo to its own edges, so the window never leaves it.
    private func pan(at scale: CGFloat) -> CGSize {
        guard livePhoto != nil else {
            return CGSize(width: AccountMetrics.cropPan * scale, height: AccountMetrics.cropPan * scale)
        }
        return CropWindow.pan(drawn: CGSize(width: drawnWidth, height: drawnHeight), scale: scale, window: windowSide)
    }

    /// The upload takes a zoom of 4 at most, so a picked photo is not shown larger than it will be cut.
    private var largestScale: CGFloat {
        guard livePhoto != nil else { return AccountMetrics.cropMax }
        return CropWindow.largestScale(drawn: CGSize(width: drawnWidth, height: drawnHeight), window: windowSide)
    }

    /// After zooming out, the photo comes back under the window.
    private func settle() {
        guard livePhoto != nil else { return }
        let lim = pan(at: scale)
        withAnimation(CheinMotion.push) {
            offsetX = min(lim.width, max(-lim.width, offsetX))
            offsetY = min(lim.height, max(-lim.height, offsetY))
        }
        baseX = offsetX
        baseY = offsetY
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                if panning == false {
                    panning = true
                    baseX = offsetX
                    baseY = offsetY
                }
                let lim = pan(at: scale)
                let rawX = baseX + value.translation.width
                let rawY = baseY + value.translation.height
                let outside = abs(rawX) > lim.width || abs(rawY) > lim.height
                if outside, limitArmed == false {
                    limitArmed = true
                    hub.pulse(.rigid)
                } else if outside == false {
                    limitArmed = false
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    offsetX = L15Feel.resist(rawX, range: -lim.width...lim.width)
                    offsetY = L15Feel.resist(rawY, range: -lim.height...lim.height)
                }
            }
            .onEnded { value in
                panning = false
                let lim = pan(at: scale)
                let predX = baseX + value.predictedEndTranslation.width
                let predY = baseY + value.predictedEndTranslation.height
                let clampedX = min(lim.width, max(-lim.width, predX))
                let clampedY = min(lim.height, max(-lim.height, predY))
                if (abs(predX) > lim.width || abs(predY) > lim.height), limitArmed == false {
                    hub.pulse(.rigid)
                }
                limitArmed = false
                baseX = clampedX
                baseY = clampedY
                withAnimation(panMotion(value.velocity.width)) { offsetX = clampedX }
                withAnimation(panMotion(value.velocity.height)) { offsetY = clampedY }
            }
    }

    /// One VoiceOver step of the drag, inside the same limits.
    private func nudge(_ dx: CGFloat, _ dy: CGFloat) {
        let lim = pan(at: scale)
        let step = AccountMetrics.cropPan / 2
        let nextX = min(lim.width, max(-lim.width, offsetX + dx * step))
        let nextY = min(lim.height, max(-lim.height, offsetY + dy * step))
        guard nextX != offsetX || nextY != offsetY else {
            hub.pulse(.rigid)
            return
        }
        withAnimation(CheinMotion.push) {
            offsetX = nextX
            offsetY = nextY
        }
        baseX = nextX
        baseY = nextY
        hub.pulse(.selection)
    }

    private func panMotion(_ velocity: CGFloat) -> Animation {
        velocity == 0 ? CheinMotion.push : L15Feel.spring(response: 0.36, dampingFraction: 0.86, velocity: velocity)
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let next = pinchBase * value.magnification
                scale = min(largestScale, max(AccountMetrics.cropMin, next))
            }
            .onEnded { _ in
                pinchBase = scale
                settle()
            }
    }

    private static let stepperBottom: CGFloat = 12
    /// What the 44 pt touch area adds above and below the 32 pt stepper.
    private static let stepperTouch: CGFloat = 6

    private var zoomStepper: some View {
        HStack(spacing: 0) {
            zoomButton("−", C("缩小", "Zoom out"), -1)
            Rectangle()
                .fill(CheinColor.textTertiary.opacity(AccountMetrics.dim))
                .frame(width: AccountMetrics.rule, height: CheinHit.minimum - Self.stepperTouch * 2)
            zoomButton("+", C("放大", "Zoom in"), 1)
        }
        .background {
            CheinRadius.continuous(CheinRadius.xs)
                .fill(CheinColor.secondaryFill)
                .padding(.vertical, Self.stepperTouch)
        }
    }

    private func zoomButton(_ symbol: String, _ label: CheinCopy, _ direction: CGFloat) -> some View {
        Button {
            let next = min(largestScale, max(AccountMetrics.cropMin, scale + AccountMetrics.cropStep * direction))
            guard next != scale else {
                hub.pulse(.rigid)
                return
            }
            withAnimation(CheinMotion.glass) { scale = next }
            pinchBase = next
            settle()
            hub.pulse(.selection)
        } label: {
            Text(symbol)
                .font(.chein(.title3))
                // The stepper keeps its height, so its signs stop growing inside it; VoiceOver has their names.
                .cheinBarText()
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
        .accessibilityLabel(Text(hub.text(label)))
    }

    /// `.member-crop .bar`: 22 pt sides, 16 pt above, 40 pt from the edge of the screen; the words have 10 pt around them.
    private func bar(safeBottom: CGFloat) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            Button {
                if phase == "submitting" { phase = "normal" }
                dropLivePhoto()
                hub.back()
            } label: {
                Text(hub.text(phase == "missing-param" ? C("返回上一页", "Back to previous page") : C("取消", "Cancel")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            // An upload that has started cannot be called back: Core counts a broken one as unknown and takes no
            // other photo after it. So 取消 waits for the answer, as the swipe back does.
            .disabled(sendingLive)
            .opacity(sendingLive ? 0.38 : 1)
            if !stacked { Spacer(minLength: 0) }
            if ["normal", "failed", "submitting", "queue"].contains(phase) {
                Button {
                    withAnimation(CheinMotion.push) {
                        offsetX = 0
                        offsetY = 0
                        baseX = 0
                        baseY = 0
                        scale = AccountMetrics.cropMin
                        pinchBase = AccountMetrics.cropMin
                    }
                    hub.say(C("已还原", "Restored"), haptic: .light)
                } label: {
                    Text(hub.text(C("还原", "Restore")))
                        .font(.chein(.body, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AccountPressStyle())
                // proto .bar justify-content:space-between: 还原 sits centred between 取消 and 选取.
                if !stacked { Spacer(minLength: 0) }
            }
            if phase == "error" {
                confirm(C("使用原图", "Use original")) {
                    if livePhoto != nil {
                        resetCrop()
                        withAnimation(CheinMotion.glass) { phase = "submitting" }
                    } else {
                        finish()
                    }
                }
            } else if phase != "missing-param" && phase != "loading" {
                confirm(rightTitle) {
                    withAnimation(CheinMotion.glass) { phase = "submitting" }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, max(6, 40 - safeBottom))
    }

    private var rightTitle: CheinCopy {
        if phase == "submitting" { return C("处理中", "Processing") }
        if phase == "failed" { return C("重试裁剪", "Retry cropping") }
        return C("选取", "Select")
    }

    private func confirm(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AccountMetrics.hair) {
                if phase == "submitting" {
                    AccountSpinner(color: CheinColor.primaryText, size: CheinRadius.m)
                }
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(CheinColor.primaryText)
            .frame(minHeight: CheinHit.minimum)
            .padding(.horizontal, 22)
            .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(AccountPressStyle())
        .disabled(phase == "submitting")
    }

    @ViewBuilder private var cropSource: some View {
        if let photo = livePhoto {
            L15APhotoView(jpeg: photo.jpeg)
        } else {
            CheinPicture(source)
        }
    }

    private func resetCrop() {
        offsetX = 0
        offsetY = 0
        baseX = 0
        baseY = 0
        scale = AccountMetrics.cropMin
        pinchBase = AccountMetrics.cropMin
    }

    /// Maps the on-screen window (centred, `windowSide` wide) onto the picked photo: the largest centred square is
    /// zoom 1; panning moves the window across the photo; zoom in shrinks the window in photo pixels.
    private var liveCrop: L15ACrop {
        guard let photo = livePhoto, photo.width > 0, photo.height > 0 else { return .centred }
        let shownWidth: Double = Double(drawnWidth * scale)
        guard shownWidth > 0 else { return .centred }
        let perPoint: Double = Double(photo.width) / shownWidth
        let shortest: Double = Double(min(photo.width, photo.height))
        let sidePixels: Double = min(shortest, max(1, Double(windowSide) * perPoint))
        let zoom: Double = min(4, max(1, shortest / sidePixels))
        let units: Double = (shortest / zoom).rounded(.down)
        // Window centre in photo pixels: the photo is centred under the window, then moved by `offset`.
        let centreX: Double = Double(photo.width) / 2 - Double(offset.width) * perPoint
        let centreY: Double = Double(photo.height) / 2 - Double(offset.height) * perPoint
        let travelX: Double = Double(photo.width) - units
        let travelY: Double = Double(photo.height) - units
        let horizontal: Double = travelX > 0 ? min(1, max(0, (centreX - units / 2) / travelX)) : 0.5
        let vertical: Double = travelY > 0 ? min(1, max(0, (centreY - units / 2) / travelY)) : 0.5
        return L15ACrop(horizontal: horizontal, vertical: vertical, zoom: zoom)
    }

    @MainActor private func liveUpload(crop: L15ACrop) async {
        guard let data = L15ALive.data, let photo = livePhoto else { return }
        liveFailure = nil
        let result: L15AWriteResult = await data.uploadPhoto(id: photo.id, crop: crop)
        guard phase == "submitting" else { return }
        switch result {
        case .done:
            L15APhotoCache.picked[photo.id] = nil
            let staged: L15AStagedPhotos = data.stagedPhotos()
            hub.pulse(.success)
            hub.profile.stagedAvatar = staged.avatar ?? photo.jpeg
            hub.say(L15APhotoCache.staged)
            hub.back()
        case .notSent, .rejected, .nameRefused:
            liveFailure = L15ALive.copy(result)
            withAnimation(CheinMotion.pop) { phase = "failed" }
            hub.pulse(.warning)
        case .signedOut, .unknown:
            // The provider dropped this photo; it cannot be sent again from here.
            L15APhotoCache.picked[photo.id] = nil
            hub.say(L15ALive.copy(result), haptic: .warning)
            hub.back()
        }
    }

    private func dropLivePhoto() {
        guard let data = L15ALive.data, let id = params["photo"] else { return }
        data.cancelPhoto(id: id)
        L15APhotoCache.picked[id] = nil
    }

    private func finish() {
        hub.pulse(.success)
        if hero {
            hub.profile.hero = source
            hub.say(C("背景已更新", "Background updated"))
        } else if L15ALive.data != nil {
            // Live: no picked photo reaches this page yet, so nothing is uploaded and nothing is claimed.
            hub.say(L15AProfileCache.notHere, haptic: .warning)
        } else {
            hub.profile.avatar = source
            hub.profile.avatarReview = true
            hub.say(C("头像已上传，审核中", "Avatar uploaded, under review"))
        }
        hub.back()
    }
}
