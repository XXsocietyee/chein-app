import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
import UniformTypeIdentifiers
#if canImport(PhotosUI)
import PhotosUI
#endif

// u3 · 导入游戏 (game-import) — see U3GameImportModel.swift for the flow, data and copy.
// 1 选来源 → 2 读取 (scan light, steps tick off as they really finish) → 3 看看对不对 (cover grows into the header) →
// confirm (.alert) → 已放进「我的游戏」; failure = .confirmationDialog with 换一个. Every container is a system one:
// system back (no hand-drawn ✕), .sheet with Cancel/Close leading and Done trailing, .alert, .confirmationDialog,
// .fileImporter, PhotosPicker, PasteButton.

enum U3GameImportSheet: String, Identifiable {
    case link, name, desc, type, shots, scan
    var id: String { rawValue }
}

enum U3GameImportStepState: Equatable { case done, running, waiting, failed }

struct U3GameImportScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Namespace private var coverSpace

    @State private var phase: U3GameImportPhase
    @State private var draft: U3GameImportDraft
    @State private var finished: Set<U3GameImportStep> = []
    @State private var fromFile = false
    @State private var uploadPercent = 0
    @State private var scanEnded = false
    @State private var sheet: U3GameImportSheet?
    @State private var confirmShown = false
    @State private var failShown = false
    @State private var coverChoice = false
    @State private var trialShown = false
    @State private var importing = false
    @State private var submitting = false
    @State private var importFailed = false
    @State private var lastSource: U3GameImportSource?
    @State private var readTask: Task<Void, Never>?
    /// The current read. A result, progress or delayed move from an older read (cancelled, restarted) is dropped.
    @State private var readID = UUID()
    @State private var pushed: L18Route?
    @State private var ticks = 0
    @State private var successes = 0
    @State private var errors = 0
    #if canImport(PhotosUI)
    @State private var picking = false
    @State private var pickedPhoto: PhotosPickerItem?
    #endif

    init(state: String) {
        self.state = state
        let p = U3GameImportPhase(state: state)
        _phase = State(initialValue: p)
        _draft = State(initialValue: U3GameImportStart.draft(p, .zh))
        _finished = State(initialValue: p == .checking ? [.open, .cover] : p == .reading ? [.open] : [])
        _fromFile = State(initialValue: p == .uploading || p == .uploadFailed)
        _uploadPercent = State(initialValue: p == .uploadFailed ? 63 : 0)
    }

    private var data: U3GameImportData? { CheinData.resolve(U3GameImportData.self) }
    /// A live source, or samples (DEBUG while `CheinData.samplesAllowed`). Otherwise: import is not open yet.
    private var available: Bool { data != nil || U3GameImportStart.samples }
    private var motion: Animation? { reduceMotion ? nil : CheinMotion.push }
    private var canTrial: Bool { data?.u3CanTrial ?? true }
    private var canScan: Bool { data?.u3CanScan ?? true }

    var body: some View {
        content
            .background(CheinColor.ground.ignoresSafeArea())
            .navigationTitle(phase.isCheck ? U3GameImportCopy.checkTitle.text(lang) : "")
            .l18TitleMode(large: false)
            .animation(motion, value: phase)
            .sheet(item: $sheet) { kind in sheetView(kind) }
            .alert(U3GameImportCopy.confirmTitle(draft.name).text(lang), isPresented: $confirmShown) {
                Button(U3GameImportCopy.importIt.text(lang)) { submit() }
                Button(U3GameImportCopy.cancel.text(lang), role: .cancel) { if phase == .confirm { go(draft.complete ? .ready : .incomplete) } }
            } message: {
                Text(U3GameImportCopy.onlyYou.text(lang))
            }
            .confirmationDialog(U3GameImportCopy.failTitle.text(lang), isPresented: $failShown, titleVisibility: .visible) {
                Button(U3GameImportCopy.another.text(lang)) { restart() }
                Button(U3GameImportCopy.cancel.text(lang), role: .cancel) {}
            } message: {
                Text(U3GameImportCopy.failMessage.text(lang))
            }
            .confirmationDialog(U3GameImportCopy.cover.text(lang), isPresented: $coverChoice, titleVisibility: .visible) {
                #if canImport(PhotosUI)
                Button(U3GameImportCopy.fromAlbum.text(lang)) { picking = true }
                #endif
                if let first = draft.shots.first {
                    Button(U3GameImportCopy.useShot.text(lang)) { draft.cover = first; settle() }
                }
                Button(U3GameImportCopy.cancel.text(lang), role: .cancel) {}
            }
            #if canImport(PhotosUI)
            .photosPicker(isPresented: $picking, selection: $pickedPhoto, matching: .images)
            .onChange(of: pickedPhoto) { _, item in useCoverPhoto(item) }
            #endif
            // 选择文件: the system document picker (Files, iCloud Drive, recents), as before.
            .fileImporter(isPresented: $importing, allowedContentTypes: [.zip, .archive]) { result in
                guard case .success(let url) = result else { return }
                startRead(.file(url))
            }
            .fullScreenCover(isPresented: $trialShown) { trialView }
            .l18SwipeGuard(sheet == nil && !confirmShown && !failShown)
            .cheinHaptic(.light, trigger: ticks)
            .cheinHaptic(.success, trigger: successes)
            .cheinHaptic(.error, trigger: errors)
            .onAppear(perform: appear)
            .onChange(of: state) { _, new in reset(to: U3GameImportPhase(state: new)) }
            .onDisappear { readTask?.cancel() }
            .accessibilityIdentifier("game-import")
            .l18Push($pushed)
    }

    @ViewBuilder private var content: some View {
        if !available {
            // No live provider and no samples (Release): never a fake import.
            CheinUnavailable(actionTitle: L18Copy.back) { leave() }
        } else if phase == .signedOut {
            L18Cuv.signedOut { pushed = L18Route("login") }
        } else if phase == .done {
            donePage.transition(.opacity)
        } else if phase.isCheck {
            checkPage
        } else if phase.isReading {
            readingPage
        } else {
            sourcePage
        }
    }

    // MARK: 1 · 选来源

    private var sourcePage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                U3GameImportFly()
                Text(U3GameImportCopy.headline.text(lang))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side + 4)
                    .accessibilityAddTraits(.isHeader)
                Text(U3GameImportCopy.sub.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side + 4)
                    .padding(.top, 4)
                    .padding(.bottom, CheinRadius.xs)
                VStack(spacing: CheinRadius.s) {
                    U3GameImportSourceRow(icon: "link", title: U3GameImportCopy.pasteLink) { sheet = .link }
                    if canScan {
                        U3GameImportSourceRow(icon: "qrcode", title: U3GameImportCopy.scan) { sheet = .scan }
                    }
                    U3GameImportSourceRow(icon: "doc", title: U3GameImportCopy.file) { importing = true }
                }
                .padding(.horizontal, CheinSpace.side)
                Text(U3GameImportCopy.rights.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CheinSpace.side * 2)
                    .padding(.vertical, CheinSpace.side)
            }
        }
    }

    // MARK: 2 · 读取

    private var readingPage: some View {
        let halted = phase == .failed || phase == .uploadFailed
        return ScrollView {
            VStack(spacing: 0) {
                U3GameImportScan(cover: finished.contains(.cover) ? draft.cover : nil, ended: scanEnded, halted: halted)
                    .u3CoverMatch(coverSpace, active: !reduceMotion)
                    .padding(.top, CheinSpace.side + 10)
                Text((phase == .failed ? U3GameImportCopy.unreadable : phase == .uploadFailed ? U3GameImportCopy.notUploaded : U3GameImportCopy.reading).text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.top, CheinRadius.l)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: CheinRadius.m + 4) {
                    U3GameImportStepRow(state: stepState(.open), title: fromFile ? U3GameImportCopy.openFile : U3GameImportCopy.openLink,
                                        percent: fromFile && stepState(.open) != .done ? uploadPercent : nil)
                    U3GameImportStepRow(state: stepState(.cover), title: U3GameImportCopy.findCover)
                    U3GameImportStepRow(state: stepState(.playable), title: U3GameImportCopy.checkPlay)
                }
                .frame(maxWidth: 300, alignment: .leading)
                .padding(.top, CheinRadius.l + 4)
                .padding(.horizontal, CheinSpace.side * 2)
            }
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameImportDock {
                VStack(spacing: CheinRadius.s) {
                    if phase == .failed {
                        CheinCapsuleButton(U3GameImportCopy.another.text(lang), haptic: .light) { restart() }
                    } else if phase == .uploadFailed {
                        CheinCapsuleButton(U3GameImportCopy.retry.text(lang), haptic: .light) { retry() }
                    }
                    U3GameImportTextButton(title: U3GameImportCopy.cancel) { cancelRead() }
                }
            }
        }
    }

    private func stepState(_ step: U3GameImportStep) -> U3GameImportStepState {
        if phase == .failed || phase == .uploadFailed { return step == .open ? .failed : .waiting }
        if finished.contains(step) { return .done }
        let firstOpen = U3GameImportStep.allCases.first { !finished.contains($0) }
        return firstOpen == step ? .running : .waiting
    }

    // MARK: 3 · 看看对不对

    private var checkPage: some View {
        ScrollView {
            VStack(spacing: CheinRadius.m - 2) {
                coverHeader
                    .u3CoverMatch(coverSpace, active: !reduceMotion)
                GameImportGroupCard {
                    Button { sheet = .type } label: {
                        U3GameImportValueRow(title: U3GameImportCopy.type, value: U3GameImportRules.typeLabel(draft, lang))
                    }
                    .buttonStyle(GameImportRowStyle())
                    GameImportRowDivider()
                    Button { sheet = .desc } label: {
                        U3GameImportTextRow(title: U3GameImportCopy.desc, text: draft.desc)
                    }
                    .buttonStyle(GameImportRowStyle())
                }
                .padding(.horizontal, -CheinSpace.side)
                GameImportGroupCard {
                    Button { sheet = .shots } label: {
                        U3GameImportValueRow(title: U3GameImportCopy.shots, value: draft.shots.isEmpty ? nil : "\(draft.shots.count)")
                    }
                    .buttonStyle(GameImportRowStyle())
                    if !draft.shots.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 5) {
                                ForEach(Array(draft.shots.enumerated()), id: \.offset) { index, path in
                                    Button { sheet = .shots } label: {
                                        U3GameImportPicture(path: path)
                                            .frame(width: 104, height: 104)
                                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                                    }
                                    .buttonStyle(L18PressStyle())
                                    .accessibilityLabel("\(U3GameImportCopy.shots.text(lang)) \(index + 1)")
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, CheinSpace.side)
                        }
                    }
                }
                .padding(.horizontal, -CheinSpace.side)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .padding(.bottom, CheinSpace.side)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameImportDock {
                VStack(spacing: CheinRadius.s) {
                    ViewThatFits(in: .horizontal) {
                        U3GameImportSplit { footButtons }
                        VStack(spacing: CheinRadius.s) { footButtons }
                    }
                    Text((importFailed ? U3GameImportCopy.importFailed : U3GameImportCopy.onlyYou).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    @ViewBuilder private var footButtons: some View {
        if canTrial {
            CheinCapsuleButton(U3GameImportCopy.trial.text(lang), kind: .secondary, systemImage: "play.fill", haptic: .light) { trialShown = true }
        }
        CheinCapsuleButton(U3GameImportCopy.importIt.text(lang), isLoading: submitting) {
            if draft.complete { confirmShown = true } else { errors += 1 }
        }
        .disabled(!draft.complete || submitting)
    }

    private var coverHeader: some View {
        Color.clear
            .aspectRatio(370 / 290, contentMode: .fit)
            .overlay {
                Button { coverChoice = true } label: {
                    ZStack {
                        CheinColor.raised
                        if let cover = draft.cover {
                            U3GameImportPicture(path: cover)
                        } else {
                            VStack(spacing: CheinRadius.xs) {
                                Image(systemName: "photo").font(.chein(.title1))
                                Text(U3GameImportCopy.addCover.text(lang)).font(.chein(.body))
                            }
                            .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                }
                .buttonStyle(L18PressStyle(scale: 0.99))
                .accessibilityLabel(U3GameImportCopy.cover.text(lang))
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [CheinColor.ground.opacity(0), CheinColor.ground.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                    .frame(maxHeight: .infinity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: CheinRadius.s) {
                    Button { sheet = .name } label: {
                        Text(draft.name.isEmpty ? U3GameImportCopy.namePrompt.text(lang) : draft.name)
                            .font(.chein(.title1, weight: .bold))
                            .foregroundStyle(draft.name.isEmpty ? CheinColor.textSecondary : CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    Button { sheet = .name } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.raised, in: Circle())
                    }
                    .buttonStyle(L18PressStyle())
                    .accessibilityLabel(U3GameImportCopy.editName.text(lang))
                }
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.bottom, CheinSpace.side + 2)
            }
            .clipShape(CheinRadius.continuous(32))
    }

    // MARK: Done (the 12-17 result)

    private var donePage: some View {
        ScrollView {
            VStack(spacing: 0) {
                U3GameImportCoverOrGrey(path: draft.cover)
                    .frame(width: 150, height: 150)
                    .clipShape(CheinRadius.continuous(36))
                    .accessibilityLabel(draft.name)
                    .padding(.top, CheinRadius.l + 8)
                Text(U3GameImportCopy.doneTitle.text(lang))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.top, CheinRadius.l)
                    .accessibilityAddTraits(.isHeader)
                Text(U3GameImportCopy.nameLine(draft.name).text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
                GameImportGroupCard {
                    U3GameImportDoneRow(icon: "checkmark", title: U3GameImportCopy.imported, detail: U3GameImportCopy.onlyYou, dim: false)
                    GameImportRowDivider(inset: CheinSpace.side + 36)
                    U3GameImportDoneRow(icon: "clock", title: U3GameImportCopy.review, detail: U3GameImportCopy.reviewTime, dim: false)
                    GameImportRowDivider(inset: CheinSpace.side + 36)
                    U3GameImportDoneRow(icon: "circle", title: U3GameImportCopy.approved, detail: U3GameImportCopy.approvedUse, dim: true)
                }
                .padding(.top, CheinRadius.l)
            }
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GameImportDock {
                VStack(spacing: CheinRadius.s) {
                    CheinCapsuleButton(U3GameImportCopy.makeTemplate.text(lang)) {
                        pushed = L18Route("template-editor", params: ["game": "import"])
                    }
                    U3GameImportTextButton(title: U3GameImportCopy.finish) { leave() }
                }
            }
        }
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ kind: U3GameImportSheet) -> some View {
        switch kind {
        case .link:
            U3GameImportLinkSheet { link in
                sheet = nil
                startRead(.link(link))
            }
        case .scan:
            if let data {
                // Live: the provider's scanner, or the honest unavailable state; never the sample scanner.
                if let scanner = data.u3ScannerView(onCode: { code in sheet = nil; startRead(.code(code)) }, onClose: { sheet = nil }) {
                    scanner.cheinOwnsNavigation()
                } else {
                    U3GameImportUnavailableSheet { sheet = nil }
                }
            } else {
                #if DEBUG
                U3GameImportSampleScanSheet { code in
                    sheet = nil
                    startRead(.code(code))
                }
                #else
                U3GameImportUnavailableSheet { sheet = nil }
                #endif
            }
        case .name:
            U3GameImportTextSheet(title: U3GameImportCopy.name, prompt: U3GameImportCopy.namePrompt, initial: draft.name,
                                  limit: U3GameImportRules.nameLimit, multiline: false) { value in
                draft.name = value
                settle()
            }
        case .desc:
            U3GameImportTextSheet(title: U3GameImportCopy.desc, prompt: U3GameImportCopy.descPrompt, initial: draft.desc,
                                  limit: U3GameImportRules.descLimit, multiline: true) { value in
                draft.desc = value
                settle()
            }
        case .type:
            U3GameImportTypeSheet(group: draft.group, item: draft.item) { group, item in
                draft.group = group
                draft.item = item
                settle()
            }
        case .shots:
            U3GameImportShotsSheet(shots: draft.shots, upload: data.map { provider -> (Data) async -> String? in { bytes in await provider.u3UploadPicture(bytes) } }) { shots in
                draft.shots = shots
                settle()
            }
        }
    }

    @ViewBuilder private var trialView: some View {
        // The imported game only ever runs in the app's existing sandboxed web view (the provider's runner).
        if let data {
            // Live: the provider's sandboxed runner, or the honest unavailable state; never the sample trial.
            if let runner = data.u3TrialView(ref: draft.ref, onClose: { trialShown = false }) {
                runner
            } else {
                U3GameImportUnavailableSheet { trialShown = false }
            }
        } else {
            #if DEBUG
            U3GameImportSampleTrial(cover: draft.cover) { trialShown = false }
            #else
            U3GameImportUnavailableSheet { trialShown = false }
            #endif
        }
    }

    // MARK: Flow

    private func appear() {
        if let data, !data.u3SignedIn {
            phase = .signedOut
            return
        }
        guard data == nil else {
            // Live: a deep link into a middle state has no source to read; start at the beginning.
            if phase.isReading || phase.isCheck || phase == .done { reset(to: .normal) }
            return
        }
        resumeSample()
    }

    private func reset(to next: U3GameImportPhase) {
        readTask?.cancel()
        readID = UUID()
        phase = next
        draft = U3GameImportStart.draft(next, lang)
        finished = next == .checking ? [.open, .cover] : next == .reading ? [.open] : []
        fromFile = next == .uploading || next == .uploadFailed
        uploadPercent = next == .uploadFailed ? 63 : 0
        scanEnded = false
        importFailed = false
        if data == nil { resumeSample() }
    }

    /// Review panel / previews: each state shows itself and, where it is a moment of the flow, carries on.
    private func resumeSample() {
        #if DEBUG
        guard U3GameImportStart.samples else { return }
        switch phase {
        case .link: sheet = .link
        case .confirm: confirmShown = true
        case .failed: failShown = true
        case .reading, .checking, .uploading:
            let source: U3GameImportSource = fromFile ? .file(URL(fileURLWithPath: "/night-walk")) : .link(draft.link.isEmpty ? U3GameImportSample.link : draft.link)
            lastSource = source
            let id = UUID()
            readID = id
            readTask = Task { @MainActor in
                let result = await U3GameImportSampleReader.read(source, from: finished, reduceMotion: reduceMotion, lang: lang) { apply($0, id: id) }
                guard !Task.isCancelled else { return }
                finish(result, link: draft.link, id: id)
            }
        default: break
        }
        #endif
    }

    private func startRead(_ source: U3GameImportSource) {
        readTask?.cancel()
        lastSource = source
        var fresh = U3GameImportDraft()
        switch source {
        case .link(let v), .code(let v): fresh.link = v
        case .file(let url): fresh.link = url.absoluteString
        }
        draft = fresh
        finished = []
        uploadPercent = 0
        scanEnded = false
        importFailed = false
        if case .file = source { fromFile = true } else { fromFile = false }
        go(fromFile ? .uploading : .reading)
        let link = fresh.link
        let id = UUID()
        readID = id
        readTask = Task { @MainActor in
            let result: U3GameImportReadResult
            if let data {
                result = await data.u3Read(source) { apply($0, id: id) }
            } else {
                #if DEBUG
                result = await U3GameImportSampleReader.read(source, from: [], reduceMotion: reduceMotion, lang: lang) { apply($0, id: id) }
                #else
                result = .unreadable // no live source: the page shows CheinUnavailable before any read can start
                #endif
            }
            guard !Task.isCancelled else { return }
            finish(result, link: link, id: id)
        }
    }

    /// Still the current read, and the page is still on the reading screen (not cancelled, restarted or left).
    private func isCurrent(_ id: UUID) -> Bool { id == readID && phase.isReading }

    private func apply(_ progress: U3GameImportProgress, id: UUID) {
        guard isCurrent(id) else { return }
        switch progress {
        case .uploading(let fraction):
            uploadPercent = max(0, min(100, Int(fraction * 100)))
        case .finished(let step):
            withAnimation(motion) {
                _ = finished.insert(step)
                if step == .cover { phase = .checking }
            }
            ticks += 1
        }
    }

    private func finish(_ result: U3GameImportReadResult, link: String, id: UUID) {
        guard isCurrent(id) else { return }
        switch result {
        case .found(let found):
            var next = U3GameImportDraft(found: found, link: link)
            if next.name.isEmpty { next.name = draft.name }
            draft = next
            finished = Set(U3GameImportStep.allCases)
            scanEnded = true // the pass ends early when reading ends
            if draft.complete { successes += 1 }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: reduceMotion ? 200_000_000 : 420_000_000)
                // 取消 (or a new read) in these 420 ms wins: never open the check with an empty draft.
                guard isCurrent(id) else { return }
                withAnimation(reduceMotion ? .easeOut(duration: 0.25) : .spring(response: 0.5, dampingFraction: 0.86)) {
                    phase = draft.complete ? .ready : .incomplete
                }
            }
        case .unreadable:
            errors += 1
            go(.failed)
            failShown = true
        case .uploadStopped(let percent):
            errors += 1
            uploadPercent = percent
            go(.uploadFailed)
        case .signedOut:
            go(.signedOut)
        }
    }

    private func cancelRead() {
        readTask?.cancel()
        restart()
    }

    private func retry() {
        guard let lastSource else { restart(); return }
        startRead(lastSource)
    }

    private func restart() {
        readTask?.cancel()
        readID = UUID()
        draft = U3GameImportDraft()
        finished = []
        scanEnded = false
        go(.normal)
    }

    /// After an edit: 导入 lights up once name, type, cover and link are all there.
    private func settle() {
        sheet = nil
        importFailed = false
        if phase.isCheck { go(draft.complete ? .ready : .incomplete) }
    }

    private func submit() {
        guard draft.complete else { return }
        guard let data else {
            successes += 1
            go(.done)
            return
        }
        submitting = true
        Task { @MainActor in
            let result = await data.u3Import(draft)
            submitting = false
            switch result {
            case .imported:
                successes += 1
                go(.done)
            case .failed:
                errors += 1
                importFailed = true
                go(draft.complete ? .ready : .incomplete)
            case .signedOut:
                go(.signedOut)
            }
        }
    }

    #if canImport(PhotosUI)
    private func useCoverPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        pickedPhoto = nil
        Task { @MainActor in
            if let data {
                guard let bytes = try? await item.loadTransferable(type: Data.self), let url = await data.u3UploadPicture(bytes) else {
                    errors += 1
                    return
                }
                draft.cover = url
            } else {
                #if DEBUG
                draft.cover = U3GameImportSample.more[0]
                #endif
            }
            settle()
        }
    }
    #endif

    private func go(_ next: U3GameImportPhase) {
        withAnimation(motion) { phase = next }
    }

    private func leave() {
        readTask?.cancel()
        l18Leave(popAction, dismiss)
    }
}

// MARK: - Cover match (step 2 → 3)

extension View {
    /// The cover grows into the header (matched geometry); Reduce Motion: no movement, the views cross-fade.
    @ViewBuilder func u3CoverMatch(_ space: Namespace.ID, active: Bool) -> some View {
        if active {
            matchedGeometryEffect(id: "u3-game-import-cover", in: space)
        } else {
            transition(.opacity)
        }
    }
}

// MARK: - Previews (samples only)

#Preview("导入游戏 · normal") { CheinNavigationRoot { U3GameImportScreen(state: "normal") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · link") { CheinNavigationRoot { U3GameImportScreen(state: "link") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · reading") { CheinNavigationRoot { U3GameImportScreen(state: "reading") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · checking") { CheinNavigationRoot { U3GameImportScreen(state: "checking") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · uploading") { CheinNavigationRoot { U3GameImportScreen(state: "uploading") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · upload-failed") { CheinNavigationRoot { U3GameImportScreen(state: "upload-failed") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · ready") { CheinNavigationRoot { U3GameImportScreen(state: "ready") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · incomplete") { CheinNavigationRoot { U3GameImportScreen(state: "incomplete") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · confirm") { CheinNavigationRoot { U3GameImportScreen(state: "confirm") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · failed") { CheinNavigationRoot { U3GameImportScreen(state: "failed") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · done") { CheinNavigationRoot { U3GameImportScreen(state: "done") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · signed-out") { CheinNavigationRoot { U3GameImportScreen(state: "signed-out") }.preferredColorScheme(.dark) }
#Preview("导入游戏 · filled (编辑信息)") { CheinNavigationRoot { U3GameImportScreen(state: "filled") }.preferredColorScheme(.dark) }
