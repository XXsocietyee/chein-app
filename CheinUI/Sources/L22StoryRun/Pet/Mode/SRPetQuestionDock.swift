#if canImport(UIKit)
import SwiftUI
import SRQuestions

/// 题壳只交已经确认过的反馈。没有回执时沿用故事页那一只，安静等待。
struct SRPetQuestionDock: View {
    let dock: SRPetDock
    let who: DGPet
    let visit: QZPetVisit?
    let speaks: Bool
    let onHint: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var player: SRPetPlayer?

    private var clip: DGPetClip {
        visit.flatMap { DGPetClip(rawValue: $0.act.rawValue) } ?? .idle
    }

    var body: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            if let visit, speaks, !visit.line.isEmpty, !visit.besideHint {
                ViewThatFits(in: .vertical) {
                    SRPetDockBubble(line: visit.line).fixedSize(horizontal: false, vertical: true)
                    if visit.offersHint { Image(systemName: "lightbulb.fill").frame(width: 44, height: 44) }
                    else { Color.clear.frame(height: 1) }
                }
                .transition(.opacity)
            }
            if let player {
                SRPetPicture(player: player, reduced: reduced).frame(width: dock.width, height: dock.height)
            }
        }
        .frame(height: dock.height)
        .padding(.trailing, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(speaks ? visit?.line ?? who.name : who.name)
        .accessibilityAction { if visit?.offersHint == true { onHint() } }
        .onTapGesture { onHint() }
        .allowsHitTesting(visit?.offersHint == true && speaks)
        .onAppear { player = SRPetPlayer(pet: who, size: .stage); player?.set(clip) }
        .onChange(of: clip) { _, value in player?.set(value) }
        .animation(reduced ? nil : .easeOut(duration: 0.2), value: speaks)
        .padding(.bottom, dock.bottom)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }
}

private struct SRPetDockKey: EnvironmentKey { static let defaultValue: Bool? = nil }
extension EnvironmentValues {
    var showRunPet: Bool? {
        get { self[SRPetDockKey.self] }
        set { self[SRPetDockKey.self] = newValue }
    }
}
#endif
