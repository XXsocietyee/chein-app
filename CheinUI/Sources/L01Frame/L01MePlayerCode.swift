import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 我的玩家码 for a signed-in player: the picture the server issues (`api/user/player-code`, asked only while the sheet is
/// open) and the player's own invitation link. The server sends no code to type, no reward and no number of invited
/// friends, so the sheet names none.
struct L01MePlayerCode: View {
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @State private var code: CheinLoad<L01LivePlayerCode> = .loading
    @State private var attempt = 0

    /// The picture address of a code that came back; anything but https is no code.
    static func picture(_ load: CheinLoad<L01LivePlayerCode>) -> URL? {
        guard case .loaded(let value) = load else { return nil }
        return L01LivePicture.remoteURL(value.pictureURL)
    }

    private var isLoading: Bool {
        if case .loading = code { return true }
        return false
    }

    var body: some View {
        VStack(spacing: CheinRadius.s) {
            L01Text(CheinCopy(zh: "我的玩家码", en: "My player code"))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            picture
                // `.om-code .qr`: the code with 16 pt around it, 22 pt corners.
                .frame(width: 168, height: 168)
                .padding(CheinSpace.cardGap)
                .background(CheinPaper.primary, in: CheinRadius.continuous(22))
            if isLoading || Self.picture(code) != nil {
                L01Text(CheinCopy(zh: "好友扫码注册", en: "Friends scan it to sign up"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
            } else {
                L01Button(title: CheinCopy(zh: "重试", en: "Retry"), kind: .secondary) { attempt += 1 }
            }
            if case .loaded(let value) = code, let link = value.inviteLink {
                L01Button(title: CheinCopy(zh: "发给好友", en: "Send to friends")) {
                    let name = CheinCopy(zh: "邀请你加入城瘾", en: "Join me on Chein").text(lang)
                    session.presentShare(L01ShareTarget(name: name, text: name, link: link))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .task(id: attempt) { await load() }
    }

    @ViewBuilder
    private var picture: some View {
        if isLoading {
            ProgressView()
                .tint(CheinPaper.onPrimary)
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        } else if let url = Self.picture(code) {
            CheinRemotePicture(url: url, mode: .fit, label: CheinCopy(zh: "玩家二维码", en: "Player QR code").text(lang),
                               exactPixels: true) { state in
                if state == .loading {
                    ProgressView().tint(CheinPaper.onPrimary)
                } else {
                    unavailable
                }
            }
        } else {
            unavailable
        }
    }

    /// Dark on the code's white card, never a drawn pattern that cannot be scanned.
    private var unavailable: some View {
        CheinPicturePlaceholder(.failed, title: CheinCopy(zh: "二维码加载失败", en: "QR code unavailable").text(lang),
                                symbol: "qrcode", fill: Color.clear, ink: CheinPaper.onPrimary)
    }

    private func load() async {
        guard let provider = L01Live.provider else {
            code = .failed(message: "")
            return
        }
        code = .loading
        let result = await provider.l01PlayerCode()
        guard !Task.isCancelled else { return }
        code = result
    }
}
