import SwiftUI

// Template 2 · Sort & match (sort, classify, match, bingo, silentorder).
// Apple reference: Reminders / Settings → Control Center (reorder with drag handles),
// Settings-style menu pickers for pairing, Fitness Awards grid for bingo.
extension PlayKitScreen {

    var nativeItems: [PlayKitOption] { PlayKitOption.read(raw["items"]) }
    var nativeLeft: [PlayKitOption] { PlayKitOption.read(raw["left"]) }
    var nativeRight: [PlayKitOption] { PlayKitOption.read(raw["right"]) }
    var nativeBins: [PlayKitOption] { PlayKitOption.read(raw["bins"]) }

    /// The draft order; a new item list from the server replaces it.
    var nativeSortIDs: [String] {
        let ids = nativeItems.map(\.id)
        if nativeOrder.count == ids.count && Set(nativeOrder) == Set(ids) { return nativeOrder }
        // MP `playkit-sort`: a passed round reopens in the server's last submitted order (`lastOrder`), not the shuffle.
        if raw["passed"].bool == true {
            let last = (raw["lastOrder"].array ?? []).compactMap(\.text)
            if last.count == ids.count && Set(last) == Set(ids) { return last }
        }
        return ids
    }

    /// MP `onTapRow`: tap one row to pick it, tap another to swap the two, tap the same row again to cancel.
    /// Sort reuses `nativeIndex` (bingo / estimate own it on their own kinds) as the picked row.
    func nativeSortTap(_ index: Int) {
        guard enabled, !nativeReasoningPassed, nativeSortIDs.indices.contains(index) else { return }
        CYHaptics.selection.play()
        guard let picked = nativeIndex, nativeSortIDs.indices.contains(picked) else { nativeIndex = index; return }
        nativeIndex = nil
        guard picked != index else { return }
        var next = nativeSortIDs
        next.swapAt(picked, index)
        nativeOrder = next
        nativeReasoningEdited()
    }

    /// Only pairs between items the server currently sends; stale picks drop out.
    var nativeCleanPlacement: [String: String] {
        if kind == .match {
            let left = Set(nativeLeft.map(\.id)), right = Set(nativeRight.map(\.id))
            return nativePlacement.filter { left.contains($0.key) && right.contains($0.value) }
        }
        let items = Set(nativeItems.map(\.id)), bins = Set(nativeBins.map(\.id))
        return nativePlacement.filter { items.contains($0.key) && bins.contains($0.value) }
    }

    /// MP sort / match / classify / compare have no title: their `prompt` is the big heading (`so__prompt`, `ma__prompt`,
    /// `cf__prompt`: --cy-type-sheet-title, weight 800), not a secondary line under one.
    var nativePromptIsHeading: Bool {
        projection.title.isEmpty && [PlayKitScreenKind.sort, .match, .classify, .compare].contains(kind)
    }

    var nativeReasoningAction: String { kind == .sort ? "SUBMIT_SORT" : kind == .match ? "SUBMIT_MATCH" : "SUBMIT_CLASSIFY" }

    var nativeReasoningPayload: [String: PlayWireValue] {
        if kind == .sort { return ["order": .array(nativeSortIDs.map(PlayWireValue.string))] }
        let placement = nativeCleanPlacement
        if kind == .match {
            return ["pairs": .array(nativeLeft.compactMap { item in placement[item.id].map { .array([.string(item.id), .string($0)]) } })]
        }
        return ["placement": .object(placement.mapValues(PlayWireValue.string))]
    }

    var nativeReasoningSubmit: NativeGameSubmit? {
        guard !projection.complete else { return nil }
        let payload = nativeReasoningPayload
        let title = kind == .sort ? "playkit.sort.submit" : kind == .match ? "playkit.match.submit" : "playkit.classify.submit"
        return nativeSubmit(nativeReasoningAction, payload, valid: nativeValid(nativeReasoningAction, payload),
                            title: Text(LocalizedStringKey(title)))
    }

    func nativeReasoningEdited() {
        reasoningFeedback.markEdited(projection)
        dirty = true
    }

    /// MP sort / match / classify show no attempt rows (MP feeds sort no max-tries, so no HUD 还能错 pill) and no how-to line;
    /// the judged outcome is one feedback line in place, overall only (the server never says which row is off).
    @ViewBuilder var nativeReasoning: some View {
        let wrongAttempts = raw["passed"].bool == false ? (raw["attempts"].integer ?? 0) : 0
        Group {
            switch kind {
            case .sort: nativeSortSection
            case .match: nativeMatchSection
            default: nativeClassifySections
            }
        }
        .cyHaptic(.error, trigger: wrongAttempts, where: CYHapticTransition.increased)
    }

    var nativeReasoningPassed: Bool { (raw["attempts"].integer ?? 0) > 0 && raw["passed"].bool == true }

