import AVFoundation
import SwiftUI

/// 街景循环片，没有声音。放不出来就什么都不画，下面那张图还在。
#if canImport(UIKit)
struct StreetLoop: UIViewRepresentable {
    var url: URL

    func makeUIView(context: Context) -> Screen { Screen() }
    func updateUIView(_ view: Screen, context: Context) { view.play(url) }
    static func dismantleUIView(_ view: Screen, coordinator: ()) { view.stop() }

    final class Screen: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        private var looper: AVPlayerLooper?
        private var url: URL?

        func play(_ next: URL) {
            guard next != url else { return }
            stop()
            url = next
            let player = AVQueuePlayer()
            player.isMuted = true
            // 不抢玩家自己在放的歌，也不让屏幕一直亮着
            player.preventsDisplaySleepDuringVideoPlayback = false
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: next))
            let screen = layer as! AVPlayerLayer
            screen.videoGravity = .resizeAspectFill
            screen.player = player
            player.play()
        }

        func stop() {
            (layer as! AVPlayerLayer).player?.pause()
            (layer as! AVPlayerLayer).player = nil
            looper = nil; url = nil
        }

        /// 从后台回来，系统会把片子停住。
        override func didMoveToWindow() {
            super.didMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            guard window != nil else { return }
            NotificationCenter.default.addObserver(self, selector: #selector(resume), name: UIApplication.willEnterForegroundNotification, object: nil)
            resume()
        }
        @objc private func resume() { (layer as! AVPlayerLayer).player?.play() }
    }
}
#else
struct StreetLoop: View { var url: URL; var body: some View { Color.clear } }
#endif
