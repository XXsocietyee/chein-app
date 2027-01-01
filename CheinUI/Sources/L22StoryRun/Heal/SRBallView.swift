#if canImport(UIKit)
import SwiftUI

struct SRBallView: View {
    let job: SRBallJob, ink: Color, pet: DGPet, feel: DGFeelSink?
    let submit: @MainActor (SRBallJob) async -> Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var motion = SRHealMotion()
    @State private var game: SRBall?
    @State private var tapping = false
    @State private var retry = false
    @State private var attempt = 0
    @State private var player: SRPetPlayer?

    var body: some View {
        VStack(spacing: 8) {
            Text(job.what == "sta" ? "体力" : job.what == "hp" ? "生命" : "生命和体力")
                .font(.headline)
            GeometryReader { geo in
                ZStack {
                    if let game {
                        ForEach(game.bits.indices, id: \.self) { i in
                            let bit = game.bits[i]
                            if game.seconds >= bit.born && game.left > 0 {
                                Image(systemName: "heart.fill").font(.title2).foregroundStyle(.red)
                                    .position(x: bit.x, y: bit.y).accessibilityHidden(true)
                            }
                        }
                        if let player, let p = game.pet {
                            SRPetPicture(player: player, reduced: reduced)
                                .frame(width: 86, height: 91).position(x: p.x, y: p.y).accessibilityHidden(true)
                        }
                        if !reduced {
                            Circle().fill(ink).frame(width: 30, height: 30)
                                .position(x: game.x, y: game.y).accessibilityHidden(true)
                        }
                        Text("\(game.left)").font(.largeTitle.bold()).monospacedDigit()
                            .padding(8).background(.regularMaterial, in: Capsule())
                            .accessibilityLabel("还差 \(game.left) 次")
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .task(id: geo.size) {
                    guard geo.size.width > 0, geo.size.height > 0, game == nil else { return }
                    let left = job.resumeKey.map { UserDefaults.standard.integer(forKey: $0) } ?? 60
                    game = SRBall(width: geo.size.width, height: geo.size.height, left: left, seed: .random(in: 1...UInt64.max))
                }
            }
            Group {
                if retry {
                    Button("再试一次") { retry = false; attempt += 1 }
                } else if game?.left == 0 {
                    ProgressView()
                } else if tapping || voiceOver || reduced {
                    Button("点按弹球") { game?.tap() }
                } else {
                    Label("摇一摇手机", systemImage: "iphone.radiowaves.left.and.right")
                }
            }
            .font(.headline).frame(maxWidth: .infinity, minHeight: 52).contentShape(Capsule())
            .buttonStyle(.borderedProminent).controlSize(.large)
        }
        .padding().foregroundStyle(ink)
        .onAppear { player = SRPetPlayer(pet: pet, size: .stage) }
        .task(id: phase) {
            guard phase == .active else { return }
            motion.start()
            defer { motion.stop() }
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, var next = game else { continue }
                if !tapping && !voiceOver && !reduced {
                    if case .tilt(_, _, let shake)? = motion.input {
                        if next.seconds >= 0.52 { next.shake(x: shake.x, y: shake.y, dt: 0.016) }
                    } else if next.seconds >= 4.5 { tapping = true }
                }
                next.advance(0.016)
                if next.left != game?.left {
                    if let key = job.resumeKey, next.left > 0 { UserDefaults.standard.set(next.left, forKey: key) }
                    feel?.buzz(next.left == 0 ? .healFull : .healHit)
                }
                game = next
                if next.left == 0 && next.seconds >= job.wait { break }
            }
        }
        .task(id: ready ? attempt : -1) {
            guard ready else { return }
            for delay in [0, 2, 4, 8] {
                if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
                guard !Task.isCancelled else { return }
                if await submit(job) {
                    if let key = job.resumeKey { UserDefaults.standard.removeObject(forKey: key) }
                    return
                }
            }
            if !Task.isCancelled { retry = true }
        }
    }

    private var ready: Bool { game.map { $0.left == 0 && $0.seconds >= job.wait } ?? false }
}
#endif
