import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// 迷雾 Mist v2 screens and overlays (prototype `mist.js` `walkHTML`, `homeHTML`, `drawPrompt`, `slam`, `revealHTML`,
// `riddleSheet`, `atlasSheet`, `rulesSheet`). Copy is the prototype's, through the String Catalog (zh-Hans and en).

// MARK: - Stat card (pcard)

/// The walking stat card: the live current-street bar with the riddle button, then 全城的街 % / 口袋 / 圈住的街块.
struct MistStatCard: View {
    @ObservedObject var mist: MistSessionModel
    @QuestifyReduceMotion private var reduceMotion
    @State private var bumpScale: CGFloat = 1
    @State private var bumpGold = false
    @State private var comboShown: Int?

    var body: some View {
        let engine = mist.engine
        let riddles = engine?.riddles ?? []
        let solved = riddles.filter(\.done).count
        VStack(spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x3) {
                streetRow(engine, riddles: riddles)
                if !riddles.isEmpty {
                    Button { mist.riddlesShown = true } label: {
                        HStack(spacing: CYDS.Space.x1) {
                            Image(systemName: "questionmark.circle").accessibilityHidden(true)
                            Text(verbatim: "\(solved)/\(riddles.count)").cyText(.label, monospacedDigit: true)
                        }
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                        .background(CYDS.Tone.raised, in: Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("mist.riddle.button"))
                    .accessibilityValue(Text(verbatim: "\(solved)/\(riddles.count)"))
                    .accessibilityIdentifier("roam.mist.riddles")
                }
            }
            Divider()
            HStack(spacing: 0) {
                cell(value: engine?.cityPercent.map { String(format: "%.1f%%", $0) } ?? "—", label: "mist.stat.city",
                     number: engine?.cityPercent ?? 0)
                    .accessibilityIdentifier("roam.mist.city")
                Divider().frame(height: 28)
                Button { mist.openPocket() } label: { pocketCell(engine?.pocket.count ?? 0) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("mist.stat.pocket.a11y \(engine?.pocket.count ?? 0)"))
                    .accessibilityIdentifier("roam.mist.pocket")
                Divider().frame(height: 28)
                cell(value: String(engine?.loopCount ?? 0), label: "mist.stat.loops", number: Double(engine?.loopCount ?? 0))
                    .accessibilityIdentifier("roam.mist.loops")
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .background(CYDS.Tone.card.opacity(0.88), in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
        .onChange(of: mist.pocketBump) { _, _ in bump() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.mist.statCard")
    }

    @ViewBuilder private func streetRow(_ engine: MistEngine?, riddles: [MistRiddle]) -> some View {
        if let engine, let name = engine.currentStreet, let pct = engine.streetPercent(name) {
            let done = engine.streetIsDone(name)
            HStack(spacing: CYDS.Space.x2) {
                Text(verbatim: name).cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                Capsule().fill(CYDS.Tone.raised)
                    .frame(height: 6)
                    .overlay(alignment: .leading) {
                        Capsule().fill(done ? CYMist.sign.swiftUIColor : CYDS.Tone.text)
                            .scaleEffect(x: max(0.001, CGFloat(pct) / 100), y: 1, anchor: .leading)
                            .cyMotion(.smooth, value: pct)
                    }
                    .accessibilityHidden(true)
                (done ? Text("mist.street.done") : Text(verbatim: "\(pct)%"))
                    .cyText(.label, monospacedDigit: true)
                    .foregroundStyle(done ? CYMist.sign.swiftUIColor : CYDS.Tone.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("roam.mist.street")
        } else {
            let left = riddles.filter { !$0.done }.count
            Group {
                if engine?.hasStreetData == false { Text("mist.street.noData") }
                else if riddles.isEmpty { Text(verbatim: " ") }
                else if left > 0 { Text("mist.street.riddlesLeft \(left)") }
                else { Text("mist.street.riddlesAll") }
            }
            .cyText(.bodyMedium)
            .foregroundStyle(CYDS.Tone.text2)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func cell(value: String, label: LocalizedStringKey, number: Double) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: value)
                .cyText(.numericTitle, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .contentTransition(.numericText(value: number))
                .cyMotion(.smooth, value: value)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(label).cyText(.caption).foregroundStyle(CYDS.Tone.text2).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: value))
    }

    private func pocketCell(_ count: Int) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                Text(verbatim: String(count))
                    .cyText(.numericTitle, monospacedDigit: true)
                    .foregroundStyle(bumpGold ? CYMist.gold.swiftUIColor : CYDS.Tone.text)
                    .scaleEffect(bumpScale)
                    .background {
                        GeometryReader { g in
                            Color.clear
                                .onAppear { mist.pocketTarget = CGPoint(x: g.frame(in: .global).midX, y: g.frame(in: .global).midY) }
                                .onChange(of: g.frame(in: .global)) { _, frame in mist.pocketTarget = CGPoint(x: frame.midX, y: frame.midY) }
                        }
                    }
                if let comboShown {
                    Text(verbatim: "×\(comboShown)")
                        .cyText(.label, monospacedDigit: true)
                        .foregroundStyle(CYMist.gold.swiftUIColor)
                        .transition(.cyMistStamp(reduceMotion: reduceMotion))
                }
            }
            Text("mist.stat.pocket").cyText(.caption).foregroundStyle(CYDS.Tone.text2).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
        .contentShape(Rectangle())
    }

    /// The counter bumps when a find lands: up to 1.4 and gold, then a spring back (`celebrate`, small thing).
    private func bump() {
        let combo = mist.combo
        if reduceMotion {
            comboShown = combo
            return
        }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { bumpScale = 1.4; bumpGold = true }
        DispatchQueue.main.async {
            CYMotion.animate(.celebrate, reduceMotion: reduceMotion) { bumpScale = 1; bumpGold = false; comboShown = combo }
        }
    }
}

// MARK: - Passport home (homeHTML)

/// Before the walk: the city share counting up, the top three districts with their tiers, today's letter, then
/// 图鉴 / 出发 / 足迹. One primary action (出发).
struct MistPassportCard: View {
    @ObservedObject var mist: MistSessionModel
    let canGo: Bool
    let onGo: () -> Void
    @QuestifyReduceMotion private var reduceMotion
    @State private var counted = false

    var body: some View {
        let engine = mist.engine
        let pct = engine?.cityPercent
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("mist.home.title").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x1) {
                    Text(verbatim: pct.map { String(format: "%.1f", counted ? $0 : 0) } ?? "—")
                        .cyText(.data2XL, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text)
                        .contentTransition(.numericText(value: counted ? (pct ?? 0) : 0))
                    if pct != nil { Text(verbatim: "%").cyText(.cardTitle).foregroundStyle(CYDS.Tone.text2) }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("mist.stat.city"))
                .accessibilityValue(Text(verbatim: pct.map { String(format: "%.1f%%", $0) } ?? "—"))
                Text("mist.home.line \(engine?.world?.city ?? "—") \(engine?.completedStreets.count ?? 0) \(engine?.loopCount ?? 0)")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
            }
            if let engine, !engine.topDistricts.isEmpty {
                VStack(spacing: CYDS.Space.x2) {
                    ForEach(engine.topDistricts, id: \.index) { row in
                        districtRow(name: engine.world?.districtNames[row.index] ?? "", percent: row.percent)
                    }
                }
            }
            if let engine, !engine.riddles.isEmpty { letter(engine.riddles) }
            HStack(spacing: CYDS.Space.x3) {
                Button { mist.atlasShown = true } label: {
                    Label { Text("mist.home.atlas \(engine?.ledger.kept.count ?? 0)") } icon: { Image(systemName: "book") }
                        .cyText(.label)
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                }
                .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                .accessibilityIdentifier("roam.mist.atlas")
                Button(action: onGo) {
                    Text("mist.home.go").frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                }
                .buttonStyle(.cy(.primary, .l, fullWidth: false))
                .disabled(!canGo)
                .accessibilityIdentifier("roam.mist.go")
                Button { mist.atlasShown = true } label: {
                    Label { Text("mist.home.walks \(engine?.ledger.walks ?? 0)") } icon: { Image(systemName: "figure.walk") }
                        .cyText(.label)
                        .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch)
                }
                .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                .accessibilityIdentifier("roam.mist.walks")
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card.opacity(0.92), in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
        .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.sheet, style: .continuous))
        .task {
            guard !counted else { return }
            if reduceMotion { counted = true } else { withAnimation(CYMotion.revealOver(CYMist.Time.homeCount)) { counted = true } }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("roam.mist.passport")
    }

