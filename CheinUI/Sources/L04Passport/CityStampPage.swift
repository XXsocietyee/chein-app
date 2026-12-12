import SwiftUI
import CheinDesign

struct CityStampPage: View {
    let state: String
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var note = ""
    @State private var drag: CGSize = .zero
    @State private var armed = false
    @State private var scratch: CGFloat = 0
    @State private var revealed = false
    @State private var askSettings = false
    @State private var flash = false
    @State private var seeded = false

    init(state: String) {
        self.state = state
        _mode = State(initialValue: state)
    }

    private var limit: Int { 30 }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            switch mode {
            case "cam", "cam-denied": camera
            case "print-empty": emptyPrint
            case "print": ticket
            default: composer
            }
            if askSettings { settingsDialog }
        }
        .onAppear {
            guard seeded == false else { return }
            seeded = true
            note = L04Copy.sampleNote.text(lang)
        }
        .task(id: mode) {
            guard mode == "sending" else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            if Task.isCancelled == false { mode = "print" }
        }
    }

    private var camera: some View {
        ZStack {
            CheinColor.surface.ignoresSafeArea()
            Image(systemName: "camera.viewfinder")
                .font(L04Font(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textTertiary)
            if mode == "cam" {
                VStack {
                    Spacer()
                    Text(L04Copy.aim.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                        .padding(CheinSpace.side)
                        .background(CheinColor.surface, in: Capsule())
                        .padding(.bottom, L04Metric.shutter)
                    HStack {
                        side("arrow.up.left.and.arrow.down.right", L04Copy.fullFinder) {
                            session.say(L04Copy.finderOpened)
                        }
                        Spacer()
                        shutter
                        Spacer()
                        side("arrow.triangle.2.circlepath.camera", L04Copy.flipped) {
                            session.say(L04Copy.flipped)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            } else {
                VStack(spacing: CheinSpace.side) {
                    Text(L04Copy.needCamera.text(lang))
                        .font(.chein(.title3, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                    Text(L04Copy.cameraSettings.text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.center)
                    CheinButton(L04Copy.turnOnSettings.text(lang)) { askSettings = true }
                }
                .padding(CheinSpace.side)
            }
            if flash {
                CheinColor.primaryFill.ignoresSafeArea()
            }
            VStack {
                HStack {
                    Spacer()
                    CheinGlassClose { session.pop() }
                }
                .padding(CheinSpace.side)
                Spacer()
            }
        }
    }

    private func side(_ symbol: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        L04Hit(haptic: .light, action: action) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
        }
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var shutter: some View {
        L04Hit(haptic: .medium) { shoot() } label: {
            Circle()
                .fill(CheinColor.primaryFill)
                .frame(width: L04Metric.shutter, height: L04Metric.shutter)
                .overlay(Circle().stroke(CheinColor.textPrimary, lineWidth: CheinRadius.xs))
        }
        .accessibilityLabel(Text(L04Copy.cityStamp.text(lang)))
    }

    private var composer: some View {
        VStack(spacing: CheinSpace.side) {
            stampNav
            noteCard
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / CheinSpace.sectionTop)))
                .animation(CheinMotion.press, value: drag)
            mailbox
            Text(hint.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
                .padding(.horizontal, CheinSpace.side)
            Spacer(minLength: 0)
            Group {
                if mode == "sending" {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .accessibilityLabel(Text(L04Copy.swapping.text(lang)))
                } else {
                    CheinButton(L04Copy.intoBox.text(lang)) { dropIn() }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var hint: CheinCopy {
        if mode == "sending" { return L04Copy.droppedIn }
        if armed { return L04Copy.releaseDrop }
        return L04Copy.dragHint
    }

    private var stampNav: some View {
        HStack(spacing: CheinSpace.side) {
            CheinBackButton { session.pop() }
            VStack(spacing: CheinRadius.xs) {
                Text(L04Copy.cityStamp.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
                Text(L04Copy.stampNav.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
            }
            .frame(maxWidth: .infinity)
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(L04Copy.leaveLine.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Text("\(min(note.count, limit))/\(limit)")
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                Spacer(minLength: CheinSpace.side)
                L04Hit(haptic: .light) { mode = "cam" } label: {
                    Image(systemName: "camera.fill")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.s))
                }
                .accessibilityLabel(Text(L04Copy.retake.text(lang)))
            }
            Text(L04Copy.sampleHint.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
            CheinField(L04Copy.leaveLine.text(lang), text: $note)
                .onChange(of: note) { _, new in
                    if new.count > limit { note = String(new.prefix(limit)) }
                }
            HStack {
                Text(L04Copy.stampPlace.text(lang))
                Spacer()
                Text(L04Copy.stampWhen.text(lang))
            }
            .font(.chein(.caption))
            .foregroundStyle(CheinColor.textTertiary)
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .gesture(dragNote)
    }

    private var dragNote: some Gesture {
        DragGesture()
            .onChanged { value in
                guard mode == "normal" else { return }
                drag = value.translation
                armed = value.translation.height > L04Metric.drop
            }
            .onEnded { value in
                guard mode == "normal" else { return }
                if value.translation.height > L04Metric.drop {
                    dropIn()
                } else {
                    drag = .zero
                    armed = false
                }
            }
    }

    private var mailbox: some View {
        VStack(spacing: CheinRadius.xs) {
            Image(systemName: "tray.full.fill")
                .font(L04Font(.largeTitle, weight: .bold))
                .foregroundStyle(armed ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(width: L04Metric.tile, height: L04Metric.tile)
                .background(armed ? CheinColor.warning : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel(Text(L04Copy.intoBox.text(lang)))
    }

    private var emptyPrint: some View {
        VStack(spacing: CheinSpace.sectionTop) {
            stampNav
            printer
            Text(L04Copy.noTicket.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
            Text(L04Copy.waitingSwap.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
                .padding(.horizontal, CheinSpace.side)
            Spacer()
            CheinButton(L04Copy.takeAndGo.text(lang)) { session.pop() }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var ticket: some View {
        ScrollView {
            VStack(spacing: CheinSpace.side) {
                stampNav
                printer
                paper
                Text((revealed ? L04Copy.takeHint : L04Copy.scratchLine).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .padding(.horizontal, CheinSpace.side)
                L04BusyButton(title: L04Copy.savePhotos, kind: .secondary, busyTitle: L04Copy.savedPhotos) {
                    session.say(L04Copy.savedPhotos)
                }
                .padding(.horizontal, CheinSpace.side)
                CheinButton(L04Copy.takeAndGo.text(lang), enabled: revealed, haptic: .heavy) {
                    session.seal()
                    session.say(L04Copy.stampSaved)
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(420))
                        session.pop()
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var printer: some View {
        CheinRadius.continuous(CheinRadius.m)
            .fill(CheinColor.surface)
            .frame(height: CheinSpace.rowHeight)
            .padding(.horizontal, L04Metric.tile)
    }

    private var paper: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top) {
                labeled(L04Copy.departed, L04Copy.stampPlace.text(lang))
                Spacer()
                labeled(L04Copy.slipNo, L04Copy.slipNumber.text(lang))
            }
            Divider().overlay(CheinColor.primaryText)
            HStack {
                labeled(L04Copy.signedBy, L04Copy.someone.text(lang))
                Spacer()
                labeled(L04Copy.leftOn, L04Copy.leftWhen.text(lang))
            }
            CheinRadius.continuous(CheinRadius.s)
                .fill(CheinColor.surface)
                .frame(height: L04Metric.cardMap)
                .overlay {
                    Image(systemName: "photo")
                        .font(L04Font(.largeTitle))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            Text(L04Copy.lineForYou.text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.primaryText)
            ZStack {
                Text(L04Copy.poem.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .l04Wrap()
                    .frame(maxWidth: .infinity, alignment: .leading)
                if revealed == false {
                    Text(L04Copy.scratchHere.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                        .background(CheinColor.surface)
                        .gesture(scratchGesture)
                }
            }
            .accessibilityAction(named: Text(L04Copy.scratchHere.text(lang))) { revealed = true }
            barcode
        }
        .padding(CheinSpace.side)
        .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func labeled(_ title: CheinCopy, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(title.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.primaryText)
            Text(value)
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(CheinColor.primaryText)
                .l04Wrap()
        }
    }

    private var scratchGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let travel = (value.translation.width * value.translation.width + value.translation.height * value.translation.height).squareRoot()
                scratch = min(1, travel / L04Metric.photoWidth)
                if scratch > 0.6 { revealed = true }
            }
    }

    private var barcode: some View {
        HStack(alignment: .bottom, spacing: CheinRadius.xs) {
            ForEach(0..<12, id: \.self) { index in
                CheinColor.primaryText
                    .frame(width: index.isMultiple(of: 3) ? CheinRadius.xs : CheinRadius.xs / 2, height: CheinSpace.titleToContent)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private var settingsDialog: some View {
        L04Confirm(
            title: L04Copy.openSettings,
            confirm: L04Copy.goSettings,
            cancel: L04Copy.cancel,
            onConfirm: {
                askSettings = false
                mode = "cam"
            },
            onCancel: { askSettings = false }
        )
    }

    private func shoot() {
        flash = true
        withAnimation(CheinMotion.press) { flash = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            flash = false
            mode = "normal"
        }
    }

    private func dropIn() {
        drag = .zero
        armed = false
        mode = "sending"
    }
}
