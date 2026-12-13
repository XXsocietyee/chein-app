import CheinDesign
import SwiftUI

struct L19ThemeEditor: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var resetting = false

    private var theme: L19Theme { model.theme }
    private var ink: Color { model.look.previewInk }
    private var paper: Color { model.look.previewFill }

    var body: some View {
        VStack(spacing: 0) {
            L19TopBar(
                title: L19Proto.text(L19Copy.lookTitle, lang),
                trailing: L19Copy.reset.text(lang),
                trailingAction: { resetting = true },
                back: { model.back(quietly: true) }
            )
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if model.state == "success" {
                        L19Banner(text: L19Proto.text(L19Copy.lookSaved, lang), tone: CheinColor.success, icon: "checkmark")
                    } else if model.state == "error" {
                        L19Banner(text: L19Proto.text(L19Copy.lookFailed, lang), tone: CheinColor.destructive, icon: "exclamationmark.triangle", actionTitle: L19Copy.retry.text(lang)) {
                            model.beginSave()
                        }
                    }
                    preview
                    L19SectionTitle(text: L19Copy.appearance.text(lang))
                    familyControl
                    L19SectionTitle(text: L19Proto.text(L19LookTable.head(model.look.family), lang))
                    swatches
                    L19Text(text: L19Proto.text(L19Copy.xmasOnly, lang), style: .footnote, color: CheinColor.textSecondary)
                    L19SectionTitle(text: L19Proto.text(L19Copy.font, lang))
                    chipScroll(L19LookTable.fonts.map { ($0.0, L19Proto.text($0.1, lang)) }, selected: model.look.font) { model.setFont($0) }
                    L19SectionTitle(text: L19Copy.background.text(lang))
                    chipScroll(L19LookTable.backgrounds.map { ($0.0, L19Proto.text($0.1, lang)) }, selected: model.look.background) { model.setBackground($0) }
                    L19SectionTitle(text: L19Proto.text(L19Copy.bodySize, lang))
                    VStack(spacing: 0) {
                        sizeRow
                        Rectangle().fill(CheinColor.textTertiary).frame(height: 1)
                        motionRow
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    cta
                }
                .padding(CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cheinGround(.settings)
        .modifier(L19SwipeBack { model.back(quietly: true) })
        .animation(reduceMotion ? nil : CheinMotion.pop, value: resetting)
        .overlay {
            if resetting {
                L19Confirm(
                    title: L19Proto.asCopy(L19Copy.resetTitle),
                    message: L19Proto.asCopy(L19Copy.resetMessage),
                    confirm: L19Proto.asCopy(L19Copy.resetConfirm),
                    cancel: L19Copy.cancel,
                    onCancel: { resetting = false },
                    onConfirm: {
                        model.look = model.authorLook
                        model.show("normal")
                        resetting = false
                    }
                )
                .transition(.opacity)
            }
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(
                text: chapterKicker,
                style: .caption,
                weight: .semibold,
                color: ink
            )
            L19Text(text: theme.name.text(lang), style: .title2, weight: .bold, color: ink)
            Text(sampleText)
                .font(.chein(L19LookTable.textStyle(for: model.look.size)))
                .foregroundStyle(ink)
                .lineSpacing(CheinSpace.side / 4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: CheinSpace.side / 2) {
                L19Text(text: L19Proto.text(L19Copy.nextStopOne, lang), style: .caption, weight: .semibold, color: ink)
                L19Text(text: theme.orderedStops.first?.name.text(lang) ?? "", style: .body, weight: .semibold, color: ink)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ink.opacity(0.08), in: CheinRadius.continuous(CheinRadius.m))
            Text(L19Proto.text(L19Copy.imHere, lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(paper)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(ink, in: Capsule())
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 6, alignment: .topLeading)
        .background { previewGround }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
    }

    /// `.gameplay-bg-cover::before`: the theme cover, blurred 18 px at brightness .45 and scaled 1.15;
    /// `.gameplay-bg-map::before`: the dark city map at 50 % over the look's paper.
    @ViewBuilder
    private var previewGround: some View {
        switch model.look.background {
        case "cover":
            ZStack {
                paper
                L19Photo(name: "cover-\(theme.id)")
                    .scaleEffect(1.15)
                    .blur(radius: 18)
                CheinColor.settingsGround.opacity(0.55)
            }
            .animation(CheinMotion.push, value: theme.id)
        case "map":
            ZStack {
                paper
                L19Photo(name: L19Media.map).opacity(0.5)
            }
        default:
            paper
        }
    }

    /// `第一章 ·` chapter name.
    private var chapterKicker: String {
        let name = theme.chapters.first?.name
        return CheinCopy(
            zh: "第一章 · \(name?.zh ?? "")",
            en: "Chapter 1 · \(name?.en ?? "")"
        ).text(lang)
    }

    /// Prototype preview: the Chinese chapter sliced at 70 characters, then `…`. English is that same fragment after the prototype rewrite.
    private var sampleText: String {
        if let sample = L19EditorSample.copy[theme.id] {
            var text = sample.text(lang)
            if text.hasSuffix("\n") { text.removeLast() }
            return text
        }
        let blocks = theme.chapters.first?.blocks ?? []
        let raw = blocks.compactMap { block -> String? in
            if case .text(let copy) = block { return copy.zh }
            return nil
        }.first ?? ""
        return String(raw.prefix(70)) + "…"
    }

    private var familyControl: some View {
        HStack(spacing: 0) {
            ForEach(L19LookTable.families, id: \.0) { id, name in
                let on = model.look.family == id
                Button {
                    model.setFamily(id)
                } label: {
                    Text(name.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side / 4)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .background(on ? CheinColor.primaryFill : Color.clear, in: Capsule())
                }
                .buttonStyle(L19PressStyle())
            }
        }
        .padding(CheinSpace.side / 4)
        .background(CheinColor.surface, in: Capsule())
        .animation(CheinMotion.push, value: model.look.family)
    }

    private var swatches: some View {
        let pals = L19LookTable.palettes(for: model.look.family)
        return LazyVGrid(
            columns: [GridItem(.adaptive(minimum: CheinHit.minimum + CheinSpace.side), spacing: CheinSpace.side)],
            alignment: .leading,
            spacing: CheinSpace.side
        ) {
            ForEach(pals, id: \.0) { id, name in
                Button {
                    model.setPalette(id)
                } label: {
                    VStack(spacing: CheinSpace.side / 4) {
                        swatchCircle(id, selected: model.look.palette == id)
                        L19Text(text: name.text(lang), style: .caption, align: .center)
                    }
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L19PressStyle())
                .accessibilityLabel(Text(name.text(lang)))
            }
        }
    }

    private func swatchCircle(_ id: String, selected: Bool) -> some View {
        let pair = swatchPair(id)
        return ZStack {
            Circle().fill(pair.1)
            Circle()
                .fill(pair.0)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .white, location: 0.5),
                            .init(color: .clear, location: 0.5),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
        .overlay(Circle().stroke(CheinColor.textPrimary.opacity(0.2), lineWidth: 1))
        .overlay {
            if selected {
                Circle().stroke(CheinColor.primaryFill, lineWidth: CheinSpace.side / 8)
            }
        }
        .scaleEffect(selected ? 1.08 : 1)
        .animation(CheinMotion.push, value: selected)
    }

    /// Diagonal pair of design-system colors. The prototype's per-family hex stops are not tokens.
    private func swatchPair(_ id: String) -> (Color, Color) {
        switch id {
        case "blue": return (CheinColor.accent, CheinColor.success)
        case "red": return (CheinColor.sealInk, CheinColor.destructive)
        case "yellow": return (CheinColor.warning, CheinColor.primaryFill)
        case "white": return (CheinColor.primaryFill, CheinColor.textSecondary)
        case "xmas": return (CheinColor.destructive, CheinColor.success)
        default: return (CheinColor.surface, CheinColor.ground)
        }
    }

    private func chipScroll(_ items: [(String, String)], selected: String, action: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.side) {
                ForEach(items, id: \.0) { id, title in
                    CheinChip(title, isOn: selected == id) { action(id) }
                }
            }
        }
    }

    private var sizeRow: some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                L19Text(text: L19Proto.text(L19Copy.sizeWord, lang), style: .body, weight: .semibold)
                L19Text(text: "\(model.look.size) pt", style: .footnote, color: CheinColor.textSecondary)
            }
            stepButton("−", label: L19Proto.text(L19Copy.smaller, lang)) { model.stepSize(-1) }
            stepButton("+", label: L19Proto.text(L19Copy.larger, lang)) { model.stepSize(1) }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func stepButton(_ glyph: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(glyph)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L19PressStyle())
        .accessibilityLabel(Text(label))
    }

    private var motionRow: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                L19Text(text: L19Copy.reduceMotion.text(lang), style: .body, weight: .semibold)
                L19Text(text: L19Proto.text(L19Copy.reduceMotionDetail, lang), style: .footnote, color: CheinColor.textSecondary)
            }
            Toggle("", isOn: Binding(
                get: { model.look.reduceMotion },
                set: { _ in toggleMotion() }
            ))
            .labelsHidden()
            .tint(CheinColor.primaryFill)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    /// The prototype toasts 已减少动态效果 when the switch turns on. Off strips the leading 已 and prefixes 已关闭 (proto.js data-toggle).
    private func toggleMotion() {
        var look = model.look
        look.reduceMotion.toggle()
        model.look = look
        let copy = look.reduceMotion
            ? CheinCopy(zh: "已减少动态效果", en: "Reduced motion on")
            : CheinCopy(zh: "已关闭减少动态效果", en: "Reduced motion off")
        model.report(copy, haptic: .selection)
    }

    private var cta: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            CheinButton(L19Proto.text(L19Copy.tryIt, lang), kind: .secondary) {
                model.go(CheinLink.to("play-session"), state: "normal")
            }
            if model.state == "submitting" {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .accessibilityLabel(Text(L19Proto.text(L19Copy.saveLook, lang)))
            } else {
                CheinButton(L19Proto.text(L19Copy.saveLook, lang), haptic: .medium) {
                    model.beginSave()
                }
            }
        }
        .padding(.top, CheinSpace.titleToContent)
    }
}

