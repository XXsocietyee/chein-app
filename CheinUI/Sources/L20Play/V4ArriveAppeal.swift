import CheinDesign
import CheinRoute
import SwiftUI

// v4 (owner 12-19) · play-arrive 被拦下 → 申诉 → 复核 → 原局重验.
// Prototype: proto/pages/gameplay/opt-play-arrive.js (states blocked / appeal-sent / reverify / rejected, opAppealReason).
// Mini-program words: play/index.js appealArrivalFromSheet / reverifyGuardArrival, arrival-guard-view.js, guard-appeal.js.
// Gated by `CheinFeature.v4Review1219` (Debug on, Release off).

enum L20V4Arrive {
    static var enabled: Bool { CheinFeature.v4Review1219 }
    static let states = ["blocked", "reverify", "rejected"]

    static let fixes: [String: ArrivalFix] = [
        "blocked": ArrivalFix(meters: 36, accuracy: 10, x: 0.49, y: 0.52, tone: .destructive, tag: "本次到达未记录", highlight: false,
                              title: "移动速度异常，本次到达未记录", body: "如有误判可申诉。此结果不是作弊判定；已到过的站和本局进度都还在。"),
        "reverify": ArrivalFix(meters: 22, accuracy: 8, x: 0.50, y: 0.50, tone: .success, tag: "申诉已通过", highlight: true,
                               title: "申诉已通过，请在本节点重新确认到达", body: "原局重验：仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。"),
        "rejected": ArrivalFix(meters: 36, accuracy: 10, x: 0.49, y: 0.52, tone: .destructive, tag: "申诉未通过", highlight: false,
                               title: "申诉未通过", body: "复核结论：两次定位间隔 40 秒、相距 1.2 公里，不像步行。可以在现场扫码到达。")
    ]

    static func fix(_ state: String) -> ArrivalFix? {
        if let fix = Arrivals.all[state] { return fix }
        return enabled ? fixes[state] : nil
    }

    /// Prototype `ast`: 被拦下 0, 复核 2 (appeal-sent / rejected), 原局重验 3. nil hides the strip.
    static func step(_ state: String) -> Int? {
        guard enabled else { return nil }
        switch state {
        case "blocked": return 0
        case "appeal-sent", "rejected": return 2
        case "reverify": return 3
        default: return nil
        }
    }

    static func stepTone(_ state: String) -> Ink {
        switch state {
        case "appeal-sent": return .warning
        case "reverify": return .success
        default: return .destructive
        }
    }

    /// The four reason chips (new in v4; the mini-program takes free text, so the chip is sent as the first line).
    static let reasons = ["定位漂移，我当时就在站点", "坐车 / 骑车到附近后步行到达", "手机切到后台后回来", "其他原因"]
}

/// English for the v4 arrival-appeal strings that go through `L20Copy.s` (prototype `L()` wording).
enum L20ENV4Event {
    static let extra: [String: String] = [
        "本次到达未记录": "Arrival not recorded",
        "申诉已通过": "Appeal accepted",
        "申诉未通过": "Appeal not accepted",
        "移动速度异常，本次到达未记录": "Unusual movement speed — this arrival was not recorded",
        "如有误判可申诉。此结果不是作弊判定；已到过的站和本局进度都还在。": "If this is a mistake you can appeal. This is not a cheating verdict; your earlier stops and progress are kept.",
        "申诉已通过，请在本节点重新确认到达": "Appeal accepted — confirm your arrival at this stop again",
        "原局重验：仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。": "Re-check in the original session: your location is read once; the same on-site, speed and distance checks apply, and no rewards are re-issued.",
        "复核结论：两次定位间隔 40 秒、相距 1.2 公里，不像步行。可以在现场扫码到达。": "Review: two fixes 40 s and 1.2 km apart — not walking speed. You can still scan the code on site.",
        "定位漂移，我当时就在站点": "GPS drifted, I was at the stop",
        "坐车 / 骑车到附近后步行到达": "Rode nearby, then walked in",
        "手机切到后台后回来": "Phone was in the background",
        "其他原因": "Other",
        "拦下原因": "Blocked for",
        "移动速度异常": "Unusual movement speed",
        "时间": "Time",
        "请填写申诉理由（1–500 字）": "Describe what happened (1–500 characters)"
    ]
}

/// 被拦下 / 申诉 / 复核 / 原局重验.
struct L20AppealSteps: View {
    @Environment(\.cheinLang) private var lang
    let step: Int
    let tone: Ink

    var body: some View {
        let titles = [L20Copy.both("被拦下", "Blocked"), L20Copy.both("申诉", "Appeal"), L20Copy.both("复核", "Review"), L20Copy.both("原局重验", "Re-check")]
        HStack(alignment: .top, spacing: 6) {
            ForEach(0..<4, id: \.self) { index in
                VStack(spacing: 4) {
                    Capsule()
                        .fill(index < step ? CheinColor.success : index == step ? tone.color : CheinColor.textPrimary.opacity(0.16))
                        .frame(height: 4)
                    Text(titles[index].text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(index <= step ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(L20Copy.both("申诉进度", "Appeal progress").text(lang)))
    }
}

/// 申诉这次到达 · C sheet: station facts, 4 reason chips, 1–500 text, 提交申诉.
struct AppealReasonSheet: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L20Session
    @State private var reason: Int?
    @State private var text = ""
    @State private var hint: CheinCopy?
    @State private var busy = false

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        SheetScaffold(title: "申诉这次到达") {
            Txt("24 小时内给出结论。结果会显示在「我的申诉」。", en: "You get a decision within 24 hours. The result shows in My appeals.", role: .secondary)
            PlayCard {
                KV(key: "站点", value: Arrivals.station)
                KV(key: "拦下原因", value: "移动速度异常")
                KV(key: "时间", value: "20:14")
            }
            Txt("申诉原因", en: "Reason", style: .footnote, weight: .semibold, role: .secondary)
            Flow {
                ForEach(Array(L20V4Arrive.reasons.enumerated()), id: \.offset) { index, line in
                    CheinChip(L20Copy.s(line).text(lang), isOn: reason == index) {
                        reason = index
                        hint = nil
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(L20Copy.both("申诉原因", "Reason").text(lang)))
            Txt("补充说明", en: "Details", style: .footnote, weight: .semibold, role: .secondary)
            NoteField(prompt: "请填写申诉理由（1–500 字）", text: $text, minHeight: CheinSpace.fieldHeight * 2)
                .onChange(of: text) { _, next in
                    if next.count > 500 { text = String(next.prefix(500)) }
                    hint = nil
                }
            HStack {
                Text((hint ?? L20Copy.both("提交成功不代表已采纳。", "Submitting does not mean it is accepted.")).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(hint == nil ? CheinColor.textTertiary : CheinColor.destructive)
                Spacer()
                Text("\(text.count)/500")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .accessibilityElement(children: .combine)
            PButton(busy ? "正在提交…" : "提交申诉", en: busy ? "Submitting…" : "Submit appeal", enabled: !busy, haptic: .light) { submit() }
            PButton("取消", en: "Cancel", kind: .secondary) { session.sheet = nil }
        }
    }

    private func submit() {
        guard reason != nil else {
            hint = L20Copy.both("请选择申诉原因", "Pick a reason")
            return
        }
        guard trimmed.isEmpty == false else {
            hint = L20Copy.both("请填写申诉理由", "Please write your reason")
            return
        }
        busy = true
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            busy = false
            session.sheet = nil
            session.setState("appeal-sent")
            session.report(L20Copy.both("申诉已提交，等待处理", "Appeal submitted"), haptic: .success)
        }
    }
}
