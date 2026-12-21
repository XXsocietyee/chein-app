import CheinDesign
import SwiftUI

enum V4MomentsMotion {
    static let fade = Animation.easeOut(duration: 0.15)

    static func spring(reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : CheinMotion.pop
    }

    static func settle(reduceMotion: Bool) -> Animation {
        reduceMotion ? fade : CheinMotion.push
    }
}

struct V4MomentChrome: ViewModifier {
    let title: String
    @Binding var playToken: Int
    @Binding var skipToken: Int
    let lang: CheinLang
    var shareText: String? = nil

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(V4MomentsCopy.replay.text(lang)) {
                        playToken += 1
                    }
                    .accessibilityIdentifier("v4.moments.replay")
                }
                if let shareText {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: shareText) {
                            Label(V4MomentsCopy.share.text(lang), systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("v4.moments.share")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: CheinSpace.cardGap) {
                    Button(V4MomentsCopy.skip.text(lang)) {
                        skipToken += 1
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .frame(minHeight: CheinHit.minimum)
                    .accessibilityIdentifier("v4.moments.skip")

                    Button(V4MomentsCopy.play.text(lang)) {
                        playToken += 1
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .frame(minHeight: CheinHit.minimum)
                    .accessibilityIdentifier("v4.moments.play")
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinSpace.cardGap)
            }
    }
}

extension View {
    func v4MomentChrome(
        title: String,
        playToken: Binding<Int>,
        skipToken: Binding<Int>,
        lang: CheinLang,
        shareText: String? = nil
    ) -> some View {
        modifier(V4MomentChrome(
            title: title,
            playToken: playToken,
            skipToken: skipToken,
            lang: lang,
            shareText: shareText
        ))
    }
}
