import SwiftUI

/// MP `publishkit/components/look-preview` (embedded, pinned at the top of the 画面风格 sheet): a sample chapter
/// screen (kick · title · story · option A) that follows the chosen style, palette and neon at once. The canvas
/// particles and per-character text effects are not drawn here; colours, corner radius and title type come from
/// `CYThemeLook`, the same tokens the play screens use.
struct ProjectEditLookPreview: View {
    let look: CYThemeLook
    @Environment(\.locale) private var locale

    private var isChinese: Bool { locale.identifier.lowercased().hasPrefix("zh") }

    private var sampleCopy: (kick: String, title: String, story: String, option: String) {
        switch look.style {
        case .paper:
            return isChinese
                ? ("第一章 · 纸本手记", "旧书店的泛黄信封", "推开木门，柜台角落留着一枚火漆印章与半张手绘地图。", "翻开信封背面")
                : ("Chapter 1 · Paper", "The Bookshop Envelope", "A wax-sealed note and half a hand-drawn map wait on the counter.", "Inspect the seal")
        case .survival:
            return isChinese
                ? ("第一章 · 末世电台", "第 7 号补给站信号", "雾气漫过江岸，对讲机里断续传来下一处避难点的坐标。", "校准电台频率")
                : ("Chapter 1 · Survival", "Outpost 7 Broadcast", "Fog rolls over the pier as a faint coordinate breaks through static.", "Tune the radio")
        case .cyber:
            return isChinese
                ? ("第一章 · 夜城终端", "霓虹雨夜的加密接入", "街角全息屏闪烁着一串未完成的门禁序列，倒计时正在跳动。", "破解接入节点")
                : ("Chapter 1 · Cyber", "Neon Terminal Breach", "A corner holo-sign flashes an incomplete access sequence in the rain.", "Decrypt the node")
        default:
            return isChinese
                ? ("第一章 · 星尘微光", "码头灯塔的微光暗号", "夜色降临后，灯塔窗口每隔七秒亮起一次，指向旧船坞深处。", "沿着灯塔线索前行")
                : ("Chapter 1 · Stardust", "Lantern Signal at the Pier", "After dusk, the lighthouse blinks every seven seconds toward the old dock.", "Follow the lantern clue")
        }
    }

    var body: some View {
        let colors = look.colors
        let copy = sampleCopy
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(verbatim: copy.kick)
                .cyText(.caption)
                .foregroundStyle(colors.readableAccent.swiftUIColor)
            Text(verbatim: copy.title)
                .cyText(.pageTitle)
                .cyLookTitle()
            Text(verbatim: copy.story)
                .cyText(.body)
                .foregroundStyle(colors.ink.swiftUIColor)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                Text(verbatim: "A")
                    .cyText(.cardTitle)
                    .foregroundStyle(colors.a.swiftUIColor)
                Text(verbatim: copy.option)
                    .cyText(.bodyCompact)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cyLookCard(pop: true, padding: CYSpacing.md)
        }
        .padding(CYSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cyThemeLook(look)
        .background(colors.bg.swiftUIColor, in: RoundedRectangle(cornerRadius: look.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: look.cardRadius, style: .continuous).strokeBorder(colors.a.swiftUIColor.opacity(0.5), lineWidth: 1))
        .animation(CYMotion.smooth, value: look)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("projectEdit.look.preview")
    }
}
