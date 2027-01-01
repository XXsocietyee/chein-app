import SRCore
import SRStory
import SwiftUI
import CheinDesign

/// 原型卡片上有、而 `StoryStop` 里没有的几项。主机有就给，没有就不显示；缺哪一项版式都不变。
/// 用环境值传，`StoryStopCard` 的约定签名不动：`StoryStopCard(…).storyStopDetail(.init(number: 1, delivery: .waiting))`。
public struct StoryStopDetail {
    /// 第几站，从 1 起。`StoryStop.id` 是服务器的编号，不是顺序，所以另外给。
    public var number: Int?
    public var pin: StoryGeo?
    public var place: String?
    public var anywhere = false
    public var locationRequired: Bool?
    public var validationMethod: Int?
    public var runStartMode: String?
    public var addressHidden = true
    /// 已经按语言写好的一小句，例如「步行约 2 分钟」。
    public var walk: String?
    public var address: String?
    /// 这一站的物件图。
    public var object: Image?
    /// 保留主机距离标记。到没到由服务器定。
    public var isFar: Bool
    public var delivery: StoryStopDelivery

    public init(number: Int? = nil, walk: String? = nil, address: String? = nil, object: Image? = nil, isFar: Bool = false,
                delivery: StoryStopDelivery = .none) {
        self.number = number; self.walk = walk; self.address = address; self.object = object; self.isFar = isFar; self.delivery = delivery
    }
}

private struct StoryStopDetailKey: EnvironmentKey { static var defaultValue: StoryStopDetail { StoryStopDetail() } }

extension EnvironmentValues {
    var storyStopDetail: StoryStopDetail {
        get { self[StoryStopDetailKey.self] }
        set { self[StoryStopDetailKey.self] = newValue }
    }
}

public extension View {
    func storyStopDetail(_ detail: StoryStopDetail) -> some View { environment(\.storyStopDetail, detail) }
}

enum StoryStopCopy {
    static let next = CheinCopy(zh: "去下一站", en: "Next stop")
    static let map = CheinCopy(zh: "地图", en: "Map")
    static let way = CheinCopy(zh: "查看位置", en: "View location")
    static let here = CheinCopy(zh: "我已到达", en: "I’m here")
    static let start = CheinCopy(zh: "开始", en: "Start")
    static let retry = CheinCopy(zh: "再试一次", en: "Try again")
    static let locked = CheinCopy(zh: "还没解锁", en: "Locked")
    static let arrived = CheinCopy(zh: "已到达", en: "Arrived")
    static let checking = CheinCopy(zh: "正在核对", en: "Checking")
    static let waiting = CheinCopy(zh: "断网了，已经记下", en: "Offline. Saved for later")
    static let failed = CheinCopy(zh: "没交成", en: "Not sent")
    static let notYet = CheinCopy(zh: "还没到这一站", en: "Not there yet")
    static let keepWalking = CheinCopy(zh: "再走走", en: "Keep walking")
    static let alreadyHere = CheinCopy(zh: "我已经到了", en: "I’m already here")
    static let goOn = CheinCopy(zh: "继续", en: "Continue")
    static func number(_ n: Int) -> CheinCopy { CheinCopy(zh: "第 \(n) 站", en: "Stop \(n)") }
    static func left(_ distance: String) -> CheinCopy { CheinCopy(zh: "还有 \(distance)", en: "\(distance) left") }
}
