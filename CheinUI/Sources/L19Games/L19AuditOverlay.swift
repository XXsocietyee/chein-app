import CheinDesign
import SwiftUI

/// Play-session banners, the face-down ritual, the chapter film, and the empty board / clue / consent sheets.
/// Drawn over the embedded game. Unknown states draw nothing.
struct L19AuditOverlay: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var model: L19Session
    @State private var busy = false
    @State private var shareRoute = true

    private var state: String { model.state }

    var body: some View {
        Group {
            switch state {
            case "lead-ended", "lead", "lead-follow", "lead-retry", "coupon":
                banner
            case "face-down", "face-down-on", "face-down-done":
                ritual
            case "chapter-video":
                film
            case "board-empty", "clues-empty", "team-consent":
                auditSheet
            default:
                EmptyView()
            }
        }
    }

    static func applies(_ state: String) -> Bool {
        switch state {
        case "lead-ended", "lead", "lead-follow", "lead-retry", "coupon",
             "face-down", "face-down-on", "face-down-done", "chapter-video",
             "board-empty", "clues-empty", "team-consent":
            return true
        default:
            return false
        }
    }

    private var banner: some View {
        Group {
            switch state {
            case "lead-retry":
                Button(action: retry) {
                    Text(CheinCopy(zh: "网络状态暂未刷新 · 点击重试", en: "Status hasn't refreshed · tap to retry").text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.warning)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(CheinColor.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .opacity(busy ? 0.55 : 1)
                }
                .buttonStyle(L19Press())
                .disabled(busy)
            case "coupon":
                Button {
                    model.go("coupon-wallet")
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(CheinCopy(zh: "已放入卡券包", en: "Added to your coupons").text(lang))
                            .font(.chein(.subhead, weight: .bold))
                        Text(CheinCopy(zh: "到店有礼 · 点击查看", en: "In-store gift · tap to view").text(lang))
                            .font(.chein(.footnote))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(L19Press())
            default:
                VStack(alignment: .leading, spacing: 4) {
                    Text(leadLine.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    if let extra = leadExtra {
                        Text(extra.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 64)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var leadLine: CheinCopy {
        switch state {
        case "lead-ended":
            return CheinCopy(zh: "本场已结束 · 你完成了 3/8 站", en: "This session has ended · you finished 3/8 stops")
        default:
            return CheinCopy(zh: "到场 4/6 人 · 第一章", en: "4/6 people here · Chapter 1")
        }
    }

    private var leadExtra: CheinCopy? {
        switch state {
        case "lead": return CheinCopy(zh: "队长带领中 · 工具在更多", en: "The leader is guiding · tools are in More")
        case "lead-follow": return CheinCopy(zh: "队长带队中", en: "A leader is guiding")
        default: return nil
        }
    }

    private var ritual: some View {
        ZStack {
            Color.black.opacity(0.72).ignoresSafeArea()
            VStack(spacing: 8) {
                Text(CheinCopy(zh: "三十秒留白仪式", en: "Thirty seconds of quiet").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                Text(ritualMark)
                    .font(.system(size: 56, weight: .heavy))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(ritualBody.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                if state == "face-down" {
                    CheinButton(CheinCopy(zh: "静默凝视 30 秒", en: "Gaze in silence for 30 seconds").text(lang)) {
                        model.show("face-down-on")
                    }
                    .padding(.top, 8)
                }
                if state == "face-down-done" {
                    CheinButton(CheinCopy(zh: "继续", en: "Continue").text(lang), haptic: .light) {
                        model.show("normal")
                    }
                    .padding(.top, 8)
                }
                if state != "face-down-done" {
                    Button {
                        model.show("normal")
                    } label: {
                        Text(CheinCopy(zh: "先收起", en: "Put this away").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L19Press())
                }
            }
            .padding(28)
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .padding(.horizontal, 28)
        }
    }

    private var ritualMark: String {
        switch state {
        case "face-down-on": return "24s"
        case "face-down-done": return CheinCopy(zh: "完成", en: "Done").text(lang)
        default: return "30s"
        }
    }

    private var ritualBody: CheinCopy {
        switch state {
        case "face-down-on":
            return CheinCopy(zh: "静默凝视中，请保持片刻宁静…", en: "Stay quiet for a moment…")
        case "face-down-done":
            return CheinCopy(zh: "此刻已被轻轻接住，继续回到故事", en: "This moment is held. Back to the story.")
        default:
            return CheinCopy(zh: "将手机正面朝下静置 30 秒，听听此刻的街道", en: "Lay the phone face down for 30 seconds and listen to the street")
        }
    }

    private var film: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
                .accessibilityLabel(Text(CheinCopy(zh: "跳过视频", en: "Skip video").text(lang)))
            Button {
                model.show("normal")
            } label: {
                Text(CheinCopy(zh: "跳过", en: "Skip").text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L19Press())
            .padding(.top, 70)
            .padding(.trailing, 16)
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        model.report(CheinCopy(zh: "已开声音", en: "Sound is on"))
                    } label: {
                        Text(CheinCopy(zh: "开声音", en: "Sound on").text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, 16)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L19Press())
                }
            }
            .padding(.trailing, 16)
            .padding(.bottom, 40)
        }
    }

    private var auditSheet: some View {
        CheinSheetHost(kind: .medium, onClose: { model.show("normal") }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(sheetTitle.text(lang))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                        CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) { model.show("normal") }
                    }
                    sheetBody
                }
                .padding(20)
            }
            .background(CheinColor.ground)
            .environmentObject(model)
        }
    }

    private var sheetTitle: CheinCopy {
        switch state {
        case "clues-empty": return CheinCopy(zh: "线索册", en: "Clue book")
        case "team-consent": return CheinCopy(zh: "同场路线", en: "Same-session route")
        default: return CheinCopy(zh: "同行者榜", en: "Companions leaderboard")
        }
    }

    @ViewBuilder private var sheetBody: some View {
        switch state {
        case "clues-empty":
            Text(CheinCopy(zh: "暂无线索，推进剧情后线索会沉淀在这里", en: "No clues yet. They collect here as the story moves.").text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "背包", en: "Backpack").text(lang), kind: .secondary) {
                model.show("normal")
                model.sheet = .bag
            }
            textDismiss(CheinCopy(zh: "收起线索册", en: "Close the clue book"))
        case "team-consent":
            Toggle(isOn: $shareRoute) {
                Text(CheinCopy(zh: "让同场队伍看到我的路线", en: "Let teams in this session see my route").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .tint(CheinColor.accent)
            CheinButton(CheinCopy(zh: "开始", en: "Start").text(lang), enabled: !busy) {
                guard !busy else { return }
                busy = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    busy = false
                    guard model.state == "team-consent" else { return }
                    model.show("normal")
                    model.report(CheinCopy(zh: "已开始", en: "已开始"))
                }
            }
        default:
            Text(CheinCopy(zh: "这一场还没人上榜，你走一关就是第一名", en: "Nobody is on this board yet. Finish one stop and you're first.").text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            CheinButton(CheinCopy(zh: "关闭", en: "Close").text(lang), kind: .secondary) {
                model.show("normal")
            }
        }
    }

    private func textDismiss(_ title: CheinCopy) -> some View {
        Button {
            model.show("normal")
        } label: {
            Text(title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L19Press())
    }

    private func retry() {
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            busy = false
            guard model.pageID == "play-session", model.state == "lead-retry" else { return }
            model.show("normal")
        }
    }
}
