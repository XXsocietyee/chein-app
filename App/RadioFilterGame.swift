import SpriteKit
import SwiftUI
import CheinDesign
import UIKit

/// The scale is 0...100. Both input methods confirm a single sample against the same interval.
struct RadioFilterRound {
    enum Mode { case sweeping, stopped, manual, solved }

    static let band = 45.0...55.0
    private(set) var mode = Mode.sweeping
    private(set) var position = 0.0
    var solvedHundredths: String? {
        guard mode == .solved else { return nil }
        return String(Int((position * 100).rounded()))
    }

    mutating func setManual(_ enabled: Bool) {
        guard mode != .solved else { return }
        if enabled {
            guard mode != .manual else { return }
            mode = .manual
            position = 20
        } else {
            mode = .sweeping
            position = 0
        }
    }

    mutating func step(right: Bool) {
        guard mode == .manual else { return }
        position = max(0, min(100, position + (right ? 10 : -10)))
    }

    /// True only on the transition to solved. A late tap from an old mode cannot finish a round.
    mutating func confirm(sample: Double? = nil) -> Bool {
        if let sample {
            guard mode == .sweeping, (0...100).contains(sample) else { return false }
            position = sample
            mode = .stopped
        } else if mode != .manual {
            return false
        }
        guard Self.band.contains(position) else { return false }
        mode = .solved
        return true
    }
}

@MainActor struct RadioFilterGame: View {
    var studio = false
    let onSolved: (String) -> Void
    @State private var round = RadioFilterRound()
    @State private var sweep: RadioFilterSweep?
    @State private var feedback = ""
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(studio ? "让指针停在中间的亮色区，滤去杂音。" : "最后十七秒里，电流声比说话声大。阿禾说“让指针停在中间那段亮色里，我就能把它滤掉。”")
                .fixedSize(horizontal: false, vertical: true)
            if round.mode != .solved {
                HStack {
                    modeButton(manual: false)
                    modeButton(manual: true)
                }
            }
            meter
                .frame(maxWidth: .infinity)
                .frame(height: 124)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            switch round.mode {
            case .sweeping:
                Button {
                    guard phase == .active, let sweep else { return }
                    confirm(sample: sweep.position)
                } label: {
                    Label("停住指针", systemImage: "pause.fill").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.cheinPrimary)
                .disabled(sweep == nil)
                .accessibilityIdentifier("radio.filter.stop")
            case .stopped:
                Button("再试一次") { select(manual: false) }
                    .buttonStyle(.cheinPrimary)
                    .accessibilityIdentifier("radio.filter.retry")
            case .manual:
                Text("不计时，每格 10。调到 45 至 55 之间，再确认滤波。")
                    .font(.callout)
                HStack {
                    step(right: false)
                    Text("\(Int(round.position))")
                        .font(.title2.monospacedDigit().bold())
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("当前刻度")
                        .accessibilityValue("\(Int(round.position))")
                        .accessibilityIdentifier("radio.filter.position")
                    step(right: true)
                }
                Button { confirm() } label: {
                    Text("确认滤波").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.cheinPrimary)
                .accessibilityIdentifier("radio.filter.confirm")
            case .solved:
                EmptyView()
            }
            if round.mode != .solved {
                RadioSoundControl(sound: .monitor, position: { sweep?.position ?? round.position })
            }
            if !feedback.isEmpty {
                Text(verbatim: feedback).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("radio.filter.feedback")
            }
        }
        .onAppear {
            if reduceMotion || voiceOver { select(manual: true) }
            else { syncSweep() }
        }
        .onChange(of: phase) { _, _ in syncSweep() }
        .onChange(of: reduceMotion) { _, enabled in if enabled { select(manual: true) } }
        .onChange(of: voiceOver) { _, enabled in if enabled { select(manual: true) } }
        .onDisappear { retireSweep() }
    }

    private func modeButton(manual: Bool) -> some View {
        let selected = (round.mode == .manual) == manual
        return Button { select(manual: manual) } label: {
            Text(manual ? "手动调节" : "自动扫频")
                .font(.subheadline.weight(selected ? .bold : .regular))
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.cheinSecondary)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(manual ? "radio.filter.manual" : "radio.filter.auto")
    }

    private func step(right: Bool) -> some View {
        Button {
            round.step(right: right)
            feedback = ""
            announce("刻度\(Int(round.position))")
        } label: {
            Image(systemName: right ? "chevron.right" : "chevron.left").frame(width: 48, height: 36)
        }
        .buttonStyle(.cheinSecondary)
        .accessibilityLabel(right ? "向右一格" : "向左一格")
        .accessibilityIdentifier(right ? "radio.filter.right" : "radio.filter.left")
        .disabled(right ? round.position >= 100 : round.position <= 0)
    }

    @ViewBuilder private var meter: some View {
        if let sweep {
            SpriteView(scene: sweep.scene, preferredFramesPerSecond: 60)
        } else {
            GeometryReader { proxy in // native-ok: game canvas sized to its frame (city-play port)
                let size = proxy.size
                Image(uiImage: RadioFilterSweep.dial).resizable()
                    .overlay {
                        Image(uiImage: RadioFilterSweep.needle).resizable()
                            .frame(width: 14, height: size.height)
                            .position(x: RadioFilterSweep.fraction(round.position) * size.width, y: size.height / 2)
                    }
            }
        }
    }

    private func select(manual: Bool) {
        guard round.mode != .solved else { return }
        round.setManual(manual)
        feedback = ""
        syncSweep()
    }

    private func syncSweep() {
        if round.mode == .sweeping, phase == .active {
            if sweep == nil { sweep = RadioFilterSweep() }
        } else { retireSweep() }
    }

    private func retireSweep() {
        sweep?.stop()
        sweep = nil
    }

    private func confirm(sample: Double? = nil) {
        guard round.mode != .solved else { return }
        let restored = round.confirm(sample: sample)
        syncSweep()
        if restored {
            feedback = studio ? "杂音消失了。" : "电流声退了，最后十七秒的人声清晰了。"
            announce(feedback)
            if let sample = round.solvedHundredths { onSolved(sample) }
        } else {
            let left = round.position < RadioFilterRound.band.lowerBound
            if round.mode == .manual {
                feedback = left ? "还在亮区左侧，向右调。" : "还在亮区右侧，向左调。"
            } else {
                feedback = left ? "停在了亮区左边，电流声还在。" : "停在了亮区右边，电流声还在。"
            }
            announce(feedback)
        }
    }

    private func announce(_ text: String) {
        if voiceOver { UIAccessibility.post(notification: .announcement, argument: text) }
    }
}

