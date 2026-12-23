import Foundation

/// 说到自己身上的那六句，五只各说各的；别的话五只一样。
/// 业主 12-23 定的稿，小程序也是这一份，改要两边一起改。
enum SRPetWords {
    static let own: [String: [DGPet: String]] = [
        "快到了，我的角在发痒。": [.douya: "快到了，我三只眼睛都看见了。", .gudu: "快到了，我头上的灯在晃。", .mashu: "快到了，我的耳朵竖起来了。", .mian: "快到了，我的毛都立起来了。"],
        "别戳，刚梳好的毛。": [.douya: "别戳，条纹要歪了。", .gudu: "别戳，我一肚子水。", .mashu: "别戳，会留下手指印。", .mian: "别戳，刚晒蓬的毛。"],
        "再戳我就掉毛了。": [.douya: "再戳我就缩起来了。", .gudu: "再戳我就冒泡了。", .mashu: "再戳我就扁了。", .mian: "再戳我就掉毛了。"],
        "嘿，别压角。": [.douya: "嘿，别碰眼睛。", .gudu: "嘿，别拽我的灯。", .mashu: "嘿，别揪耳朵。", .mian: "嘿，别压角。"],
        "头发乱了！": [.douya: "三只眼都花了！", .gudu: "灯要灭了！", .mashu: "耳朵打结了！", .mian: "卷毛乱了！"],
        "等等，我头发乱不乱？": [.douya: "等等，我该看哪边？", .gudu: "等等，我擦擦脸。", .mashu: "等等，我耳朵歪没歪？", .mian: "等等，我是不是太蓬了？"],
    ]
    /// 把阿蓬的原句换成这一只的，再填上名字。
    static func line(_ words: String, pet: DGPet) -> String { pet.fill(own[words]?[pet] ?? words) }
}