    private func districtRow(name: String, percent: Double) -> some View {
        let tier = MistEngine.tier(of: percent)
        return HStack(spacing: CYDS.Space.x3) {
            Text(verbatim: name).cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text).lineLimit(1)
                .frame(minWidth: 64, alignment: .leading)
            Capsule().fill(CYDS.Tone.raised).frame(height: 6)
                .overlay(alignment: .leading) {
                    // Full at 60 %: a district is complete when lit.
                    Capsule().fill(CYDS.Tone.text)
                        .scaleEffect(x: max(0.001, min(1, (counted ? percent : 0) / 60)), y: 1, anchor: .leading)
                }
                .accessibilityHidden(true)
            Text(mist.text(MistSessionModel.tierKey(tier))).cyText(.label).foregroundStyle(CYDS.Tone.text2)
        }
        .accessibilityElement(children: .combine)
    }

    private func letter(_ riddles: [MistRiddle]) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x3) {
                Image("mist_cat").resizable().frame(width: 32, height: 32).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("mist.letter.title").cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text)
                    Text("mist.letter.sub").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }
            }
            ForEach(riddles, id: \.index) { r in
                MistRiddleLine(mist: mist, riddle: r)
            }
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.raised.opacity(0.6), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { mist.riddlesShown = true }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("roam.mist.letter")
    }
}

