import SRCore
import SRSkins
import SRStory
import SwiftUI

/// 纸本的一道折痕：上面一线暗，下面一线亮，左右淡掉。
struct StoryFoldLine: View {
    let margin: Double
    @Environment(\.storySkin) private var skin

    var body: some View {
        let night = skin.pal == .standard
        LinearGradient(colors: [StoryPaint.dark.opacity(0), StoryPaint.dark.opacity(night ? 0.5 : 0.22), StoryPaint.dark.opacity(0)], startPoint: .leading, endPoint: .trailing)
            .frame(height: StoryPageFold.height)
            .overlay(alignment: .top) {
                (night ? Color(RGBA(0xFFF0D2, 0.09)) : StoryPaint.light.opacity(0.6)).frame(height: 1).offset(y: 1)
            }
            .padding(.horizontal, -margin)
            .padding(.top, StoryTextMetrics(look: skin.look, pal: skin.pal).ruled ? 10 : 0)
            .padding(.bottom, StoryPageFold.after)
            .accessibilityHidden(true)
    }
}

/// 翻动时纸边微微卷起来，停下就平。只有纸本有；减弱动态时没有。
struct StoryPaperCurlView: View {
    let model: StoryPageModel
    @Environment(\.storySkin) private var skin
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var sheet = Sheet()
    @State private var isMoving = false

    @MainActor private final class Sheet {
        var curl = StoryPaperCurl()
        func step(_ offset: Double, _ date: Date) -> StoryPaperCurl {
            curl.step(offset: offset, at: date.timeIntervalSinceReferenceDate)
            return curl
        }
    }

    var body: some View {
        TimelineView(.animation(paused: !isMoving)) { clock in
            let curl = isMoving ? sheet.step(model.shownOffset, clock.date) : StoryPaperCurl()
            ZStack {
                edges.opacity(curl.lift)
                band(isTop: true).frame(height: 110).scaleEffect(y: 0.35 + 0.65 * curl.top, anchor: .top).opacity(curl.top)
                    .padding(.top, 96).frame(maxHeight: .infinity, alignment: .top)
                band(isTop: false).frame(height: 120).scaleEffect(y: 0.35 + 0.65 * curl.bottom, anchor: .bottom).opacity(curl.bottom)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .onChange(of: model.shownOffset) { if !isMoving, !reduced { isMoving = true } }
        .task(id: isMoving) {
            while isMoving, (try? await Task.sleep(for: .milliseconds(250))) != nil {
                if sheet.curl.isFlat { isMoving = false }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var night: Bool { skin.pal == .standard }

    /// 卷起来那条边的明暗，从里到外。
    private func band(isTop: Bool) -> some View {
        let shade = night ? StoryPaint.dark : Color(RGBA(0x463016)), shine = night ? Color(RGBA(0xFFECC8)) : StoryPaint.light
        let stops: [Gradient.Stop] = night
            ? [.init(color: shade.opacity(0), location: 0), .init(color: shade.opacity(0.12), location: 0.52), .init(color: shine.opacity(isTop ? 0.06 : 0.07), location: isTop ? 0.82 : 0.8),
               .init(color: shine.opacity(0.03), location: 0.88), .init(color: shade.opacity(isTop ? 0.35 : 0.45), location: 1)]
            : [.init(color: shade.opacity(0), location: 0), .init(color: shade.opacity(0.05), location: 0.52), .init(color: shine.opacity(isTop ? 0.28 : 0.3), location: isTop ? 0.8 : 0.78),
               .init(color: shine.opacity(isTop ? 0.1 : 0.12), location: isTop ? 0.88 : 0.86), .init(color: shade.opacity(isTop ? 0.16 : 0.2), location: 1)]
        return LinearGradient(stops: stops, startPoint: isTop ? .bottom : .top, endPoint: isTop ? .top : .bottom)
    }

    /// 四边往里收的一圈暗。
    private var edges: some View {
        let tone = (night ? StoryPaint.dark : Color(RGBA(0x3C2812))).opacity(night ? 0.25 : 0.08), none = tone.opacity(0)
        return ZStack {
            HStack(spacing: 0) {
                LinearGradient(colors: [tone, none], startPoint: .leading, endPoint: .trailing).frame(width: 25)
                Spacer(minLength: 0)
                LinearGradient(colors: [none, tone], startPoint: .leading, endPoint: .trailing).frame(width: 25)
            }
            VStack(spacing: 0) {
                LinearGradient(colors: [tone, none], startPoint: .top, endPoint: .bottom).frame(height: 25)
                Spacer(minLength: 0)
                LinearGradient(colors: [none, tone], startPoint: .top, endPoint: .bottom).frame(height: 40)
            }
        }
    }
}