    /// MP `so__fb` / `ma__fb`: only after a judged submit (classify draws its own verdict row).
    var nativeReasoningFeedback: (key: LocalizedStringKey, ok: Bool)? {
        // MP clears the verdict as soon as a row moves / a pair changes: hide it after an edit until the next judged submit.
        guard (raw["attempts"].integer ?? 0) > 0, let passed = raw["passed"].bool,
              reasoningFeedback.showsResult(for: projection) else { return nil }
        switch kind {
        case .sort:
            if passed { return ("playkit.sort.fb.ok", true) }
            let key = raw["finished"].bool == true ? "playkit.sort.fb.exhausted" : "playkit.sort.fb.retry"
            return (LocalizedStringKey(key), false)
        case .match:
            if passed { return ("playkit.match.fb.ok", true) }
            // MP `ma__fb` is-no: 还有没连对的.
            return ("playkit.match.fb.retryUnpair", false)
        default:
            return nil
        }
    }

    /// MP `so__fb` / `ma__fb`: one bold line on a soft tint — the stage ink on grey when passed, danger red otherwise
    /// (page standard: red only for errors, no green text).
    @ViewBuilder var nativeReasoningFeedbackLine: some View {
        if let feedback = nativeReasoningFeedback {
            Text(feedback.key)
                .font(.body.weight(.bold))
                .foregroundStyle(feedback.ok ? Color.primary : CYColor.dangerText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, CYSpacing.sm)
                .padding(.horizontal, CYSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(feedback.ok ? CYDS.Tone.raised : CYColor.dangerSoft,
                            in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                .accessibilityIdentifier("playkit.reasoning.feedback")
        }
    }

    /// MP `playkit-sort`: prompt (shell header) → numbered rows (picture when the item has one; all rows turn green only
    /// once the whole order passed, never per row) → one feedback line → 就这个顺序 on the bottom bar. No how-to line and no
    /// attempt rows (MP shows neither; a capped kit keeps the HUD 还能错 pill). ↑ / ↓ buttons on every row (no drag, owner
    /// rule buttons-not-swipes), the same moves as VoiceOver actions.
    @ViewBuilder var nativeSortSection: some View {
        let ids = nativeSortIDs
        let items = nativeItems
        let passed = nativeReasoningPassed
        Section {
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                let item = items.first { $0.id == id }
                let picked = nativeIndex == index && !passed
                HStack(spacing: CYDS.Space.x3) {
                    nativeSortNumberBadge(index: index, passed: passed, picked: picked)
                    if let image = item?.raw["img"].text, !image.isEmpty {
                        // MP `so__img` 72rpx (36pt).
                        PlayKitArtwork(source: image, approvedHosts: approvedArtworkHosts)
                            .frame(width: 36, height: 36)
                            .clipShape(.rect(cornerRadius: CYRadius.sm))
                            .accessibilityHidden(true)
                    }
                    // MP `so__label`: two lines at most.
                    Text(verbatim: item?.label ?? id)
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if passed {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(CYDS.Tone.success)
                            .accessibilityHidden(true)
                    } else {
                        // Owner rule (buttons, not swipes; prototype games.js `sort`): ↑ / ↓ move the row one place.
                        HStack(spacing: CYDS.Space.x1) {
                            nativeSortArrow("chevron.up", label: "playkit.sort.up", disabled: !enabled || index == 0) { nativeMove(index, by: -1) }
                                .accessibilityIdentifier("playkit.sort.up." + id)
                            nativeSortArrow("chevron.down", label: "playkit.sort.down", disabled: !enabled || index == ids.count - 1) { nativeMove(index, by: 1) }
                                .accessibilityIdentifier("playkit.sort.down." + id)
                        }
                    }
                }
                .frame(minHeight: 58)
                .padding(.vertical, CYDS.Space.x1)
                // Tactile standalone slot card (`12-game-sort`): rounded card fill + crisp hairline/selection border.
                .listRowBackground(nativeSortRowBackground(passed: passed, picked: picked))
                .listRowSeparator(.hidden)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("playkit.sort.rowLabel \(index + 1) \(item?.label ?? id)"))
                .accessibilityAction(named: Text("playkit.sort.up")) { nativeMove(index, by: -1) }
                .accessibilityAction(named: Text("playkit.sort.down")) { nativeMove(index, by: 1) }
                .accessibilityIdentifier("playkit.sort.row." + id)
            }
        } footer: {
            nativeReasoningFeedbackLine
        }
        .cyHaptic(.selection, trigger: nativeIndex)
    }

