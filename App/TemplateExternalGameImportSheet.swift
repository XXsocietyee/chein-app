import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

// 外部游戏 in the play-template editor (编辑玩法模板): one floating card that goes 选择玩法 → 导入游戏 → 可以用了,
// the 游戏 / 过关分数 / 试玩 / 结果反馈 block of the gameplay card, the advanced fields, and a stub 试玩.
// State and rules: Core/TemplateExternalGameImport.swift. Reading and checking is a LOCAL STUB there.

/// The floating card. Opened on 选择玩法 (the gameplay card's 更换) or straight on 导入游戏 (the 游戏 row).
@MainActor struct TemplateExternalGameImportCard: View {
    /// What the editor needs to land the game: the game and where its cover was, so the cover can fly to the row.
    struct Finish: Equatable {
        let game: TemplateExternalGameDraft.Game
        let coverFrame: CGRect
    }

    @Binding var isPresented: Bool
    let locked: Bool
    let current: TemplateAuthoringMethod
    let hasImportedGame: Bool
    /// A built-in gameplay was chosen on 选择玩法.
    let applyItem: (TemplateGameplayPickerSheet.CatalogItem) -> Void
    /// 外部游戏 was chosen while a game is already imported.
    let keepExternal: () -> Void
    let finish: (Finish) -> Void

    @QuestifyReduceMotion private var reduceMotion
    /// Owned by the editor, so the card always opens on the page and selection it was asked for.
    @Binding private var machine: TemplateExternalGameImportMachine
    @State private var category: TemplateGameplayPickerSheet.Category = .all
    @State private var scanning = false
    @State private var choosingFile = false
    @State private var readTask: Task<Void, Never>?
    @State private var game: TemplateExternalGameDraft.Game?
    @State private var coverFrame: CGRect = .zero
    @State private var selectTick = 0
    @FocusState private var linkFocused: Bool

    init(isPresented: Binding<Bool>, machine: Binding<TemplateExternalGameImportMachine>, locked: Bool, current: TemplateAuthoringMethod,
         hasImportedGame: Bool, applyItem: @escaping (TemplateGameplayPickerSheet.CatalogItem) -> Void,
         keepExternal: @escaping () -> Void, finish: @escaping (Finish) -> Void) {
        _isPresented = isPresented
        _machine = machine
        self.locked = locked
        self.current = current
        self.hasImportedGame = hasImportedGame
        self.applyItem = applyItem
        self.keepExternal = keepExternal
        self.finish = finish
    }

    /// Opened on 导入游戏 there is no 选择玩法 to go back to, so the card has no page for it.
    private var pages: [TemplateExternalGameImportMachine.Page] {
        machine.openedFromPicker ? [.picker, .importGame, .result] : [.importGame, .result]
    }

    private var items: [TemplateGameplayPickerSheet.CatalogItem] {
        #if DEBUG
        TemplateGameplayPickerSheet.catalogItems(current: current)
        #else
        // 外部游戏 runs on `TemplateExternalGameStubReader` (fixed timing, made-up size, no server check), so Release
        // does not offer it until a real import contract exists.
        TemplateGameplayPickerSheet.catalogItems(current: current, includeExternal: false)
        #endif
    }

    private var visibleItems: [TemplateGameplayPickerSheet.CatalogItem] {
        category == .all ? items : items.filter { $0.category == category }
    }

    private var selectedItem: TemplateGameplayPickerSheet.CatalogItem? {
        items.first { $0.id == machine.pickerSelection }
    }