/// One line of the letter: the tag (一 / 二 / 三, a tick when solved) and the riddle.
struct MistRiddleLine: View {
    @ObservedObject var mist: MistSessionModel
    let riddle: MistRiddle

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            Group {
                if riddle.done { Image(systemName: "checkmark").accessibilityLabel(Text("mist.slam.riddle")) } else { Text(MistRiddleLine.tagKey(riddle.index)) }
            }
            .cyText(.label)
            .foregroundStyle(riddle.done ? CYDS.Tone.success : CYDS.Tone.text2)
            .frame(width: 20)
            Text(verbatim: mist.riddleText(riddle))
                .cyText(.bodyCompact)
                .foregroundStyle(riddle.done ? CYDS.Tone.text2 : CYDS.Tone.text)
                .strikethrough(riddle.done)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    static func tagKey(_ index: Int) -> LocalizedStringKey {
        switch index {
        case 1: return "mist.riddle.tag.1"
        case 2: return "mist.riddle.tag.2"
        default: return "mist.riddle.tag.3"
        }
    }
}

// MARK: - Prompt (drawPrompt)

struct MistPromptView: View {
    let prompt: MistPrompt

    var body: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Group {
                switch prompt.icon {
                case .cat: Image("mist_cat").resizable().scaledToFit()
                case let .sticker(glyph, color): CYMistSticker(glyph: glyph, color: color, size: 30)
                }
            }
            .frame(width: 32, height: 32)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: prompt.title).cyText(.bodyMedium).foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub = prompt.sub {
                    Text(verbatim: sub).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let coach = prompt.coach {
                Text(verbatim: coach).cyText(.caption, monospacedDigit: true).foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.vertical, CYDS.Space.x3)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .padding(.horizontal, CYDS.Space.pageX)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roam.mist.prompt")
    }
}

// MARK: - Stamp (slam)

struct MistStampView: View {
    let moment: MistStampMoment

