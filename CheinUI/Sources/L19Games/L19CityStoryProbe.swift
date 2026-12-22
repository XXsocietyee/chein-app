import Foundation

/// Reads where the player is from the owner's City Orienteering page (`S`, its running story). Reads only: it sets
/// nothing, calls nothing that changes the game, and leaves out answers, clues, endings and later chapters.
enum L19CityStoryProbe {
    static let call = #"""
    (function () {
        try {
            if (typeof S !== 'object' || !S || !S.g || !S.ex || !S.ex.char) return null;
            var ch = S.inEnding ? S.ending : S.route[S.ci], c = S.ex.char, stop = S.stops[S.si];
            var text = function (v) { return String(v == null ? '' : v).slice(0, 200); };
            var list = function (v, n) { return (Array.isArray(v) ? v : []).slice(0, n).map(text); };
            return JSON.stringify({
                themeID: text(S.g.id), themeName: text(S.g.name), chapter: text(ch && ch.name),
                stopsDone: Math.min(S.si, S.stops.length), stopsTotal: S.stops.length,
                nextStop: stop && stop.n && stop.n.name ? text(stop.n.name) : null,
                character: text(c.n), opening: text(c.open), questions: list(c.sugs, 6), replies: list(c.fb, 8)
            });
        } catch (e) { return null; }
    })()
    """#
}