    var body: some View {
        CYFloatingCard {
            VStack(spacing: CYDS.Space.x3) {
                header
                if machine.page == .picker {
                    categoryRail
                        .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                }
                CYCardPager(pages, selection: pageBinding, canSwipe: { _, target in machine.canMove(to: target) }) { page in
                    pageContent(page)
                        // The incoming page's content comes into focus as it arrives.
                        .blur(radius: page == machine.page || reduceMotion ? 0 : CYMotion.Blur.text)
                        .opacity(page == machine.page ? 1 : 0.5)
                        .animation(reduceMotion ? nil : CYMotion.smooth, value: machine.page)
                }
                .layoutPriority(1)
            }
        } footer: {
            footerButton
        }
        .animation(reduceMotion ? nil : CYMotion.smooth, value: machine.page)
        .sensoryFeedback(.selection, trigger: selectTick)
        .cyFullScreenCover(isPresented: $scanning) {
            NativeQRScanner { payload in
                scanning = false
                run(machine.received(origin: payload))
            }
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.zip, .data], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                run(machine.received(origin: url.lastPathComponent))
            }
        }
        .onDisappear { readTask?.cancel() }
        .accessibilityIdentifier("templateExternalGame.card")
    }

    private var pageBinding: Binding<TemplateExternalGameImportMachine.Page> {
        Binding(get: { machine.page }, set: { target in
            guard target != machine.page else { return }
            machine.swipe(to: target)
            linkFocused = false
        })
    }

    // MARK: Header

    private var header: some View {
        ZStack {
            Text(titleKey)
                .cyText(CYDS.TypeRole.sheetTitle)
                .cyLookTitle()
                // The result page keeps 导入游戏 on screen (prototype v5); VoiceOver hears 导入完成.
                .accessibilityLabel(machine.page == .result ? Text("templateExternalGame.title.result") : Text(titleKey))
                // Import and result share the visible title, so only leaving the picker swaps it.
                .id(machine.page == .picker)
                .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                .accessibilityAddTraits(.isHeader)
            HStack {
                if machine.page == .importGame, machine.canMove(to: .picker) {
                    CYBareBackButton(label: "templateExternalGame.back") {
                        linkFocused = false
                        machine.back()
                    }
                    .accessibilityIdentifier("templateExternalGame.back")
                    .transition(.opacity)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, CYDS.Space.x2)
    }

    private var titleKey: LocalizedStringKey {
        switch machine.page {
        case .picker: return "templateExternalGame.title.picker"
        case .importGame, .result: return "templateExternalGame.title.import"
        }
    }

    private var categoryRail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CYDS.Space.x2) {
                ForEach(TemplateGameplayPickerSheet.Category.allCases.filter { value in value == .all || items.contains { $0.category == value } }) { value in
                    let count = value == .all ? items.count : items.filter { $0.category == value }.count
                    CYFilterChip(verbatim: value.label, systemImage: value.systemImage, count: count, isSelected: category == value) {
                        withAnimation(reduceMotion ? nil : CYMotion.snappy) { category = value }
                    }
                    .accessibilityIdentifier("templateExternalGame.category." + value.id)
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
        }
    }

    // MARK: Pages

    @ViewBuilder
    private func pageContent(_ page: TemplateExternalGameImportMachine.Page) -> some View {
        switch page {
        case .picker: pickerPage
        case .importGame: importPage
        case .result: resultPage
        }
    }

    private var pickerPage: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: CYDS.Space.x3), GridItem(.flexible(), spacing: CYDS.Space.x3)],
                  spacing: CYDS.Space.x3) {
            ForEach(visibleItems) { item in
                TemplateGameplayCatalogCard(item: item, isSelected: machine.pickerSelection == item.id && !item.isInfoOnly,
                                            locked: locked) {
                    machine.pickerSelection = item.id
                    selectTick += 1
                }
            }
        }
        .padding(.vertical, CYDS.Space.x1)
        .accessibilityIdentifier("templateExternalGame.picker.grid")
    }

    private var importPage: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            CYSegmented([
                CYSegment(TemplateExternalGameImportMachine.Source.link, "templateExternalGame.source.link"),
                CYSegment(TemplateExternalGameImportMachine.Source.scan, "templateExternalGame.source.scan"),
                CYSegment(TemplateExternalGameImportMachine.Source.file, "templateExternalGame.source.file"),
            ], selection: Binding(get: { machine.source }, set: { next in
                withAnimation(reduceMotion ? nil : CYMotion.smooth) { machine.selectSource(next) }
            }))
            .accessibilityIdentifier("templateExternalGame.source")

            Group {
                switch machine.source {
                case .link: linkField
                case .scan: sourceHint("qrcode.viewfinder", "templateExternalGame.scan.hint")
                case .file: sourceHint("doc.zipper", "templateExternalGame.file.hint")
                }
            }
            .id(machine.source)
            .transition(.cyBlurSwap(reduceMotion: reduceMotion))

            if machine.linkProblem == .notHTTPS {
                problemLine("templateExternalGame.problem.https")
            } else if machine.phase == .rejected {
                problemLine("templateExternalGame.problem.payment")
            }

            Label("templateExternalGame.import.note", systemImage: "checkmark.shield")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .padding(.vertical, CYDS.Space.x1)
        .disabled(machine.isBusy || locked)
    }

    private var linkField: some View {
        TextField("templateExternalGame.link.prompt", text: Binding(get: { machine.link }, set: { machine.editLink($0) }))
            .cyText(.body)
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .focused($linkFocused)
            .onSubmit { tapFooter() }
            .padding(.horizontal, CYDS.Space.x4)
            .frame(minHeight: CYDS.Size.button)
            .background(machine.linkProblem == nil && machine.phase != .rejected ? CYDS.Tone.raised : CYDS.Tone.fieldError,
                        in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .accessibilityLabel(Text("templateExternalGame.source.link"))
            .accessibilityIdentifier("templateExternalGame.link")
    }

    private func sourceHint(_ symbol: String, _ key: LocalizedStringKey) -> some View {
        HStack(spacing: CYDS.Space.x3) {
            Image(systemName: symbol)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .frame(width: 44, height: 44)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(key)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                if !machine.origin.isEmpty, machine.source != .link {
                    Text(verbatim: machine.origin)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func problemLine(_ key: LocalizedStringKey) -> some View {
        Label(key, systemImage: "exclamationmark.circle.fill")
            .cyText(.caption, weight: .medium)
            .foregroundStyle(CYDS.Tone.danger)
            .transition(.cyBlurSwap(reduceMotion: reduceMotion))
            .accessibilityIdentifier("templateExternalGame.problem")
    }

    private var resultPage: some View {
        VStack(spacing: CYDS.Space.x3) {
            if let game {
                TemplateExternalGameCover(size: 132, glows: true)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { coverFrame = $0 }
                    .rotation3DEffect(.degrees(machine.page == .result || reduceMotion ? 0 : -70), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                    .scaleEffect(machine.page == .result || reduceMotion ? 1 : 0.7)
                    .animation(reduceMotion ? nil : CYMotion.morph, value: machine.page)
                Text(verbatim: game.name)
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Text("templateExternalGame.meta \(game.version) \(TemplateExternalGameSizeText.megabytes(game.packageBytes))")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CYDS.Space.x1)
        .accessibilityIdentifier("templateExternalGame.result")
    }

    // MARK: The one button

    private enum FooterLook: Equatable {
        case pickerNext, pickerDone
        case machine(TemplateExternalGameImportMachine.Button)
    }

    private var footerLook: FooterLook {
        guard machine.page == .picker else { return .machine(machine.button) }
        if selectedItem?.payload == .externalGame, !hasImportedGame { return .pickerNext }
        return .pickerDone
    }

    private var footerEnabled: Bool {
        guard !locked else { return false }
        switch footerLook {
        case .pickerNext, .pickerDone: return selectedItem.map { !$0.isInfoOnly } ?? false
        case .machine: return machine.buttonEnabled
        }
    }

    private var footerLabelKey: LocalizedStringKey {
        switch footerLook {
        case .pickerNext: return "templateExternalGame.button.next"
        case .pickerDone, .machine(.done), .machine(.hidden): return "templateExternalGame.button.done"
        case .machine(.read): return "templateExternalGame.button.read"
        case .machine(.openScanner): return "templateExternalGame.button.scan"
        case .machine(.chooseFile): return "templateExternalGame.button.file"
        case .machine(.reading): return "templateExternalGame.button.reading"
        case .machine(.checking): return "templateExternalGame.button.checking"
        case .machine(.accepted): return "templateExternalGame.button.accepted"
        case .machine(.retry): return "templateExternalGame.button.retry"
        }
    }

    /// Changes only when the label does, so the reading percentage does not re-run the label swap.
    private var footerLabelID: String {
        switch footerLook {
        case .machine(.reading): return "reading"
        default: return String(describing: footerLook)
        }
    }

    private var footerSymbol: String? {
        switch footerLook {
        case .machine(.accepted): return "checkmark"
        case .machine(.retry): return "arrow.clockwise"
        default: return nil
        }
    }

    private var footerFill: Double {
        switch footerLook {
        case .machine(.reading(let progress)): return progress
        case .machine(.checking): return 1
        default: return 0
        }
    }

    private var footerBackground: Color {
        if case .machine(.accepted) = footerLook { return CYDS.Tone.success }
        return footerEnabled || machine.isBusy ? CYDS.Tone.accent : CYDS.Tone.disabledFill
    }

    private var footerButton: some View {
        Button(action: tapFooter) {
            ZStack {
                GeometryReader { proxy in
                    Capsule(style: .continuous)
                        .fill(CYDS.Tone.onAccent.opacity(0.18))
                        .frame(width: proxy.size.width * footerFill)
                }
                HStack(spacing: CYDS.Space.x2) {
                    if machine.phase == .checking {
                        ProgressView()
                            .tint(CYDS.Tone.onAccent)
                    }
                    if let footerSymbol {
                        Image(systemName: footerSymbol)
                            .cyText(.bodyMedium, weight: .bold)
                    }
                    Text(footerLabelKey)
                        .cyText(.bodyMedium, weight: .semibold)
                        .lineLimit(1)
                }
                .id(footerLabelID)
                .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                .foregroundStyle(footerEnabled || machine.isBusy || machine.phase == .accepted ? CYDS.Tone.onAccent : CYDS.Tone.text2)
            }
            .frame(maxWidth: .infinity, minHeight: CYDS.Size.button)
            .background(footerBackground, in: Capsule(style: .continuous))
            .clipShape(Capsule(style: .continuous))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        // Not `.disabled`: the system would grey the fill while it reads and checks. Taps are gated here and in
        // `tapFooter`; the idle look already shows the disabled fill.
        .allowsHitTesting(footerEnabled)
        .accessibilityRespondsToUserInteraction(footerEnabled)
        .animation(reduceMotion ? nil : CYMotion.smooth, value: footerLook)
        .accessibilityIdentifier("templateExternalGame.button")
    }

    private func tapFooter() {
        guard footerEnabled else { return }
        linkFocused = false
        if machine.page == .picker {
            confirmPicker()
        } else {
            let effect = machine.tapButton()
            if effect == nil, machine.linkProblem != nil { CYHaptic.error() }
            run(effect)
        }
    }

    private func confirmPicker() {
        guard let item = selectedItem, !item.isInfoOnly else { return }
        guard item.payload == .externalGame else {
            applyItem(item)
            isPresented = false
            return
        }
        switch machine.confirmPicker(hasImportedGame: hasImportedGame) {
        case .importGame:
            selectTick += 1
        case .close:
            keepExternal()
            isPresented = false
        case .nothing:
            break
        }
    }

    private func run(_ effect: TemplateExternalGameImportMachine.Effect?) {
        switch effect {
        case .read(_, let origin)?: startReading(origin)
        case .pick(.scan)?: scanning = true
        case .pick(.file)?: choosingFile = true
        case .pick(.link)?, nil: break
        case .finish?:
            guard let game else { return }
            finish(Finish(game: game, coverFrame: coverFrame))
            isPresented = false
        }
    }

    /// LOCAL STUB timing (see `TemplateExternalGameStubReader`): fill the button, check, then accept or reject.
    private func startReading(_ origin: String) {
        readTask?.cancel()
        readTask = Task { @MainActor in
            for progress in TemplateExternalGameStubReader.progressTicks {
                try? await Task.sleep(nanoseconds: TemplateExternalGameStubReader.tickNanoseconds)
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : CYMotion.smooth) { machine.readProgress(progress) }
            }
            machine.readFinished()
            try? await Task.sleep(nanoseconds: TemplateExternalGameStubReader.checkNanoseconds)
            guard !Task.isCancelled else { return }
            switch TemplateExternalGameStubReader.read(origin: origin) {
            case .accepted(let value):
                game = value
                machine.checkFinished(accepted: true)
                CYHaptic.success()
                try? await Task.sleep(nanoseconds: 900_000_000)
                guard !Task.isCancelled else { return }
                machine.settle()
            case .rejectedPaymentCode:
                machine.checkFinished(accepted: false)
                CYHaptic.error()
            }
        }
    }
}

/// The game's cover: the prototype's orange tile with the cat mark (see `CYGameCoverArt`).
struct TemplateExternalGameCover: View {
    let size: CGFloat
    var glows = false

    var body: some View {
        CYGameCoverArt(size: size, glows: glows)
    }
}

// MARK: - Gameplay card block

/// 游戏 / 过关分数 / 按这份配置试玩 / 结果反馈, inside the editor's gameplay card when the gameplay is 外部游戏.
@MainActor struct TemplateExternalGameplaySection: View {
    let external: TemplateExternalGameDraft
    let editable: Bool
    /// The cover is flying in; the row shows it once it lands.
    let coverHidden: Bool
    let setPassScore: (Int) -> Void
    let importGame: () -> Void
    let tryPlay: () -> Void
    /// 成功反馈 / 失败反馈 switch and text.
    let setFeedbackOn: (TemplateExternalGamePassScore.Outcome, Bool) -> Void
    let setFeedbackText: (TemplateExternalGamePassScore.Outcome, String) -> Void
    let coverFrame: (CGRect) -> Void

    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            gameRow
            divider
            passScore
            divider
            Button(action: tryPlay) {
                Label("templateExternalGame.tryPlay", systemImage: "play.fill")
                    .cyText(.bodyMedium, weight: .semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary, .l))
            .disabled(external.game == nil)
            .accessibilityIdentifier("templateExternalGame.tryPlay")
            divider
            feedbackSteps
            feedbackForm(.success)
            feedbackForm(.failure)
        }
        .animation(reduceMotion ? nil : CYMotion.smooth, value: external.successFeedback != nil)
        .animation(reduceMotion ? nil : CYMotion.smooth, value: external.failureFeedback != nil)
    }

    private var divider: some View {
        Divider().overlay(CYDS.Tone.hairline.opacity(0.35))
    }

    private var gameRow: some View {
        HStack(spacing: CYDS.Space.x3) {
            Group {
                if external.game != nil {
                    TemplateExternalGameCover(size: 38)
                        .opacity(coverHidden ? 0 : 1)
                } else {
                    Image(systemName: "shippingbox")
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text2)
                        .frame(width: 38, height: 38)
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                        .accessibilityHidden(true)
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { coverFrame($0) }

            VStack(alignment: .leading, spacing: 2) {
                Text("templateExternalGame.game")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                if let game = external.game {
                    Text(verbatim: game.name)
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(1)
                    Text("templateExternalGame.meta \(game.version) \(TemplateExternalGameSizeText.megabytes(game.packageBytes))")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                } else {
                    Text("templateExternalGame.game.missing")
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.danger)
                }
            }
            Spacer(minLength: CYDS.Space.x2)
            Button(action: importGame) {
                Text(external.game == nil ? LocalizedStringKey("templateExternalGame.game.import") : LocalizedStringKey("templateExternalGame.game.replace"))
                    .cyText(.caption, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(.horizontal, CYDS.Space.x3)
                    .frame(minHeight: CYDS.Size.chip)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!editable)
            .accessibilityIdentifier("templateExternalGame.game.import")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("templateExternalGame.gameRow")
    }

    private var passScore: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("templateExternalGame.passScore")
                .cyText(.bodyMedium, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
            CYSegmented(TemplateExternalGamePassScore.options.map { CYSegment($0, verbatim: String($0)) },
                        selection: Binding(get: { external.passScore }, set: setPassScore))
                .disabled(!editable)
                .accessibilityIdentifier("templateExternalGame.passScore")
            Text("templateExternalGame.passScore.rule \(external.passScore)")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : CYMotion.snappy, value: external.passScore)
        }
    }

    /// The prototype's three steps (import.html v5 `.fbsteps`): plain grey numbers, 14 pt text.
    private var feedbackSteps: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("templateExternalGame.feedback")
                .cyText(.bodyMedium, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
                .accessibilityAddTraits(.isHeader)
            step(1, "templateExternalGame.feedback.step1")
            step(2, "templateExternalGame.feedback.step2")
            step(3, "templateExternalGame.feedback.step3")
        }
    }

    /// import.html v5 `.line` + `.fbbody`: a hairline, the label and its switch; switched on, the text box and an
    /// image tile underneath.
    private func feedbackForm(_ outcome: TemplateExternalGamePassScore.Outcome) -> some View {
        let success = outcome == .success
        let text = external.feedback(for: outcome)
        return VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            divider
            Toggle(isOn: Binding(get: { text != nil }, set: { setFeedbackOn(outcome, $0) })) {
                Text(success ? LocalizedStringKey("templateExternalGame.feedback.success") : LocalizedStringKey("templateExternalGame.feedback.failure"))
                    .cyText(.bodyCompact, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text)
            }
            .frame(minHeight: 44)
            .disabled(!editable)
            .accessibilityIdentifier(success ? "templateExternalGame.feedback.success" : "templateExternalGame.feedback.failure")
            if let text {
                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                    TextField(success ? LocalizedStringKey("templateExternalGame.feedback.success.prompt") : LocalizedStringKey("templateExternalGame.feedback.failure.prompt"),
                              text: Binding(get: { text }, set: { setFeedbackText(outcome, $0) }), axis: .vertical)
                        .cyText(.bodyCompact)
                        .lineLimit(2...6)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 11)
                        .frame(minHeight: 64, alignment: .topLeading)
                        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                        .disabled(!editable)
                        .accessibilityIdentifier(success ? "templateExternalGame.feedback.success.text" : "templateExternalGame.feedback.failure.text")
                    TemplateExternalGameFeedbackImages(outcome: outcome, editable: editable)
                }
                .transition(.cyBlurSwap(reduceMotion: reduceMotion))
            }
        }
    }

    private func step(_ number: Int, _ key: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYDS.Space.x2) {
            Text(verbatim: String(number))
                .cyText(.bodyCompact, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(width: 16, alignment: .leading)
                .accessibilityHidden(true)
            Text(key)
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The feedback's image row (import.html v5 `.imgs` / `.imgadd`): a 64 pt add tile, then the chosen pictures.
/// LOCAL ONLY: there is no upload route for external-game feedback yet, so pictures stay in this view and are not
/// saved with the draft.
@MainActor private struct TemplateExternalGameFeedbackImages: View {
    let outcome: TemplateExternalGamePassScore.Outcome
    let editable: Bool

    @State private var items: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []

    var body: some View {
        HStack(spacing: CYDS.Space.x2) {
            ForEach(images.indices, id: \.self) { index in
                Image(uiImage: images[index])
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                    .accessibilityHidden(true)
            }
            if images.count < 3 {
                PhotosPicker(selection: $items, maxSelectionCount: 3, matching: .images) {
                    Image(systemName: "plus")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text3)
                        .frame(width: 64, height: 64)
                        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
                }
                .buttonStyle(.plain)
                .disabled(!editable)
                .accessibilityLabel(Text(outcome == .success ? LocalizedStringKey("templateExternalGame.feedback.success.image") : LocalizedStringKey("templateExternalGame.feedback.failure.image")))
                .accessibilityIdentifier(outcome == .success ? "templateExternalGame.feedback.success.image" : "templateExternalGame.feedback.failure.image")
            }
            Spacer(minLength: 0)
        }
        .onChange(of: items) { _, picked in
            Task { @MainActor in
                var loaded: [UIImage] = []
                for item in picked {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) { loaded.append(image) }
                }
                images = loaded
            }
        }
    }
}

