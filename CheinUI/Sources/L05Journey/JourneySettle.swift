import SwiftUI
import CheinDesign

struct JourneySettlePage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var stars = 0
    @State private var dimensions = [4, 4, 4]
    @State private var tags: Set<Int> = []
    @State private var spoiler = false
    @State private var review = ""
    @State private var story = false
    @State private var shownScore = 0.0
    @State private var share = false
    @State private var toast: CheinCopy?
    @State private var submitting = false
    @State private var glow = false
    @State private var risen = false

    private let steps = ["normal", "rank", "rate", "share"]
    private let tagCopies: [CheinCopy] = [
        CheinCopy(zh: "谜题有意思", en: "Clever puzzle"),
        CheinCopy(zh: "路线好走", en: "Easy route"),
        CheinCopy(zh: "拍照好看", en: "Photogenic"),
        CheinCopy(zh: "适合朋友", en: "Great for friends"),
        CheinCopy(zh: "有点难", en: "A bit hard"),
        CheinCopy(zh: "剧情感人", en: "Moving story")
    ]
    private let dimensionCopies: [CheinCopy] = [
        CheinCopy(zh: "故事氛围", en: "Story mood"),
        CheinCopy(zh: "互动玩法", en: "Interactive games"),
        CheinCopy(zh: "路线实景", en: "Route view")
    ]

    private var blocked: Bool {
        ["loading", "missing-param", "signed-out", "not-ended", "error"].contains(state)
    }
    private var stepIndex: Int {
        let key = state == "rated" ? "rate" : state
        return steps.firstIndex(of: key) ?? 0
    }

    var body: some View {
        L05Screen(title: CheinCopy(zh: "结算", en: "Checkout")) {
            if blocked {
                blockedBody
            } else {
                ScrollView { live }
                    .safeAreaInset(edge: .bottom, spacing: 0) { cta }
            }
        }
        .overlay {
            if state == "rated" {
                thanks.transition(.opacity.combined(with: .scale(scale: 1.08)))
            }
        }
        .animation(reduce ? nil : CheinMotion.pop, value: state == "rated")
        .overlay {
            if share {
                L05SheetHost(full: false, token: "share", onDismiss: { share = false }) {
                    L05ShareSheet { outcome in
                        share = false
                        toast = outcome
                    }
                }
            }
        }
        .l05Toast($toast)
        .onAppear {
            glow = true
            risen = true
            if state == "rated" { stars = 5 }
            if state == "normal" { playScore() }
        }
        .onChange(of: state) { value in
            if value == "rated" { stars = 5 }
            if value == "normal" { playScore() }
            if value != "rate" { submitting = false }
        }
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            L05Skeleton(rows: 4)
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { l05.back() }
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看结算", en: "Log in to view settlements"), actionTitle: CheinCopy(zh: "登录", en: "Log in")) { l05.open(CheinLink.to("login")) }
        case "not-ended":
            L05Status(symbol: "clock", title: CheinCopy(zh: "这一局还没结束", en: "This game isn't over yet"))
        default:
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "结算暂未加载", en: "Settlement hasn’t loaded yet"), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), busy: true) { state = "normal" }
        }
    }

    @ViewBuilder
    private var live: some View {
        VStack(spacing: CheinSpace.cardGap) {
            dots
            switch state {
            case "rank": rankBody
            case "rate", "rated": rateBody
            case "share": shareBody
            default: summaryBody
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private var dots: some View {
        HStack(spacing: CheinRadius.xs) {
            ForEach(0..<steps.count, id: \.self) { index in
                Capsule()
                    .fill(index <= stepIndex ? CheinColor.primaryFill : CheinColor.textPrimary.opacity(0.2))
                    .frame(width: CheinSpace.titleToContent, height: CheinRadius.xs / 2)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel(Text(lang == .en ? "Step \(stepIndex + 1) of \(steps.count)" : "第 \(stepIndex + 1) 步，共 \(steps.count) 步"))
    }

    private var summaryBody: some View {
        VStack(spacing: CheinSpace.cardGap) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [CheinColor.warning.opacity(0.35), .clear], center: .center, startRadius: 0, endRadius: CheinSpace.rowHeight))
                    .frame(
                        width: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + CheinRadius.xs / 4,
                        height: CheinSpace.rowHeight * 2 + CheinSpace.titleToContent + CheinRadius.xs / 4
                    )
                    .scaleEffect(reduce ? 1 : (glow ? 1.06 : 1))
                    .animation(reduce ? nil : CheinMotion.pop.repeatForever(autoreverses: true), value: glow)
                Image(systemName: "medal")
                    .font(.chein(.largeTitle, weight: .bold))
                    .scaleEffect(CheinSpace.rowHeight / CheinSpace.titleToContent)
                    .foregroundStyle(CheinColor.warning)
            }
            L05Text(copy: CheinCopy(zh: "已通关", en: "Cleared"), style: .body, color: CheinColor.textSecondary)
            L05Text(copy: L05ReportData.theme, style: .title2, weight: .bold, align: .center)
            HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                L05Text(copy: CheinCopy(zh: "本关", en: "This level"), style: .body)
                Text(CheinCopy(zh: "第 3 名", en: "3rd place").text(lang))
                    .font(.chein(.title1, weight: .black))
                    .italic()
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 0) {
                VStack(spacing: CheinRadius.xs) {
                    L05CountUp(value: shownScore)
                    L05Text(copy: CheinCopy(zh: "分数", en: "Score"), style: .caption, color: CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity)
                statDivider
                statBlock("6/6", CheinCopy(zh: "节点", en: "Stop"))
                statDivider
                statBlock(CheinCopy(zh: "海报", en: "Poster").text(lang), CheinCopy(zh: "开局", en: "Round start"))
            }
            .padding(.vertical, CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            L05HitButton { state = "share" } label: { ticket(compact: true) }
            L05HitButton { l05.open(CheinLink.to("market")) } label: {
                HStack(spacing: CheinRadius.s) {
                    Image(systemName: "ticket")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    L05Text(copy: CheinCopy(zh: "城市通行证 · 30 天", en: "City Pass · 30 days"), style: .body, weight: .semibold)
                    Spacer(minLength: CheinRadius.xs)
                    Text("¥ 68")
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.warning)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .opacity(reduce || risen ? 1 : 0)
        .offset(y: reduce || risen ? 0 : CheinSpace.side)
        .animation(reduce ? nil : CheinMotion.push, value: risen)
    }

    private var statDivider: some View {
        Rectangle()
            .fill(CheinColor.textTertiary.opacity(0.45))
            .frame(width: 0.5, height: CheinSpace.titleToContent + CheinRadius.xs)
    }

    private func statBlock(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: CheinRadius.xs) {
            Text(value)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            L05Text(copy: label, style: .caption, color: CheinColor.textTertiary, align: .center)
        }
        .frame(maxWidth: .infinity)
    }

    private var rankBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L05Text(copy: L05ReportData.theme, style: .title3, weight: .bold)
            L05RankBoard()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 9, alignment: .top)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinRadius.s)
    }

    private var rateBody: some View {
        VStack(spacing: CheinSpace.cardGap) {
            L05Text(copy: CheinCopy(zh: "这一局怎么样？", en: "How was this game?"), style: .title2, weight: .bold, align: .center)
                .padding(.top, CheinRadius.s)
            HStack(spacing: CheinRadius.s) {
                ForEach(1...5, id: \.self) { mark in
                    L05HitButton { stars = mark } label: {
                        Image(systemName: mark <= stars ? "star.fill" : "star")
                            .font(.chein(.title1, weight: .bold))
                            .foregroundStyle(mark <= stars ? CheinColor.warning : CheinColor.textPrimary.opacity(0.25))
                            .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                            .scaleEffect(mark <= stars ? 1.1 : 1)
                    }
                    .accessibilityLabel(Text(CheinCopy(zh: "\(mark)星", en: mark == 1 ? "1 star" : "\(mark) stars").text(lang)))
                }
            }
            .animation(reduce ? nil : CheinMotion.pop, value: stars)
            if stars > 0 {
                ForEach(Array(dimensionCopies.enumerated()), id: \.offset) { index, copy in
                    dimensionRow(index, copy)
                }
                WrapTags(tags: tagCopies, selected: $tags)
            }
            L05HitButton { spoiler.toggle() } label: {
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    ZStack {
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .stroke(CheinColor.textTertiary, lineWidth: 1.5)
                        RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous)
                            .fill(spoiler ? CheinColor.primaryFill : Color.clear)
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .opacity(spoiler ? 1 : 0)
                    }
                    .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                    .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                    L05Text(copy: CheinCopy(zh: "含剧透内容（标记 [剧透] 折叠防误看）", en: "Contains spoilers (mark with [Spoiler] to fold and avoid accidents)"), style: .subhead, color: CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                TextField(CheinCopy(zh: "喜欢哪一站？", en: "Which stop did you like?").text(lang), text: $review, axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(3...)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .padding(CheinSpace.side)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .onChange(of: review) { value in
                        if value.count > 200 { review = String(value.prefix(200)) }
                    }
                Text("\(review.count) / 200")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func dimensionRow(_ index: Int, _ copy: CheinCopy) -> some View {
        let scores = HStack(spacing: CheinRadius.xs) {
            ForEach(1...5, id: \.self) { mark in
                L05HitButton { dimensions[index] = mark } label: {
                    Text("\(mark)")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(dimensions[index] == mark ? CheinColor.primaryText : CheinColor.textSecondary)
                        .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                        .background(dimensions[index] == mark ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                }
                .accessibilityLabel(Text(lang == .en ? "\(copy.en) \(mark)" : "\(copy.zh) \(mark)"))
            }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                L05Text(copy: copy, style: .subhead)
                Spacer(minLength: CheinRadius.xs)
                scores
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L05Text(copy: copy, style: .subhead)
                scores
            }
        }
    }

    private var shareBody: some View {
        VStack(spacing: CheinSpace.cardGap) {
            L05FillTabs(
                titles: [CheinCopy(zh: "帖文", en: "Posts"), CheinCopy(zh: "故事", en: "Story")],
                index: Binding(get: { story ? 1 : 0 }, set: { story = $0 == 1 })
            )
            if story {
                storyCard
            } else {
                ticket(compact: false)
            }
            L05LinkButton(title: CheinCopy(zh: "保存纪念海报", en: "Save commemorative poster")) {
                toast = CheinCopy(zh: "纪念海报已保存", en: "Souvenir poster saved")
            }
            L05HitButton { l05.open(CheinLink.to("template-detail")) } label: {
                HStack(spacing: CheinRadius.s) {
                    L05Text(copy: CheinCopy(zh: "推荐下一程", en: "Suggest the next leg"), style: .subhead, color: CheinColor.textSecondary)
                    Spacer(minLength: CheinRadius.xs)
                    L05Text(copy: CheinCopy(zh: "苏州河胶片计划", en: "Suzhou Creek Film Project"), style: .body, weight: .semibold, align: .trailing)
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var storyCard: some View {
        ZStack(alignment: .bottomLeading) {
            L05Tone.color(1)
            L05Text(copy: CheinCopy(zh: "我在外滩夜行拿了第 3 名", en: "I got 3rd place in Bund Night Walk"), style: .title3, weight: .bold)
                .padding(CheinSpace.side)
        }
        .frame(width: CheinSpace.rowHeight * 3 + CheinSpace.side, height: CheinSpace.rowHeight * 6 + CheinRadius.m)
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .frame(maxWidth: .infinity)
    }

    private func ticket(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(L05Tone.color(0))
                .frame(height: compact ? CheinSpace.rowHeight + CheinSpace.sectionTop : CheinSpace.rowHeight * 3 + CheinRadius.l)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if compact {
                    L05Text(copy: CheinCopy(zh: "点击放大 / 保存纪念票根", en: "Tap to enlarge / save the souvenir ticket stub"), style: .caption, color: CheinColor.primaryText)
                } else {
                    L05Text(copy: CheinCopy(zh: "ADMIT ONE · 城瘾", en: "ADMIT ONE · Chein"), style: .caption, color: CheinColor.primaryText.opacity(0.45))
                    L05Text(copy: L05ReportData.theme, style: .title3, weight: .bold, color: CheinColor.primaryText)
                    HStack {
                        L05Text(copy: CheinCopy(zh: "第 3 名", en: "3rd place"), style: .caption, color: CheinColor.primaryText)
                        Spacer(minLength: CheinRadius.xs)
                        L05Text(copy: CheinCopy(zh: "905 分", en: "905 pts"), style: .caption, weight: .semibold, color: CheinColor.primaryText)
                        Spacer(minLength: CheinRadius.xs)
                        Text("12.10")
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.primaryText)
                    }
                    .padding(.top, CheinRadius.xs)
                }
            }
            .padding(compact ? CheinRadius.xs : CheinRadius.s)
        }
        .frame(maxWidth: compact ? CheinSpace.rowHeight * 3 + CheinRadius.s : CheinSpace.rowHeight * 4 + CheinRadius.l)
        .background(CheinColor.primaryFill)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var cta: some View {
        L05CTA {
            switch state {
            case "rank":
                CheinButton(CheinCopy(zh: "评价与分享", en: "Reviews and sharing").text(lang)) { state = "rate" }
                L05LinkButton(title: CheinCopy(zh: "完成", en: "Done")) { l05.back() }
            case "rate", "rated":
                CheinButton(
                    submitting
                        ? CheinCopy(zh: "正在提交", en: "Submitting").text(lang)
                        : CheinCopy(zh: "提交", en: "Submit").text(lang),
                    enabled: !submitting
                ) { submit() }
                L05LinkButton(title: CheinCopy(zh: "跳过", en: "Skip")) { state = "share" }
            case "share":
                HStack(spacing: CheinSpace.cardGap) {
                    CheinButton(CheinCopy(zh: "分享", en: "Share").text(lang)) { share = true }
                    CheinButton(CheinCopy(zh: "完成", en: "Done").text(lang), kind: .secondary) { l05.back() }
                }
            default:
                CheinButton(CheinCopy(zh: "5 秒评价与分享", en: "5s Reviews and sharing").text(lang)) { state = "rate" }
                HStack(spacing: CheinSpace.sectionTop) {
                    L05LinkButton(title: CheinCopy(zh: "看排行榜", en: "View leaderboard")) { state = "rank" }
                    L05LinkButton(title: CheinCopy(zh: "完成", en: "Done")) { l05.back() }
                }
            }
        }
    }

    private var thanks: some View {
        ZStack {
            CheinColor.primaryText.opacity(0.6).ignoresSafeArea()
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "star.fill")
                    .font(.chein(.largeTitle, weight: .bold))
                    .scaleEffect(CheinSpace.rowHeight / CheinSpace.titleToContent)
                    .foregroundStyle(CheinColor.warning)
                    .frame(height: CheinSpace.rowHeight + CheinRadius.l)
                L05Text(copy: CheinCopy(zh: "谢谢", en: "Thank you"), style: .title2, weight: .bold)
                CheinButton(CheinCopy(zh: "去分享", en: "Share").text(lang)) { state = "share" }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: CheinSpace.rowHeight * 4 + CheinSpace.sectionTop)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(CheinSpace.side)
        }
    }

    private func playScore() {
        shownScore = 0
        withAnimation(reduce ? nil : CheinMotion.push) { shownScore = 905 }
    }

    private func submit() {
        guard stars > 0 else {
            toast = CheinCopy(zh: "先点一下星星", en: "Tap the star first")
            return
        }
        guard !submitting else { return }
        submitting = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            submitting = false
            guard state == "rate" else { return }
            state = "rated"
        }
    }
}

struct L05CountUp: View, Animatable {
    var value: Double
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text("\(Int(value.rounded()))")
            .font(.chein(.title2, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .monospacedDigit()
    }
}

struct WrapTags: View {
    let tags: [CheinCopy]
    @Binding var selected: Set<Int>
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CenterFlow(spacing: CheinRadius.xs) {
            ForEach(Array(tags.enumerated()), id: \.offset) { index, copy in
                CheinChip(copy.text(lang), isOn: selected.contains(index)) {
                    if selected.contains(index) { selected.remove(index) } else { selected.insert(index) }
                }
            }
        }
    }
}

struct CenterFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let rows = rows(subviews, maxWidth: width)
        var height: CGFloat = 0
        for row in rows { height += row.map(\.height).max() ?? 0 }
        height += spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, maxWidth: bounds.width) {
            let rowWidth = row.reduce(CGFloat.zero) { $0 + $1.width } + spacing * CGFloat(max(row.count - 1, 0))
            var x = bounds.midX - rowWidth / 2
            let rowHeight = row.map(\.height).max() ?? 0
            for item in row {
                item.view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: item.width, height: item.height))
                x += item.width + spacing
            }
            y += rowHeight + spacing
        }
    }

    private func rows(_ subviews: Subviews, maxWidth: CGFloat) -> [[(view: LayoutSubview, width: CGFloat, height: CGFloat)]] {
        var rows: [[(view: LayoutSubview, width: CGFloat, height: CGFloat)]] = [[]]
        var used: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let width = min(size.width, maxWidth)
            if used + width > maxWidth, !rows[rows.count - 1].isEmpty {
                rows.append([])
                used = 0
            }
            rows[rows.count - 1].append((view, width, size.height))
            used += width + spacing
        }
        return rows
    }
}
