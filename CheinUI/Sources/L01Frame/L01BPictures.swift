import CheinAssets
import CheinDesign
import SwiftUI

// MARK: - Pictures for 俱乐部 / 帖文 / 主页 (fork B)

extension L01Pictures {
    /// The player's chosen background (`P.data.userBg`), shared by 主页 and 帖文; empty = default.
    static let bUserBgKey = "l01.userBg"
    /// zz-bg.js: 上传图片 stands in with this picture.
    static let bUploadedBg = "gameplay/ch-9914612.jpg"
    /// roots.js 我的订单 card (`background-image:url(assets/fe-night.jpg)`).
    static let bOrderCover = "fe-night.jpg"

    /// zz-bg.js `own() || 'assets/member/profile-hero.jpg'`.
    static func bBackdrop(_ own: String) -> String { own.isEmpty ? profileHero : own }

    /// member/zz-opt.js 收集册 decks (印章 / 徽章 / 明信片 / 角色卡), three cards each.
    static func bDeck(_ index: Int) -> [String] {
        switch index {
        case 0: return ["fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg"]
        case 1: return ["heat-escape.jpg", "midlife-day.jpg", "treasure-hunter.jpg"]
        case 2: return ["shanghai-slice.jpg", "fe-night.jpg", "city-camera.jpg"]
        default: return ["treasure-hunter.jpg", "flavor-tour.jpg", "heat-escape.jpg"]
        }
    }
}

extension L01Fixtures.FeedCard {
    /// 我的 → 帖文 republishes cards as `me-<id>`; pictures follow the original card.
    var bBaseID: String { id.hasPrefix("me-") ? String(id.dropFirst(3)) : id }
    /// 帖文详情 and 回复: a live card opens the server post id.
    var detailParams: [String: String] { ["id": liveID.map(String.init) ?? bBaseID] }
    var bPictures: [String] { L01Pictures.feedPhotos(bBaseID) }
    /// threads.js: your own posts use `P.data.me.avatar`.
    var bFace: String { mine ? L01Pictures.meAvatar : L01Pictures.feedFace(bBaseID) }
    var bPlayPicture: String? { L01Pictures.feedPlay(bBaseID) }
    /// QA-404: a server post (`live-<id>`) shows its author's own photo or the neutral fill, never a sample face.
    var avatarCover: L01Cover { bBaseID.hasPrefix("live-") ? .live(url: avatarURL) : .sample }
}

/// proto `.amb > i.img > b`: the picture blurred 46 px (saturate 1.35, brightness .72, opacity .9) under a
/// 15% → 45% → ground (78%) wash; a new picture cross-fades in over .45 s (`P.setAmb`).
struct L01BAmbient: View {
    let picture: String
    var postFeed = false

    var body: some View {
        ZStack {
            CheinColor.ground
            ZStack {
                CheinPicture(picture)
                    .padding(postFeed ? -80 : -CheinSpace.rowHeight * 1.8)
                    .blur(radius: 46)
                    .saturation(1.35)
                    // CSS brightness(.72) multiplies the blurred image without crushing dark tones.
                    .brightness(postFeed ? 0 : -0.28)
                    .colorMultiply(postFeed ? Color(white: 0.72) : .white)
                    .opacity(0.9)
                    .id(picture)
                    .transition(.opacity)
            }
            .animation(CheinMotion.sheet, value: picture)
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.15), location: 0),
                    .init(color: CheinColor.ground.opacity(0.45), location: 0.38),
                    .init(color: CheinColor.ground, location: 0.78)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// zz-bg.js `P.sheets.userBg` (主页背景): 上传图片 + six presets in a 3-column 3:4 grid, the chosen one ringed white,
/// then 恢复默认. Picking applies to 主页 and 帖文 at once and toasts the outcome.
struct L01BUserBgSheet: View {
    @Binding var shown: Bool
    /// False when hosted inside the shell's sheet, which already draws the round ×.
    var showsClose: Bool = true
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @AppStorage(L01Pictures.bUserBgKey) private var own: String = ""
    @State private var picks = 0

    private let columns: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs + 2), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if showsClose {
                    HStack {
                        Spacer(minLength: 0)
                        CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { shown = false }
                    }
                }
                L01Text(CheinCopy(zh: "主页背景", en: "Profile background"))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                L01Text(CheinCopy(zh: "我的主页和帖文都会用这张图，保持模糊效果", en: "Your profile and posts both use this picture, softly blurred"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                LazyVGrid(columns: columns, spacing: CheinRadius.xs + 2) {
                    Button {
                        pick(L01Pictures.bUploadedBg, CheinCopy(zh: "已从相册选择 · 背景已更新", en: "Picked from Photos · Background updated"))
                    } label: {
                        VStack(spacing: CheinRadius.xs * 0.75) {
                            Image(systemName: "camera")
                                .font(.chein(.title3))
                                .accessibilityHidden(true)
                            Text(CheinCopy(zh: "上传图片", en: "Upload photo").text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .aspectRatio(3 / 4, contentMode: .fit)
                        .background(CheinColor.textPrimary.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
                        .contentShape(CheinRadius.continuous(CheinRadius.m))
                    }
                    .buttonStyle(L01PressStyle())
                    ForEach(L01Pictures.backdropPresets, id: \.self) { path in
                        preset(path)
                    }
                }
                .padding(.top, CheinRadius.xs / 2)
                L01Button(title: CheinCopy(zh: "恢复默认", en: "Reset to default"), kind: .secondary) {
                    pick("", CheinCopy(zh: "已恢复默认背景", en: "Default background restored"))
                }
                .padding(.top, CheinRadius.xs / 2)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side + CheinRadius.xs / 2)
            .padding(.bottom, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: picks)
    }

    private func preset(_ path: String) -> some View {
        let on = own == path
        return Button {
            pick(path, CheinCopy(zh: "背景已更新", en: "Background updated"))
        } label: {
            Color.clear
                .aspectRatio(3 / 4, contentMode: .fit)
                .overlay { CheinPicture(path) }
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .overlay {
                    CheinRadius.continuous(CheinRadius.m)
                        .strokeBorder(CheinColor.textPrimary, lineWidth: on ? 3 : 0)
                }
                .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L01PressStyle())
        .accessibilityLabel(Text(CheinCopy(zh: "选这张背景", en: "Use this background").text(lang)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func pick(_ path: String, _ outcome: CheinCopy) {
        withAnimation(CheinMotion.sheet) { own = path }
        picks += 1
        shown = false
        session.toast(outcome)
    }
}
