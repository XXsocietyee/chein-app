import SwiftUI

/// r17 #18 deduction kits, native. Same server contract as the mini program (`DeductionKits.java`):
/// the server judges and keeps the answers; these views read `playKit.<kind>` and send one action at a time.
/// Returns once the write settled or was not sent, so a failed one frees the buttons again.
typealias DeductionKitWrite = @MainActor (_ action: String, _ payload: [String: PlayWireValue]) async -> Void

@MainActor struct DeductionKitView: View {
    let kind: DeductionKitKind
    let segment: PlayWireValue
    let enabled: Bool
    let submit: DeductionKitWrite
    let close: () -> Void

    var body: some View {
        switch kind {
        case .casebook: DeductionCasebookView(book: DeductionCasebook(segment: segment), enabled: enabled, submit: submit, close: close)
        case .testimony: DeductionTestimonyView(testimony: DeductionTestimony(segment: segment), enabled: enabled, submit: submit, close: close)
        case .streetSeq: DeductionStreetView(street: DeductionStreet(segment: segment), enabled: enabled, submit: submit, close: close)
        }
    }
}

/// Verdict line, cooldown and the continue button, shared by the three kits.
private struct DeductionVerdictFooter: View {
    let verdict: DeductionVerdict
    let kind: DeductionKitKind
    let okText: LocalizedStringKey
    let prefix: LocalizedStringKey?
    let cooldownLeft: Int
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            if verdict.attempts > 0 {
                if verdict.lastCorrect || verdict.passed {
                    Label(okText, systemImage: "checkmark.seal.fill").foregroundStyle(CYColor.successText)
                } else {
                    Label {
                        HStack(spacing: 0) {
                            if let prefix { Text(prefix) }
                            if let feedback = verdict.lastFeedback { Text(verbatim: feedback) } else { Text(verdict.finished ? "deduce.ended" : "deduce.retry") }
                        }
                    } icon: { Image(systemName: "xmark.circle.fill") }
                    .foregroundStyle(CYColor.dangerText)
                }
            }
            if cooldownLeft > 0 && !verdict.passed { Text("deduce.cooldown \(cooldownLeft)").cyText(.meta) }
            if verdict.done(kind) { CYPillButton("deduce.continue", action: close).accessibilityIdentifier("deduce.continue") }
        }
        .accessibilityElement(children: .contain)
    }
}

/// One haptic per judged submission: success when it was right, error when it was not.
private struct DeductionVerdictHaptics: ViewModifier {
    let verdict: DeductionVerdict
    private var right: Bool { verdict.lastCorrect || verdict.passed }
    func body(content: Content) -> some View {
        content
            .cyHaptic(.success, trigger: right ? verdict.attempts : 0, where: CYHapticTransition.increased)
            .cyHaptic(.error, trigger: right ? 0 : verdict.attempts, where: CYHapticTransition.increased)
    }
}

/// Server cooldown (0–15 s) shown as a local countdown after a wrong answer. It never decides anything.
private struct DeductionCooldown {
    var left = 0
    mutating func start(_ seconds: Int) { left = seconds }
}

private struct DeductionCardChip: View {
    let card: DeductionCard
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(verbatim: card.owned ? (card.label ?? "") : "?")
                .padding(.horizontal, CYSpacing.md).padding(.vertical, CYSpacing.xs)
                .background(Capsule().fill(selected ? Self.tint(card.kind) : Color.clear))
                .overlay(Capsule().strokeBorder(Self.tint(card.kind), style: StrokeStyle(lineWidth: 1, dash: card.owned ? [] : [4])))
                .foregroundStyle(selected ? CYColor.textInverse : Self.tint(card.kind))
                .opacity(card.owned ? 1 : 0.6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(card.owned ? Text(verbatim: card.label ?? "") : Text("deduce.unowned"))
    }
    static func tint(_ kind: String?) -> Color {
        switch kind {
        case "person": return CYColor.infoText
        case "object": return CYColor.warningText
        case "place": return CYColor.successText
        case "time": return CYColor.medalBronze
        case "motive": return CYColor.dangerText
        default: return CYColor.textSecondary
        }
    }
}

// MARK: - Casebook

@MainActor struct DeductionCasebookView: View {
    let book: DeductionCasebook
    let enabled: Bool
    let submit: DeductionKitWrite
    let close: () -> Void
    @State private var tab = 0
    @State private var selected: String?
    @State private var fills: [String: [String: String]] = [:]
    @State private var note: String?
    @State private var noteKey: LocalizedStringKey?
    @State private var busy = false
    @State private var cooldown = DeductionCooldown()
    @State private var placed = 0

