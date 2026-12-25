import SwiftUI
import CheinDesign
#if canImport(UIKit)
import UIKit
#endif

/// roam-nearby state copy (`roam.js` roam-nearby: TEAM_MODES, the place card, the viewfinder, the fail sheet).
enum L03NearbyStateCopy {
    // Team sheet (TEAM_MODES)
    static let needTicketNote = CheinCopy(zh: "加入队伍需要先持有这一场的票", en: "You need a ticket for this session to join the team")
    static let hasTicketNote = CheinCopy(zh: "✓ 你已持有这一场的票", en: "✓ You have a ticket for this session")
    static let inTeamNote = CheinCopy(zh: "✓ 你已在这支队伍里", en: "✓ You're in this team")
    static let pendingNote = CheinCopy(zh: "◷ 已申请 · 等队长同意", en: "◷ Requested · waiting for the captain")
    static let rejectedNote = CheinCopy(zh: "不能再申请这支队伍", en: "You can't request to join this team again")
    static let buyThisTicket = CheinCopy(zh: "去买这场的票", en: "Get a ticket for this session")
    static let applyJoin = CheinCopy(zh: "申请加入", en: "Request to join")
    static let enterTeam = CheinCopy(zh: "进入队伍", en: "Open team")
    static let withdraw = CheinCopy(zh: "撤回申请", en: "Withdraw request")
    static let autoExpire = CheinCopy(zh: "开场前未处理会自动失效", en: "Expires automatically if not handled before the start")

    // Fail sheet
    static let failTitle = CheinCopy(zh: "要先买这一场的票", en: "Get a ticket for this session first")
    static let failSub = CheinCopy(zh: "请稍后再试", en: "Please try again later")
    static let buyTicket = CheinCopy(zh: "去买票", en: "Buy ticket")
    static let notNow = CheinCopy(zh: "先不买", en: "Not now")

    // Place card
    static let swipeUp = CheinCopy(zh: "上滑展开", en: "Swipe up to expand")
    static let flip = CheinCopy(zh: "翻面看介绍", en: "Flip to see the intro")
    static let type = CheinCopy(zh: "类型", en: "Type")
    static let address = CheinCopy(zh: "地址", en: "Address")
    static let sourcesShow = CheinCopy(zh: "资料来源 展开", en: "Sources · Show")
    static let sourcesHide = CheinCopy(zh: "资料来源 收起", en: "Sources · Hide")
    static let goHere = CheinCopy(zh: "去这里", en: "Go here")
    static let challenge = CheinCopy(zh: "地点挑战", en: "Place challenge")
    static let steps = [
        CheinCopy(zh: "1 到场拍照", en: "1 Take a photo on site"),
        CheinCopy(zh: "2 观察答题", en: "2 Observe and answer"),
        CheinCopy(zh: "3 收藏勋章", en: "3 Collect the badge")
    ]
    static let xhs = CheinCopy(zh: "小红书", en: "Xiaohongshu")
    static let xhsAction = CheinCopy(zh: "复制地点名去搜笔记", en: "Copy the place name to search notes")
    static let nameCopied = CheinCopy(zh: "已复制地点名", en: "Place name copied")
    static let reviews = CheinCopy(zh: "玩家评价", en: "Player reviews")
    static let noReviews = CheinCopy(zh: "还没有评价。完成挑战后来写第一条。", en: "No reviews yet. Finish the challenge and write the first one.")
    static let hint = CheinCopy(zh: "需要定位才能确认你到了这里", en: "Location is needed to confirm you're here")
    static let startChallenge = CheinCopy(zh: "开始挑战", en: "Start challenge")

    // Viewfinder
    static let opening = CheinCopy(zh: "正在打开相机", en: "Opening camera")
    static let fullScreen = CheinCopy(zh: "全屏放大", en: "Full screen")
    static let exitFull = CheinCopy(zh: "退出全屏", en: "Exit full screen")
    static let flipLens = CheinCopy(zh: "翻转镜头", en: "Flip camera")
    static let shutter = CheinCopy(zh: "拍照", en: "Take photo")

