import Foundation

/// r17-L18 (G2 #8) `keepGoingSeq`: how many times this run has hit an author-marked intermediate answer
/// (`wrongReplies[].keepGoing`). The server only sends it once it is positive. The mini-program `playkit-qa`
/// observer replays its 「接着想」 cue whenever the number grows, so a second hit on the same reply is announced
/// again instead of looking like a re-read. Old servers send nothing: `seq` is 0 and nothing ever pulses.
public enum PlayKitKeepGoingPulse {
    public static func seq(segment: PlayWireValue) -> Int {
        guard let value = segment["keepGoingSeq"].integer, value > 0, value < Int(Int32.max) else { return 0 }
        return value
    }

    /// True only when the new segment reports a later hit than the one already shown.
    public static func isNewHit(previous: Int, segment: PlayWireValue) -> Bool {
        seq(segment: segment) > max(0, previous)
    }
}