    private var current: DeductionCasebook.Panel? { book.panels.indices.contains(tab) ? book.panels[tab] : book.panels.first }
    private var canSubmit: Bool {
        guard enabled, !busy, cooldown.left == 0, !book.verdict.finished, let p = current, !p.locked else { return false }
        return book.complete(p, fill: fills[p.id] ?? [:])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if !book.title.isEmpty { Text(verbatim: book.title).cyText(.cardTitle) }
            if book.panels.count > 1 {
                Picker("playkit.kind.casebook", selection: $tab) {
                    ForEach(book.panels.indices, id: \.self) { i in Text("deduce.casebook.sentence \(i + 1)").tag(i) }
                }.cyAdaptiveSegmented()
            }
            if let panel = current { sentence(panel) }
            DeductionVerdictFooter(verdict: book.verdict, kind: .casebook, okText: book.verdict.passed ? "deduce.casebook.done" : "deduce.casebook.panelDone",
                                   prefix: nil, cooldownLeft: cooldown.left, close: close)
            if !book.verdict.finished {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: CYSpacing.sm)], alignment: .leading, spacing: CYSpacing.sm) {
                    ForEach(book.chips) { chip in
                        DeductionCardChip(card: chip, selected: selected == chip.id) {
                            if chip.owned { selected = selected == chip.id ? nil : chip.id; note = nil; noteKey = nil }
                            else { selected = nil; note = chip.rumor; noteKey = chip.rumor == nil ? "deduce.unowned" : nil }
                        }
                    }
                }
                if let note { Text(verbatim: note).cyText(.meta) } else if let noteKey { Text(noteKey).cyText(.meta) }
                CYPillButton("deduce.casebook.submit") { send() }
                    .disabled(!canSubmit)
                    .accessibilityIdentifier("deduce.casebook.submit")
            }
        }
        .sensoryFeedback(.selection, trigger: placed)
        .modifier(DeductionVerdictHaptics(verdict: book.verdict))
        .onChange(of: book) { old, new in
            if new.verdict.attempts != old.verdict.attempts, !new.verdict.lastCorrect, !new.verdict.finished { cooldown.start(new.verdict.cooldownSeconds) }
            if let p = current, p.locked, let open = new.panels.firstIndex(where: { !$0.locked }) { tab = open }
        }
        .task(id: cooldown.left) {
            guard cooldown.left > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            cooldown.left -= 1
        }
    }

    private func sentence(_ panel: DeductionCasebook.Panel) -> some View {
        let fill = panel.locked ? panel.fill : (fills[panel.id] ?? [:])
        let pieces = panel.pieces.enumerated().map { (i, piece) -> FlowText.Piece in
            switch piece {
            case .text(let t): return FlowText.Piece(id: "t\(i)", text: t, blank: nil)
            case .blank(let b): return FlowText.Piece(id: "b\(b)", text: book.chips.first { $0.id == fill[b] }?.label ?? "＿＿", blank: b)
            }
        }
        return FlowText(pieces: pieces, locked: panel.locked) { blank in place(blank, panel: panel) }
        .padding(CYSpacing.md)
        .background(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous).fill(CYColor.bgSurfaceSubtle))
        .foregroundStyle(panel.locked ? CYColor.medalGold : CYColor.textPrimary)
    }

    private func place(_ blank: String, panel: DeductionCasebook.Panel) {
        guard !panel.locked, !busy else { return }
        var fill = fills[panel.id] ?? [:]
        if let chip = selected {
            guard book.canPlace(chip, in: blank, panel: panel) else { noteKey = "deduce.casebook.wrongKind"; note = nil; return }
            fill = fill.filter { $0.value != chip }
            fill[blank] = chip
            placed += 1
        } else { fill[blank] = nil }
        fills[panel.id] = fill
        selected = nil
    }

    private func send() {
        guard canSubmit, let p = current else { return }
        let payload = book.payload(current: p, fills: fills)
        busy = true
        Task { await submit(DeductionKitKind.casebook.submitAction, payload); busy = false }
    }
}