/// Confirm card for resets and leaves. Confirming does only what the prototype's `then` says.
struct L19Confirm: View {
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    let cancel: CheinCopy
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            CheinColor.ground.opacity(0.55).ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: title.text(lang), style: .title3, weight: .bold)
                L19Text(text: message.text(lang), style: .body, color: CheinColor.textSecondary)
                HStack(spacing: CheinSpace.side) {
                    CheinButton(cancel.text(lang), kind: .secondary) { onCancel() }
                    CheinButton(confirm.text(lang), haptic: .warning) { onConfirm() }
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
            .padding(CheinSpace.side)
        }
    }
}

/// English the prototype actually paints. Whole phrases come from the dictionary; anything already equal to `CheinCopy` is left alone.
enum L19Proto {
    static func text(_ source: CheinCopy, _ lang: CheinLang) -> String {
        asCopy(source).text(lang)
    }

    static func asCopy(_ source: CheinCopy) -> CheinCopy {
        CheinCopy(zh: source.zh, en: english[source.zh] ?? source.en)
    }

    private static let english: [String: String] = [
        "主题没加载出来": "Theme didn't load",
        "网络开小差了，请稍后重试": "Connection hiccup. Try again in a moment.",
        "网络未连接，显示的是上次缓存的内容": "No connection; showing content cached last time",
        "分钟": " min",
        "章": " chapters",
        "圈下真实的店，别人来打卡就付你租金": "Claim real shops and earn rent when others check in",
        "走过的街会亮起来，点亮一个个片区": "Streets you've walked light up, district by district",
        "检查点、计时、计分，和同场队伍比一比": "Checkpoints, timing, scoring. Compare with other teams in the session",
        "预约 · 换店 · 评价": "Reserve · Switch store · Review",
        "外观与配色": "Appearance and colors",
        "恢复主题默认外观？": "Restore the theme's default look?",
        "会回到作者给这条线配的外观和配色。": "Returns to the look and colors the author set for this route.",
        "恢复默认": "Reset to default",
        "已保存 · 下次进入这条线就用这套外观": "Saved · This route will use this look from now on",
        "没保存上，网络开小差了": "Not saved. The network zoned out",
        "圣诞配色只给「星尘」外观，用于圣诞寻树主题。": "Christmas colors are only for the “Stardust” look, used in the Christmas Tree Hunt theme.",
        "字体": "Font",
        "正文字号": "Body text size",
        "下一站 · 第 1 站": "Next stop · Stop 1",
        "到了，开始": "I'm here, start",
        "字号": "Font size",
        "减小": "Decrease",
        "增大": "Enlarge",
        "星空漂移、雪花与路线绘制": "Starry drift, snowflakes, and route drawing",
        "试玩一下": "Try it out",
        "保存外观": "Save look",
        "宋体": "Song typeface",
        "楷体": "Kaiti",
        "黑体": "Sans-serif",
        "等宽": "Monospaced",
        "跟随外观": "Match appearance",
        "纯色": "Solid color",
        "时段": "Time slot",
        "每座城有好几条路线、好几个起点。大多数树免费看，要买票的会标出来。": "Each city has several routes and starting points. Most trees are free to view. Paid ones are marked.",
        "今年的树还在路上": "This year's tree is still on its way",
        "各城确认 5 棵以上今年的树后再放出": "Released once each city confirms 5+ trees this year",
        "本故事改编自查尔斯·狄更斯《圣诞颂歌》（1843）。": "This story is adapted from Charles Dickens' A Christmas Carol (1843).",
        "上次走到": "Last reached",
        "北外滩到外滩源 · 第二节": "North Bund to Rockbund · Part 2",
        "上次的进度会清掉。": "Your last progress will be cleared.",
        "已点亮": "Lit up",
        "未点亮": "Not lit",
        "需购票": "Ticket required",
        "同行邀请": "Walk invite",
        "邀请与收益": "Invites & earnings",
        "邀请朋友同行，查看奖励到账": "Invite friends along and see your rewards",
        "没有这座城": "No such city",
        "地图加载失败，仍可直接选路线出发": "Couldn't load the map. You can still pick a route and start.",
        "第二节": "Section 2",
        "点地图上的路线，或下面的一条": "Tap a route on the map, or one below",
        "故事约 40 分钟，比走路长，可以坐下来听；中途可「今天先到这儿」，改天接着走": #"About 40 min of story, longer than a walk. You can sit and listen, pause with "Stop here for today," and pick it up another day"#,
        "圣诞颂歌 · 完": "Christmas Carol · The End",
        "拼成圣诞卡": "Piece together a Christmas card",
        "再走一条": "Take another route",
        "参加圣诞抽奖": "Enter the Christmas raffle",
        "已参加圣诞抽奖 · 12月25日开奖": "Entered the Christmas draw · Winners announced Dec 25",
        "我已到达": "I've arrived",
        "圣诞颂歌": "Christmas Carol",
        "保存进度，改天接着走": "Save progress and pick up another day",
        "已在地图打开步行导航": "Walking directions opened in Maps",
        "微信好友": "WeChat friends",
        "生成海报": "Create poster",
        "保存图片": "Save image",
    ]
}

