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
    private let fixture = "CY-7Q2K"

    var body: some View {
        ZStack {
            if live == "link" {
                linkLanding
            } else if live == "found" {
                found
            } else {
                camera
            }
            if askCode { codeSheet }
            if askCamera {
                L02ConfirmCard(
                    title: CheinCopy(zh: "需要相机权限", en: "Camera permission needed").text(lang),
                    message: CheinCopy(zh: "扫码需要使用相机。请在系统设置里允许城瘾使用相机。", en: "Scanning needs the camera. Allow Chein to use the camera in Settings.").text(lang),
                    confirm: L02Copy.settings.text(lang),
                    cancel: L02Copy.notNow.text(lang),
                    onConfirm: { askCamera = false; mode = "normal" },
                    onCancel: { askCamera = false }
                )
            }
        }
        .l02Screen()
        .onAppear {
            if mode.isEmpty { mode = state }
            if state == "no-camera" { askCamera = true }
        }
    }

    private var camera: some View {
        VStack(spacing: CheinSpace.side) {
            HStack {
                CheinBackButton { session.pop() }
                Spacer()
                Text(CheinCopy(zh: "扫一扫", en: "Scan").text(lang))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: CheinRadius.l, style: .continuous)
                    .stroke(live == "invalid" ? CheinColor.destructive : CheinColor.primaryFill, lineWidth: CheinRadius.xs)
                    .frame(width: CheinSpace.rowHeight * 4, height: CheinSpace.rowHeight * 4)
                VStack(spacing: CheinSpace.side) {
                    Image(systemName: live == "invalid" ? "xmark" : "qrcode")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(live == "invalid" ? CheinColor.destructive : CheinColor.textPrimary)
                    Text(fixture)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .accessibilityLabel(Text(CheinCopy(zh: "示例二维码 \(fixture)", en: "Sample QR code \(fixture)").text(lang)))
            Text(live == "invalid" ? CheinCopy(zh: "这个码不是城瘾的", en: "This code isn’t from Chein").text(lang) : CheinCopy(zh: "将二维码放入框内", en: "Place the QR code inside the frame").text(lang))
                .font(.chein(.body))
                .foregroundStyle(live == "invalid" ? CheinColor.destructive : CheinColor.textSecondary)
                .l02Wrap()
                .multilineTextAlignment(.center)
                .padding(.horizontal, CheinSpace.side)
            Spacer()
            if live == "invalid" {
                CheinButton(CheinCopy(zh: "重新扫描", en: "Scan again").text(lang)) { mode = "normal" }
                    .padding(.horizontal, CheinSpace.side)
            } else {
                CheinButton(CheinCopy(zh: "模拟扫码", en: "Simulate scan").text(lang)) { mode = "found" }
                    .padding(.horizontal, CheinSpace.side)
            }
            HStack(spacing: CheinSpace.side) {
                CheinButton(CheinCopy(zh: "相册", en: "Photos").text(lang), kind: .secondary) {
                    session.say(CheinCopy(zh: "已打开相册", en: "Photos opened"), lang)
                }
                CheinButton(CheinCopy(zh: "输入编号", en: "Enter a code").text(lang), kind: .secondary) {
                    askCode = true
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var found: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                CheinBackButton { mode = "normal" }
                Spacer()
            }
            .padding(.horizontal, CheinSpace.side)
            L02LargeTitle(title: CheinCopy(zh: "门店码 · 外滩老码头", en: "Store code · Bund Old Dock").text(lang))
            Text(CheinCopy(zh: "外滩夜行 · 第 3 站", en: "Bund Night Walk · Stop 3").text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            Text(fixture)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "开始这一站", en: "Start this stop").text(lang)) {
                session.open("play-session")
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "重新扫描", en: "Scan again").text(lang), kind: .secondary) {
                mode = "normal"
            }
            .padding(.horizontal, CheinSpace.side)
            Spacer()
        }
    }

    private var linkLanding: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                CheinBackButton { session.pop() }
                Spacer()
            }
            .padding(.horizontal, CheinSpace.side)
            L02LargeTitle(title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter").text(lang))
            Text("chein.app/t/\(fixture)")
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            Text(CheinCopy(zh: "一条巷子一口味道。从这条链接打开主题，或稍后再看。", en: "One alley, one flavor. Open the theme from this link, or look later.").text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "查看主题", en: "View theme").text(lang)) {
                session.open("topic-detail")
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "稍后", en: "Later").text(lang), kind: .secondary) {
                session.say(CheinCopy(zh: "已收起", en: "Dismissed"), lang)
                mode = "normal"
            }
            .padding(.horizontal, CheinSpace.side)
            Text(CheinCopy(zh: "邀请链接只打开这条主题，不会改你的城市。", en: "This invite link only opens the theme. It does not change your city.").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
                .padding(CheinSpace.side)
            Spacer()
        }
    }

    private var codeSheet: some View {
        L02Cover(
            title: CheinCopy(zh: "输入编号", en: "Enter a code").text(lang),
            confirm: {
                askCode = false
                mode = "found"
                session.say(CheinCopy(zh: "已识别 \(fixture)", en: "Recognized \(fixture)"), lang)
            },
            confirmReady: code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == fixture,
            missing: CheinCopy(zh: "请输入编号", en: "Enter the code").text(lang),
            onClose: { askCode = false }
        ) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                CheinField(CheinCopy(zh: "编号", en: "Code").text(lang), text: $code)
                Text(CheinCopy(zh: "示例编号 \(fixture)", en: "Sample code \(fixture)").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
            }
            .padding(CheinSpace.side)
        }
    }
}