/// A single SpriteKit action owns the moving needle. Sample the displayed node instead of running
/// a second timer. The stopped and untimed modes reuse the same images without a render loop.
@MainActor private final class RadioFilterSweep {
    let scene = SKScene(size: CGSize(width: 320, height: 124))
    private let cursor = SKSpriteNode(texture: SKTexture(image: RadioFilterSweep.needle))
    static func fraction(_ value: Double) -> CGFloat { (16 + value * 2.88) / 320 }
    var position: Double { max(0, min(100, (cursor.position.x - 16) / 2.88)) }

    init() {
        scene.scaleMode = .fill
        let background = SKSpriteNode(texture: SKTexture(image: Self.dial))
        background.position = CGPoint(x: 160, y: 62)
        scene.addChild(background)
        cursor.position = CGPoint(x: 16, y: 62)
        cursor.zPosition = 1
        scene.addChild(cursor)
        cursor.run(.repeatForever(.sequence([.moveTo(x: 304, duration: 2.6), .moveTo(x: 16, duration: 2.6)])))
    }

    func stop() {
        scene.isPaused = true
        cursor.removeAllActions()
    }

    static let dial = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 124)).image { renderer in
        let c = renderer.cgContext
        c.setFillColor(UIColor(red: 0.035, green: 0.11, blue: 0.15, alpha: 1).cgColor) // native-ok: fixed scene palette of the game art (city-play port)
        c.fill(CGRect(x: 0, y: 0, width: 320, height: 124))
        let band = RadioFilterRound.band
        let left = fraction(band.lowerBound) * 320
        let right = fraction(band.upperBound) * 320
        let amber = UIColor(red: 1, green: 0.77, blue: 0.28, alpha: 1) // native-ok: fixed scene palette of the game art (city-play port)
        c.setFillColor(amber.cgColor)
        c.fill(CGRect(x: left, y: 9, width: right - left, height: 106))
        for mark in 0...20 {
            let x = fraction(Double(mark) * 5) * 320
            c.setFillColor(UIColor.white.withAlphaComponent(0.72).cgColor)
            let h: CGFloat = mark.isMultiple(of: 5) ? 9 : 4
            c.fill(CGRect(x: x, y: 10, width: 1, height: h))
            c.fill(CGRect(x: x, y: 114 - h, width: 1, height: h))
        }
        for i in 0...96 {
            let x = CGFloat(16 + i * 3)
            let wave = abs(sin(Double(i) * 0.14) * cos(Double(i) * 0.41))
            let h = 5 + 62 * wave + Double((i * 31) % 13)
            let color = x >= left && x <= right ? UIColor.black : UIColor(red: 0.53, green: 0.86, blue: 0.82, alpha: 1) // native-ok: fixed scene palette of the game art (city-play port)
            c.setFillColor(color.cgColor)
            c.fill(CGRect(x: x - 0.8, y: 62 - h / 2, width: 1.6, height: h))
        }
    }

    static let needle = UIGraphicsImageRenderer(size: CGSize(width: 14, height: 124)).image { renderer in
        let c = renderer.cgContext
        c.setShadow(offset: .zero, blur: 2, color: UIColor.black.cgColor)
        c.setFillColor(UIColor.white.cgColor)
        c.fill(CGRect(x: 5.5, y: 10, width: 3, height: 104))
        for (edge, tip): (CGFloat, CGFloat) in [(2, 16), (122, 108)] {
            c.move(to: CGPoint(x: 0, y: edge))
            c.addLine(to: CGPoint(x: 14, y: edge))
            c.addLine(to: CGPoint(x: 7, y: tip))
            c.closePath()
            c.fillPath()
        }
    }
}