/// A sentence with tappable blanks, wrapped like text.
private struct FlowText: View {
    struct Piece: Identifiable { let id: String; let text: String; let blank: String? }
    let pieces: [Piece]
    let locked: Bool
    let tap: (String) -> Void
    var body: some View {
        WrapLayout(spacing: 2) {
            ForEach(pieces) { piece in
                if let blank = piece.blank {
                    Button { tap(blank) } label: {
                        Text(verbatim: piece.text).underline(true, pattern: locked ? .solid : .dash)
                    }
                    .buttonStyle(.plain).disabled(locked)
                    .accessibilityLabel(piece.text == "＿＿" ? Text("deduce.casebook.blank") : Text(verbatim: piece.text))
                } else { Text(verbatim: piece.text) }
            }
        }
        .font(.title3)
    }
}

/// Minimal flow layout: places subviews left to right and wraps.
private struct WrapLayout: Layout {
    var spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        rows(proposal.width ?? .infinity, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, point) in rows(bounds.width, subviews).points.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }
    private func rows(_ width: CGFloat, _ subviews: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        var points: [CGPoint] = []
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += line + spacing; line = 0 }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing; line = max(line, size.height); widest = max(widest, x)
        }
        return (CGSize(width: min(widest, width), height: y + line), points)
    }
}

// MARK: - Testimony

@MainActor struct DeductionTestimonyView: View {
    let testimony: DeductionTestimony
    let enabled: Bool
    let submit: DeductionKitWrite
    let close: () -> Void
    @State private var index = 0
    @State private var presenting = false
    @State private var note: String?
    @State private var unownedNote = false
    @State private var busy = false
    @State private var cooldown = DeductionCooldown()

    private var current: DeductionTestimony.Statement? { testimony.statements.indices.contains(index) ? testimony.statements[index] : testimony.statements.first }
    private var ready: Bool { enabled && !busy && !testimony.verdict.done(.testimony) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            HStack {
                Text(verbatim: testimony.speakerName).cyText(.cardTitle)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(0..<testimony.credibilityMax, id: \.self) { i in
                        Image(systemName: i < testimony.credibility ? "circle.fill" : "circle").font(.caption)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("deduce.testimony.credibility \(testimony.credibility) \(testimony.credibilityMax)"))
            }
            if let s = current {
                VStack(alignment: .leading, spacing: CYSpacing.sm) {
                    Text(verbatim: s.text).font(.title3)
                    if let press = s.press, s.pressed { Text(verbatim: press).cyText(.meta) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYSpacing.md)
                .background(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous).fill(CYColor.bgSurfaceSubtle))
                Text("deduce.street.progress \(index + 1) \(testimony.statements.count)").cyText(.meta)
            }
            DeductionVerdictFooter(verdict: testimony.verdict, kind: .testimony, okText: "deduce.testimony.contradiction",
                                   prefix: testimony.lastRestart ? "deduce.testimony.restart" : nil, cooldownLeft: cooldown.left, close: close)
            if !testimony.verdict.done(.testimony) {
                HStack {
                    Button("deduce.testimony.previous") { step(-1) }
                    Spacer()
                    Button("deduce.testimony.press") { press() }.disabled(!ready || current?.pressed == true)
                    Button("deduce.testimony.present") { presenting.toggle(); note = nil; unownedNote = false }.disabled(!ready || cooldown.left > 0)
                        .buttonStyle(.cy(.primary, fullWidth: false))
                    Spacer()
                    Button("deduce.testimony.next") { step(1) }
                }
                if presenting {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: CYSpacing.sm)], alignment: .leading, spacing: CYSpacing.sm) {
                        ForEach(testimony.evidence) { card in
                            DeductionCardChip(card: card, selected: false) { present(card) }
                        }
                    }
                }
                if let note { Text(verbatim: note).cyText(.meta) } else if unownedNote { Text("deduce.unowned").cyText(.meta) }
            }
        }
        .modifier(DeductionVerdictHaptics(verdict: testimony.verdict))
        .onChange(of: testimony) { old, new in
            if new.verdict.attempts != old.verdict.attempts {
                presenting = false
                if new.lastRestart { index = 0 }
                if !new.verdict.passed { cooldown.start(new.verdict.cooldownSeconds) }
            }
        }
        .task(id: cooldown.left) {
            guard cooldown.left > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            cooldown.left -= 1
        }
    }

    private func step(_ d: Int) {
        let n = testimony.statements.count
        guard n > 0 else { return }
        index = ((index + d) % n + n) % n
        note = nil; unownedNote = false
    }
    private func press() {
        guard ready, let s = current, !s.pressed else { return }
        busy = true
        Task { await submit(DeductionKitKind.pressAction, ["statementId": .string(s.id)]); busy = false }
    }
    private func present(_ card: DeductionCard) {
        guard card.owned else { note = card.rumor; unownedNote = card.rumor == nil; return }
        guard ready, cooldown.left == 0, let s = current else { return }
        busy = true
        Task { await submit(DeductionKitKind.testimony.submitAction, ["statementId": .string(s.id), "evidenceId": .string(card.id)]); busy = false }
    }
}

