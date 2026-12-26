import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

/// city-stamp camera lines (roam.js `city-stamp` cam states) the shared copy table does not carry.
enum L04CityCamCopy {
    static let failed = L04Copy.c("相机无法打开，去设置里检查权限", "The camera can't open. Check its permission in Settings")
    static let opening = L04Copy.c("正在打开相机", "Opening the camera")
    static let enterFull = L04Copy.c("全屏放大", "Full screen")
    static let exitFull = L04Copy.c("退出全屏", "Exit full screen")
}

struct CityStampPage: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: String
    /// `kind` (sticker / sign) and `place` from the opening link (old citystamp query keys).
    var params: [String: String] = [:]
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.l04HasSystemBack) private var hasSystemBack
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var note = ""
    @FocusState private var noteFocused: Bool
    @State private var drag: CGSize = .zero
    @State private var armed = false
    @State private var dropTick = 0
    @State private var noteV: CGFloat = 0
    @State private var revealed = false
    @State private var askSettings = false
    @State private var askPhotos: Bool
    @State private var flash = false
    @State private var seeded = false
    @State private var paperOut = false
    @State private var paperHeight = CheinCityStamp.windowHeight
    @State private var scratchReady = false
    @State private var saving = false
    @State private var draggingNote = false
    /// The prototype prints a static `10/30` until the first `input` event.
    @State private var edited = false
    // Live (L04PassportData registered): the real shot, the created stamp (a retry reuses it), the ticket.
    @State private var shot: L04Shot?
    @State private var cameraOpen = false
    @State private var stampID: Int?
    /// Why there is no ticket, in the server's words.
    @State private var emptyReason: String?
    @State private var ticket: L04LiveTicket?
    @State private var problem: CheinCopy?
    @State private var openedAt = Date()
    /// The camera was opened from the note (重拍, or 投进信箱 without a photo): its ✕ goes back to the note, not off the page.
    @State private var backToNote = false

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.params = params
        _mode = State(initialValue: state)
        _askPhotos = State(initialValue: state == "album-denied")
    }

    private var live: L04PassportData? { l04Live(L04PassportData.self) }
    private var guest: Bool { live.map { $0.l04SignedIn == false } ?? false }

    /// `maxlength="30"` on the prototype textarea. English copy runs about three times longer per thought,
    /// so the translated build counts against 90 instead of cutting the sample line mid-word.
    /// Live the server takes 30 (UTF-16) in either language: the counter says 30, so no line is cut after it was sent.
    private var limit: Int { live != nil || lang == .zh ? L04NoteLine.serverLimit : 90 }
    private var ink: Color { CheinCityStamp.ink }
    private var paper: Color { CheinCityStamp.paper }
    private var mute: Color { CheinColor.primaryText.opacity(0.6) }

    var body: some View {
        ZStack {
            scene
            if askSettings { settingsLayer }
            if askPhotos { photosLayer }
        }
        .animation(CheinMotion.pop, value: askSettings)
        .animation(CheinMotion.pop, value: askPhotos)
        .modifier(L04CameraSheet(isPresented: $cameraOpen) { taken in
            cameraOpen = false
            guard let taken else {
                // 不允许 in the system's question: the page says so and offers 去设置里开启, not the same dark finder.
                if live != nil && L04CameraAccess.current == .denied { mode = "cam-denied" }
                return
            }
            shot = taken
            backToNote = false
            // A new photo is a new stamp: the old one (if any) stays in the album, the next drop creates another.
            stampID = nil
            problem = nil
            shoot()
        })
        .onAppear {
            guard seeded == false else { return }
            seeded = true
            if let live {
                // Live: the player writes their own line; the counter counts from the first character.
                edited = true
                if live.l04SignedIn == false && (mode == "cam" || mode == "cam-denied") { mode = "normal" }
                if mode == "cam" && L04CameraAccess.current == .denied { mode = "cam-denied" }
                // No camera on this device (simulator) or it cannot start: the prototype's `cam-fail` finder.
                if (mode == "cam" || mode == "cam-full") && L04CameraAccess.current == .unavailable { mode = "cam-fail" }
                return
            }
            note = L04Copy.c(
                "巷口那家豆浆七点才开",
                "The soy milk stand at the alley entrance only opens at seven"
            ).text(lang)
        }
        .task(id: mode) {
            guard mode == "sending", live == nil else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            if Task.isCancelled == false { mode = "print" }
        }
    }

    @ViewBuilder private var scene: some View {
        switch mode {
        case "cam", "cam-denied", "cam-fail", "cam-full":
            camera
        case "print-empty":
            emptyPrint
        case "print", "album-denied", "save-miss", "exchange-fail", "print-guard", "print-noimg":
            ticketSlip
        default:
            composer
        }
    }

    /// `.§sg{background:#000}` on the A ramp: the flat paper-black ground, no sky glow.
    private var backdrop: some View {
        CheinColor.ground
            .ignoresSafeArea()
    }

    private var camera: some View {
        GeometryReader { geo in
            let top = max(0, CheinCityStamp.finderTop - geo.frame(in: .global).minY)
            let full = mode == "cam-full"
            // Reference city-stamp@cam / @cam-fail: a 360 pt viewfinder card with the +, shutter and flip inside its
            // bottom edge. `cam-full` (`.xcxn-cam.full`): edge to edge, square corners, down to the bottom of the screen.
            let height = full
                ? max(0, geo.size.height + geo.safeAreaInsets.bottom - top)
                : min(L04CityCam.window, max(0, geo.size.height - top - CheinSpace.side))
            ZStack(alignment: .topLeading) {
                L04FogMap(scene: .overview)
                    .ignoresSafeArea()
                CheinColor.ground.opacity(0.6).ignoresSafeArea()
                finder
                    .clipShape(CheinRadius.continuous(full ? 0 : L04CityCam.radius))
                    .overlay(alignment: .bottom) {
                        if showsControls {
                            cameraControls
                                .padding(.bottom, full ? geo.safeAreaInsets.bottom + CheinSpace.side : CheinSpace.side)
                                .transition(.opacity)
                        }
                    }
                    .overlay(alignment: .topLeading) {
                        glassClose
                            .padding(.leading, CheinRadius.s - (CheinHit.minimum - L04CityCam.close) / 2)
                            .padding(.top, CheinRadius.s - (CheinHit.minimum - L04CityCam.close) / 2)
                    }
                    .frame(height: height)
                    .padding(.horizontal, full ? 0 : L04CityCam.side)
                    .padding(.top, top)
                    .ignoresSafeArea(edges: full ? Edge.Set.bottom : Edge.Set())
            }
        }
        .animation(CheinMotion.glass, value: mode)
    }

    /// Shutter, full-screen and flip: the live finder, the failed one (its shutter still tries again) and full screen.
    private var showsControls: Bool { mode == "cam" || mode == "cam-fail" || mode == "cam-full" }

    private var finder: some View {
        ZStack {
            // `.§cam` paints RJ.covers[2] (flavor-tour.jpg) centre/cover behind the viewfinder. Live: a plain dark
            // finder in the same frame, never a stock photo that looks like the player's own.
            if live == nil {
                CheinPicture("flavor-tour.jpg")
                // .live: the viewfinder drifts like a hand-held camera while it waits for the shutter.
                .modifier(L04Sway(active: mode == "cam"))
            } else {
                CheinColor.ground
            }
            if mode == "cam" {
                VStack {
                    Text(L04Copy.aim.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap(.center)
                        .padding(.top, CheinRadius.s)
                    Spacer()
                }
            } else if mode == "cam-fail" || mode == "cam-full" {
                // `.xcxn-cam .off`: one centred grey line on the finder ground.
                CheinColor.ground
                Text((mode == "cam-fail" ? L04CityCamCopy.failed : L04CityCamCopy.opening).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .padding(.horizontal, CheinSpace.side)
            } else {
                CheinColor.ground
                ViewThatFits(in: .vertical) {
                    cameraPermission
                    ScrollView { cameraPermission }
                        .padding(.top, CheinHit.minimum + CheinRadius.s)
                }
            }
            if flash {
                paper.opacity(0.95)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(CheinMotion.glass, value: flash)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }

    private var cameraPermission: some View {
        VStack(spacing: CheinSpace.side) {
            Text(L04Copy.needCamera.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
            Text(L04Copy.cameraSettings.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
            L04Hit(haptic: .medium) { askSettings = true } label: {
                Text(L04Copy.turnOnSettings.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.primaryText)
                    .l04Wrap(.center)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
        }
        .padding(CheinSpace.side)
    }

    private var cameraControls: some View {
        VStack {
            HStack {
                // `.fs`: + enlarges the finder to full screen (`cam-full`), ↓ brings it back. Live: the finder is a still
                // frame and the camera opens only with the shutter, so 全屏放大 is not offered.
                if live == nil {
                    pad(mode == "cam-full" ? "chevron.down" : "plus",
                        mode == "cam-full" ? L04CityCamCopy.exitFull : L04CityCamCopy.enterFull) {
                        withAnimation(CheinMotion.glass) {
                            mode = mode == "cam-full" ? "cam" : "cam-full"
                        }
                    }
                }
                Spacer()
                shutter
                Spacer()
                // Reference: a plain camera glyph, no disc, on the finder's right. L04-1: only where samples are; the
                // live finder is a still frame and the system camera the shutter opens has its own flip.
                if live == nil {
                    L04Hit(haptic: .light) { session.say(L04Copy.flipped) } label: {
                        Image(systemName: "camera.fill")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .accessibilityLabel(Text(L04Copy.c("翻转", "Flip").text(lang)))
                }
            }
            .padding(.horizontal, CheinRadius.s)
        }
    }

    private func pad(_ symbol: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        L04Hit(haptic: .light, action: action) {
            Image(systemName: symbol)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.ground.opacity(0.55), in: Circle())
        }
        .accessibilityLabel(Text(label.text(lang)))
    }

    private var shutter: some View {
        L04Hit(haptic: .medium) { shutterTapped() } label: {
            // Reference: a solid white 62 pt disc with a 4 pt translucent rim.
            Circle()
                .fill(paper)
                .overlay(Circle().strokeBorder(paper.opacity(0.45), lineWidth: 4))
                .frame(width: L04CityCam.shutter, height: L04CityCam.shutter)
        }
        .accessibilityLabel(Text(L04Copy.c("拍照", "Take photo").text(lang)))
    }

    private var glassClose: some View {
        L04Hit(haptic: .light) { closeCamera() } label: {
            // Reference: a 32 pt dark disc; the tap area stays 44 pt.
            Image(systemName: "xmark")
                .font(.chein(.caption, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: L04CityCam.close, height: L04CityCam.close)
                .background(CheinColor.ground.opacity(0.5), in: Circle())
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(Text(L04Copy.close.text(lang)))
    }

    @ViewBuilder private var composer: some View {
        if typeSize.isAccessibilitySize { tallComposer } else { dragComposer }
    }

    /// The accessibility sizes: the card is taller than the screen allows, so it scrolls and the button stays below it.
    /// Dragging the card would fight the scroll, so 投进信箱 is the one way there and the drag line is not shown.
    private var tallComposer: some View {
        ScrollView {
            VStack(spacing: 0) {
                composerTop
                if mode == "sending" {
                    Text(hint.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.center)
                        .padding(CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            dropButton
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s)
                .background(CheinColor.ground.ignoresSafeArea(edges: .bottom))
        }
        .background(backdrop)
    }

    @ViewBuilder private var composerTop: some View {
        if mode == "mail-fail" {
            L04Banner(text: L04Copy.photoDidntUpload)
                .padding(.top, CheinRadius.s)
        }
        stampNav
        noteCard
            .offset(mode == "sending" ? CGSize(width: 0, height: L04Metric.photoWidth + CheinSpace.side + CheinRadius.xs / 2) : drag)
            .rotationEffect(.degrees(mode == "sending" ? 0 : Double(drag.width / CheinSpace.sectionTop)))
            .scaleEffect(mode == "sending" ? 0.3 : (drag == .zero ? 1 : 0.88))
            .opacity(mode == "sending" ? 0 : 1)
            .animation(CheinMotion.push, value: mode)
            .animation(draggingNote ? nil : noteSpring, value: drag)
        if guest {
            L04Banner(text: L04Copy.loginFirst, actionTitle: L04Copy.login) { session.open(CheinLink.to("login")) }
                .padding(.top, CheinRadius.s)
        } else if let problem, mode == "normal" {
            L04Banner(text: problem, actionTitle: L04Copy.retry) { dropIn() }
                .padding(.top, CheinRadius.s)
        }
    }

    private var dragComposer: some View {
        VStack(spacing: 0) {
            composerTop
            Spacer(minLength: CheinSpace.side)
            mailbox
            Text(hint.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap(.center)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinSpace.side)
            dropButton
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(backdrop)
    }

    private var hint: CheinCopy {
        if mode == "sending" { return L04Copy.droppedIn }
        if armed { return L04Copy.releaseDrop }
        return L04Copy.dragHint
    }

    private var dropButton: some View {
        Group {
            if mode == "sending" {
                HStack(spacing: CheinSpace.side) {
                    ProgressView()
                        .tint(ink)
                    Text(L04Copy.swapping.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(ink)
                        .l04Wrap(.center)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(paper, in: Capsule())
                .accessibilityLabel(Text(L04Copy.swapping.text(lang)))
            } else {
                CheinButton(L04Copy.intoBox.text(lang)) { dropIn() }
            }
        }
    }

    /// Back, title and subtitle stand in the navigation bar, as on the other L04 pages (`L04Header`): the system back
    /// (or the lane's `CheinBackButton`) gets the bar's glass (pictures 27: the back had no disc here). In the content
    /// only a 12 pt gap stays above the first card.
    private var stampNav: some View {
        let title = (params["kind"] == "sticker" ? L04Copy.citySticker : L04Copy.cityStamp).text(lang)
        return Color.clear
            .frame(height: CheinRadius.s)
            .accessibilityHidden(true)
            .navigationTitle(title)
            .l04InlineTitle()
            .toolbar {
                if !hasSystemBack {
                    ToolbarItem(placement: .l04Lead) {
                        CheinBackButton { session.pop() }
                    }
                }
                ToolbarItem(placement: .principal) {
                    VStack(spacing: CheinRadius.xs / 2) {
                        Text(title)
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            // native-ok: a navigation bar title has one line; the full title is the page's title.
                            .lineLimit(1)
                        Text(navLine)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textSecondary)
                            // native-ok: the bar's subtitle (date and place) has one line, VoiceOver reads it whole.
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
            }
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(L04Copy.leaveLine.text(lang))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(ink)
                        .l04Wrap()
                        .simultaneousGesture(dragNote)
                    Text(edited ? "\(note.utf16.count)/\(limit)" : "10/30")
                        .font(.chein(.caption))
                        .foregroundStyle(mute)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                L04Hit(haptic: .light) { retake() } label: {
                    shotPhoto
                        .frame(width: CheinSpace.titleToContent + CheinRadius.s, height: CheinSpace.titleToContent + CheinRadius.s)
                        .clipShape(CheinRadius.continuous(CheinRadius.xs / 2))
                        // Pictures 27: the photo's top edge on the line of 给下一个来这里的人留一句; the 44 pt target stays.
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                }
                .accessibilityLabel(Text(L04Copy.retake.text(lang)))
            }
            TextField(L04Copy.sampleHint.text(lang), text: $note, axis: .vertical)
                .disabled(mode == "sending")
                // A line changed after a failed swap is a new stamp, as in the mini-program; the old one keeps its line.
                .onChange(of: note) { _, _ in stampID = nil }
                .font(.chein(.body, weight: .semibold))
                // `.§note`: the line sits flush with the card's text column, one 36 pt line tall.
                .frame(minHeight: CheinSpace.titleToContent + CheinRadius.s, alignment: .top)
                .foregroundStyle(ink)
                .tint(ink)
                // Native behaviour 6: the note is one line; return closes the keyboard instead of starting a new line.
                .focused($noteFocused)
                .submitLabel(.done)
                .onChange(of: note) { old, next in
                    if let line = L04NoteLine.oneLine(next) {
                        note = line
                        noteFocused = false
                        return
                    }
                    if seeded && old.isEmpty == false { edited = true }
                    let fitted = L04NoteLine.fit(next, limit: limit)
                    if fitted != next { note = fitted }
                }
                .accessibilityLabel(Text(L04Copy.c("留一句给下一个人", "Leave a line for the next person").text(lang)))
            DashLine(color: ink.opacity(0.2))
            HStack(alignment: .top) {
                Text(placeLine)
                    .l04Wrap()
                Spacer(minLength: CheinSpace.side)
                Text(timeLine)
            }
            .font(.chein(.caption))
            .foregroundStyle(mute)
            .simultaneousGesture(dragNote)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
        .background(paper, in: CheinRadius.continuous(CheinRadius.xs))
        // `.§note`: 22 pt from the edges, as the printer.
        .padding(.horizontal, 22)
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .contain)
    }

    private var noteSpring: Animation {
        noteV == 0 ? CheinMotion.push : L04Feel.spring(response: 0.36, dampingFraction: 0.86, velocity: noteV)
    }

    private var dragNote: some Gesture {
        DragGesture()
            .onChanged { value in
                guard mode == "normal", !typeSize.isAccessibilitySize else { return }
                let over = value.translation.height > L04Metric.drop
                if over && !armed { dropTick += 1 }
                var tx = Transaction()
                tx.disablesAnimations = true
                withTransaction(tx) {
                    draggingNote = true
                    drag = value.translation
                    armed = over
                }
            }
            .onEnded { value in
                guard mode == "normal", !typeSize.isAccessibilitySize else { return }
                draggingNote = false
                if value.predictedEndTranslation.height > L04Metric.drop {
                    noteV = 0
                    dropIn()
                } else {
                    noteV = value.velocity.height
                    drag = .zero
                    armed = false
                }
            }
    }

    /// `.§box`: the prototype's mailbox picture (roam-journey/mailbox.png), 150pt wide, deep drop shadow,
    /// lifting 8pt and growing 4% while the note is held over it. The box is `hidden` at rest in the reference:
    /// it fades in only while the note is being dragged, so it is there to aim at.
    private var mailbox: some View {
        // mailbox.png is 420 × 662: at the prototype's 150pt width it stands ~236pt tall (width:100%, height auto).
        CheinPicture("roam-journey/mailbox.png", mode: .fit)
            .frame(width: L04Metric.mailbox, height: L04Metric.mailbox * 662 / 420)
            .shadow(color: CheinColor.ground.opacity(0.6), radius: CheinSpace.side, y: CheinSpace.titleToContent - CheinRadius.xs / 2)
            .scaleEffect(armed ? 1.04 : 1)
            .offset(y: armed ? -CheinRadius.xs : 0)
            .animation(CheinMotion.pop, value: armed)
            .opacity(draggingNote || armed ? 1 : 0)
            .animation(CheinMotion.push, value: draggingNote)
            .cheinHaptic(.selection, trigger: dropTick)
            .accessibilityHidden(true)
    }

    // The system top inset already includes the prototype's 58 pt status area.
    private var printGap: CGFloat { CheinRadius.s - CheinRadius.xs / 4 }

    private var emptyPrint: some View {
        VStack(spacing: CheinSpace.sectionTop) {
            VStack(spacing: printGap) {
                stampNav
                printer
            }
            VStack(spacing: CheinSpace.side) {
                Text(L04ServerLine.copy(emptyReason ?? "", or: L04Copy.noTicket).text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
                Text(L04Copy.waitingSwap.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            Spacer()
            CheinButton(L04Copy.takeAndGo.text(lang)) { session.pop() }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(backdrop)
    }

    private var ticketSlip: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let notice = slipNotice {
                    L04Banner(text: notice)
                        .padding(.top, CheinRadius.s)
                }
                stampNav
                    .padding(.bottom, printGap)
                VStack(spacing: -CheinRadius.card) {
                    printer
                    paperTicket
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { paperHeight = $0 }
                        .offset(y: reduceMotion || paperOut ? 0 : -paperHeight)
                        .frame(minHeight: CheinCityStamp.windowHeight, alignment: .top)
                        .clipped()
                }
                Text((revealed ? L04Copy.takeHint : L04Copy.scratchLine).text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, printGap)
                saveLink
                takeControl
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .background(backdrop)
        .task {
            guard !scratchReady else { return }
            if !paperOut {
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : CheinCityStamp.feed) { paperOut = true }
            }
            try? await Task.sleep(for: .milliseconds(1550))
            guard !Task.isCancelled else { return }
            scratchReady = true
        }
    }

    private var printer: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(
                colors: [CheinCityStamp.printerTop, CheinCityStamp.printerBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            Capsule()
                .fill(ink)
                .frame(height: CheinRadius.xs)
                .padding(.horizontal, CheinSpace.side + CheinRadius.xs / 4)
                .padding(.bottom, CheinSpace.side)
        }
        .frame(height: CheinSpace.fieldHeight)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, 22)
        .accessibilityHidden(true)
    }

    private var paperTicket: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            HStack(alignment: .top, spacing: CheinRadius.xs) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L04Copy.departed.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(mute)
                    Text(placeLine)
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(ink)
                        .l04Wrap()
                    Text(timeLine)
                        .font(.chein(.caption))
                        .foregroundStyle(mute)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(L04Copy.slipNo.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(mute)
                    Text(ticket?.serial ?? L04Copy.slipNumber.text(lang))
                        .font(.chein(.title3, weight: .heavy).monospaced())
                        .foregroundStyle(ink)
                        .l04Wrap(.trailing)
                }
            }
            DashLine(color: ink.opacity(0.2))
            HStack(alignment: .top, spacing: CheinCityStamp.paperInset) {
                labeled(L04Copy.signedBy, L04Copy.someone.text(lang))
                labeled(L04Copy.leftOn, leftLine)
            }
            DashLine(color: ink.opacity(0.2))
            placePhoto
                .frame(maxWidth: .infinity)
                .frame(height: 140)
                .clipShape(CheinRadius.continuous(CheinRadius.xs / 2))
            DashLine(color: ink.opacity(0.2))
            Text(L04Copy.lineForYou.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(mute)
            ScratchCard(
                revealed: $revealed,
                prompt: L04Copy.scratchHere.text(lang),
                label: L04Copy.scratchLine.text(lang),
                poem: poemLine,
                ink: ink,
                armed: scratchReady
            )
            DashLine(color: ink.opacity(0.2))
            barcode
                .padding(.top, CheinRadius.s / 2)
        }
        .padding(CheinCityStamp.inset)
        .padding(.bottom, CheinRadius.xs / 2)
        .background(paper)
        .overlay(alignment: .bottom) { perforation }
        .padding(.horizontal, CheinCityStamp.paperInset)
    }

    private func labeled(_ title: CheinCopy, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(mute)
            Text(value)
                .font(.chein(.footnote, weight: .bold))
                .foregroundStyle(ink)
                .l04Wrap()
        }
    }

    /// The print slip's photo is RJ.covers[5] (midlife-day.jpg), object-fit cover. Live: the exchanged stamp.
    @ViewBuilder private var placePhoto: some View {
        if let ticket {
            L04RemotePicture(url: ticket.picture)
        } else {
            CheinPicture("midlife-day.jpg")
        }
    }

    /// `.§shot.has`: the shot just taken, RJ.covers[2] (flavor-tour.jpg), cover-cropped. Live: the real shot.
    @ViewBuilder private var shotPhoto: some View {
        if let shot {
            shot.image.resizable().scaledToFill()
        } else if live == nil {
            CheinPicture("flavor-tour.jpg")
        } else {
            // Live, before the first shot: an empty dark thumbnail, not a stock photo.
            CheinColor.ground
        }
    }

    // MARK: Live text (the prototype sample when nothing is registered)

    private var placeLine: String {
        guard live != nil else { return L04Copy.stampPlace.text(lang) }
        let place: String = (params["place"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return place.isEmpty ? L04Copy.thisStop.text(lang) : place
    }

    private var timeLine: String {
        guard live != nil else { return L04Copy.stampWhen.text(lang) }
        return Self.format(openedAt, "HH:mm")
    }

    private var navLine: String {
        guard live != nil else { return L04Copy.stampNav.text(lang) }
        return Self.format(openedAt, "M.dd") + " · " + placeLine
    }

    private var leftLine: String {
        guard let ticket else { return L04Copy.leftWhen.text(lang) }
        return ticket.leftAt ?? "—"
    }

    private var poemLine: String {
        guard let ticket else { return L04Copy.poem.text(lang) }
        let caption: String = (ticket.caption ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return caption.isEmpty ? L04Copy.noLineLeft.text(lang) : caption
    }

    /// Live only: the stamp is taken now, by the player, so it reads the phone's clock (`CheinZone` rule 1).
    static func format(_ date: Date, _ pattern: String, zone: TimeZone = CheinZone.player) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    private var barcode: some View {
        Canvas { context, size in
            var x: CGFloat = 0
            let spans: [(CGFloat, CGFloat)] = (0..<46).map { index in
                let a = CGFloat(1 + (index * 7) % 3)
                let b = CGFloat(1 + (index * 5) % 3)
                return (a, b)
            }
            var units: CGFloat = 0
            for span in spans { units += span.0 + span.1 }
            let unit = min(1, size.width / units)
            for span in spans {
                let width = span.0 * unit
                let gap = span.1 * unit
                context.fill(
                    Path(CGRect(x: x, y: 0, width: max(unit, width), height: size.height)),
                    with: .color(ink)
                )
                x += width + gap
            }
        }
        .frame(height: CheinSpace.titleToContent + CheinRadius.xs / 4)
        .accessibilityHidden(true)
    }

    private var perforation: some View {
        Canvas { context, size in
            let step = CheinCityStamp.perforation
            for x in stride(from: 0, to: size.width, by: step) {
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: size.height - step / 2, width: step, height: step)),
                    with: .color(CheinCityStamp.ground)
                )
            }
        }
        .frame(height: CheinRadius.xs)
        .clipped()
        .accessibilityHidden(true)
    }

    private var slipNotice: CheinCopy? {
        switch mode {
        case "save-miss": return L04Copy.didntSave
        case "exchange-fail": return L04Copy.exchangeDropped
        default: return nil
        }
    }

    @ViewBuilder private var takeControl: some View {
        if mode == "print-guard" {
            CheinButton(L04Copy.takeAndGo.text(lang)) { session.say(L04Copy.scratchFirst) }
        } else {
            CheinButton(L04Copy.takeAndGo.text(lang), enabled: revealed) {
                session.say(L04Copy.stampSaved)
                session.pop()
            }
        }
    }

    private var saveLink: some View {
        L04Hit(haptic: .light) { savePhoto() } label: {
            Text(L04Copy.savePhotos.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.accent)
                .l04Wrap(.center)
                .frame(minHeight: CheinHit.minimum)
                .frame(maxWidth: .infinity)
        }
        .disabled(saving)
        .opacity(saving ? 0.6 : 1)
        .accessibilityLabel(Text(L04Copy.savePhotos.text(lang)))
    }

    private var photosLayer: some View {
        L04Confirm(
            title: L04Copy.needPhotos,
            message: L04Copy.photosSaveAgain,
            confirm: L04Copy.goSettings,
            cancel: L04Copy.cancel,
            onConfirm: {
                askPhotos = false
                if live != nil {
                    L04CameraAccess.openSettings()
                } else {
                    session.say(L04Copy.goSettings)
                }
            },
            onCancel: { askPhotos = false }
        )
        .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    private var settingsLayer: some View {
        L04Confirm(
            title: L04Copy.openSettings,
            confirm: L04Copy.goSettings,
            cancel: L04Copy.cancel,
            onConfirm: {
                askSettings = false
                if live != nil { L04CameraAccess.openSettings() }
                mode = "cam"
            },
            onCancel: { askSettings = false }
        )
    }

    private func shoot() {
        flash = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            flash = false
            mode = "normal"
        }
    }

    private func shutterTapped() {
        guard live != nil else { shoot(); return }
        switch L04CameraAccess.current {
        case .allowed: cameraOpen = true
        case .denied: mode = "cam-denied"
        case .unavailable:
            // The system camera cannot start here: show the prototype's failed finder and say so once.
            if mode == "cam-fail" { session.say(L04Copy.cameraOff) } else { mode = "cam-fail" }
        }
    }

    private func retake() {
        if live != nil { openCameraFromNote() } else { session.open(CheinLink.to("city-stamp"), state: "cam") }
    }

    /// Live, the camera stands in the note's own page, so the written line and the last photo wait behind it.
    private func openCameraFromNote() {
        backToNote = true
        mode = "cam"
    }

    private func closeCamera() {
        guard backToNote else {
            session.pop()
            return
        }
        backToNote = false
        mode = "normal"
    }

    private func dropIn() {
        drag = .zero
        armed = false
        guard let live else {
            mode = "sending"
            return
        }
        guard live.l04SignedIn else {
            session.open(CheinLink.to("login"))
            return
        }
        guard let shot else {
            session.say(L04Copy.shootFirst)
            openCameraFromNote()
            return
        }
        guard mode != "sending" else { return }
        problem = nil
        mode = "sending"
        Task { @MainActor in await sendLive(live, shot: shot) }
    }

    /// 投一张换一张: create the stamp once (upload + `api/roam/stamp/create`), then exchange it.
    /// A failed exchange keeps the created stamp, so 重试 only resends the (idempotent) exchange.
    @MainActor private func sendLive(_ data: L04PassportData, shot: L04Shot) async {
        let started = Date()
        var created: Int? = stampID
        if created == nil {
            let result: L04LiveStampCreate = await data.l04CityStampCreate(jpeg: shot.jpeg, caption: note)
            switch result {
            case .created(let id):
                stampID = id
                created = id
            case .signedOut:
                failLive(L04Copy.loginFirst)
                return
            case .unavailable:
                failLive(L04Copy.stampOff)
                return
            case .failed(let message):
                failLive(message.isEmpty ? L04Copy.saveFailed : L04ServerLine.copy(message))
                return
            }
        }
        guard let id = created else { return }
        let exchange: L04LiveStampExchange = await data.l04CityStampExchange(stampID: id)
        // Keep the prototype's drop beat (the note falls into the box) before the slip prints.
        let elapsed = Date().timeIntervalSince(started)
        if elapsed < 1.5 { try? await Task.sleep(for: .milliseconds(Int((1.5 - elapsed) * 1000))) }
        switch exchange {
        case .ticket(let value):
            ticket = value
            mode = "print"
        case .noTicket(let reason):
            emptyReason = reason
            mode = "print-empty"
        case .signedOut:
            failLive(L04Copy.loginFirst)
        case .failed(let message):
            failLive(L04ServerLine.copy(message, or: L04Copy.swapFailed))
        }
    }

    @MainActor private func failLive(_ copy: CheinCopy) {
        problem = copy
        mode = "normal"
        session.warn()
    }

    private func savePhoto() {
        // Live, a ticket without an approved picture address has nothing to save either.
        if mode == "print-noimg" || ticket?.picture.isEmpty == true {
            session.say(L04Copy.noImageToSave)
            return
        }
        guard saving == false else { return }
        saving = true
        if let live, let ticket {
            Task { @MainActor in
                let result: L04LiveWrite = await live.l04CityStampSavePhoto(picture: ticket.picture)
                saving = false
                if result == .done {
                    session.succeed()
                    session.say(L04Copy.savedPhotos)
                } else if L04PhotosAccess.refused {
                    // 重试 can never work while Photos is refused: 需要相册权限 and 去设置.
                    session.warn()
                    askPhotos = true
                } else {
                    session.warn()
                    session.say(L04Copy.saveFailed)
                }
            }
            return
        }
        // Release and live sessions without the live writer: nothing would be saved, so the lane's own failure.
        guard CheinData.samplesAllowed else {
            saving = false
            session.warn()
            session.say(L04Copy.saveFailed)
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            session.succeed()
            saving = false
            session.say(L04Copy.savedPhotos)
        }
    }
}

private struct DashLine: View {
    var color: Color

    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: size.width, y: 0))
            context.stroke(
                path,
                with: .color(color),
                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
            )
        }
        .frame(height: 1)
        .accessibilityHidden(true)
    }
}

private struct ScratchTrace {
    var holes = Path()

    mutating func erase(at point: CGPoint, in size: CGSize) {
        let radius = CheinSpace.side
        let brush = CGRect(origin: point, size: .zero).insetBy(dx: -radius, dy: -radius)
        guard brush.intersects(CGRect(origin: .zero, size: size)) else { return }
        holes.addEllipse(in: brush)
    }

    // On release, count fully erased samples every four pixels as in roam.js. Overlaps count once.
    func exceedsThreshold(in size: CGSize) -> Bool {
        let width = Int(size.width)
        let height = Int(size.height)
        guard width > 0, height > 0, !holes.isEmpty else { return false }
        var mask = [UInt8](repeating: 0, count: width * height)
        return mask.withUnsafeMutableBytes { pixels in
            guard let context = CGContext(
                data: pixels.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            context.setFillColor(gray: 1, alpha: 1)
            context.addPath(holes.cgPath)
            context.fillPath()
            var clear = 0
            for i in stride(from: 0, to: pixels.count, by: 4) where pixels[i] == 255 {
                clear += 1
            }
            return clear * 4 * 10 > pixels.count * 6
        }
    }
}

private struct ScratchCard: View {
    @Binding var revealed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let prompt: String
    let label: String
    let poem: String
    let ink: Color
    var armed: Bool = true
    @State private var trace = ScratchTrace()

    var body: some View {
        Text(poem)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(ink)
            .l04Wrap()
            .padding(CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta, alignment: .leading)
            .overlay {
                if !revealed { cover.transition(.opacity) }
            }
            .animation(reduceMotion ? nil : CheinMotion.glass, value: revealed)
            .background(ink.opacity(0.06), in: CheinRadius.continuous(CheinRadius.xs))
            .accessibilityRepresentation {
                if revealed {
                    Text(poem)
                } else {
                    Button(action: reveal) { Text(label) }
                        .disabled(!armed)
                        .accessibilityAction(named: Text(prompt), reveal)
                }
            }
    }

    private func reveal() {
        guard armed, !revealed else { return }
        revealed = true
    }

    private var cover: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                CheinCityStamp.scratch
                Text(prompt)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(ink.opacity(0.75))
                    .padding(.horizontal, CheinRadius.s)
                    .l04Wrap(.center)
                trace.holes.fill(CheinColor.primaryText).blendMode(.destinationOut)
            }
            .compositingGroup()
            .contentShape(Rectangle())
            .gesture(scratch(in: geo.size))
            .simultaneousGesture(TapGesture(count: 2).onEnded { reveal() })
            .onChange(of: geo.size) { _, _ in trace = ScratchTrace() }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.xs))
    }

    private func scratch(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard armed else { return }
                trace.erase(at: value.location, in: size)
            }
            .onEnded { _ in
                guard armed, trace.exceedsThreshold(in: size) else { return }
                reveal()
            }
    }
}

/// City-stamp camera geometry from the 12-20 reference (`.xcxn-cam`).
private enum L04CityCam {
    static let window: CGFloat = 360
    static let radius: CGFloat = 20
    static let side: CGFloat = 14
    static let shutter: CGFloat = 62
    static let close: CGFloat = 32
}

/// Native behaviour 6: the 城市签 note is one line. A return typed into it (the vertical field takes it as a new line)
/// closes the keyboard; the answer is the note without it, or nil when there is none.
enum L04NoteLine {
    static func oneLine(_ text: String) -> String? {
        guard text.contains(where: \.isNewline) else { return nil }
        return String(text.filter { !$0.isNewline })
    }

    /// `RoamExperienceMath.validCaption`: at most 30 UTF-16 units; an emoji counts two or more.
    static let serverLimit = 30

    /// As many whole characters as fit into `limit` UTF-16 units.
    static func fit(_ text: String, limit: Int) -> String {
        guard text.utf16.count > limit else { return text }
        var kept = ""
        var used = 0
        for character in text {
            used += character.utf16.count
            if used > limit { break }
            kept.append(character)
        }
        return kept
    }
}
