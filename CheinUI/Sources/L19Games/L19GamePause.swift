import Foundation
#if canImport(WebKit)
import WebKit
#endif

/// G3: the page side of pausing a city game (Monopoly, Mist, Orienteering) while the app keeps it in memory.
///
/// Measured in Chromium (Tests/GamesKeep/chromium_hidden_probe.js, a hidden tab, raw CDP): `requestAnimationFrame`
/// stops, but `setTimeout` / `setInterval` keep firing (about once a second), Web Audio keeps playing and
/// `performance.now()` keeps running. So hiding the web view alone does not pause a game. This script, added to the
/// page before the game's own code, does the rest when the app calls `pause()`:
/// - timers and animation frames the page asked for are held (their native timers are cancelled, so nothing wakes
///   the phone) and restarted on `resume()` with the time they had left;
/// - `performance.now()` and frame timestamps stand still while paused, so the game's animations and counters go on
///   from the same point (`Date.now()` stays the wall clock: the games use it for real dates);
/// - playing `<audio>` / `new Audio()` elements, running `AudioContext`s, speech and CSS/Web animations are paused and
///   only those are started again. The games' own sound settings are never read or changed.
/// If anything is missing the script installs nothing and the game runs as before (`pauseCall` then does nothing).
/// The native side also calls `setAllMediaPlaybackSuspended(true)` (iOS 15+ / macOS 12+) as a second stop for media.
enum L19GamePause {
    /// Added at document start, main frame only, before `L19GameGuard.install` loads the page.
    static let script: String = #"""
    /*chein-keep*/(function () {
      try {
        if (window.__cheinKeep) return;
        var W = window, P = W.performance;
        if (!P || typeof P.now !== 'function' || typeof W.requestAnimationFrame !== 'function') return;
        var realNow = P.now.bind(P);
        var st = W.setTimeout, ct = W.clearTimeout, si = W.setInterval, ci = W.clearInterval;
        var raf = W.requestAnimationFrame, caf = W.cancelAnimationFrame;
        var paused = false, since = 0, shift = 0, seq = 9000000, ran = 0, lastFrame = 0;
        var timers = {}, frames = {}, media = new Set(), contexts = [], held = null;
        function now() { return (paused ? since : realNow()) - shift; }
        function call(t) { ran++; t.fn.apply(W, t.args); }
        function start(k, t, first, fresh) {
          t.due = now() + first;
          if (!t.rep) {
            t.n = st.call(W, function () { var x = timers[k]; if (!x) return; delete timers[k]; call(x); }, first);
          } else if (fresh) {
            t.n = si.call(W, function () { var x = timers[k]; if (!x) return; x.due = now() + x.ms; call(x); }, t.ms);
          } else {
            t.n = st.call(W, function () { var x = timers[k]; if (!x) return; start(k, x, x.ms, true); call(x); }, first);
          }
        }
        function add(rep, native) {
          return function (fn, ms) {
            if (typeof fn !== 'function') return native.apply(W, arguments);
            var k = ++seq, d = Math.max(0, Number(ms) || 0);
            var t = { fn: fn, args: Array.prototype.slice.call(arguments, 2), ms: d, rep: rep, n: null, due: 0, left: d };
            timers[k] = t;
            if (!paused) start(k, t, d, true);
            return k;
          };
        }
        function clear(k) {
          var t = timers[k];
          if (!t) { ct.call(W, k); return; }
          delete timers[k];
          if (t.n != null) { ct.call(W, t.n); ci.call(W, t.n); }
        }
        function frame(k, time) {
          var f = frames[k];
          if (!f) return;
          delete frames[k];
          ran++;
          // A frame right after resume can carry a time from just before the resume call: never step back.
          var at = time - shift;
          if (at < lastFrame) at = lastFrame;
          lastFrame = at;
          f.cb.call(W, at);
        }
        function ask(k, f) { f.n = raf.call(W, function (time) { frame(k, time); }); }
        function pause() {
          if (paused) return true;
          since = realNow();
          paused = true;
          Object.keys(timers).forEach(function (k) {
            var t = timers[k];
            if (t.n == null) return;
            ct.call(W, t.n); ci.call(W, t.n); t.n = null;
            t.left = Math.max(0, t.due - now());
          });
          Object.keys(frames).forEach(function (k) {
            var f = frames[k];
            if (f.n != null) { caf.call(W, f.n); f.n = null; }
          });
          var h = { media: [], contexts: [], speech: false, anims: [] };
          held = h;
          try { document.querySelectorAll('audio,video').forEach(function (m) { media.add(m); }); } catch (e) {}
          media.forEach(function (m) { try { if (!m.paused && !m.ended) { h.media.push(m); m.pause(); } } catch (e) {} });
          contexts = contexts.filter(function (c) { return c.state !== 'closed'; });
          contexts.forEach(function (c) { try { if (c.state === 'running') { h.contexts.push(c); c.suspend(); } } catch (e) {} });
          try { var S = W.speechSynthesis; if (S && S.speaking && !S.paused) { S.pause(); h.speech = true; } } catch (e) {}
          try {
            if (document.getAnimations) document.getAnimations().forEach(function (a) {
              if (a.playState === 'running') { h.anims.push(a); a.pause(); }
            });
          } catch (e) {}
          return true;
        }
        function resume() {
          if (!paused) return true;
          shift += realNow() - since;
          paused = false;
          var h = held || { media: [], contexts: [], speech: false, anims: [] };
          held = null;
          h.anims.forEach(function (a) { try { a.play(); } catch (e) {} });
          h.contexts.forEach(function (c) { try { if (c.state === 'suspended') c.resume(); } catch (e) {} });
          if (h.speech) { try { W.speechSynthesis.resume(); } catch (e) {} }
          h.media.forEach(function (m) { try { var p = m.play(); if (p && p.catch) p.catch(function () {}); } catch (e) {} });
          Object.keys(timers).forEach(function (k) { var t = timers[k]; if (t.n == null) start(k, t, t.left, false); });
          Object.keys(frames).forEach(function (k) { var f = frames[k]; if (f.n == null) ask(k, f); });
          return true;
        }
        var Ctx = [];
        ['AudioContext', 'webkitAudioContext'].forEach(function (name) {
          var C = W[name];
          if (typeof C !== 'function') return;
          try {
            var K = class extends C { constructor(...a) { super(...a); try { contexts.push(this); } catch (e) {} } };
            Ctx.push([name, K]);
          } catch (e) {}
        });
        var MP = W.HTMLMediaElement && W.HTMLMediaElement.prototype, play = MP && MP.play;
        P.now = function () { return now(); };
        W.setTimeout = add(false, st);
        W.setInterval = add(true, si);
        W.clearTimeout = clear;
        W.clearInterval = clear;
        W.requestAnimationFrame = function (cb) {
          if (typeof cb !== 'function') return raf.call(W, cb);
          var k = ++seq, f = { cb: cb, n: null };
          frames[k] = f;
          if (!paused) ask(k, f);
          return k;
        };
        W.cancelAnimationFrame = function (k) {
          var f = frames[k];
          if (!f) { caf.call(W, k); return; }
          delete frames[k];
          if (f.n != null) caf.call(W, f.n);
        };
        Ctx.forEach(function (pair) { try { W[pair[0]] = pair[1]; } catch (e) {} });
        if (typeof play === 'function') {
          MP.play = function () { try { media.add(this); } catch (e) {} return play.apply(this, arguments); };
        }
        Object.defineProperty(W, '__cheinKeep', { value: Object.freeze({
          pause: pause,
          resume: resume,
          get paused() { return paused; },
          get ran() { return ran; }
        }) });
      } catch (e) {}
    })();/*end-chein-keep*/
    """#

    /// Pauses the page. Never throws into the page; does nothing when the script did not install.
    static let pauseCall = "(function(){try{var k=window.__cheinKeep;return !!(k&&k.pause());}catch(e){return false;}})()"

    /// Continues the page from where it was paused.
    static let resumeCall = "(function(){try{var k=window.__cheinKeep;return !!(k&&k.resume());}catch(e){return false;}})()"

    #if canImport(WebKit)
    @MainActor
    static var userScript: WKUserScript {
        WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }
    #endif
}
