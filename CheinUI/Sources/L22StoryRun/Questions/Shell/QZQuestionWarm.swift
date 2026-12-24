import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 每种题用到的着色器，和它们各自的参数样子。参数的值不影响编译，只看类型和个数，要和画的地方一样。
@MainActor public enum QZQuestionWarm {
    /// 玩家还在读故事的时候，先把下一道题的着色器编好，点了不用等。编过的系统自己记着，再叫一次不花时间。
    /// iOS 17 没有这个办法：第一次画的时候才编，正好盖在字变成题的那一秒里。
    public static func ready(_ question: QZQuestion, look: Look) async {
        let kind = question.body.kind
        await stock(question.body, look)
        #if canImport(UIKit)
        guard #available(iOS 18.0, *) else { return }
        for (shader, use) in shaders(kind, look) {
            guard !Task.isCancelled else { return }
            try? await shader.compile(as: use)
        }
        #endif
    }

    /// 公用的颗粒表第一次用才算，选图的图第一次看才下：都挪到读故事的时候，点了就有。
    private static func stock(_ body: QZBody, _ look: Look) async {
        switch body {
        case .match: await Task.detached(priority: .utility) { _ = QZMatchGrain.shared }.value
        case .spell: await Task.detached(priority: .utility) { _ = QZSpellGrain.shared }.value
        case .image(let items):
            await Task.detached(priority: .utility) { _ = QZImageGrain.shared }.value
            for item in items where !Task.isCancelled { _ = await QZImageShelf.load(item) }
        case .choice where look.choiceStyle == .dot: _ = await QZChoiceDotWearArt.load()
        case .choice, .sorting, .order: await Task.detached(priority: .utility) { _ = QZOrderNoise.tables }.value
        case .story: break
        }
    }

    #if canImport(UIKit)
    @available(iOS 18.0, *)
    private static func shaders(_ kind: QZKind, _ look: Look) -> [(Shader, Shader.UsageType)] {
        let name = look.rawValue
        switch kind {
        case .match: return [(make("qz_match_" + name, [table, picture] + tints(6)), .colorEffect)]
        case .spell: return [(make("qz_spell_" + name, [table, bytes, picture] + tints(4)), .colorEffect)]
        case .story: return [(make("qz_story_" + name, [table, bytes, picture] + tints(6)), .colorEffect)]
        case .image: return [(make("qz_image_" + name, [table, picture] + tints(5)), .layerEffect)]
        case .choice where look.choiceStyle == .dot: return []
        case .choice: return [(make("qz_choice_bamboo_" + name, [table, picture] + tints(5)), .colorEffect)]
        case .sorting: return [(make("qz_sorting_draw", [.float3(0, 0, 0)] + tints(5) + [table, picture]), .layerEffect)]
        case .order:
            let four = Shader.Argument.float4(0, 0, 0, 0), two = Shader.Argument.float2(0, 0)
            return [(make("qz_order_sheet", [four, two, picture]), .colorEffect), (make("qz_order_fuse", [four, two, picture]), .colorEffect),
                    (make("qz_order_trace", [four, four, four, two] + tints(2) + [table, picture]), .layerEffect)]
        }
    }

    private static func make(_ name: String, _ arguments: [Shader.Argument]) -> Shader {
        Shader(function: ShaderFunction(library: ShaderLibrary.bundle(.module), name: name), arguments: arguments)
    }
    private static let table = Shader.Argument.floatArray([0]), bytes = Shader.Argument.data(Data([0])), picture = Shader.Argument.image(QZOrderFace.noise)
    private static func tints(_ n: Int) -> [Shader.Argument] { Array(repeating: .color(.white), count: n) }
    #endif
}