    var body: some View {
        VStack(spacing: CYDS.Space.x3) {
            CYMistSticker(glyph: moment.glyph, color: moment.color, size: 132)
            Text(verbatim: moment.title).cyText(.sheetTitle).foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
            if let sub = moment.sub {
                Text(verbatim: sub).cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CYDS.Space.x6)
        .frame(maxWidth: 320)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.floatingSheet, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roam.mist.stamp")
    }
}

// MARK: - Pocket reveal (revealHTML)

/// Finds one at a time: the front shows the sticker and what it is; a tap turns it over to its name and line.
struct MistRevealView: View {
    @ObservedObject var mist: MistSessionModel
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        if let reveal = mist.reveal, let engine = mist.engine, reveal.index < engine.pocket.count {
            let find = engine.pocket[reveal.index]
            let count = engine.pocket.count
            ZStack {
                CYDS.Tone.scrim.ignoresSafeArea()
                    .onTapGesture { mist.reveal = nil }
                    .accessibilityLabel(Text("action.close"))
                    .accessibilityAddTraits(.isButton)
                VStack(spacing: CYDS.Space.x4) {
                    Button {
                        CYHaptics.selection.play()
                        CYMotion.animate(.morph, reduceMotion: reduceMotion) { mist.flipReveal() }
                    } label: {
                        ZStack {
                            front(find, index: reveal.index, count: count)
                                .opacity(reveal.flipped ? 0 : 1)
                            back(find)
                                .opacity(reveal.flipped ? 1 : 0)
                                .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                        }
                        .rotation3DEffect(.degrees(reduceMotion ? 0 : (reveal.flipped ? 180 : 0)), axis: (x: 0, y: 1, z: 0))
                        .frame(width: 290, height: 360)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.floatingSheet, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("mist.reveal.flip"))
                    .accessibilityIdentifier("roam.mist.reveal.card")
                    Button {
                        CYMotion.animate(.snappy, reduceMotion: reduceMotion) { mist.nextReveal() }
                    } label: {
                        Text(reveal.index + 1 < count ? "mist.reveal.next" : "mist.reveal.done")
                            .frame(maxWidth: 290, minHeight: CYDS.Size.touch)
                    }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.mist.reveal.next")
                }
            }
            .transition(.cyModal(reduceMotion: reduceMotion))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("roam.mist.reveal")
        }
    }

    private func front(_ f: MistFind, index: Int, count: Int) -> some View {
        VStack(spacing: CYDS.Space.x3) {
            Text(verbatim: "\(index + 1) / \(count)").cyText(.caption, monospacedDigit: true).foregroundStyle(CYDS.Tone.text2)
            Spacer(minLength: 0)
            CYMistSticker(glyph: f.glyphAsset, color: CYMist.color(of: f), size: 150)
            Text(verbatim: mist.label(of: f)).cyText(.sheetTitle).foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: 0)
            Text("mist.reveal.flip").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        }
        .padding(CYDS.Space.x4)
    }

    private func back(_ f: MistFind) -> some View {
        VStack(spacing: CYDS.Space.x3) {
            CYMistSticker(glyph: f.glyphAsset, color: CYMist.color(of: f), size: 64)
            Text(verbatim: mist.name(of: f)).cyText(.sheetTitle).foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
            Text(verbatim: mist.line(of: f)).cyText(.body).foregroundStyle(CYDS.Tone.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let home = mist.home(of: f) {
                Text("mist.reveal.kept \(home)").cyText(.caption).foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(CYDS.Space.x5)
    }
}

// MARK: - Sheets

/// 今天的信: three riddles, any order, one hint each.
struct MistRiddleSheet: View {
    @ObservedObject var mist: MistSessionModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("mist.riddles.lede").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Section {
                    ForEach(mist.engine?.riddles ?? [], id: \.index) { r in row(r) }
                }
            }
            .navigationTitle(Text("mist.letter.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("action.done") { dismiss() } }
            }
        }
        .cySheet(detents: [.medium, .large])
        .accessibilityIdentifier("roam.mist.riddleSheet")
    }

    private func row(_ r: MistRiddle) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            MistRiddleLine(mist: mist, riddle: r)
            if r.done {
                Text("mist.riddles.solved \(r.kind == .dead ? mist.text("mist.riddles.deadAnswer") : (r.answer ?? ""))")
                    .cyText(.caption).foregroundStyle(CYDS.Tone.success)
            } else if r.hinted {
                Label { Text(verbatim: mist.riddleHint(r)) } icon: { Image(systemName: "lightbulb") }
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Button("mist.riddles.hint") { mist.hint(r.index) }
                    .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                    .accessibilityIdentifier("roam.mist.hint.\(r.index)")
            }
        }
        .padding(.vertical, CYDS.Space.x1)
    }
}

