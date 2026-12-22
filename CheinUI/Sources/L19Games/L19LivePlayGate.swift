import CheinDesign
import SwiftUI

/// play-session states decided by the live play read (`L19Session.loadLivePlay`). Only shown while
/// `livePlayGated`; an active play opens the server-driven run (`L19LivePlay`, L11), never the local game.
/// Copy reuses the prototype play-session masks; nothing here shows sample progress.
struct L19LivePlayGate: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Group {
            switch model.state {
            case "loading":
                ZStack(alignment: .topLeading) {
                    VStack(spacing: CheinSpace.cardGap) {
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 4)
                        L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
                    }
                    .padding(CheinSpace.side)
                    .padding(.top, CheinSpace.rowHeight)
                    CheinBackButton { model.back() }
                        .padding(CheinSpace.side)
                }
                .accessibilityLabel(Text(L19LiveCopy.loading.text(lang)))
            case "signed-out":
                L19Mask(message: L19Copy.signedOut.text(lang), primary: L19Copy.signIn.text(lang), primaryAction: {
                    model.go("login")
                }, back: { model.back() })
            case "signup":
                L19Mask(message: L19Copy.notSignedUp.text(lang), primary: L19Copy.goSignUp.text(lang), primaryAction: {
                    model.go("activity-detail", params: model.liveSignUpParams)
                }, back: { model.back() })
            case "missing-param":
                L19Mask(message: L19Copy.linkExpired.text(lang), primary: L19Copy.back.text(lang), primaryAction: { model.back() }, back: { model.back() })
            case "error":
                L19Mask(message: L19LiveCopy.failed.text(lang), primary: L19Copy.reload.text(lang), primaryAction: {
                    Task { await model.loadLivePlay() }
                }, secondary: L19Copy.back.text(lang), secondaryAction: { model.back() }, back: { model.back() })
            case "success", "ended":
                L19FinishRecordView(ended: model.state == "ended", summary: summary(ended: model.state == "ended"))
            default:
                L19Mask(message: L19Copy.routeSettingUp.text(lang), secondary: L19Copy.back.text(lang), secondaryAction: { model.back() }, back: { model.back() })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
    static let failed = CheinCopy(zh: "游戏没有加载出来，网络开小差了", en: "The game didn't load. The network dropped")
    static let needAnswer = CheinCopy(zh: "先写下你的答案", en: "Write your answer first")
    static let needCode = CheinCopy(zh: "先输入现场编号", en: "Enter the on-site number first")
    static let confirmedDone = CheinCopy(zh: "服务器已确认，这一站完成", en: "Confirmed by the server. This stop is done")
    static let confirmedArrived = CheinCopy(zh: "服务器已确认你到了", en: "The server confirmed you're here")
    static let rejected = CheinCopy(zh: "这次没有通过", en: "That didn't pass")
    static let pending = CheinCopy(zh: "已提交，等服务器确认。不会算失败，也不会重复提交", en: "Sent. Waiting for the server. It isn't a failure and won't be sent twice")
    static let unavailable = CheinCopy(zh: "这一站现在提交不了", en: "This stop can't be submitted right now")
    static let checking = CheinCopy(zh: "正在核对上次提交的结果", en: "Checking the result of your last submission")
    static let waiting = CheinCopy(zh: "上次提交还在等服务器确认", en: "Your last submission is waiting for the server")
    static let confirmed = CheinCopy(zh: "上次提交已确认", en: "Your last submission is confirmed")
    static let refresh = CheinCopy(zh: "刷新", en: "Refresh")
    static let readOnly = CheinCopy(zh: "这个版本只能查看进度，到达和答题请在小程序完成", en: "This build shows progress only. Arrive and answer in the mini program")
    static let offline = CheinCopy(zh: "当前离线，内容可能不是最新的", en: "You're offline. This may not be up to date")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let lit = CheinCopy(zh: "已点亮", en: "Lit")
    static let done = CheinCopy(zh: "已完成", en: "Done")
    static let locked = CheinCopy(zh: "还没解锁", en: "Not unlocked yet")
    static let open = CheinCopy(zh: "去这一站", en: "Go to this stop")
    static let arrive = CheinCopy(zh: "我已到达", en: "I've arrived")
    static let arrived = CheinCopy(zh: "已到达，可以答题了", en: "You're here. You can answer now")
    static let scan = CheinCopy(zh: "扫现场的码", en: "Scan the code on site")
    static let typeCode = CheinCopy(zh: "现场编号", en: "On-site number")
    static let sendCode = CheinCopy(zh: "提交编号", en: "Send the number")
    static let yourAnswer = CheinCopy(zh: "你的答案", en: "Your answer")
    static let submit = CheinCopy(zh: "提交答案", en: "Submit the answer")
    static let hint = CheinCopy(zh: "提示", en: "Hint")
    static func answerIn(_ seconds: Int) -> CheinCopy {
        CheinCopy(zh: "\(seconds) 秒后再试", en: "Try again in \(seconds) s")
    }
    static func endsIn(_ minutes: Int, inGrace: Bool) -> CheinCopy {
        inGrace
            ? CheinCopy(zh: "活动已结束 · 本局还可玩 \(minutes) 分钟", en: "Activity ended · \(minutes) min left for this run")
            : CheinCopy(zh: "距活动结束 \(minutes) 分钟", en: "Activity ends in \(minutes) min")
    }
    static let sending = CheinCopy(zh: "正在提交", en: "Sending")
    static let other = CheinCopy(zh: "这一站的玩法要在现场按提示完成", en: "Finish this stop on site, following its prompt")
    static let noCamera = CheinCopy(zh: "相机暂时用不了，可以手动输入现场编号", en: "The camera isn't available. You can type the on-site number")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let judged = CheinCopy(zh: "到达和答案都由服务器判定", en: "The server judges every arrival and answer")
    static let accuracyLow = CheinCopy(zh: "定位不准，到空旷处再试，或扫现场的码；也看看设置里的「精确位置」有没有打开",
                                       en: "Location is imprecise. Try in the open, scan the code, or check Precise Location in Settings")
    static let locationOff = CheinCopy(zh: "没拿到定位。可以打开定位权限，或扫现场的码", en: "No location. Allow location, or scan the code on site")
    static let scanRequired = CheinCopy(zh: "这一站要扫现场的码", en: "Scan the code at this stop")
    static let notOpen = CheinCopy(zh: "这一站现在还不能提交", en: "This stop can't take that yet")