// MARK: - 工具与高级设置

/// 游戏能用的 (存档 / 震动), 适合年龄 and 所需材料, at the top of 工具与高级设置 for an external game.
@MainActor struct TemplateExternalGameAdvancedFields: View {
    @ObservedObject var model: TemplateAuthoringModel

    var body: some View {
        if let external = model.draft.externalGame {
            TemplateGlassModuleCard {
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    Text("templateExternalGame.permissions")
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .accessibilityAddTraits(.isHeader)
                    Toggle("templateExternalGame.permission.save", isOn: binding(\.allowsSave, external))
                        .cyText(.body)
                        .accessibilityIdentifier("templateExternalGame.permission.save")
                    Toggle("templateExternalGame.permission.haptics", isOn: binding(\.allowsHaptics, external))
                        .cyText(.body)
                        .accessibilityIdentifier("templateExternalGame.permission.haptics")
                    Divider().overlay(CYDS.Tone.hairline.opacity(0.35))
                    Text("templateExternalGame.age")
                        .cyText(.bodyMedium, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                    CYSegmented(ExternalGameContentRating.allCases.map { CYSegment($0, verbatim: $0.rawValue) },
                                selection: binding(\.ageRating, external))
                        .accessibilityIdentifier("templateExternalGame.age")
                    Divider().overlay(CYDS.Tone.hairline.opacity(0.35))
                    TemplateAuthoringField("requiredMaterials", text: model.optional(\.requiredMaterials))
                }
                .disabled(!model.canEdit)
            }
            .accessibilityIdentifier("templateExternalGame.advanced")
        }
    }

