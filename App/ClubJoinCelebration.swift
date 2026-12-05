import SwiftUI

/// OWNER RULE 3 (11-28) celebration "club joined": the first entry after joining (MP `maybeWelcome`) is the one moment
/// that gets character. The club symbol springs in and bounces once while a short lantern `CYBurst` plays behind it,
/// with one success haptic. Reduce Motion / Low Power: the symbol shows in place and `CYBurst` draws nothing.
struct ClubJoinCelebrationMark: View {
    /// cloud-1205 reward-moments: the club's own emblem (`ClubRecord.logo`). The generic symbol only while it loads
    /// or when the club has none.
    var logo: String? = nil
    @State private var arrived = false
    @QuestifyReduceMotion private var reduceMotion

    var body: some View {
        ZStack {
            if arrived && !reduceMotion {
                CYBurst(origin: .center, count: 32, duration: CYMotion.Duration.burst, style: .dust, reach: 84,
                        colors: [CYNight.lantern, CYNight.lanternHot, CYColor.brand])
                    .frame(maxWidth: .infinity)
                    .frame(height: 120)
            }
            Group {
                if let url = QuestifyCardArtwork.safeURL(logo) {
                    // The emblem is the object: it springs in once (`CYMotion.celebrate`), no symbol bounce on top.
                    CYAsyncImage(url: url) { image in
                        image.resizable().scaledToFit()
                    } placeholder: {
                        symbol
                    }
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
                } else {
                    symbol.symbolEffect(.bounce, value: arrived && !reduceMotion)
                }
            }
            .scaleEffect(arrived || reduceMotion ? 1 : 0.6)
            .opacity(arrived || reduceMotion ? 1 : 0)
        }
        .frame(maxWidth: .infinity, minHeight: 56)
        .accessibilityHidden(true)
        .cyHaptic(.success, trigger: arrived)
        .onAppear(perform: land)
    }

    private var symbol: some View {
        Image(systemName: "person.3.fill")
            .accessibilityHidden(true)
            .font(.largeTitle)
            .imageScale(.large)
            .foregroundStyle(.tint)
    }

    private func land() {
        guard !arrived else { return }
        if reduceMotion { arrived = true }
        else { withAnimation(CYMotion.celebrate) { arrived = true } }
    }
}