    // Range / list / filter
    static let allDistance = CheinCopy(zh: "全部距离", en: "Any distance")
    /// Prototype fixture range (`rangeText = '20 公里'`).
    static let sampleRange = CheinCopy(zh: "20 公里", en: "20 km")
    static let foldOptions = CheinCopy(zh: "收起选项", en: "Close options")

    /// `范围 20 公里内 · 0 个` / `范围 全部距离 · 0 个`.
    static func listHeader(_ range: String, all: Bool, count: Int, lang: CheinLang) -> String {
        if lang == .en { return all ? "Range: any distance · \(count)" : "Within \(range) · \(count)" }
        return all ? "范围 \(range) · \(count) 个" : "范围 \(range)内 · \(count) 个"
    }

    /// Prototype `NB` team names and member lines (sample teams only).
    static let sampleNames: [String: CheinCopy] = [
        "tm1": CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"),
        "tm2": CheinCopy(zh: "苏州河胶片小队", en: "Suzhou Creek film squad")
    ]
    static let sampleMembers: [String: CheinCopy] = [
        "tm1": CheinCopy(zh: "队长 玩家 · 已组 3 人 · 还差 1 人满员", en: "Captain Player · 3 joined · 1 more to fill"),
        "tm2": CheinCopy(zh: "队长 玩家 · 已组 2 人 · 还差 3 人满员", en: "Captain Player · 2 joined · 3 more to fill")
    ]
}

/// Prototype `NB[2]`: the sample place behind the place card (previews, CheinHost, tests).
struct L03NearbyPlace {
    let name: CheinCopy
    let letter: String
    let chip: CheinCopy
    let address: CheinCopy
    let desc: CheinCopy
    let tags: CheinCopy
    let image: String
    let sources: [String]

    static let sample = L03NearbyPlace(
        name: CheinCopy(zh: "山阴路", en: "Shanyin Road"),
        letter: "里",
        chip: CheinCopy(zh: "里弄建筑", en: "Lane houses"),
        address: CheinCopy(zh: "上海市虹口区山阴路", en: "Shanyin Road, Hongkou District, Shanghai"),
        desc: CheinCopy(
            zh: "看里弄与老公寓的门窗细节，把阅读上海的起点放在居民日常里。",
            en: "Look at the doors and windows of the lanes and old apartments, and start reading Shanghai from residents' everyday life."
        ),
        tags: CheinCopy(zh: "里弄建筑 · 街巷漫步", en: "Lane houses · Street walks"),
        image: L03Data.covers[2],
        sources: [
            "https://touch.shio.gov.cn/jsp/whjljd_detail.jsp?id=89",
            "https://www.shhk.gov.cn/qyfwy/030002/030002002/030002002002/20181206/7cc9807d-1b83-42ec-8803-c81449ed54c5.html"
        ]
    )
}

/// Prototype `.xcxn-list` with no rows: the range line, then 附近暂无节点.
struct L03NearbyListEmpty: View {
    let header: String
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Text(header)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
            Text(L03Text.noNodes.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
    }
}

/// Prototype `.xcxn-mdd`: the open 地点玩法 / 商家 dropdown (option, count). The live chips are system menus;
/// this draws the menu's open state for the `filter` / `filter-shop` fixtures.
struct L03NearbyDropdown: View {
    let options: [(CheinCopy, Int)]
    let onPick: (Int) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { index in
                Button { onPick(index) } label: {
                    HStack(spacing: L03Measure.tight) {
                        // Reference roam-nearby@filter: muted footnote options (rows keep the 44 pt hit height).
                        Text(options[index].0.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l03Fit()
                        Spacer(minLength: L03Measure.tight)
                        Text("\(options[index].1)")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L03L03MapPressStyle())
            }
        }
        .padding(6)
        .frame(width: 180)
        .background(CheinColor.surface.opacity(0.97), in: CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .contain)
    }
}