    private func binding<Value>(_ path: WritableKeyPath<TemplateExternalGameDraft, Value>, _ external: TemplateExternalGameDraft) -> Binding<Value> {
        Binding(get: { model.draft.externalGame?[keyPath: path] ?? external[keyPath: path] }, set: { value in
            model.updateExternalGame { $0[keyPath: path] = value }
        })
    }
}

// MARK: - 试玩 (stub game)

/// 按这份配置试玩. LOCAL STUB: the imported game cannot run yet, so a stand-in round lets the author check the
/// 过关分数 rule: tap to score, end the round, see 成功 or 失败 as a player would.
@MainActor struct TemplateExternalGameStubPlay: View {
    let game: TemplateExternalGameDraft.Game
    let passScore: Int
    /// The author's 成功反馈 / 失败反馈 text for an outcome, nil when switched off.
    var feedback: (TemplateExternalGamePassScore.Outcome) -> String? = { _ in nil }
    let close: () -> Void

    @QuestifyReduceMotion private var reduceMotion
    @State private var score = 0
    @State private var outcome: TemplateExternalGamePassScore.Outcome?

    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            Text("templateExternalGame.stubPlay.badge")
                .cyText(.micro, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x3)
                .padding(.vertical, CYDS.Space.x1)
                .background(CYDS.Tone.raised, in: Capsule())
            TemplateExternalGameCover(size: 72)
            Text(verbatim: game.name)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
            Text("templateExternalGame.stubPlay.pass \(passScore)")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            Text(verbatim: String(score))
                .cyText(.display)
                .foregroundStyle(CYDS.Tone.text)
                .contentTransition(.numericText(value: Double(score)))
                .animation(reduceMotion ? nil : CYMotion.snappy, value: score)
                .accessibilityIdentifier("templateExternalGame.stubPlay.score")
            if let outcome {
                Label(outcome == .success ? LocalizedStringKey("templateExternalGame.stubPlay.success") : LocalizedStringKey("templateExternalGame.stubPlay.failure"),
                      systemImage: outcome == .success ? "checkmark.seal.fill" : "xmark.seal.fill")
                    .cyText(.bodyMedium, weight: .semibold)
                    .foregroundStyle(outcome == .success ? CYDS.Tone.success : CYDS.Tone.danger)
                    .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                    .accessibilityIdentifier("templateExternalGame.stubPlay.outcome")
                if let text = feedback(outcome), !text.isEmpty {
                    Text(verbatim: text)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                        .multilineTextAlignment(.center)
                        .transition(.cyBlurSwap(reduceMotion: reduceMotion))
                        .accessibilityIdentifier("templateExternalGame.stubPlay.feedback")
                }
                Button {
                    withAnimation(reduceMotion ? nil : CYMotion.smooth) { score = 0; self.outcome = nil }
                } label: { Text("templateExternalGame.stubPlay.again").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.secondary, .l))
            } else {
                Button { score += 1 } label: { Text("templateExternalGame.stubPlay.score").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary, .l))
                    .sensoryFeedback(.selection, trigger: score)
                    .accessibilityIdentifier("templateExternalGame.stubPlay.add")
                Button {
                    let result = TemplateExternalGamePassScore.outcome(score: score, passScore: passScore)
                    withAnimation(reduceMotion ? nil : CYMotion.smooth) { outcome = result }
                    if result == .success { CYHaptic.success() } else { CYHaptic.warning() }
                } label: { Text("templateExternalGame.stubPlay.end").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.secondary, .l))
                    .accessibilityIdentifier("templateExternalGame.stubPlay.end")
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYDS.Tone.bg.ignoresSafeArea())
    }
}