/// English the theme-editor preview shows for each theme: the prototype rewrite of the Chinese 70-character slice.
enum L19EditorSample {
    static let copy: [String: CheinCopy] = [
        "9914601": CheinCopy(
            zh: """
两点差三分，你在永嘉路和陕西南路的路口，被一面墙拦住了。
红砖院墙上并排贴着三张手绘寻猫启事，浆糊还没干透，边角被风掀起来又落下去。身后陕西…
""",
            en: """
两点差三分，你在 Yongjia Road 和 Shaanxi South Road 的路口，被一面墙拦住了。
红砖院墙上并排贴着三张手绘寻猫启事，浆糊还没干透，边角被风掀起来又落下去。身后陕西…
"""
        ),
        "9913301": CheinCopy(
            zh: """
天津解放北路的晨光斜照在厚重的花岗岩柱廊上。从80号一路向东南望去，一栋栋百年老银行像沉默的石匣一字排开。

我站在解放北路80号街对面的开…
""",
            en: """
Tianjin 解放北路的晨光斜照在厚重的花岗岩柱廊上。从80号一路向东南望去，一栋栋百年老银行像沉默的石匣一字排开。

我站在解放北路80号街对面的开…
"""
        ),
        "9913601": CheinCopy(
            zh: """
「嗒」的一声，螺丝刀撬开第三道锈扣，那只退役绿漆信筒的内胆终于松动了。
我伸手进去，指尖先碰见一层微凉泛黄的棉纸——七张没贴邮票、没盖邮戳的…
""",
            en: """
「嗒」的一声，螺丝刀撬开第三道锈扣，那只退役绿漆信筒的内胆终于松动了。
我伸手进去，指尖先碰见一层微凉泛黄的棉纸——七张没贴 Stamps 、没盖邮戳的…
"""
        ),
        "9914001": CheinCopy(
            zh: """
爷爷走后的第一个秋天，我陪母亲回老屋收拾旧物。抽屉最底下压着一幅没有署名的长卷：街巷、古井、一座山，右下角却空着一整块。
母亲利落地把画卷起…
""",
            en: """
爷爷走后的第一个秋天，我陪母亲回老屋收拾旧物。抽屉最底下压着一幅没有署名的长卷：街巷、古井、一座山，右下角却空着一整块。
母亲利落地把画卷起…
"""
        ),
        "9914301": CheinCopy(
            zh: """
傍晚六点半，手机在口袋里震了一下。
是「罗准旧物维修室」的客户群：“您送修的怀表已修好，请今晚到武夷路155号外侧取件。”
外公的怀表，我送…
""",
            en: """
Evening 六点半， Phone 在 Pocket 里震了一下。
是「罗准旧物维修室」的 Customers 群：“您送修的怀表已修好，请今晚到武夷路155号外侧取件。”
外公的怀表，我送…
"""
        ),
    ]
}
