import SwiftUI
import CheinDesign

struct L02ScanEntry: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var mode = ""
    @State private var code = ""
    @State private var askCode = false
    @State private var askCamera = false

    private var live: String { mode.isEmpty ? state : mode }
    var body: some View {
        ZStack {
            if live == "link" {
                linkLanding
            } else if live == "no-camera" {
                noCamera
            } else {
                camera
            }
            if askCode {
                codeSheet
                    .l02Sheet(onDismiss: { askCode = false })
                    .transition(.move(edge: .bottom))
            }
            if askCamera {
                L02ConfirmCard(
                    title: CheinCopy(zh: "在“设置”中允许相机", en: "Allow camera in Settings").l02(lang),
                    message: CheinCopy(zh: "扫门店、活动或主题上的城瘾码", en: "Scan the Chein code on a shop, event, or theme").l02(lang),
                    confirm: L02Copy.settings.l02(lang),
                    cancel: L02Copy.cancel.l02(lang),
                    onConfirm: { askCamera = false; mode = "normal" },
                    onCancel: { askCamera = false }
                )
                .l02Pop(onDismiss: { askCamera = false })
                .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(CheinMotion.sheet, value: askCode)
        .animation(CheinMotion.pop, value: askCamera)
        .l02Screen()
        .l02EdgeBack { session.pop() }
        .onAppear {
            if mode.isEmpty { mode = state }
        }
    }

    private var camera: some View {
        VStack(spacing: 0) {
            HStack {
                CheinBackButton { session.pop() }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: CheinSpace.side)
            finder
            Text(hint)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.sectionTop)
                .padding(.top, CheinSpace.sectionTop)
            if live == "found" {
                foundCard
                HStack(spacing: CheinSpace.side) {
                    CheinButton(CheinCopy(zh: "重新扫描", en: "Rescan").l02(lang), kind: .secondary) { mode = "normal" }
                    CheinButton(CheinCopy(zh: "开始这一站", en: "Start this stop").l02(lang)) {
                        session.open(CheinLink.to("play-session"))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            } else {
                HStack(spacing: CheinSpace.side) {
                    tool(system: "qrcode", title: CheinCopy(zh: "模拟扫码", en: "Simulate scan"), label: CheinCopy(zh: "模拟扫到门店码", en: "Simulate scanning shop code")) { mode = "found" }
                    tool(system: "photo", title: CheinCopy(zh: "相册", en: "Photo library"), label: CheinCopy(zh: "从相册识别", en: "Scan from Photos")) {
                        session.say(CheinCopy(zh: "打开相册", en: "Open Photos"), lang)
                    }
                    tool(system: "pencil", title: CheinCopy(zh: "输入编号", en: "Enter number")) { askCode = true }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.side)
            }
            Spacer(minLength: CheinSpace.side)
        }
        .background(CheinColor.ground)
    }

    private var finder: some View {
        ZStack {
            finderCorners
                .frame(width: CheinSpace.rowHeight * 4, height: CheinSpace.rowHeight * 4)
            if live != "found" {
                Rectangle()
                    .fill(live == "invalid" ? CheinColor.destructive : CheinColor.accent)
                    .frame(height: 2)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
        .accessibilityLabel(Text(CheinCopy(zh: "相机取景", en: "Camera view").l02(lang)))
    }

    private var finderCorners: some View {
        let color: Color = live == "invalid" ? CheinColor.destructive : live == "found" ? CheinColor.success : CheinColor.textPrimary
        return ZStack {
            corner(.topLeading, color)
            corner(.topTrailing, color)
            corner(.bottomLeading, color)
            corner(.bottomTrailing, color)
        }
    }

    private func corner(_ alignment: Alignment, _ color: Color) -> some View {
        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
            .trim(from: 0, to: 0.5)
            .stroke(color, lineWidth: CheinRadius.xs / 2)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }

    private var hint: String {
        if live == "invalid" {
            return CheinCopy(zh: "这个码不是城瘾的，换一个试试", en: "This isn't a Chein code. Try another.").l02(lang)
        }
        if live == "found" {
            return CheinCopy(zh: "已识别：门店码", en: "Recognized: shop code").l02(lang)
        }
        return CheinCopy(zh: "把门店、活动或主题上的城瘾码放进框里", en: "Fit the Chein code on a shop, event, or theme in the frame").l02(lang)
    }

    private var foundCard: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            ZStack {
                CheinColor.secondaryFill
                Image(systemName: "moon.stars")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(CheinCopy(zh: "门店码 · 外滩老码头", en: "Shop code · Old Dock, the Bund").l02(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l02Wrap()
                Text(CheinCopy(zh: "外滩夜行 · 第 3 站", en: "Bund Night Walk · Stop 3").l02(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(CheinCopy(zh: "你在 30 米内，可以直接开始这一站", en: "You're within 30 m. You can start this stop now.").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    private func tool(system: String, title: CheinCopy, label: CheinCopy? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.cardGap / 2) {
                Image(systemName: system)
                    .font(.chein(.title3))
                Text(title.l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .l02Wrap()
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L02SearchPressStyle())
        .l02Glass()
        .accessibilityLabel(Text((label ?? title).l02(lang)))
    }

    private var noCamera: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                CheinBackButton { session.pop() }
                Spacer(minLength: CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            L02StateBox(
                title: CheinCopy(zh: "需要相机权限", en: "Camera permission needed").l02(lang),
                detail: CheinCopy(zh: "扫门店、活动或主题上的城瘾码", en: "Scan the Chein code on a shop, event, or theme").l02(lang),
                action: { askCamera = true },
                actionTitle: L02Copy.settings.l02(lang)
            )
            Spacer(minLength: 0)
        }
    }

    private var linkLanding: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                CheinBackButton { session.pop() }
                Spacer(minLength: CheinSpace.side)
                Text(CheinCopy(zh: "打开链接", en: "Open link").l02(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.horizontal, CheinSpace.side)
            HStack(alignment: .center, spacing: CheinSpace.side) {
                ZStack {
                    CheinColor.secondaryFill
                    Image(systemName: "fork.knife")
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.textPrimary)
                }
                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(CheinCopy(zh: "chein.app/t/CY-7Q2K · 来自 阿柚 的邀请", en: "chein.app/t/CY-7Q2K · Invite from A-You").l02(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                    Text(CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter").l02(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Text(CheinCopy(zh: "城市定向 · 3 章 · 约 4 小时", en: "City Orienteering · 3 chapters · about 4 hours").l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "查看主题", en: "View theme").l02(lang)) {
                session.open(CheinLink.to("topic-detail"))
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "稍后", en: "Later").l02(lang), kind: .secondary) {
                if session.stack.count > 1 { session.pop() } else { mode = "normal" }
            }
            .padding(.horizontal, CheinSpace.side)
            Text(CheinCopy(zh: "通过邀请首单立减 10 元，邀请人获得 1 枚纪念印章", en: "¥10 off the first order with your invite, and the inviter gets 1 commemorative stamp").l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(CheinSpace.side)
            Spacer(minLength: 0)
        }
    }

    private var codeReady: Bool {
        !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func acceptCode() {
        guard codeReady else {
            session.say(CheinCopy(zh: "请输入城瘾码", en: "Enter a Chein code"), lang)
            return
        }
        askCode = false
        mode = "found"
    }

    private var codeSheet: some View {
        L02Cover(
            title: CheinCopy(zh: "输入城瘾码", en: "Enter Chein code").l02(lang),
            confirm: { acceptCode() },
            confirmReady: codeReady,
            missing: CheinCopy(zh: "请输入城瘾码", en: "Enter a Chein code").l02(lang),
            onClose: { askCode = false }
        ) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                CheinField(CheinCopy(zh: "例如：CY-7Q2K", en: "e.g. CY-7Q2K").l02(lang), text: $code)
                Text(CheinCopy(zh: "印在门店桌牌、活动海报和主题卡上", en: "Printed on shop table cards, event posters, and theme cards").l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                CheinButton(L02Copy.confirm.l02(lang)) { acceptCode() }
                    .opacity(codeReady ? 1 : 0.45)
            }
            .padding(CheinSpace.side)
        }
    }
}