    static let atStart = CheinCopy(zh: "我已在现场 · 开启定位", en: "I'm here · Turn on location")

    static func youAreHere(_ name: String) -> CheinCopy {
        let stop = stopName(name)
        return CheinCopy(zh: "你到了：\(stop)", en: "You're here: \(stop)")
    }

    /// The stop's name without the route's leading number ("1 · 外滩源" → "外滩源").
    static func stopName(_ raw: String) -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let range = name.range(of: #"^\d+\s*[·.、]\s*"#, options: .regularExpression) else { return name }
        return String(name[range.upperBound...])
    }

    /// 「约 1.2 公里 · 步行 16 分钟」, at the mini program's 80 m a minute.
    static func walk(_ meters: Double) -> CheinCopy {
        let minutes = max(1, Int((meters / 80).rounded(.up)))
        let ten = max(10, Int((meters / 10).rounded()) * 10)
        let km = String(format: "%.1f", meters / 1000)
        return ten < 1000
            ? CheinCopy(zh: "约 \(ten) 米 · 步行 \(minutes) 分钟", en: "About \(ten) m · \(minutes) min walk")
            : CheinCopy(zh: "约 \(km) 公里 · 步行 \(minutes) 分钟", en: "About \(km) km · \(minutes) min walk")
    }

    /// `codes: false`: a route without on-site codes; the words never send the player to scan one.
    static func refusal(_ refusal: L19Refusal, fallback: CheinCopy, codes: Bool = true) -> CheinCopy {
        switch refusal {
        case .server(let message):
            return message.isEmpty ? fallback : CheinCopy(zh: message, en: message)
        case .tooFar(let meters?):
            return CheinCopy(zh: "离这一站还有约 \(meters) 米", en: "About \(meters) m from this stop")
        case .tooFar(nil):
            return CheinCopy(zh: "离这一站还有点远", en: "You're not at this stop yet")
        case .accuracyLow: return codes ? accuracyLow : L19RunCopy.accuracyNoCode
        case .locationOff: return codes ? locationOff : L19RunCopy.locationOffNoCode
        case .scanRequired: return scanRequired
        case .notOpen: return notOpen
        case .cameraOff: return noCamera
        case .modelUnavailable: return L19RecoveryCopy.detail(.model)
        case .placeClosed: return L19RecoveryCopy.detail(.closed)
        }
    }
}

/// The live station sheet's identity (`L19Session.liveStop`).
struct L19LiveStopRef: Identifiable, Equatable {
    let id: Int
}

/// r17 L06: metres from the player to one station.
struct L19LiveDistance: Equatable {
    /// `PlayArrivalPolicy.stationHighlightMeters`: only a cue, never an arrival.
    static let near = 50.0
    let stationID: Int
    let meters: Double
}
