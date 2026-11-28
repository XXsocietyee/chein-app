import Foundation

/// MP `publish/temp/index.wxml:418-600` card copy for the built-in games (抛硬币 · 掷骰子 · 反应 · 撞球 · 安静 · 指南针 · 喊 · 倒计时 · 秒表 · 排序 · 连线 · 分类).
/// Only labels and placeholders: wire keys, order of the stored fields and validation stay as they are (mp-publish-b field-level audit).
public enum TemplateAdvancedGameMPCopy {
    /// Placeholder key for `section.key`; nil keeps the field's own prompt.
    public static func prompt(section: String, key: String, diceMode: String? = nil) -> String? {
        if section == "diceRoll", key == "kicker" {
            return diceMode == "d20" ? "templateAuthor.mp.diceRoll.kicker.d20" : "templateAuthor.mp.diceRoll.kicker"
        }
        return prompts[section + "." + key]
    }
    /// Label key for `section.key`; nil keeps `templateAuthor.field.<key>`.
    public static func label(section: String, key: String) -> String? { labels[section + "." + key] }
    static let prompts: [String: String] = [
        "coinFlip.kicker": "templateAuthor.mp.coinFlip.kicker",
        "coinFlip.heads.label": "templateAuthor.mp.coinFlip.heads.label",
        "coinFlip.heads.action": "templateAuthor.mp.coinFlip.heads.action",
        "coinFlip.tails.label": "templateAuthor.mp.coinFlip.tails.label",
        "coinFlip.tails.action": "templateAuthor.mp.coinFlip.tails.action",
        "reaction.kicker": "templateAuthor.mp.reaction.kicker",
        "ballShake.kicker": "templateAuthor.mp.ballShake.kicker",
        "quietHold.kicker": "templateAuthor.mp.quietHold.kicker",
        "quietHold.sub": "templateAuthor.mp.quietHold.sub",
        "countdown.kicker": "templateAuthor.mp.countdown.kicker",
        "countdown.doneText": "templateAuthor.mp.countdown.doneText",
        "stopwatch.kicker": "templateAuthor.mp.stopwatch.kicker",
        "compass.kicker": "templateAuthor.mp.compass.kicker",
        "compass.compassHint": "templateAuthor.mp.compass.hint",
        "shout.kicker": "templateAuthor.mp.shout.kicker",
        "sort.prompt": "templateAuthor.mp.sort.prompt",
        "sort.items": "templateAuthor.mp.sort.item",
        "match.prompt": "templateAuthor.mp.match.prompt",
        "match.left": "templateAuthor.mp.match.left",
        "match.right": "templateAuthor.mp.match.right",
        "classify.prompt": "templateAuthor.mp.classify.prompt",
        "classify.bins": "templateAuthor.mp.classify.bin",
        "classify.items": "templateAuthor.mp.classify.item"
    ]
    static let labels: [String: String] = [
        "ballShake.goal": "templateAuthor.mp.ballShake.goal",
        "ballShake.timed": "templateAuthor.mp.ballShake.timed",
        "ballShake.seconds": "templateAuthor.mp.ballShake.seconds",
        "quietHold.seconds": "templateAuthor.mp.quietHold.seconds",
        "quietHold.sub": "templateAuthor.mp.quietHold.subLabel",
        "countdown.seconds": "templateAuthor.mp.countdown.seconds",
        "stopwatch.targetSeconds": "templateAuthor.mp.stopwatch.targetSeconds",
        "stopwatch.toleranceMs": "templateAuthor.mp.stopwatch.toleranceMs",
        "compass.bearing": "templateAuthor.mp.compass.bearing",
        "compass.holdSeconds": "templateAuthor.mp.compass.holdSeconds",
        "compass.compassHint": "templateAuthor.mp.compass.hintLabel",
        "shout.seconds": "templateAuthor.mp.shout.seconds",
        "sort.add": "templateAuthor.mp.sort.add",
        "classify.bins": "templateAuthor.mp.classify.bins",
        "classify.items": "templateAuthor.mp.classify.items"
    ]
}
