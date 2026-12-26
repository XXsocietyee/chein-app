import CheinDesign
import CheinRoute
import SwiftUI

/// play-session states decided by the live play read (`L19Session.loadLivePlay`). Only shown while
/// `livePlayGated`; an active play opens the server-driven run (`L19LivePlay`, L11), never the local game.
/// Copy reuses the prototype play-session masks; nothing here shows sample progress.
struct L19LivePlayGate: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    /// The kept chapters of a play whose ticket ran out (the app's own read-only page).
    @State private var opened: L19FinishSheetRef?

    var body: some View {
        Group {
            switch model.state {
            case "loading":
                ZStack(alignment: .topLeading) {
                    VStack(spacing: CheinSpace.cardGap) {
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 4)
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
                    }
                    // The grey blocks are one element that says what loads; the back keeps its own name.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(L19LiveCopy.loading.text(lang)))
                    .padding(CheinSpace.side)
                    .padding(.top, CheinSpace.rowHeight)
                    CheinBackButton { model.back() }
                        .padding(CheinSpace.side)
                }
            case "signed-out":
                L19Mask(message: (model.signInExpired ? L19Copy.signedOut : L19Copy.guest).text(lang),
                        primary: (model.signInExpired ? L19Copy.signIn : L19Copy.guestSignIn).text(lang), primaryAction: {
                    model.go("login")
                }, back: { model.back() })
            case "signup":
                if model.liveSignUpParams.isEmpty {
                    // No activity named by the read: nothing to sign up on, only the way back.
                    L19Mask(message: L19Copy.notSignedUp.text(lang), secondary: L19Copy.back.text(lang), secondaryAction: { model.back() },
                            back: { model.back() })
                } else {
                    L19Mask(message: L19Copy.notSignedUp.text(lang), primary: L19Copy.goSignUp.text(lang), primaryAction: {
                        model.go("activity-detail", params: model.liveSignUpParams)
                    }, back: { model.back() })
                }
            case "need-pass":
                // No platform pass is sold in 1.0: the words say ticket, and the page that explains the play is one tap away.
                switch L19PlayScope.from(params: model.routeParams) {
                case .topic(let id):
                    L19Mask(message: L19Copy.needPass.text(lang), primary: L19Copy.viewTheme.text(lang), primaryAction: {
                        model.go("topic-detail", params: ["id": String(id)])
                    }, secondary: readChapters, secondaryAction: { openChapters() }, back: { model.back() })
                case .activity(let id):
                    L19Mask(message: L19Copy.needPass.text(lang), primary: L19Copy.viewEvent.text(lang), primaryAction: {
                        model.go("activity-detail", params: ["id": String(id)])
                    }, secondary: readChapters, secondaryAction: { openChapters() }, back: { model.back() })
                case nil:
                    L19Mask(message: L19Copy.needPass.text(lang), secondary: L19Copy.back.text(lang), secondaryAction: { model.back() },
                            back: { model.back() })
                }
            case "missing-param":
                L19Mask(message: L19Copy.linkExpired.text(lang), primary: L19Copy.back.text(lang), primaryAction: { model.back() }, back: { model.back() })
            case "error":
                // play-session.js `error`: the bar, 游戏没有加载出来, one short line and 重新加载; the bar has the way back.
                L19LiveErrorPage(title: model.livePlay?.title ?? "", reload: {
                    Task { await model.loadLivePlay() }
                }, back: { model.back() })
            case "success", "ended":
                L19FinishRecordView(ended: model.state == "ended", summary: summary(ended: model.state == "ended"))
                    // ui-1 play-chapter: the ending chapter the last stop opened shows once over the finished page.
                    .modifier(L19ChapterCover())
            default:
                if Self.reloads(registered: model.liveRegistered, params: model.routeParams) {
                    // `empty` / `unknown` from the server: read again, or go back; never a dead end.
                    L19Mask(message: Self.message(model.livePlay, lang: lang), primary: L19Copy.reload.text(lang), primaryAction: {
                        Task { await model.loadLivePlay() }
                    }, secondary: L19Copy.back.text(lang), secondaryAction: { model.back() }, back: { model.back() })
                } else {
                    L19Mask(message: L19Copy.routeSettingUp.text(lang), secondary: L19Copy.back.text(lang), secondaryAction: { model.back() }, back: { model.back() })
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(item: $opened) { ref in
            L19FinishSheet(ref: ref) { opened = nil }
        }
        // One player's chapters never stay up once that player is signed out.
        .onChange(of: model.state) { _, state in
            if state == "signed-out" { opened = nil }
        }
    }

    /// The app's page with the chapters already reached; nil when none are kept. Read inside the body, so the button
    /// follows the runtime's archive.
    static func chaptersPage(params: [String: String]) -> AnyView? {
        guard let scope = L19PlayScope.from(params: params), let data = CheinData.resolve(L19GamesData.self) else { return nil }
        return data.l19FinishPage(scope: scope, part: .archive, toSquare: {})
    }

    /// The second button of the ticket card; nil draws none.
    private var readChapters: String? {
        Self.chaptersPage(params: model.routeParams) == nil ? nil : L19FinishCopy.readChapters.text(lang)
    }

    private func openChapters() {
        guard let page = Self.chaptersPage(params: model.routeParams) else { return }
        opened = L19FinishSheetRef(part: .archive, page: page)
    }

    /// The other states' mask offers 重新加载 only where a read can run: a live provider and a play scope.
    nonisolated static func reloads(registered: Bool, params: [String: String]) -> Bool {
        registered && L19PlayScope.from(params: params) != nil
    }

    /// The server's own line for a play that is not playable, else 路线配置中.
    nonisolated static func message(_ read: L19PlayRead?, lang: CheinLang) -> String {
        if let note = read?.unavailableNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty { return note }
        return L19Copy.routeSettingUp.text(lang)
    }

    /// 「<title> · 已通关 · 点亮站点 3/5」 from the real read.
    private func summary(ended: Bool) -> String {
        let status: String = (ended ? L19Copy.ended : L19Copy.cleared).text(lang)
        guard let read = model.livePlay else { return status }
        let total: Int = read.stations.count
        let lit: String = "\(L19Copy.litStops.text(lang)) \(read.doneCount)/\(total)"
        let title: String = read.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? "\(status) · \(lit)" : "\(title) · \(status) · \(lit)"
    }
}

enum L19LiveCopy {
    static let loading = CheinCopy(zh: "正在读取本场游戏", en: "Loading this game")
    static let failed = CheinCopy(zh: "请检查网络后重试", en: "Check your connection and try again.")
    static let needAnswer = CheinCopy(zh: "请输入答案", en: "Enter your answer")
    static let needCode = CheinCopy(zh: "请输入现场编号", en: "Enter the on-site number")
    static let confirmedDone = CheinCopy(zh: "已确认，本站完成", en: "Confirmed. Stop complete")
    static let confirmedArrived = CheinCopy(zh: "已确认到达", en: "Arrival confirmed")
    static let rejected = CheinCopy(zh: "未通过", en: "Not passed")
    static let pending = CheinCopy(zh: "已提交，等待确认", en: "Sent. Awaiting confirmation")
    static let unavailable = CheinCopy(zh: "本站暂时无法提交", en: "Can't submit at this stop right now")
    static let checking = CheinCopy(zh: "正在核对上次提交", en: "Checking last submission")
    static let waiting = CheinCopy(zh: "上次提交待确认", en: "Last submission pending")
    static let confirmed = CheinCopy(zh: "上次提交已确认", en: "Your last submission is confirmed")
    static let refresh = CheinCopy(zh: "刷新", en: "Refresh")
    static let readOnly = CheinCopy(zh: "暂不能提交", en: "Submitting unavailable")
    static let lit = CheinCopy(zh: "已点亮", en: "Lit")
    static let done = CheinCopy(zh: "已完成", en: "Done")
    static let locked = CheinCopy(zh: "未解锁", en: "Locked")
    static let open = CheinCopy(zh: "去这一站", en: "Go to this stop")
    static let arrive = CheinCopy(zh: "我到了", en: "I'm here")
    static let arrived = CheinCopy(zh: "已到达，可以答题了", en: "You're here. You can answer now")
    static let scan = CheinCopy(zh: "扫现场的码", en: "Scan the code on site")
    static let typeCode = CheinCopy(zh: "现场编号", en: "On-site number")
    static let sendCode = CheinCopy(zh: "提交编号", en: "Send the number")
    static let yourAnswer = CheinCopy(zh: "你的答案", en: "Your answer")
    static let submit = CheinCopy(zh: "提交答案", en: "Submit the answer")
    static let sending = CheinCopy(zh: "正在提交", en: "Sending")
    static let other = CheinCopy(zh: "请按现场提示完成", en: "Follow the on-site prompt")
    static let noCamera = CheinCopy(zh: "相机不可用，请输入现场编号", en: "Camera unavailable. Enter the on-site number")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let accuracyLow = CheinCopy(zh: "定位不准，到开阔处再试，或扫现场的码", en: "Location is imprecise. Try in the open, or scan the code")
    static let locationOff = CheinCopy(zh: "无法获取定位，请开启定位权限或扫现场的码", en: "Location unavailable. Allow location or scan the code on site")
    static let scanRequired = CheinCopy(zh: "请扫现场的码", en: "Scan the code at this stop")
    static let notOpen = CheinCopy(zh: "本站尚未开放提交", en: "This stop isn't open yet")

    static func refusal(_ refusal: L19Refusal, fallback: CheinCopy) -> CheinCopy {
        switch refusal {
        case .server(let message):
            return message.isEmpty ? fallback : CheinCopy(zh: message, en: fallback.en)
        case .tooFar(let meters?):
            return CheinCopy(zh: "距本站约 \(meters) 米", en: "About \(meters) m from this stop")
        case .tooFar(nil):
            return CheinCopy(zh: "尚未到达本站", en: "You're not at this stop yet")
        case .accuracyLow: return accuracyLow
        case .locationOff: return locationOff
        case .scanRequired: return scanRequired
        case .notOpen: return notOpen
        case .cameraOff: return noCamera
        case .modelUnavailable: return L19RecoveryCopy.detail(.model)
        case .placeClosed: return L19RecoveryCopy.detail(.closed)
        case .network: return L19Copy.networkBlip
        case .signedOut: return L19Copy.signedOut
        }
    }
}

/// The live station sheet's identity (`L19Session.liveStop`).
struct L19LiveStopRef: Identifiable, Equatable {
    let id: Int
}
