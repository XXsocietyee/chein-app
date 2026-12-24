import Foundation

/// 五个时刻宠物说的话，五只各自的口气。逐字照抄小程序 core/pet-words.js，只抄不改。{n} 是真的门槛。
enum SRDuelWords: String, CaseIterable, Sendable {
    /// 开局开口：赢了真有东西拿；不知道有没有。
    case startPrize, startPlain
    /// 路上开口：开局赢过它；没赢过。
    case midAgain, midFirst
    /// 输了马上接一句：开局、路上。
    case startLost, midLost
    /// 分点。
    case deal

    func line(_ pet: DGPet, need: Int = 0) -> String { text(pet).replacingOccurrences(of: "{n}", with: "\(need)") }

    private func text(_ pet: DGPet) -> String {
        switch (self, pet) {
        case (.startPrize, .peng): "掷到 {n} 就算你赢，赢了有大奖励！"
        case (.startPrize, .douya): "掷到 {n} 就算你赢，大奖励我三只眼睛都盯着！"
        case (.startPrize, .gudu): "掷到 {n} 就算你赢，大奖励我给你照着！"
        case (.startPrize, .mashu): "掷到 {n} 就算你赢，赢了有大奖励，我不偷吃！"
        case (.startPrize, .mian): "掷到 {n} 就算你赢，大奖励我捂得热乎乎的！"
        case (.startPlain, _): "掷到 {n} 就算你赢！"
        case (.midAgain, .peng): "再赢我一次，多给你一段路！"
        case (.midAgain, .douya): "再赢我一次，我指一段新路给你！"
        case (.midAgain, .gudu): "再赢我一次，我亮着灯多带你走一段！"
        case (.midAgain, .mashu): "再赢我一次，多分你一段路！"
        case (.midAgain, .mian): "再赢我一次，多陪你走一段路！"
        case (.midFirst, .peng): "这次赢了我，多给你一段路！"
        case (.midFirst, .douya): "这次赢了我，我指一段新路给你！"
        case (.midFirst, .gudu): "这次赢了我，我亮着灯多带你走一段！"
        case (.midFirst, .mashu): "这次赢了我，多分你一段路！"
        case (.midFirst, .mian): "这次赢了我，多陪你走一段路！"
        case (.startLost, .peng): "没关系，点数照样给你。"
        case (.startLost, .douya): "没关系，点数照样给你，我数过了。"
        case (.startLost, .gudu): "没关系，点数照样给你，拿好。"
        case (.startLost, .mashu): "没关系，点数照样给你，我没偷吃。"
        case (.startLost, .mian): "没关系，点数照样给你，抱一个！"
        case (.midLost, .peng): "这段路先归我了。"
        case (.midLost, .douya): "这段路先归我了，我替你看着。"
        case (.midLost, .gudu): "这段路先归我了，我去照一照。"
        case (.midLost, .mashu): "这段路先归我了，我揣好了。"
        case (.midLost, .mian): "这段路先归我了，我去滚一圈。"
        case (.deal, .peng): "挑你的开局点数吧！"
        case (.deal, .douya): "挑你的开局点数吧，我帮你看着！"
        case (.deal, .gudu): "挑你的开局点数吧，我给你打灯！"
        case (.deal, .mashu): "挑你的开局点数吧，随你分！"
        case (.deal, .mian): "挑你的开局点数吧，慢慢挑！"
        }
    }
}