/// 图鉴: streets done, loops, finds kept; then street signs, stamps and each kind of find.
struct MistAtlasSheet: View {
    @ObservedObject var mist: MistSessionModel
    @Environment(\.dismiss) private var dismiss
    private let columns = [GridItem(.adaptive(minimum: 72), spacing: CYDS.Space.x3, alignment: .top)]

    var body: some View {
        let engine = mist.engine
        let kept = engine?.ledger.kept ?? []
        let signs = kept.filter { $0.find.type == .sign }
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 0) {
                        top(engine?.completedStreets.count ?? 0, "mist.atlas.streets")
                        top(engine?.loopCount ?? 0, "mist.atlas.loops")
                        top(kept.count, "mist.atlas.finds")
                    }
                }
                Section {
                    if signs.isEmpty {
                        Text("mist.atlas.signs.empty").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    } else {
                        ForEach(signs, id: \.find.keepKey) { k in
                            Label { Text(verbatim: k.find.street ?? "") } icon: { CYMistSticker(glyph: "mist_glyph_sign", color: CYMist.sign, size: 28) }
                        }
                    }
                } header: {
                    Text("mist.atlas.signs \(signs.count) \(engine?.world?.streets.count ?? 0)")
                }
                Section {
                    let stamps = engine?.ledger.stamps ?? []
                    let places = kept.filter { $0.find.type == .place }
                    if stamps.isEmpty && places.isEmpty {
                        Text("mist.atlas.stamps.empty").cyText(.bodyCompact).foregroundStyle(CYDS.Tone.text2)
                    }
                    ForEach(Array(stamps.enumerated()), id: \.offset) { _, s in
                        Text(verbatim: stampName(s, engine: engine)).cyText(.body)
                    }
                    ForEach(places, id: \.find.keepKey) { k in
                        Text(verbatim: k.find.placeName ?? "").cyText(.body)
                    }
                } header: {
                    Text("mist.atlas.stamps")
                }
                ForEach(MistObjectKind.allCases, id: \.self) { kind in
                    let mine = kept.filter { $0.find.kind == kind }
                    let total = engine?.objects.filter { $0.kind == kind }.count ?? 0
                    Section {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: CYDS.Space.x3) {
                            ForEach(mine, id: \.find.keepKey) { k in
                                VStack(spacing: CYDS.Space.x1) {
                                    CYMistSticker(glyph: k.find.glyphAsset, color: CYMist.color(of: k.find), size: 54)
                                    Text(verbatim: mist.name(of: k.find)).cyText(.micro).foregroundStyle(CYDS.Tone.text)
                                        .multilineTextAlignment(.center).lineLimit(2)
                                }
                                .accessibilityElement(children: .combine)
                            }
                            ForEach(0..<min(4, max(0, total - mine.count)), id: \.self) { _ in
                                VStack(spacing: CYDS.Space.x1) {
                                    Circle().strokeBorder(CYDS.Tone.hairline, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                                        .frame(width: 54, height: 54)
                                    Text("mist.atlas.notFound").cyText(.micro).foregroundStyle(CYDS.Tone.text3)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .padding(.vertical, CYDS.Space.x2)
                    } header: {
                        Text(verbatim: "\(mist.kindName(kind)) \(mine.count)/\(total)")
                    }
                }
            }
            .navigationTitle(Text("mist.atlas.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("action.done") { dismiss() } }
            }
        }
        .cySheet(detents: [.large])
        .accessibilityIdentifier("roam.mist.atlasSheet")
    }

    private func top(_ value: Int, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: String(value)).cyText(.numericTitle, monospacedDigit: true).foregroundStyle(CYDS.Tone.text)
            Text(label).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func stampName(_ s: MistStamp, engine: MistEngine?) -> String {
        switch s.kind {
        case .riddle:
            return mist.text("mist.atlas.stamp.riddle \(mist.text(MistAtlasSheet.tagValue(s.index)))")
        case .district:
            let name = s.name ?? engine?.world.flatMap { s.index < $0.districtNames.count ? $0.districtNames[s.index] : nil } ?? ""
            return mist.text("mist.tier.title \(name) \(mist.text(MistSessionModel.tierKey(s.tier ?? 0)))")
        }
    }
    static func tagValue(_ index: Int) -> String.LocalizationValue {
        switch index {
        case 1: return "mist.riddle.tag.1"
        case 2: return "mist.riddle.tag.2"
        default: return "mist.riddle.tag.3"
        }
    }
}

