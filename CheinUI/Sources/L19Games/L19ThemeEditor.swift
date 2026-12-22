import CheinDesign
import SwiftUI
import CheinRoute

struct L19ThemeEditor: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title2) private var previewTitle: CGFloat = 24
    @State private var resetting = false
    @Environment(\.cheinSessionPage) private var sessionPage
    @State private var loaded = false

    private var theme: L19Theme { model.theme }
    private var tokens: L19LookTokens { L19LookPalette.tokens(family: model.look.family, palette: model.look.palette) }
    private var ink: Color { tokens.ink }
    private var paper: Color { tokens.bg }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CheinBackButton { model.back(quietly: true) }
                Spacer()
                Button { resetting = true } label: {
                    Text(L19Copy.reset.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(CheinColor.surface.opacity(0.55), in: Capsule())
                        .overlay(Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.16), lineWidth: 0.5))
                }
                .buttonStyle(L19Press())
            }
            .padding(.leading, CheinRadius.xs)
            .padding(.trailing, CheinSpace.side)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L19Text(text: L19Proto.text(L19Copy.lookTitle, lang), style: .largeTitle, weight: .bold)
                        .padding(.trailing, CheinRadius.s)
                        .padding(.bottom, CheinSpace.titleToContent)
                        .accessibilityAddTraits(.isHeader)
                    if model.state == "success" && (sessionPage == nil || loaded) {
                        L19Banner(text: sessionPage == nil ? L19Proto.text(L19Copy.lookSaved, lang) : CheinCopy(zh: "外观已保存到本机", en: "Look saved on this device").text(lang), tone: CheinColor.success, icon: "checkmark")
                            .padding(.bottom, CheinRadius.s)
                    } else if model.state == "error" {
                        L19Banner(text: L19Proto.text(L19Copy.lookFailed, lang), tone: CheinColor.destructive, icon: "exclamationmark.triangle.fill", actionTitle: L19Copy.retry.text(lang)) {
                            model.beginSave()
                        }
                        .padding(.bottom, CheinRadius.s)
                    }
                    preview
                    sectionTitle(L19Copy.appearance.text(lang))
                    familyControl
                    sectionTitle(L19Proto.text(L19LookTable.head(model.look.family), lang))
                    swatches
                    L19Text(text: L19Proto.text(L19Copy.xmasOnly, lang), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.top, 7)
                        .padding(.horizontal, CheinSpace.side)
                    sectionTitle(L19Proto.text(L19Copy.font, lang))
                    chipScroll(L19LookTable.fonts.map { ($0.0, L19Proto.text($0.1, lang)) }, selected: model.look.font, fonts: true) { model.setFont($0) }
                    sectionTitle(L19Copy.background.text(lang))
                    chipScroll(L19LookTable.backgrounds.map { ($0.0, L19Proto.text($0.1, lang)) }, selected: model.look.background) { model.setBackground($0) }
                    sectionTitle(L19Proto.text(L19Copy.bodySize, lang))
                    VStack(spacing: 0) {
                        sizeRow
                        Rectangle().fill(CheinColor.textTertiary).frame(height: 1)
                        motionRow
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { cta }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { CheinAmbientGround() }
        .accessibilityHidden(resetting)
        .allowsHitTesting(!resetting)
        .modifier(L19SwipeBack(enabled: !resetting) { model.back(quietly: true) })
        .task(id: model.state) {
            if sessionPage != nil {
                if !loaded {
                    loaded = true
                    model.look = L19Look.saved(for: theme.id) ?? model.authorLook
                    if model.state == "success" || model.state == "submitting" { model.show("normal") }
                } else if model.state == "submitting" {
                    let saved = model.look.save(for: theme.id)
                    model.show(saved ? "success" : "error")
                    model.pulse(saved ? .success : .error)
                }
            } else if model.state == "submitting" {
                await model.finishSave()
            }
        }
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
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape) { resetting = false }
                .transition(.opacity)
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        L19SectionTitle(text: title)
            .padding(.leading, 4)
            .padding(.bottom, CheinRadius.s)
    }

    /// `.gameplay-preview`: 360 pt, 28 pt corners, 1 pt white-8 % ring; inside `.gameplay-look` at 22/18 padding in the
    /// look's own tokens — kicker ink2, 24 pt title, body at the chosen size (line-height 1.7), a `.gameplay-card` in the
    /// family's card shape, and the look's primary button. Background/ink cross-fade (`transition: background .35s`).
    private var preview: some View {
        let gameLook = L19GameLook(model.look)
        return VStack(alignment: .leading, spacing: 0) {
            Text(chapterKicker)
                .font(.chein(.caption, weight: .semibold))
                .tracking(0.7)
                .foregroundStyle(tokens.ink2)
            Text(theme.name.text(lang))
                .font(gameLook.font(size: previewTitle, weight: .bold, english: lang == .en))
                .tracking(0.5)
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, CheinSpace.side * 3 / 8)
                .padding(.bottom, CheinSpace.side / 2)
            Text(sampleText)
                .font(gameLook.font(english: lang == .en))
                .foregroundStyle(ink)
                // Native line boxes already take about 1.2 em of the prototype's 1.7 em.
                .lineSpacing(CGFloat(model.look.size) * 0.5)
                .padding(.vertical, CGFloat(model.look.size) * 0.25)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, CheinRadius.s + 2)
            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                Text(L19Proto.text(L19Copy.nextStopOne, lang))
                    .font(.chein(.caption, weight: .semibold))
                    .tracking(0.7)
                    .foregroundStyle(tokens.ink2)
                L19Text(text: theme.orderedStops.first?.name.text(lang) ?? "", style: .body, weight: .bold, color: ink)
            }
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { previewCard }
            .padding(.bottom, CheinRadius.s)
            Text(L19Proto.text(L19Copy.imHere, lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(tokens.buttonInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(tokens.button, in: RoundedRectangle(cornerRadius: squareButton ? CheinRadius.xs / 2 : CheinHit.minimum / 2, style: .continuous))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinSpace.side + 6)
        .frame(maxWidth: .infinity, minHeight: L19EditorMetric.preview, maxHeight: dynamicTypeSize.isAccessibilitySize ? nil : L19EditorMetric.preview, alignment: .topLeading)
        .background { previewGround }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.textPrimary.opacity(0.08), lineWidth: 1))
        .animation(reduceMotion ? nil : CheinMotion.sheet, value: model.look)
    }

    /// `.gameplay-fam-survival .btn.primary, .gameplay-fam-cyber .btn.primary{border-radius:4px}`
    private var squareButton: Bool { model.look.family == "survival" || model.look.family == "cyber" }

    /// `.gameplay-card` per family: stardust 22 pt; cyber 8 pt with a 3 pt accent rule on the left; paper 4 pt lifted;
    /// survival 3 pt with chamfered corners.
    @ViewBuilder
    private var previewCard: some View {
        switch model.look.family {
        case "cyber":
            RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                .fill(tokens.card)
                .overlay(alignment: .leading) {
                    Rectangle().fill(tokens.accent).frame(width: 3)
                }
                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
        case "paper":
            RoundedRectangle(cornerRadius: CheinRadius.xs / 2, style: .continuous)
                .fill(tokens.card)
                .shadow(color: L19LookColor.rgb(60, 40, 10, 0.12), radius: 10, x: 0, y: 8)
        case "survival":
            L19ChamferShape(cut: 6).fill(tokens.card)
        default:
            RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous).fill(tokens.card)
        }
    }

    /// `gameplay-bg-*` over `--gp-bg`: auto = the family texture (stars, ruled paper, rain hatching, neon grid),
    /// cover = the theme cover blurred 18 at brightness .45 scaled 1.15, map = the dark city map at 50 %, plain = bg only.
    /// The xmas palette adds drifting snow (`gameplay-snow`, off with Reduce Motion or the look's own switch).
    @ViewBuilder
    private var previewGround: some View {
        ZStack {
            tokens.bg
            switch model.look.background {
            case "cover":
                L19Photo(name: "cover-\(theme.id)")
                    .scaleEffect(1.15)
                    .blur(radius: 18)
                    .overlay(CheinColor.settingsGround.opacity(0.55))
                    .clipped()
            case "map":
                L19Photo(name: L19Media.map).opacity(0.5)
            case "plain":
                Color.clear
            default:
                if model.look.family == "stardust" {
                    RadialGradient(colors: [tokens.accent.opacity(0.1), .clear], center: .top, startRadius: 0, endRadius: L19EditorMetric.preview * 0.48)
                }
                L19LookTexture(family: model.look.family, accent: tokens.accent)
            }
            if model.look.palette == "xmas" {
                L19LookSnow(still: reduceMotion || model.look.reduceMotion)
            }
        }
        .allowsHitTesting(false)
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
        if sessionPage != nil, lang == .en {
            return L19EditorSample.englishExcerpt(theme)
        }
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
        let large = dynamicTypeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(L19LookTable.families, id: \.0) { id, name in
                let on = model.look.family == id
                Button {
                    model.setFamily(id)
                } label: {
                    Text(name.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .lineLimit(large ? nil : 2)
                        .minimumScaleFactor(large ? 1 : 0.75)
                        .padding(.horizontal, 2)
                        .frame(maxWidth: .infinity, minHeight: L19EditorMetric.segThumb)
                        // r4 `.seg .thumb`: #5A4E42, 8 pt radius, 2 pt inset; not a white capsule.
                        .background(on ? L19EditorMetric.segThumbFill : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        // 34 pt visual, 44 pt hit target
                        .contentShape(Rectangle().inset(by: -7))
                }
                .buttonStyle(L19PressStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        // r4 `.seg`: --r4-seg (the strong system fill), 10 pt radius, 34 pt tall. Side margin stays 16 pt (§5).
        .background(CheinColor.secondaryFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.horizontal, large ? 0 : CheinSpace.side)
        .animation(reduceMotion ? nil : CheinMotion.push, value: model.look.family)
    }

    private var swatches: some View {
        let gap: CGFloat = 14
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: gap) { paletteButtons }
                .fixedSize(horizontal: true, vertical: false)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: CheinHit.minimum + CheinSpace.side), spacing: gap)],
                alignment: .leading,
                spacing: gap
            ) { paletteButtons }
        }
    }

    private var paletteButtons: some View {
        ForEach(L19LookTable.palettes(for: model.look.family), id: \.0) { id, name in
            Button {
                model.setPalette(id)
            } label: {
                VStack(spacing: CheinSpace.side / 4) {
                    swatchCircle(id, selected: model.look.palette == id)
                    L19Text(text: name.text(lang), style: .caption, color: CheinColor.textSecondary, align: .center)
                }
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L19PressStyle())
            .accessibilityLabel(Text(name.text(lang)))
            .accessibilityAddTraits(model.look.palette == id ? .isSelected : [])
        }
    }

    /// `.gameplay-swatch`: 44 pt disc, `linear-gradient(135deg, bg 50%, accent 50%)`, inset 1 pt white-20 % ring;
    /// selected = 2 pt white border and scale 1.08.
    private func swatchCircle(_ id: String, selected: Bool) -> some View {
        let pair = L19LookPalette.tokens(family: model.look.family, palette: id)
        return ZStack {
            Circle().fill(pair.accent)
            Circle()
                .fill(pair.bg)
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
        .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(0.2), lineWidth: 1))
        .overlay {
            Circle().strokeBorder(selected ? CheinColor.primaryFill : Color.clear, lineWidth: 2)
        }
        .scaleEffect(selected ? 1.08 : 1)
        .animation(CheinMotion.push, value: selected)
    }

    /// `.chips`: 10 pt gaps, 36 pt pills (44 pt hit), white-8 % fill with a white-14 % hairline; selected = white pill,
    /// black semibold. Font chips render in their own face (`style="font-family:…"`).
    private func chipScroll(_ items: [(String, String)], selected: String, fonts: Bool = false, action: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.s - 2) {
                ForEach(items, id: \.0) { id, title in
                    let on = selected == id
                    Button {
                        action(id)
                    } label: {
                        Text(title)
                            .font(fonts && lang != .en ? L19LookFont.font(id, size: L19EditorMetric.chipFont, weight: on ? .semibold : .medium) : .chein(.subhead, weight: on ? .semibold : .medium))
                            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: L19EditorMetric.chip)
                            .background(on ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.08), in: Capsule())
                            .overlay(Capsule().strokeBorder(on ? Color.clear : CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5))
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L19PressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .animation(CheinMotion.press, value: on)
                }
            }
            .padding(.vertical, CheinSpace.side / 4)
        }
    }

    /// `.cell` with a `.stepper`: one 8 pt grey capsule holding − | + (44 × 32 each, hairline between).
    private var sizeRow: some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side / 4) {
                L19Text(text: L19Proto.text(L19Copy.sizeWord, lang), style: .body, weight: .semibold)
                L19Text(text: "\(model.look.size) pt", style: .footnote, color: CheinColor.textSecondary)
                    .contentTransition(.numericText())
                    .animation(CheinMotion.press, value: model.look.size)
            }
            HStack(spacing: 0) {
                stepButton("−", label: L19Proto.text(L19Copy.smaller, lang), enabled: model.look.size > 14) { model.stepSize(-1) }
                Rectangle().fill(CheinColor.textTertiary).frame(width: 0.5, height: L19EditorMetric.stepper)
                stepButton("+", label: L19Proto.text(L19Copy.larger, lang), enabled: model.look.size < 22) { model.stepSize(1) }
            }
            .background(CheinColor.secondaryFill, in: RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private func stepButton(_ glyph: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(glyph)
                .font(.chein(.title3))
                .foregroundStyle(enabled ? CheinColor.textPrimary : CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, height: L19EditorMetric.stepper)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L19PressStyle())
        .accessibilityLabel(Text(label))
        .accessibilityHint(Text(enabled ? "" : (lang == .zh ? "字号范围 14–22 pt" : "Size range is 14–22 pt")))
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
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { ctaActions }
            VStack(spacing: 10) { ctaActions }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 18)
        .background {
            LinearGradient(
                stops: [
                    .init(color: dynamicTypeSize.isAccessibilitySize ? CheinColor.settingsGround : .clear, location: 0),
                    .init(color: CheinColor.settingsGround, location: 0.4)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    @ViewBuilder
    private var ctaActions: some View {
        CheinButton(L19Proto.text(L19Copy.tryIt, lang), kind: .secondary) {
            model.go(CheinLink.to("play-session"), state: "normal", params: ["theme": theme.id])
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
            VStack(spacing: CheinSpace.side - 6) {
                L19Text(text: title.text(lang), style: .title3, weight: .bold, align: .center)
                L19Text(text: message.text(lang), style: .subhead, color: CheinColor.textSecondary, align: .center)
                    .padding(.horizontal, CheinSpace.side / 4)
                    .padding(.bottom, CheinSpace.side - 4)
                CheinButton(confirm.text(lang), haptic: .light) { onConfirm() }
                CheinButton(cancel.text(lang), kind: .secondary) { onCancel() }
            }
            .padding(.top, CheinSpace.sectionTop)
            .padding([.horizontal, .bottom], CheinSpace.side + 6)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(.horizontal, CheinSpace.side + 2)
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
    static func englishExcerpt(_ theme: L19Theme) -> String {
        for block in theme.chapters.first?.blocks ?? [] {
            guard case .text(let copy) = block else { continue }
            let words = copy.en.split(whereSeparator: { $0.isWhitespace })
            return words.prefix(35).joined(separator: " ") + (words.count > 35 ? "…" : "")
        }
        return ""
    }

    static let copy: [String: CheinCopy] = [
        "9914601": CheinCopy(
            zh: """
两点差三分，你在永嘉路和陕西南路的路口，被一面墙拦住了。
红砖院墙上并排贴着三张手绘寻猫启事，浆糊还没干透，边角被风掀起来又落下去。身后陕西…
""",
            en: """
At 2:57 PM, at the corner of Yongjia Road and Shaanxi South Road, a wall stops you.
Three hand-drawn lost-cat posters hang side by side on the red brick, the paste still wet, their corners lifting in the wind. Behind you, Shaanxi…
"""
        ),
        "9913301": CheinCopy(
            zh: """
天津解放北路的晨光斜照在厚重的花岗岩柱廊上。从80号一路向东南望去，一栋栋百年老银行像沉默的石匣一字排开。

我站在解放北路80号街对面的开…
""",
            en: """
Morning light slants across the heavy granite colonnades of Jiefang North Road in Tianjin. From No. 80 looking southeast, century-old banks line up like silent stone boxes.

I stand across the street from No. 80 Jiefang North Road…
"""
        ),
        "9913601": CheinCopy(
            zh: """
「嗒」的一声，螺丝刀撬开第三道锈扣，那只退役绿漆信筒的内胆终于松动了。
我伸手进去，指尖先碰见一层微凉泛黄的棉纸——七张没贴邮票、没盖邮戳的…
""",
            en: """
With a click, the screwdriver pries open the third rusted clasp, and the lining of the retired green mailbox finally comes loose.
I reach in, and my fingertips first meet a layer of cool, yellowed tissue: seven letters with no stamps and no postmarks…
"""
        ),
        "9914001": CheinCopy(
            zh: """
爷爷走后的第一个秋天，我陪母亲回老屋收拾旧物。抽屉最底下压着一幅没有署名的长卷：街巷、古井、一座山，右下角却空着一整块。
母亲利落地把画卷起…
""",
            en: """
The first autumn after Grandpa passed away, I went with my mother to clear out the old house. At the bottom of a drawer lay an unsigned scroll: streets, an old well, a mountain, and a whole patch left blank in the lower right corner.
My mother briskly rolled it up…
"""
        ),
        "9914301": CheinCopy(
            zh: """
傍晚六点半，手机在口袋里震了一下。
是「罗准旧物维修室」的客户群：“您送修的怀表已修好，请今晚到武夷路155号外侧取件。”
外公的怀表，我送…
""",
            en: """
At half past six in the evening, my phone buzzes in my pocket.
It's the customer group of Luo Zhun's repair shop: “The pocket watch you sent in is ready. Please collect it tonight outside No. 155 Wuyi Road.”
Grandpa's pocket watch, the one I…
"""
        ),
    ]
}

fileprivate enum L19EditorMetric {
    static let preview: CGFloat = 360
    static let chip: CGFloat = 36
    /// `.chein(.subhead)`: chip labels, drawn in each chip's own face.
    static let chipFont: CGFloat = 15
    static let segThumb: CGFloat = 30
    /// r4 `--r4-thumb` (kit request K-G8-2: a segmented-thumb token).
    static let segThumbFill = Color(red: 0x5A / 255, green: 0x4E / 255, blue: 0x42 / 255)
    static let stepper: CGFloat = 32
}

/// `clip-path: polygon(0 6px, 6px 0, 100% 0, 100% calc(100% - 6px), calc(100% - 6px) 100%, 0 100%)`.
struct L19ChamferShape: Shape {
    var cut: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + cut))
        path.addLine(to: CGPoint(x: rect.minX + cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cut))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The `gameplay-bg-auto::before` textures per look family.
struct L19LookTexture: View {
    let family: String
    let accent: Color

    var body: some View {
        Canvas { context, size in
            switch family {
            case "paper":
                // ruled every 32 pt in accent at 14 %, plus a soft brown vignette from below
                var y: CGFloat = 31
                while y < size.height {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(accent.opacity(0.14)))
                    y += 32
                }
                let rect = CGRect(origin: .zero, size: size)
                context.fill(Path(rect), with: .radialGradient(
                    Gradient(stops: [.init(color: .clear, location: 0.5), .init(color: L19LookColor.rgb(60, 40, 10, 0.18), location: 1)]),
                    center: CGPoint(x: size.width / 2, y: 0), startRadius: 0, endRadius: max(size.width, size.height) * 1.2))
            case "survival":
                // 115° hatching, white 2.5 %, and an accent glow rising from the bottom
                var path = Path()
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + size.height * 0.466, y: 0))
                    x += 4
                }
                context.stroke(path, with: .color(Color.white.opacity(0.025)), lineWidth: 1)
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                    Gradient(colors: [accent.opacity(0.16), .clear]),
                    center: CGPoint(x: size.width / 2, y: size.height), startRadius: 0, endRadius: size.width * 0.84))
            case "cyber":
                // 28 pt accent grid at 10 %, masked in from the top (transparent → opaque at 60 %)
                var grid = Path()
                var gx: CGFloat = 0
                while gx < size.width { grid.addRect(CGRect(x: gx, y: 0, width: 1, height: size.height)); gx += 28 }
                var gy: CGFloat = 0
                while gy < size.height { grid.addRect(CGRect(x: 0, y: gy, width: size.width, height: 1)); gy += 28 }
                context.clipToLayer { layer in
                    layer.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                        Gradient(stops: [.init(color: .clear, location: 0), .init(color: .white, location: 0.6)]),
                        startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                }
                context.fill(grid, with: .color(accent.opacity(0.1)))
            default:
                // stardust: the prototype's fixed field of 1–1.5 pt stars
                let stars: [(CGFloat, CGFloat, CGFloat, Double)] = [
                    (0.12, 0.18, 1, 0.53), (0.72, 0.08, 1, 0.6), (0.40, 0.36, 1.5, 0.47), (0.88, 0.44, 1, 0.4),
                    (0.22, 0.62, 1, 0.53), (0.60, 0.74, 1.5, 0.4), (0.30, 0.88, 1, 0.5), (0.80, 0.86, 1, 0.45),
                ]
                for star in stars {
                    let rect = CGRect(x: size.width * star.0, y: size.height * star.1, width: star.2 * 2, height: star.2 * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(star.3)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.gameplay-pal-xmas::after`: four snow flecks per 200 × 260 tile drifting down one tile every 14 s.
struct L19LookSnow: View {
    let still: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { timeline in
            Canvas { context, size in
                let t = still ? 0 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 14) / 14
                let shift = CGFloat(t) * 260
                let flecks: [(CGFloat, CGFloat, CGFloat, Double)] = [(0.2, 0.1, 2, 1), (0.7, 0.3, 2, 0.8), (0.4, 0.6, 1.5, 0.67), (0.85, 0.8, 2, 0.8)]
                var ty: CGFloat = -260
                while ty < size.height + 260 {
                    var tx: CGFloat = 0
                    while tx < size.width {
                        for f in flecks {
                            let y = ty + f.1 * 260 + shift
                            let rect = CGRect(x: tx + f.0 * 200, y: y, width: f.2 * 2, height: f.2 * 2)
                            context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(f.3)))
                        }
                        tx += 200
                    }
                    ty += 260
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