// MARK: - Street sequence

@MainActor struct DeductionStreetView: View {
    let street: DeductionStreet
    let enabled: Bool
    let submit: DeductionKitWrite
    let close: () -> Void
    @State private var heading = PlayHUDHeadingSource()
    @State private var steps: [String] = []
    @State private var bearings: [Double] = []
    @State private var useTap = false
    @State private var busy = false
    @State private var cooldown = DeductionCooldown()

    private var sensor: Bool { street.heading && !useTap }
    private var ready: Bool { enabled && !busy && cooldown.left == 0 && !street.verdict.finished }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if !street.prompt.isEmpty { Text(verbatim: street.prompt).cyText(.cardTitle) }
            if let pictogram = street.pictogram, let url = URL(string: pictogram), url.scheme == "https" {
                AsyncImage(url: url) { $0.resizable().scaledToFit() } placeholder: { ProgressView() }
                    .frame(maxWidth: .infinity, maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .accessibilityHidden(true)
            }
            HStack(spacing: CYSpacing.sm) {
                ForEach(0..<street.length, id: \.self) { i in Image(systemName: i < count ? "circle.fill" : "circle") }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("deduce.street.progress \(count) \(street.length)"))
            DeductionVerdictFooter(verdict: street.verdict, kind: .streetSeq, okText: "deduce.street.right", prefix: nil, cooldownLeft: cooldown.left, close: close)
            if !street.verdict.finished {
                if sensor {
                    if let deg = heading.heading {
                        Text(LocalizedStringKey("deduce.dir." + DeductionStreet.direction(for: deg, ways: street.directions)))
                            .font(.largeTitle.weight(.semibold)).frame(maxWidth: .infinity)
                        Text("deduce.street.capture")
                            .frame(maxWidth: .infinity).padding().background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                            .onLongPressGesture(minimumDuration: Double(street.holdSeconds)) { capture(deg) }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { capture(deg) }
                    } else { Text("deduce.street.noSensor").cyText(.meta).frame(maxWidth: .infinity) }
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: CYSpacing.sm)], spacing: CYSpacing.sm) {
                        ForEach(street.heading ? street.rose : street.icons.map(\.id), id: \.self) { id in
                            Button { tap(id) } label: {
                                Group {
                                    if street.heading { Text(LocalizedStringKey("deduce.dir." + id)) }
                                    else { Text(verbatim: street.icons.first { $0.id == id }?.label ?? id) }
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, CYSpacing.sm)
                            }
                            .buttonStyle(.cy(.secondary)).disabled(!ready)
                        }
                    }
                }
                HStack {
                    Button("deduce.reset") { steps = []; bearings = [] }.disabled(busy)
                    Spacer()
                    if sensor && street.tapFallback { Button("deduce.street.useTap") { useTap = true; heading.stop(); steps = []; bearings = [] } }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: count)
        .modifier(DeductionVerdictHaptics(verdict: street.verdict))
        .onAppear { if sensor && !street.verdict.finished { heading.start() } }
        .onDisappear { heading.stop() }
        .onChange(of: street) { old, new in
            if new.verdict.attempts != old.verdict.attempts {
                steps = []; bearings = []
                if new.verdict.finished { heading.stop() } else if !new.verdict.passed { cooldown.start(new.verdict.cooldownSeconds) }
            }
        }
        .task(id: cooldown.left) {
            guard cooldown.left > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            cooldown.left -= 1
        }
    }

    private var count: Int { sensor ? bearings.count : steps.count }

    private func capture(_ degrees: Double) {
        guard ready, bearings.count < street.length else { return }
        bearings.append(degrees)
        if bearings.count == street.length { send(DeductionStreet.payload(bearings: bearings)) }
    }
    private func tap(_ id: String) {
        guard ready, steps.count < street.length else { return }
        steps.append(id)
        if steps.count == street.length { send(DeductionStreet.payload(sequence: steps)) }
    }
    /// A write that did not settle drops the recorded steps: the player records them again.
    private func send(_ payload: [String: PlayWireValue]) {
        busy = true
        Task {
            await submit(DeductionKitKind.streetSeq.submitAction, payload)
            busy = false
            if count == street.length { steps = []; bearings = [] }
        }
    }
}
