import SwiftUI

/// OWNER RULE 3 (11-28) celebration "club joined": the first entry after joining (MP `maybeWelcome`) is the one moment
/// that gets character. The club symbol springs in and bounces once while a short lantern `CYBurst` plays behind it,
/// with one success haptic. Reduce Motion / Low Power: the symbol shows in place and `CYBurst` draws nothing.
struct ClubJoinCelebrationMark: View {
    @State private var arrived = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if arrived && !reduceMotion {
                CYBurst(origin: .center, count: 32, duration: 1.15, style: .dust, reach: 84,
                        colors: [CYNight.lantern, CYNight.lanternHot, CYColor.brand])
                    .frame(maxWidth: .infinity)
                    .frame(height: 120)
            }
            Image(systemName: "person.3.fill")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.tint)
                .symbolEffect(.bounce, value: arrived && !reduceMotion)
                .scaleEffect(arrived || reduceMotion ? 1 : 0.6)
                .opacity(arrived || reduceMotion ? 1 : 0)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .accessibilityHidden(true)
        .cyHaptic(.success, trigger: arrived)
        .onAppear(perform: land)
    }

    private func land() {
        guard !arrived else { return }
        if reduceMotion { arrived = true }
        else { withAnimation(.spring(response: 0.5, dampingFraction: 0.62)) { arrived = true } }
    }
}
