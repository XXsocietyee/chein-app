import Foundation

/// 题面或回看正文下沿与操作按钮之间。放不下时把空间还给正文。
struct SRPetDock: Equatable {
    let height: Double, bottom: Double, width: Double
    init?(width: Double, screen: Double, textBottom: Double, buttonTop: Double) {
        let room = buttonTop - textBottom - 12
        guard width >= 120, room >= 48, buttonTop <= screen else { return nil }
        height = min(104, room)
        bottom = screen - buttonTop + 6
        self.width = min(width - 24, height * 150 / 159)
    }
}
