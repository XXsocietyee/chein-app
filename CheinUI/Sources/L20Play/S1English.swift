import CheinDesign

/// Wave-1224 S1: English for the play-arrive appeal states and the GP-B kits that fell back to Chinese
/// (`L20Copy.s` finds no key). Labels in sentence case, product voice (TRANSLATION.md).
enum L20ENS1 {
    static let extra: [String: String] = [
        // play-arrive appeal (被拦下 → 申诉 → 复核 → 原局重验)
        "本次到达未记录": "Arrival not recorded",
        "移动速度异常，本次到达未记录": "Moving too fast, so this arrival wasn't recorded",
        "如有误判可申诉。此结果不是作弊判定；已到过的站和本局进度都还在。": "If we got it wrong, appeal. This isn't a cheating verdict, and your stops and progress are kept.",
        "申诉已通过": "Appeal approved",
        "申诉已通过，请在本节点重新确认到达": "Appeal approved. Confirm your arrival here again",
        "原局重验 · 只取一次当前位置": "Re-check in this run · location read once",
        "申诉未通过": "Appeal declined",
        "40 秒移动 1.2 公里，不像步行 · 可扫码到达": "1.2 km in 40 s isn't walking · scan the code to arrive",
        "被拦下": "Stopped",
        "复核": "Review",
        "原局重验": "Re-check",
        // GP-B kits
        "点一格走过去": "Tap a square to walk there",
        "侦察员": "Scout",
        "记录员": "Recorder",
        "解码员": "Decoder",
        "阿青": "A-Qing",
        "又走了 400 步": "400 more steps",
    ]
}
