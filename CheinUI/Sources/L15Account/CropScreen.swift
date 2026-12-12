import CheinDesign
import SwiftUI

struct CropScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var phase: String
    @State private var offset: CGSize = .zero
    @State private var scale: CGFloat = AccountMetrics.cropMin

    init(state: String, params: [String: String]) {
        self.state = state
        self.params = params
        _phase = State(initialValue: state)
    }

    private var hero: Bool { params["from"] == "hero" }
    private var round: Bool { params["round"] == "1" }
    private var title: CheinCopy { hero ? C("裁剪背景", "Crop background") : C("裁剪头像", "Crop avatar") }

    var body: some View {
        AccountScreen(ground: .settings) {
            Text(hub.text(title))
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.sectionTop)
            stage
            bar
        }
        .task(id: phase) {
            guard phase == "submitting" else { return }
            try? await Task.sleep(for: .seconds(CheinUndo.window))
            guard phase == "submitting" else { return }
            finish()
        }
    }

    @ViewBuilder private var stage: some View {
        ZStack {
            switch phase {
            case "missing-param":
                AccountStatus(systemImage: "photo", title: C("没有可裁剪的图片", "No image to crop"))
            case "error":
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("图片没能打开", "Couldn't open image"),
                    detail: C("图片文件可能已损坏或被删除", "The image file may be damaged or deleted")
                )
            case "loading":
                VStack(spacing: AccountMetrics.tight) {
                    ProgressView()
                        .tint(CheinColor.textPrimary)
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
            let side = min(geo.size.width, geo.size.height) - CheinSpace.side * 2
            ZStack {
                Image(systemName: hero ? "photo" : "person.crop.circle")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: side, height: side)
                    .background(CheinColor.surface)
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(drag)
                cropWindow(side: side)
                if phase == "failed" {
                    AccountBanner(
                        tone: .failure,
                        text: C("裁剪没有完成", "Cropping wasn’t completed"),
                        actionTitle: C("使用原图", "Use original")
                    ) { finish() }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
                HStack(spacing: CheinSpace.side) {
                    zoomButton("minus", C("缩小", "Zoom out"), -1)
                    zoomButton("plus", C("放大", "Zoom in"), 1)
                }
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, CheinSpace.side)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
    }

    private func cropWindow(side: CGFloat) -> some View {
        Group {
            if round {
                Circle().stroke(CheinColor.textPrimary, lineWidth: 1).frame(width: side, height: side)
            } else {
                CheinRadius.continuous(CheinRadius.m).stroke(CheinColor.textPrimary, lineWidth: 1).frame(width: side, height: side)
            }
        }
        .allowsHitTesting(false)
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = value.translation
            }
            .onEnded { value in
                withAnimation(CheinMotion.glass) {
                    offset = value.translation
                }
            }
    }

    private func zoomButton(_ symbol: String, _ label: CheinCopy, _ direction: CGFloat) -> some View {
        Button {
            let next = scale + AccountMetrics.cropStep * direction
            scale = min(AccountMetrics.cropMax, max(AccountMetrics.cropMin, next))
            hub.pulse(.selection)
        } label: {
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(hub.text(label)))
    }

    private var bar: some View {
        HStack(spacing: CheinSpace.side) {
            Button {
                hub.back()
            } label: {
                Text(hub.text(phase == "missing-param" ? C("返回上一页", "Back to previous page") : C("取消", "Cancel")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            if ["normal", "failed", "submitting"].contains(phase) {
                Button {
                    withAnimation(CheinMotion.glass) {
                        offset = .zero
                        scale = AccountMetrics.cropMin
                    }
                    hub.say(C("已还原", "Restored"), haptic: .light)
                } label: {
                    Text(hub.text(C("还原", "Restore")))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            if phase == "error" {
                confirm(C("使用原图", "Use original")) { finish() }
            } else if phase != "missing-param" && phase != "loading" {
                confirm(rightTitle) {
                    if phase == "failed" { phase = "submitting" } else { phase = "submitting" }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
    }

    private var rightTitle: CheinCopy {
        if phase == "submitting" { return C("处理中", "Processing") }
        if phase == "failed" { return C("重试裁剪", "Retry cropping") }
        return C("选取", "Select")
    }

    private func confirm(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(hub.text(title))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: CheinHit.minimum)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.primaryFill, in: Capsule())
                .opacity(phase == "submitting" ? AccountMetrics.dim : 1)
        }
        .buttonStyle(.plain)
        .disabled(phase == "submitting")
    }

    private func finish() {
        if hero {
            hub.say(C("背景已更新", "Background updated"))
        } else {
            hub.profile.avatarReview = true
            hub.say(C("头像已上传，审核中", "Avatar uploaded, under review"))
        }
        hub.back()
    }
}