/// 玩法 (`rulesSheet`).
struct MistRulesView: View {
    var body: some View {
        List {
            Section {
                Text("mist.rules.lede").cyText(.body).foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Section {
                rule("figure.walk", "mist.rules.street.title", "mist.rules.street.body")
                rule("arrow.triangle.capsulepath", "mist.rules.loop.title", "mist.rules.loop.body")
                rule("bag", "mist.rules.pick.title", "mist.rules.pick.body")
                rule("questionmark.circle", "mist.rules.riddle.title", "mist.rules.riddle.body")
            } footer: {
                Text("mist.rules.foot \(Int(MistRules.tierPercents[MistRules.litTier]))")
            }
        }
        .navigationTitle(Text("mist.rules.title"))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("roam.mist.rules")
    }

    private func rule(_ symbol: String, _ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
        Label {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(title).cyText(.bodyMedium)
                Text(body).cyText(.caption).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: symbol)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Overlays on the live screen

/// The prompt (top), the stamp (centre), the pocket reveal and the two Mist sheets, plus the once-a-second tick.
struct MistOverlays: ViewModifier {
    @ObservedObject var mist: MistSessionModel
    let enabled: Bool
    let walking: Bool
    /// A sheet or card is up: the pocket does not open itself.
    let blocked: Bool
    @QuestifyReduceMotion private var reduceMotion

    /// One structure whether or not Mist is on. `enabled` flips when the finish report appears; an `if/else` here gave
    /// `content` (the whole live session) a new identity at that moment, so its `onDisappear` paused the finished owner
    /// and retired the finished route and place memory. Only the Mist layers are gated now.
    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if enabled, let prompt = mist.prompt, mist.reveal == nil {
                    MistPromptView(prompt: prompt)
                        .id(prompt.id)
                        .padding(.top, CYDS.Space.x2)
                        .transition(.cyEnter(reduceMotion: reduceMotion))
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if enabled, let stamp = mist.stamp {
                    MistStampView(moment: stamp)
                        .id(stamp.id)
                        .transition(.cyMistStamp(reduceMotion: reduceMotion))
                        .onTapGesture { mist.dismissStamp() }
                        .task(id: stamp.id) {
                            try? await Task.sleep(for: .seconds(CYMist.Time.stamp))
                            guard !Task.isCancelled else { return }
                            mist.dismissStamp()
                        }
                }
            }
            .overlay { if enabled { MistRevealView(mist: mist) } }
            .sheet(isPresented: enabled ? $mist.riddlesShown : Binding<Bool>.constant(false)) { MistRiddleSheet(mist: mist) }
            .sheet(isPresented: enabled ? $mist.atlasShown : Binding<Bool>.constant(false)) { MistAtlasSheet(mist: mist) }
            .task(id: enabled && walking) {
                guard enabled && walking else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled else { return }
                    mist.tick(blocked: blocked || mist.riddlesShown || mist.atlasShown)
                }
            }
    }
}