    func nativeSortArrow(_ symbol: String, label: LocalizedStringKey, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .cyText(.label, weight: .bold)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.cy(.text, fullWidth: false))
        .foregroundStyle(disabled ? CYDS.Tone.text3 : CYDS.Tone.text)
        .disabled(disabled)
        .accessibilityLabel(Text(label))
    }

    @ViewBuilder func nativeSortNumberBadge(index: Int, passed: Bool, picked: Bool) -> some View {
        ZStack {
            if passed {
                Circle().fill(CYDS.Tone.success.opacity(0.20))
                Circle().strokeBorder(CYDS.Tone.success.opacity(0.55), lineWidth: 1)
                Text(verbatim: String(index + 1))
                    .cyText(.label, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.success)
            } else if picked {
                Circle().fill(CYDS.Tone.accent)
                Text(verbatim: String(index + 1))
                    .cyText(.label, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.onAccent)
            } else {
                Circle().fill(CYDS.Tone.raised)
                Circle().strokeBorder(CYDS.Tone.text.opacity(0.14), lineWidth: 1)
                Text(verbatim: String(index + 1))
                    .cyText(.label, weight: .bold)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text)
            }
        }
        .frame(width: 30, height: 30)
        .accessibilityHidden(true)
    }

    /// Tactile standalone card surface for each sortable slot (`12-game-sort`).
    func nativeSortRowBackground(passed: Bool, picked: Bool) -> some View {
        let fill: Color = passed ? CYDS.Tone.success.opacity(0.12) : CYDS.Tone.card
        let stroke: Color = passed ? CYDS.Tone.success.opacity(0.55) : (picked ? CYDS.Tone.accent : CYDS.Tone.hairline)
        let strokeWidth: CGFloat = (passed || picked) ? 1.5 : CYDS.Size.hairline
        return RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
            .fill(CYDS.Tone.card)
            .overlay {
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .fill(fill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                    .strokeBorder(stroke, lineWidth: strokeWidth)
            }
            .padding(.vertical, 5)
    }

    func nativeMove(_ index: Int, by delta: Int) {
        var next = nativeSortIDs
        let destination = index + delta
        guard enabled, next.indices.contains(index), next.indices.contains(destination) else { return }
        let value = next.remove(at: index)
        next.insert(value, at: destination)
        nativeOrder = next
        nativeIndex = nil
        nativeReasoningEdited()
    }

    /// One row per left item, a menu of right items. A right item pairs once; reassigning moves it.
    @ViewBuilder var nativeMatchSection: some View {
        let placement = nativeCleanPlacement
        let right = nativeRight
        Section {
            ForEach(nativeLeft) { item in
                Picker(selection: Binding(get: { placement[item.id] ?? "" }, set: { value in
                    guard enabled, value != (nativeCleanPlacement[item.id] ?? "") else { return }
                    var next = nativeCleanPlacement
                    if value.isEmpty { next.removeValue(forKey: item.id) }
                    else { next = next.filter { $0.key == item.id || $0.value != value }; next[item.id] = value }
                    nativePlacement = next
                    nativeReasoningEdited()
                })) {
                    Text("playkit.choose").tag("")
                    ForEach(right) { option in Text(verbatim: option.label).tag(option.id) }
                } label: {
                    // MP `ma__anchor`: a small dot per card — the pair's colour once linked, all green after a pass.
                    HStack(spacing: CYSpacing.sm) {
                        Circle()
                            .fill(nativeMatchDotColor(item.id, placement: placement))
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                        Text(verbatim: item.label).fontWeight(.semibold).lineLimit(2)
                    }
                }
                .pickerStyle(.menu)
                .disabled(!enabled || nativeReasoningPassed)
                .accessibilityIdentifier("playkit.match.row." + item.id)
            }
        } footer: {
            nativeReasoningFeedbackLine
        }
        .cyHaptic(.selection, trigger: nativePlacement)
    }

    /// MP `ma__c0…c5` pair colours (`CYSortKitPalette.matchPairs`), one per pair in turn; `--sub` at half strength
    /// before a link; `--cy-color-status-success` for every pair once the whole set passed.
    func nativeMatchDotColor(_ leftID: String, placement: [String: String]) -> Color {
        guard placement[leftID] != nil else { return Color.secondary.opacity(0.5) } // MP --sub at .5
        if nativeReasoningPassed { return CYColor.successText }
        let paired = nativeLeft.map(\.id).filter { placement[$0] != nil }
        let palette = CYSortKitPalette.matchPairs
        return palette[(paired.firstIndex(of: leftID) ?? 0) % palette.count]
    }

    /// MP `playkit-classify`: prompt (shell) → the top card (n / total · label) with the bins as buttons (label · count)
    /// → each bin's placed items (tap to take back; all green after a pass) → 还有 N 条没分 → 全分对了 / 还有分错的… → 分好了.
    @ViewBuilder var nativeClassifySections: some View {
        let placement = nativeCleanPlacement
        let items = nativeItems
        let unsorted = items.filter { placement[$0.id] == nil }
        let passed = raw["passed"].bool == true
        if let top = unsorted.first, !passed {
            Section {
                nativeClassifyCard(top, number: items.count - unsorted.count + 1, total: items.count, waiting: unsorted.count)
                ForEach(nativeBins) { bin in
                    let count = items.filter { placement[$0.id] == bin.id }.count
                    Button {
                        guard enabled else { return }
                        var next = nativeCleanPlacement
                        next[top.id] = bin.id
                        nativePlacement = next
                        nativeReasoningEdited()
                    } label: {
                        LabeledContent {
                            Text(verbatim: String(count)).monospacedDigit()
                        } label: {
                            Label(bin.label, systemImage: "tray.and.arrow.down")
                        }
                    }
                    .disabled(!enabled)
                    .accessibilityLabel(Text("playkit.classify.dropInto \(bin.label) \(count)"))
                    .accessibilityIdentifier("playkit.classify.bin." + bin.id)
                }
            }
            .cyHaptic(.selection, trigger: nativePlacement)
        }
        ForEach(nativeBins) { bin in
            let placed = items.filter { placement[$0.id] == bin.id }
            if !placed.isEmpty {
                Section {
                    ForEach(placed) { item in
                        Button {
                            guard enabled, !passed else { return }
                            var next = nativeCleanPlacement
                            next.removeValue(forKey: item.id)
                            nativePlacement = next
                            nativeReasoningEdited()
                        } label: {
                            Label {
                                Text(verbatim: item.label).foregroundStyle(.primary)
                            } icon: {
                                Image(systemName: passed ? "checkmark.circle.fill" : "arrow.uturn.backward.circle")
                                    .foregroundStyle(passed ? CYColor.successText : Color.secondary)
                            }
                        }
                        .disabled(!enabled || passed)
                        .accessibilityLabel(passed ? Text("playkit.classify.placed \(item.label)") : Text("playkit.classify.takeBackItem \(item.label)"))
                        .accessibilityIdentifier("playkit.classify.row." + item.id)
                    }
                } header: {
                    HStack {
                        Text(verbatim: bin.label)
                        Spacer()
                        Text(verbatim: String(placed.count)).monospacedDigit()
                    }
                }
            }
        }
        let judged = reasoningFeedback.showsResult(for: projection) && ((raw["attempts"].integer ?? 0) > 0 || passed)
        if !unsorted.isEmpty || judged {
            Section {
                if !unsorted.isEmpty {
                    Text("playkit.classify.leftLine \(unsorted.count)")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("playkit.classify.remaining")
                }
                if judged {
                    let ok = passed || raw["lastCorrect"].bool == true
                    // Page standard: a pass is ink text with a green icon; red only for the wrong line.
                    Label {
                        Text(ok ? LocalizedStringKey("playkit.classify.allRight") : LocalizedStringKey("playkit.classify.someWrong"))
                            .foregroundStyle(ok ? Color.primary : CYColor.dangerText)
                    } icon: {
                        Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(ok ? CYColor.successText : CYColor.dangerText)
                    }
                        .font(.headline)
                        .accessibilityIdentifier("playkit.classify.verdict")
                }
            }
        }
    }

    /// MP `cf__stack`: the top card of the pile on the paper face (`CYSortKitPalette.classify*`, playkit-classify/index.wxss:64-74)
    /// with `n / total` in italic numerals; up to two cards peek behind it, smaller and fainter.
    func nativeClassifyCard(_ top: PlayKitOption, number: Int, total: Int, waiting: Int) -> some View {
        let paper = CYSortKitPalette.classifyPaper
        let face = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return VStack(alignment: .leading, spacing: CYSpacing.md) {
            Text(verbatim: "\(number) / \(total)")
                .font(.body.weight(.heavy).italic())
                .monospacedDigit()
                .foregroundStyle(CYSortKitPalette.classifyCount)
            Spacer(minLength: 0)
            Text(verbatim: top.label)
                .font(.title3.weight(.black))
                .foregroundStyle(CYSortKitPalette.classifyInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(CYSpacing.lg)
        .frame(maxWidth: 240, minHeight: 200, alignment: .leading)
        .background(paper, in: face)
        .background {
            ZStack {
                if waiting > 2 { face.fill(paper).opacity(0.25).scaleEffect(0.84).offset(y: -20) }
                if waiting > 1 { face.fill(paper).opacity(0.5).scaleEffect(0.92).offset(y: -10) }
            }
            .accessibilityHidden(true)
        }
        .shadow(color: .black.opacity(0.35), radius: 14, y: 10)
        .padding(.top, 20)
        .padding(.bottom, CYSpacing.sm)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playkit.classify.card")
        .listRowBackground(Color.clear)
    }

    func nativeClassifyRow(_ item: PlayKitOption) -> some View {
        Picker(selection: Binding(get: { nativeCleanPlacement[item.id] ?? "" }, set: { value in
            guard enabled, value != (nativeCleanPlacement[item.id] ?? "") else { return }
            var next = nativeCleanPlacement
            if value.isEmpty { next.removeValue(forKey: item.id) } else { next[item.id] = value }
            nativePlacement = next
            nativeReasoningEdited()
        })) {
            Text("playkit.choose").tag("")
            ForEach(nativeBins) { bin in Text(verbatim: bin.label).tag(bin.id) }
        } label: {
            Text(verbatim: item.label)
        }
        .pickerStyle(.menu)
        .disabled(!enabled)
        .accessibilityIdentifier("playkit.classify.row." + item.id)
    }

    // MARK: bingo (read only: cells light up from play elsewhere)

    /// MP `playkit-bingo` under the shell title: ribbon only once earned (九格全亮 · full reward, else 连成一条线 · line
    /// reward) → 3 × 3 board (name · how, scan / play / done glyph, completed lines tinted) → 已完成 n / 9 → tap an unlit
    /// cell for how it lights (知道了). The MP shows no how-to line under the title ("删除提示语").
    @ViewBuilder var nativeBingo: some View {
        let board = PlayKitBingoBoard(raw)
        let full = board.filled.count >= 9
        let fullReward = raw["fullReward"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let lineReward = raw["lineReward"].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if full, !fullReward.isEmpty {
            Section {
                NativeGameBingoRibbon(text: Text("playkit.bingo.fullBanner \(fullReward)"))
                    .accessibilityIdentifier("playkit.bingo.fullBanner")
            }
        } else if !full, !board.completedLines.isEmpty, !lineReward.isEmpty {
            Section {
                NativeGameBingoRibbon(text: Text("playkit.bingo.lineBanner \(lineReward)"))
                    .accessibilityIdentifier("playkit.bingo.lineBanner")
            }
        }
        Section {
            // One column at accessibility sizes so the three-line cell titles are not cut to "…".
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: dynamicTypeSize.isAccessibilitySize ? 1 : 3), spacing: 8) {
                ForEach(0..<9, id: \.self) { index in nativeBingoCell(board, index: index) }
            }
            Text("playkit.bingo.filledCount \(board.filled.count)")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("playkit.bingo.filledCount")
        }
        .cyHaptic(.impactMedium, trigger: board.completedLines.count + (full ? 1 : 0), where: CYHapticTransition.increased)
    }

    /// MP cell: how it lights (default 走到即亮); a scan cell (how mentions 扫码) shows the QR glyph, others the play glyph.
    func nativeBingoHow(_ board: PlayKitBingoBoard, index: Int) -> String? {
        let how = board.instruction(at: index).trimmingCharacters(in: .whitespacesAndNewlines)
        return how.isEmpty ? nil : how
    }

    func nativeBingoIsScan(_ board: PlayKitBingoBoard, index: Int) -> Bool {
        let how = board.instruction(at: index)
        return how.contains("扫码") || how.localizedCaseInsensitiveContains("scan")
    }

    /// An unlit cell explains itself in place (sheet with 知道了); a lit cell is done and opens nothing (MP `onCell`).
    @ViewBuilder func nativeBingoCell(_ board: PlayKitBingoBoard, index: Int) -> some View {
        let filled = board.filled.contains(index)
        let inLine = board.linePositions.contains(index)
        let scan = nativeBingoIsScan(board, index: index)
        let how = nativeBingoHow(board, index: index)
        let face = NativeGameBingoCellFace(title: board.title(at: index), how: how, filled: filled, inLine: inLine, scan: scan,
                                           dark: (index / 3 + index % 3) % 2 == 1)
        // kits.js K.bingo: an unlit cell opens its how-to; a lit cell is done and is not a button (no trait, no press).
        Group {
            if filled {
                face
            } else {
                Button { nativeIndex = index } label: { face }
                    .buttonStyle(.plain)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: board.title(at: index)))
        .accessibilityValue(filled ? Text("nativeGames.bingo.filled") : (how.map { Text(verbatim: $0) } ?? Text("playkit.bingo.howDefault")))
        .accessibilityAddTraits(filled ? .isSelected : .isButton)
        .accessibilityIdentifier("playkit.bingo.cell.\(index)")
        // G11: the cell explains itself in the one `CYSheet`, 知道了 pinned at the bottom.
        .cySheet(isPresented: Binding(get: { nativeIndex == index }, set: { if !$0 { nativeIndex = nil } })) {
            CYSheet(verbatim: board.title(at: index)) {
                Group {
                    if scan { Text("playkit.bingo.panel.scan") }
                    else if let how { Text("playkit.bingo.panel.play \(how)") }
                    else { Text("playkit.bingo.panel.playDefault") }
                }
                .cyText(.body)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            } footer: {
                CYButton("playkit.bingo.panel.ok") { nativeIndex = nil }
                    .accessibilityIdentifier("playkit.bingo.panel.ok")
            }
        }
    }

    // MARK: silentorder (a staff-witnessed dare; the clock is a companion, not evidence)

    @ViewBuilder var nativeSilentOrder: some View {
        // MP body.wxml: eyebrow · title (shell) → `pk-desc` rule (body, secondary) → white QR tile → caption → clock row.
        if let rule = raw["rule"].text, !rule.isEmpty {
            Section { Text(verbatim: rule).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
        Section {
            // MP `so__qr`: 150pt pure-white tile (`--cy-comp-sheet-invite-qr-bg`, never themed so the code always scans),
            // the 132pt code inside, or 见证码生成中 while the server has none yet.
            Group {
                if let qr = raw["qrUrl"].text, !qr.isEmpty {
                    artwork(qr)
                        .frame(width: 132, height: 132)
                        .accessibilityLabel(Text("playkit.silent.qrA11y"))
                } else {
                    Text("playkit.silent.generating")
                        .font(.subheadline)
                        .foregroundStyle(CYColor.textOnAccent)
                        .multilineTextAlignment(.center)
                        .padding(CYSpacing.sm)
                }
            }
            // A least size: the waiting line grows with the text size.
            .frame(minWidth: 150, minHeight: 150)
            // G11: the QR sits on its own white paper so it scans (design-system `nativeGamePaper`).
            .nativeGamePaper(in: RoundedRectangle(cornerRadius: CYRadius.lg, style: .continuous))
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.clear)
            if (raw["qrUrl"].text ?? "").isEmpty {
                Button("mp.common.reload", action: nativeReload)
                    .accessibilityIdentifier("playkit.silentOrder.reload")
            }
        } footer: {
            Text("playkitLegacy.silent.qrCaption").frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("playkit.silentOrder.witness")
        NativeGameSilentOrderClock(segment: raw, active: model.isCurrent, onDirty: { dirty = true },
                                   close: presentation == .inline ? nil : { dirty = false; dismiss() })
    }

    // MARK: walk (server step reading only; no pedometer substitutes for the proof)

    @ViewBuilder var nativeWalk: some View {
        let goal = raw["goal"].integer.flatMap { $0 > 0 ? $0 : nil }
        if let steps = raw["todaySteps"].integer, steps >= 0 {
            Section {
                VStack(spacing: 4) {
                    if let goal {
                        Text("playkit.walk.remainingLabel").font(.subheadline).foregroundStyle(.secondary)
                        Text(verbatim: max(0, goal - steps).formatted())
                            .cyText(.dataXL)
                            .contentTransition(.numericText(countsDown: true))
                            .accessibilityIdentifier("playkit.walk.remaining")
                        Text("playkit.walk.stepsUnit").font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Text(verbatim: steps.formatted())
                            .cyText(.dataXL)
                    }
                }
                .frame(maxWidth: .infinity)
                if let goal {
                    ProgressView(value: Double(min(steps, goal)), total: Double(goal)) {
                        Text("playkit.walk.progress")
                    } currentValueLabel: {
                        Text(verbatim: "\(steps.formatted()) / \(goal.formatted()) · \(min(100, steps * 100 / goal))%").monospacedDigit()
                    }
                }
            }
            Section {
                if let goal {
                    LabeledContent { Text(verbatim: goal.formatted()).monospacedDigit() } label: { Text("playkit.walk.goal") }
                }
                LabeledContent { Text(verbatim: steps.formatted()).monospacedDigit() } label: { Text("playkit.walk.walked") }
                if let co2 = raw["co2Kg"].double, co2.isFinite, co2 >= 0 {
                    LabeledContent { Text(verbatim: String(format: "%.2f kg", co2)).monospacedDigit() } label: { Text("playkit.walk.co2") }
                }
            } footer: {
                Label("playkit.walk.providerGate", systemImage: "figure.walk")
            }
        } else {
            Section {
                Text("playkit.walk.noReading")
                if let goal {
                    LabeledContent { Text(verbatim: goal.formatted()).monospacedDigit() } label: { Text("playkit.walk.goal") }
                }
            } footer: {
                Label("playkit.walk.providerGate", systemImage: "figure.walk")
            }
        }
    }

    // MARK: slowtask (the server owns the day count; the claimed text is scratched open, MP cy-scratch 0.4)
    // mp-journey r3: MP `playkit-slowtask` order — eyebrow 慢一点 · 跨日任务 → title (server) → one state block
    // (startHint / clock + 还有 N 天 + waitHint / ready line / unlocked text) → footer CTA (start · 明天再来 disabled · unlock).

    private func slowText(_ key: String) -> String? {
        let value = (raw[key].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// The server's day count; nil when it sent none (or a negative one). The claim is only accepted at exactly 0
    /// (`PlayKitInputContract`), so without a count the task is not ready.
    var nativeSlowDaysLeft: Int? { raw["daysLeft"].integer.flatMap { $0 >= 0 ? $0 : nil } }

    @ViewBuilder var nativeSlowTask: some View {
        let claimed = raw["claimed"].bool == true
        Group {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: slowText("eyebrow") ?? appLocalized("playkit.slow.eyebrow", locale: Locale.current))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    if let title = slowText("title") {
                        Text(verbatim: title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                if claimed {
                    // MP `sl__done`: the unlock text only shows by scratching `cy-scratch label=今日进度 threshold=0.4`.
                    CYScratchCard(coverLabel: appLocalized("playkit.slow.scratchLabel", locale: Locale.current), threshold: 0.4) {
                        Text(verbatim: slowText("unlockText") ?? "").fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("playkit.slowTask.unlockText")
                    }
                } else if raw["started"].bool == true {
                    if nativeSlowDaysLeft != 0 {
                        if let days = nativeSlowDaysLeft {
                            Label { Text("playkitLegacy.slow.daysLeftCount \(days)") } icon: { Image(systemName: "clock") }
                                .font(.title2).monospacedDigit()
                                .accessibilityIdentifier("playkit.slowTask.daysLeft")
                        }
                        Text(verbatim: slowText("waitHint") ?? appLocalized("playkit.slow.waitHint", locale: Locale.current))
                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    } else {
                        Label("playkit.slow.ready", systemImage: "checkmark.circle")
                    }
                } else {
                    Text(verbatim: slowText("startHint") ?? appLocalized("playkit.slow.startHint", locale: Locale.current))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .cyHaptic(.impactMedium, trigger: claimed, where: CYHapticTransition.turnedOn)
    }

    var nativeSlowTaskSubmit: NativeGameSubmit? {
        // MP footer: `wx:elif="{{daysLeft > 0}}"` keeps the disabled 明天再来 even after a claim while days remain.
        if raw["claimed"].bool == true {
            guard raw["started"].bool == true, (nativeSlowDaysLeft ?? 0) > 0 else { return nil }
            return nativeSubmit("CLAIM_SLOW_TASK", [:], valid: false, title: Text("playkit.slow.waitCta"),
                                identifier: "playkit.slowTask.wait")
        }
        if raw["started"].bool == true {
            // MP: while days remain the footer keeps a disabled 明天再来 button instead of disappearing.
            if nativeSlowDaysLeft != 0 {
                return nativeSubmit("CLAIM_SLOW_TASK", [:], valid: false, title: Text("playkit.slow.waitCta"),
                                    identifier: "playkit.slowTask.wait")
            }
            return nativeSubmit("CLAIM_SLOW_TASK", [:], valid: true,
                                title: slowText("unlockLabel").map { Text(verbatim: $0) } ?? Text("playkit.slow.unlockLabel"),
                                identifier: "playkit.slowTask.claim")
        }
        return nativeSubmit("START_SLOW_TASK", [:], valid: true,
                            title: slowText("startLabel").map { Text(verbatim: $0) } ?? Text("playkit.slow.startLabel"),
                            identifier: "playkit.slowTask.start")
    }
}

/// Silent order's companion clock. Same local behaviour as `PlayKitSilentOrderBody`: no action
/// callback, no completion, score or reward. MP `so__foot`: one row, 已表演 MM:SS beside 认输说话;
/// 认输说话 stops the clock and closes the kit straight away (MP `giveup` → closePlayKit, nothing is sent).
@MainActor struct NativeGameSilentOrderClock: View {
    let segment: PlayWireValue
    let active: Bool
    let onDirty: () -> Void
    var close: (() -> Void)? = nil
    @State private var startedAt: TimeInterval?
    @State private var elapsed = 0
    @State private var gaveUp = false
    @State private var giveUps = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The clock and 认输说话 stand under each other at accessibility text sizes.
        let row = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                                                      : AnyLayout(HStackLayout(spacing: 12))
        Section {
            row {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let seconds = elapsed + (startedAt.map { Int(max(0, ProcessInfo.processInfo.systemUptime - $0)) } ?? 0)
                    Label {
                        Text("playkitLegacy.silent.performed \(String(format: "%02d:%02d", seconds / 60, seconds % 60))")
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    } icon: { Image(systemName: "clock") }
                    // MP `so__timer`: italic heavy numerals; page standard (games lead 12-24): grey, not orange.
                    .font(.body.weight(.black).italic())
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("playkit.silent.performing"))
                    // Read when the player reaches it, not every second.
                    .accessibilityValue(Text(Duration.seconds(seconds), format: .units(allowed: [.minutes, .seconds], width: .wide)))
                }
                Spacer(minLength: 8)
                if !gaveUp {
                    // MP `so__giveup`: a plain text action 认输说话 →, not a red destructive button; grey (page standard).
                    Button { giveUp() } label: {
                        HStack(spacing: 4) {
                            Text("playkitLegacy.silent.giveUp")
                            Image(systemName: "arrow.right")
                        }
                        .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .disabled(!active)
                    .accessibilityLabel(Text("playkit.silent.giveUpA11y"))
                    .accessibilityIdentifier("playkit.silentOrder.giveUp")
                }
            }
        }
        .cyHaptic(.impactMedium, trigger: giveUps)
        .onAppear { seed() }
        // MP observer: a new `elapsedSeconds` from the server re-seeds the clock.
        .onChange(of: segment["elapsedSeconds"].integer) { _, _ in seed() }
        .onChange(of: active) { _, value in if value { resume() } else { stop() } }
        .onChange(of: scenePhase) { _, value in if value == .active { resume() } else { stop() } }
        .onDisappear { stop() }
    }

    private func seed() {
        startedAt = nil
        elapsed = max(0, segment["elapsedSeconds"].integer ?? 0)
        resume()
    }

    private func giveUp() {
        var transition = PlayKitSilentOrderGiveUp(running: startedAt != nil, gaveUp: gaveUp)
        transition.giveUp()
        stop()
        gaveUp = transition.gaveUp
        giveUps += 1
        if let close { close() } else { onDirty() }
    }

    private func resume() {
        guard active, !gaveUp, startedAt == nil, scenePhase == .active else { return }
        startedAt = ProcessInfo.processInfo.systemUptime
    }

    private func stop() {
        if let startedAt { elapsed += Int(max(0, ProcessInfo.processInfo.systemUptime - startedAt)); self.startedAt = nil }
    }
}

/// MP `bg__ribbon`: one banner with a black border and wall, heavy centred text. Page standard: white with black text
/// (the kits.js lit-cell pair), not the mini-program pink.
@MainActor struct NativeGameBingoRibbon: View {
    let text: Text
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        text
            .font(.body.weight(.black))
            .multilineTextAlignment(.center)
            .foregroundStyle(NativeBingoTone.litInk)
            .frame(maxWidth: .infinity)
            .padding(.vertical, CYSpacing.sm)
            .padding(.horizontal, CYSpacing.md)
            .background(NativeBingoTone.litFace, in: shape)
            .overlay(shape.strokeBorder(CYSortKitPalette.bingoEdge, lineWidth: 2))
            .background(shape.fill(CYSortKitPalette.bingoEdge).offset(y: 4))
            .padding(.bottom, 4)
            .listRowBackground(Color.clear)
    }
}

/// MP `bg__cell` (playkit-bingo/index.wxss:61-102): pale cells read `--lk-ink` / `--lk-bg`, dark cells `--lk-ctl` /
/// `--lk-ink` in a theme; a lit cell sinks (shorter wall). Page standard (kits.js `.gameplay-cellb`, games lead 12-24):
/// outside a theme an unlit cell is 8 % white; a lit cell (and a finished line) is white with black text.
@MainActor struct NativeGameBingoCellFace: View {
    let title: String
    let how: String?
    let filled: Bool
    let inLine: Bool
    let scan: Bool
    let dark: Bool
    @Environment(\.cyThemeLook) private var look
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var face: Color {
        if inLine || filled { return NativeBingoTone.litFace }
        guard look != nil else { return NativeBingoTone.unlitFace }
        return dark ? CYSortKitPalette.bingoDarkFace(look) : CYSortKitPalette.bingoPaleFace(look)
    }

    private var ink: Color {
        if inLine || filled { return NativeBingoTone.litInk }
        guard look != nil else { return Color.primary }
        return dark ? CYSortKitPalette.bingoDarkInk(look) : CYSortKitPalette.bingoPaleInk(look)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
        VStack(spacing: 3) {
            Image(systemName: filled ? "checkmark" : (scan ? "qrcode.viewfinder" : "play.fill")).font(.body.weight(.bold)).accessibilityHidden(true)
            Text(verbatim: title).font(.caption.weight(.bold)).lineLimit(3).multilineTextAlignment(.center)
            Group {
                if let how { Text(verbatim: how) } else { Text("playkit.bingo.howDefault") }
            }
            .font(.caption.weight(.bold)).lineLimit(2).multilineTextAlignment(.center).opacity(0.6)
        }
        .padding(.horizontal, CYSpacing.xs)
        .padding(.vertical, CYSpacing.sm)
        .frame(maxWidth: .infinity, minHeight: 96)
        .foregroundStyle(ink)
        .background(face, in: shape)
        .overlay(shape.strokeBorder(CYSortKitPalette.bingoEdge, lineWidth: 2))
        // The solid wall under the piece: 4pt standing, 1pt once pressed down.
        .background(shape.fill(CYSortKitPalette.bingoEdge).offset(y: filled ? 1 : 4))
        .offset(y: filled ? 3 : 0)
        .padding(.bottom, 4)
        .animation(reduceMotion ? nil : CYMotion.press, value: filled)
        .contentShape(Rectangle())
    }
}

/// kits.js `.gameplay-cellb` / `.gameplay-cellb.on`: 8 % white for an unlit cell, white with black text once lit.
enum NativeBingoTone {
    static let unlitFace = Color.white.opacity(0.08)
    static let litFace = Color.white
    static let litInk = Color.black
}