/// Prototype `.xcxn-cam`: the viewfinder shown while the camera opens, or where there is no camera
/// (simulator). `full` is `.xcxn-cam.full`.
struct L03NearbyViewfinder: View {
    let full: Bool
    var onClose: () -> Void
    var onToggle: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            if full {
                CheinColor.surface.ignoresSafeArea()
            } else {
                CheinColor.surface
            }
            Text(L03NearbyStateCopy.opening.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l03Fit()
        }
        .overlay(alignment: .topLeading) {
            CheinGlassClose(action: onClose)
                .padding(CheinRadius.s)
        }
        .overlay(alignment: .bottom) {
            HStack(alignment: .center) {
                Button(action: onToggle) {
                    Image(systemName: full ? "chevron.down" : "plus")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(CheinColor.ground.opacity(0.5), in: Circle())
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Circle())
                }
                .buttonStyle(L03L03MapPressStyle())
                .accessibilityLabel((full ? L03NearbyStateCopy.exitFull : L03NearbyStateCopy.fullScreen).text(lang))
                Spacer(minLength: 0)
                // The fallback has no live camera, so the shutter and lens flip are drawn, not wired.
                Circle()
                    .fill(CheinColor.primaryFill)
                    .frame(width: 62, height: 62)
                    .overlay(Circle().stroke(CheinColor.primaryFill.opacity(0.45), lineWidth: 4))
                    .accessibilityLabel(L03NearbyStateCopy.shutter.text(lang))
                Spacer(minLength: 0)
                Image(systemName: "camera.fill")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityLabel(L03NearbyStateCopy.flipLens.text(lang))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 18)
        }
        .modifier(L03ViewfinderFrame(full: full))
    }
}

/// The inset viewfinder is a rounded card with a shadow; `.xcxn-cam.full` is full-bleed, so nothing clips it to the
/// safe area (reference roam-nearby@cam-full).
private struct L03ViewfinderFrame: ViewModifier {
    let full: Bool

    func body(content: Content) -> some View {
        if full {
            content
        } else {
            content
                .clipShape(CheinRadius.continuous(22))
                .shadow(color: CheinColor.ground.opacity(0.7), radius: 22, y: 18)
        }
    }
}

enum L03NearbyCamera {
    /// A real camera is present (false in the simulator).
    @MainActor static var available: Bool {
        #if os(iOS)
        UIImagePickerController.isSourceTypeAvailable(.camera)
        #else
        false
        #endif
    }
}

/// The system camera for the place challenge (`开始挑战`), shown in a full-screen cover.
struct L03NearbyCameraScreen: View {
    var onDone: (Bool) -> Void

    var body: some View {
        #if os(iOS)
        L03NearbyCameraPicker(onDone: onDone)
            .ignoresSafeArea()
        #else
        L03NearbyViewfinder(full: true, onClose: { onDone(false) }, onToggle: {})
        #endif
    }
}

#if os(iOS)
/// `UIImagePickerController` with the camera source; reports whether a photo was taken.
struct L03NearbyCameraPicker: UIViewControllerRepresentable {
    var onDone: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onDone: onDone)
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onDone: (Bool) -> Void

        init(onDone: @escaping (Bool) -> Void) {
            self.onDone = onDone
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onDone(true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onDone(false)
        }
    }
}
#endif

/// Place card detents: opens at medium (front / back face), large is the expanded card.
struct L03NearbyPlaceDetents: ViewModifier {
    @Binding var selection: PresentationDetent

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .presentationDetents([.medium, .large], selection: $selection)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(CheinRadius.sheet)
            .presentationBackground { CheinPresentationSurface() }
        #else
        content
        #endif
    }
}
