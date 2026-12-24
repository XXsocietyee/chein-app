import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 多选还没交的那几项存在本机。
@MainActor
enum QZChoiceDraft {
    private static let key = "qz.choice.multi.draft"
    private static var saved: QZMultiDraft = {
        guard let data = UserDefaults.standard.data(forKey: key) else { return QZMultiDraft() }
        return (try? JSONDecoder().decode(QZMultiDraft.self, from: data)) ?? QZMultiDraft()
    }()
    static func picks(_ question: QZQuestion, scope: String) -> [String] { saved.picks(scope: scope, question: question) }
    static func set(_ ids: [String], _ question: QZQuestion, scope: String) {
        guard saved.set(ids, scope: scope, questionID: question.id), let data = try? JSONEncoder().encode(saved) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

/// 多选底下那个交的按钮，和「继续」同一处、同一个样子（q-shell/index.wxss 的 .qs__go）。选了才有，马上出来，不淡入。
struct QZChoiceGo: View {
    let text: String, look: Look, ground: RGBA, ink: RGBA, width: Double, press: () -> Void

    var body: some View {
        Button(action: press) {
            Text(text)
                // 文楷只有一个粗细
                .font(SkinFont.body(look, 16, weight: look == .paper ? .regular : .semibold))
                .foregroundStyle(Color(ink))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: max(0, width - QZShellLayout.side * 2), height: QZShellLayout.buttonHeight)
                .background(Color(ground), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(look.choiceStyle == .dot || text == "重试" ? .storyPress : .storyPressSilent)  // 竹简交的那一下自己会震
    }
}

private struct QZChoiceGoPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
