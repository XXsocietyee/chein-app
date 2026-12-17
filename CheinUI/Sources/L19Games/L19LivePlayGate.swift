import CheinDesign
import SwiftUI

/// play-session states decided by the live play read (`L19Session.loadLivePlay`). Only shown while
/// `livePlayGated`; an active play opens the embedded theme-world game as before (owner decision 22).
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
                L19Mask(
                    message: summary(ended: model.state == "ended"),
                    primary: L19Copy.myHistory.text(lang),
                    primaryAction: { model.go("participation-list") },
                    secondary: L19Copy.back.text(lang),
                    secondaryAction: { model.back() },
                    back: { model.back() }
                )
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
}
