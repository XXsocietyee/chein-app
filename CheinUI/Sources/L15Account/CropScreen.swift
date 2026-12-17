import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct CropScreen: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var offset: CGSize = .zero
    @State private var base: CGSize = .zero
    @State private var scale: CGFloat = AccountMetrics.cropMin
    @State private var pinchBase: CGFloat = AccountMetrics.cropMin

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
    }

    private var hero: Bool { params["from"] == "hero" }
    private var round: Bool { params["round"] == "1" }
    private var source: String { hero ? "home-bg.jpg" : "avatar.jpg" }
    private var title: CheinCopy { hero ? C("裁剪背景", "Crop background") : C("裁剪头像", "Crop avatar") }

    var body: some View {
        GeometryReader { geo in
            AccountScreen(ground: .settings) {
                // proto .member-crop .title: 600 17 pt, 62 pt from the top, 10 pt above the stage.
                Text(hub.text(title))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.top, max(0, CheinSpace.rowHeight - geo.frame(in: .global).minY))
                    .padding(.bottom, CheinRadius.s - 2)
                stage
                bar
            }
        }
        .task(id: phase) {
            guard phase == "submitting" else { return }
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
            case "normal", "submitting", "failed":
                cropper
            case "missing-param":
                AccountStatus(systemImage: "photo", title: C("没有可裁剪的图片", "No image to crop"))
            case "error":
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("图片没能打开", "Couldn't open image"),
                    detail: C("图片文件可能已损坏或被删除", "The image file may be damaged or deleted"),
                    actionTitle: C("重试", "Retry")
                ) {
                    withAnimation(CheinMotion.glass) { phase = "normal" }
                }
            case "loading":
                VStack(spacing: AccountMetrics.tight) {
                    AccountSpinner(color: CheinColor.textSecondary, size: CheinSpace.titleToContent + 4, line: AccountMetrics.thumb)
                    Text(hub.text(C("正在准备图片", "Preparing image")))
                        .font(.chein(.body))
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
                CheinPicture(source)
                    // home-bg.jpg is 520 × 386, avatar.jpg is square: keep each source's own aspect at 520 pt wide.
                    .frame(width: AccountMetrics.cropImage, height: hero ? AccountMetrics.cropImage * 386 / 520 : AccountMetrics.cropImage)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(hub.text(C("待裁剪图片", "Image to crop"))))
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
                        text: C("裁剪没有完成", "Cropping wasn’t completed"),
                        actionTitle: C("使用原图", "Use original")
                    ) { finish() }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, CheinSpace.cta + CheinSpace.side)
                }
                zoomStepper
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, CheinSpace.side)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(drag.simultaneously(with: pinch))
            .clipped()
        }
    }

    /// proto .frame box-shadow 0 0 0 2000px rgba(0,0,0,.6): everything outside the centred window is dimmed.
    private func scrim(side: CGFloat) -> some View {
        Rectangle()
            .fill(CheinColor.settingsGround.opacity(AccountMetrics.cropScrim))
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

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = CGSize(width: base.width + value.translation.width, height: base.height + value.translation.height)
            }
            .onEnded { value in
                let next = CGSize(width: base.width + value.translation.width, height: base.height + value.translation.height)
                let lim = AccountMetrics.cropPan * scale
                let clamped = CGSize(
                    width: min(lim, max(-lim, next.width)),
                    height: min(lim, max(-lim, next.height))
                )
                base = clamped
                withAnimation(CheinMotion.push) { offset = clamped }
            }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let next = pinchBase * value.magnification
                scale = min(AccountMetrics.cropMax, max(AccountMetrics.cropMin, next))
            }
            .onEnded { _ in
                pinchBase = scale
            }
    }

    private var zoomStepper: some View {
        HStack(spacing: 0) {
            zoomButton("−", C("缩小", "Zoom out"), -1)
            Rectangle()
                .fill(CheinColor.textTertiary.opacity(AccountMetrics.dim))
                .frame(width: AccountMetrics.rule, height: CheinHit.minimum)
            zoomButton("+", C("放大", "Zoom in"), 1)
        }
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
    }

    private func zoomButton(_ symbol: String, _ label: CheinCopy, _ direction: CGFloat) -> some View {
        Button {
            let next = min(AccountMetrics.cropMax, max(AccountMetrics.cropMin, scale + AccountMetrics.cropStep * direction))
            guard next != scale else {
                hub.pulse(.rigid)
                return
            }
            withAnimation(CheinMotion.glass) { scale = next }
            pinchBase = next
            hub.pulse(.selection)
        } label: {
            Text(symbol)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
        .accessibilityLabel(Text(hub.text(label)))
    }

    private var bar: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(spacing: CheinRadius.xs))
            : AnyLayout(HStackLayout(spacing: CheinSpace.side))
        return layout {
            Button {
                if phase == "submitting" { phase = "normal" }
                hub.back()
            } label: {
                Text(hub.text(phase == "missing-param" ? C("返回上一页", "Back to previous page") : C("取消", "Cancel")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            if !stacked { Spacer(minLength: 0) }
            if ["normal", "failed", "submitting"].contains(phase) {
                Button {
                    withAnimation(CheinMotion.push) {
                        offset = .zero
                        base = .zero
                        scale = AccountMetrics.cropMin
                        pinchBase = AccountMetrics.cropMin
                    }
                    hub.say(C("已还原", "Restored"), haptic: .light)
                } label: {
                    Text(hub.text(C("还原", "Restore")))
                        .font(.chein(.body, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(AccountPressStyle())
                // proto .bar justify-content:space-between: 还原 sits centred between 取消 and 选取.
                if !stacked { Spacer(minLength: 0) }
            }
            if phase == "error" {
                confirm(C("使用原图", "Use original")) { finish() }
            } else if phase != "missing-param" && phase != "loading" {
                confirm(rightTitle) {
                    withAnimation(CheinMotion.glass) { phase = "submitting" }
                }
            }
        }
        .padding(.horizontal, CheinRadius.card - CheinRadius.s + 2)
        .padding(.top, CheinSpace.side - CheinRadius.s + 2)
        .padding(.bottom, CheinSpace.titleToContent + CheinSpace.side)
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
            .padding(.horizontal, CheinRadius.card)
            .background(CheinColor.primaryFill, in: Capsule())
        }
        .buttonStyle(AccountPressStyle())
        .disabled(phase == "submitting")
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
