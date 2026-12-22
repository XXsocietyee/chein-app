import CheinDesign
import CoreGraphics
import Foundation
#if canImport(WebKit)
import WebKit
#endif
#if os(iOS)
import Photos
import UIKit
#endif

/// G1 share a game picture, G2 save it to Photos (docs/games/GAME-HOST-1222.md). The owner's games stay untouched: a
/// page script catches the demo share/save buttons and posts one message per tap on `cheinPicture`; the app answers
/// with the system share sheet or an add-only save. Everything the page sends is untrusted and checked here.
///
/// | Button (game) | Picture |
/// |---|---|
/// | 分享地契 on a shop screen (monopoly.deed) | snapshot of the deed card `.gdeed` |
/// | 分享地契 in the long-press menu (monopoly.card) | snapshot of the place card, its buttons hidden and the route row cut off |
/// | 分享 on the walk result (mist.walk) | snapshot of `.mset`, cut above its buttons |
/// | 存到相册 on the souvenir card (world.souvenir) | snapshot of `.sc__card` |
/// | 存到相册 on the plain finish screen (world.finish) | snapshot of `.fin__c`, cut above its buttons |
/// | 保存图片 in the share card (world.share-card) | snapshot of `.sharecard` |
/// | 发给朋友 on the Christmas card (world.xmas-share) | snapshot of `.xcard__c` |
/// | 保存到相册 on the Christmas card (world.xmas-save) | the game's own 1080 × 1440 canvas picture |
/// | 保存到相册 in the daily sign game (world.sign) | the game's own sign canvas; a snapshot of it if the page may not read it |
enum L19GamePicture {
    static let channel = "cheinPicture"
    /// A data URL longer than this is refused (the page checks the same limit before posting).
    static let maxDataURLLength = 12 * 1024 * 1024

    static let failed = CheinCopy(zh: "没能生成图片，请再试一次", en: "Couldn't make the picture. Try again")
    static let notSaved = CheinCopy(zh: "没有保存，请再试一次", en: "Not saved. Try again")

    enum Kind: String, Sendable, Equatable {
        case share
        case save
    }

    /// What a button does and where its picture may come from.
    struct Spec: Sendable, Equatable {
        let kind: Kind
        /// The page's own picture, sent as a PNG or JPEG data URL.
        let canvas: Bool
        /// A rectangle of the web view, taken as a snapshot.
        let snapshot: Bool
    }

    static let buttons: [String: Spec] = [
        "monopoly.deed": Spec(kind: .share, canvas: false, snapshot: true),
        "monopoly.card": Spec(kind: .share, canvas: false, snapshot: true),
        "mist.walk": Spec(kind: .share, canvas: false, snapshot: true),
        "world.souvenir": Spec(kind: .save, canvas: false, snapshot: true),
        "world.finish": Spec(kind: .save, canvas: false, snapshot: true),
        "world.share-card": Spec(kind: .save, canvas: false, snapshot: true),
        "world.xmas-share": Spec(kind: .share, canvas: false, snapshot: true),
        "world.xmas-save": Spec(kind: .save, canvas: true, snapshot: false),
        "world.sign": Spec(kind: .save, canvas: true, snapshot: true),
    ]

    enum Source: Sendable, Equatable {
        /// A rectangle in the page's CSS pixels and the page's viewport size at that moment.
        case snapshot(CGRect, viewport: CGSize)
        /// Decoded PNG or JPEG bytes.
        case image(Data)
    }

    struct Request: Sendable, Equatable {
        let id: Int
        let kind: Kind
        let button: String
        let source: Source
    }

    enum Saved: Sendable, Equatable {
        case saved
        case denied
        case failed
    }

    /// The game whose page gets the picture script. play-session keeps its real plays as they are (brief rule 7).
    static func game(for pageID: String) -> String? {
        switch pageID {
        case "monopoly": return "monopoly"
        case "city-fog": return "mist"
        case "orienteering", "orient-world": return "world"
        default: return nil
        }
    }

    /// The document-end script for one game, or nil for anything else.
    static func script(game: String) -> String? {
        guard game == "monopoly" || game == "mist" || game == "world" else { return nil }
        return page + "('" + game + "');"
    }

    /// The answer to message `id`: the page finishes the tap (restores the card, plays the game's own step, drops the demo line).
    static func doneScript(id: Int) -> String {
        "window.__cheinPicture && window.__cheinPicture.done(\(id));"
    }

    /// The message's id, a whole number from 1 to 1,000,000; nil otherwise.
    static func messageID(_ body: Any) -> Int? {
        guard let fields = body as? [String: Any], let value = number(fields["id"]) else { return nil }
        guard value >= 1, value <= 1_000_000, value == value.rounded() else { return nil }
        return Int(value)
    }

    /// Accepts only version 1 messages for a known button of this game, with the kind and source that button allows.
    static func decode(_ body: Any, game: String) -> Request? {
        guard let fields = body as? [String: Any],
              number(fields["v"]) == 1,
              let id = messageID(body),
              let kindName = fields["kind"] as? String,
              let kind = Kind(rawValue: kindName),
              let button = fields["button"] as? String,
              button.hasPrefix(game + "."),
              let spec = buttons[button],
              spec.kind == kind else { return nil }
        if let url = fields["image"] {
            guard spec.canvas, fields["rect"] == nil, let text = url as? String,
                  let data = imageData(fromDataURL: text) else { return nil }
            return Request(id: id, kind: kind, button: button, source: .image(data))
        }
        guard spec.snapshot, let area = rect(fields["rect"]), let viewport = size(fields["viewport"]) else { return nil }
        return Request(id: id, kind: kind, button: button, source: .snapshot(area, viewport: viewport))
    }

    /// PNG or JPEG bytes from a base64 data URL of at most `maxDataURLLength` characters; nil for anything else.
    static func imageData(fromDataURL text: String) -> Data? {
        guard text.utf8.count <= maxDataURLLength else { return nil }
        let png = "data:image/png;base64,"
        let jpeg = "data:image/jpeg;base64,"
        let payload: Substring
        let magic: [UInt8]
        if text.hasPrefix(png) {
            payload = text.dropFirst(png.count)
            magic = [0x89, 0x50, 0x4E, 0x47]
        } else if text.hasPrefix(jpeg) {
            payload = text.dropFirst(jpeg.count)
            magic = [0xFF, 0xD8, 0xFF]
        } else {
            return nil
        }
        guard let data = Data(base64Encoded: String(payload)), data.count > magic.count,
              Array(data.prefix(magic.count)) == magic else { return nil }
        return data
    }

    /// The page's rectangle in the web view's points. Nil unless it lies inside the view (half a point of rounding
    /// allowed) and is at least 8 points each way.
    static func snapshotRect(_ area: CGRect, viewport: CGSize, bounds: CGSize) -> CGRect? {
        guard viewport.width > 0, viewport.height > 0, bounds.width > 0, bounds.height > 0 else { return nil }
        let scaleX = bounds.width / viewport.width
        let scaleY = bounds.height / viewport.height
        let mapped = CGRect(x: area.minX * scaleX, y: area.minY * scaleY, width: area.width * scaleX, height: area.height * scaleY)
        let view = CGRect(origin: .zero, size: bounds)
        guard view.insetBy(dx: -0.5, dy: -0.5).contains(mapped) else { return nil }
        let inside = mapped.intersection(view)
        guard !inside.isNull, inside.width >= 8, inside.height >= 8 else { return nil }
        return inside
    }

    /// What the player is told after a save.
    @MainActor
    static func note(for saved: Saved) -> (copy: CheinCopy, haptic: CheinHaptic) {
        switch saved {
        case .saved: return (CheinPhotoSave.saved, .success)
        case .denied: return (CheinPhotoSave.denied, .error)
        case .failed: return (notSaved, .error)
        }
    }

    private static func number(_ value: Any?) -> Double? {
        guard let value = value as? NSNumber else { return nil }
        let double = value.doubleValue
        return double.isFinite ? double : nil
    }

    private static func rect(_ value: Any?) -> CGRect? {
        guard let fields = value as? [String: Any],
              let x = number(fields["x"]), let y = number(fields["y"]),
              let width = number(fields["width"]), let height = number(fields["height"]),
              width > 0, height > 0, abs(x) <= 20_000, abs(y) <= 20_000, width <= 20_000, height <= 20_000 else { return nil }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private static func size(_ value: Any?) -> CGSize? {
        guard let fields = value as? [String: Any],
              let width = number(fields["width"]), let height = number(fields["height"]),
              width > 0, height > 0, width <= 20_000, height <= 20_000 else { return nil }
        return CGSize(width: width, height: height)
    }

    #if os(iOS)
    /// Adds the picture to Photos with add-only access, asked the first time the player saves.
    static func save(_ png: Data) async -> Saved {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
    #endif

    /// The page script, called with the game key. Tests/GamePictureWeb runs this same text in the real game files.
    static let page = #"""
    (function (GAME) {
        'use strict';
        var hs = window.webkit && window.webkit.messageHandlers, h = hs && hs.cheinPicture;
        if (!h || window.__cheinPicture) return;
        var LIMIT = 12 * 1024 * 1024;
        var WAIT = 4000;
        var TAPS = {
            monopoly: [
                {id: 'monopoly.deed', kind: 'share', demo: '地契图已生成', match: '#phone .grbtns [data-a="share"]',
                    card: function (b) { var s = b.closest('.gscreen'); return s && s.querySelector('.gdeed'); }},
                {id: 'monopoly.card', kind: 'share', demo: '地契图已生成', match: '#phone [data-a="ctx-share"]',
                    card: function () { return document.querySelector('#ovl .gcard'); }, cut: '.pc-main', hide: '.pc-x, .pc-turn, .pc-tag'}
            ],
            mist: [
                {id: 'mist.walk', kind: 'share', demo: '分享图已生成', match: '#phone .mset [data-a="share"]',
                    card: function (b) { return b.closest('.mset'); }, cut: '.ms-acts'}
            ],
            world: [
                {id: 'world.souvenir', kind: 'save', demo: '（演示）已存到“照片”', match: '.sc__acts button', text: '存到相册',
                    card: function (b) { var s = b.closest('.sc__acts').parentElement; return s && s.querySelector('.sc__card'); }},
                {id: 'world.finish', kind: 'save', demo: '（演示）已存到“照片”', match: '.fin__c .fin__acts button', text: '存到相册',
                    card: function (b) { return b.closest('.fin__c'); }, cut: '.fin__acts'},
                {id: 'world.share-card', kind: 'save', demo: '（演示）长按图片即可保存', match: '.sheet .sbtn', text: '保存图片',
                    card: function (b) { return b.closest('.sheet').querySelector('.sharecard'); }},
                {id: 'world.xmas-share', kind: 'share', demo: '已生成分享卡片', match: '.xcard .xcard__go--2',
                    card: function (b) { return b.closest('.xcard').querySelector('.xcard__c'); }}
            ]
        };
        var taps = TAPS[GAME];
        if (!taps) return;
        var seq = 0, pending = null, replaying = false;

        function post(message) {
            try { h.postMessage(message); return true; } catch (e) { return false; }
        }
        function frames(n, then) {
            if (n <= 0) return then();
            requestAnimationFrame(function () { frames(n - 1, then); });
        }
        function rectOf(card, cut) {
            var r = card.getBoundingClientRect(), bottom = r.bottom;
            if (cut) {
                var c = card.querySelector(cut);
                if (c) {
                    var cr = c.getBoundingClientRect(), above = c.previousElementSibling, gap = 0;
                    if (above) gap = Math.min(24, Math.max(0, cr.top - above.getBoundingClientRect().bottom));
                    if (cr.height > 0 && cr.top > r.top && cr.top < bottom) bottom = cr.top + gap;
                }
            }
            var x = Math.max(0, r.left), y = Math.max(0, r.top);
            var x2 = Math.min(window.innerWidth, r.right), y2 = Math.min(window.innerHeight, bottom);
            if (x2 - x < 8 || y2 - y < 8) return null;
            return {x: x, y: y, width: x2 - x, height: y2 - y};
        }
        function reveal(job) {
            var r = job.card.getBoundingClientRect();
            if (r.top >= 0 && r.bottom <= window.innerHeight) return;
            for (var n = job.card.parentElement; n && n !== document.body; n = n.parentElement) {
                if (n.scrollHeight > n.clientHeight + 1 && /(auto|scroll)/.test(getComputedStyle(n).overflowY)) {
                    var nr = n.getBoundingClientRect();
                    job.scrolls.push([n, n.scrollTop, n.style.scrollBehavior]);
                    n.style.scrollBehavior = 'auto';
                    n.scrollTop += r.top - nr.top - Math.max(0, (nr.height - r.height) / 2);
                    return;
                }
            }
        }
        function hide(job) {
            var which = [job.rule.hide, job.rule.cut].filter(Boolean).join(', ');
            if (!which) return;
            var list = job.card.querySelectorAll(which);
            for (var i = 0; i < list.length; i++) {
                job.hidden.push([list[i], list[i].style.visibility]);
                list[i].style.visibility = 'hidden';
            }
        }
        function restore(job) {
            job.hidden.forEach(function (p) { p[0].style.visibility = p[1]; });
            job.scrolls.forEach(function (p) { p[0].scrollTop = p[1]; p[0].style.scrollBehavior = p[2]; });
        }
        function finish(id, answered) {
            var job = pending;
            if (!job || job.id !== id) return;
            pending = null;
            clearTimeout(job.timer);
            try { restore(job); } catch (e) {}
            // An answer that comes while the app has paused the game (L19GamePause) finishes the tap after it goes on:
            // the pause script holds setTimeout, so the game's own step never runs in a paused page.
            var keep = window.__cheinKeep;
            if (keep && keep.paused) { setTimeout(function () { replay(job, answered); }, 0); return; }
            replay(job, answered);
        }
        function replay(job, answered) {
            if (answered && job.after) { try { job.after(); } catch (e) {} }
            if (!job.button) return;
            replaying = true;
            try { if (job.button.isConnected) job.button.click(); } catch (e) {} finally { replaying = false; }
            // The replayed tap ends in the game's demo message; when the app answered, it is taken away before it is drawn.
            if (answered && job.rule.demo) {
                var shown = document.querySelectorAll('.toast, .mtoast');
                for (var i = 0; i < shown.length; i++) { if (shown[i].textContent.indexOf(job.rule.demo) === 0) shown[i].remove(); }
            }
        }
        function start(rule, button, card, after) {
            var job = {id: ++seq, rule: rule, button: button, card: card, hidden: [], scrolls: [], timer: 0, after: after};
            pending = job;
            job.timer = setTimeout(function () { finish(job.id, false); }, WAIT);
            try { reveal(job); hide(job); } catch (e) {}
            frames(2, function () {
                var rect = null;
                try { rect = rectOf(card, rule.cut); } catch (e) { rect = null; }
                var sent = rect && post({v: 1, id: job.id, kind: rule.kind, button: rule.id, rect: rect,
                    viewport: {width: window.innerWidth, height: window.innerHeight}});
                if (!sent) finish(job.id, false);
            });
            return job;
        }
        function picture(button, url, after) {
            if (pending || typeof url !== 'string' || url.length > LIMIT || !/^data:image\/(png|jpeg);base64,/.test(url)) return false;
            var job = {id: ++seq, rule: {id: button, demo: null}, button: null, card: null, hidden: [], scrolls: [], timer: 0, after: after};
            pending = job;
            job.timer = setTimeout(function () { finish(job.id, false); }, WAIT);
            if (post({v: 1, id: job.id, kind: 'save', button: button, image: url})) return true;
            finish(job.id, false);
            return false;
        }

        // The app answers every message it accepted with done(id), after the picture was taken.
        try {
            Object.defineProperty(window, '__cheinPicture', {value: Object.freeze({done: function (id) { finish(Number(id), true); }})});
        } catch (e) { return; }

        window.addEventListener('click', function (e) {
            if (replaying) return;
            try {
                var t = e.target;
                if (!t || !t.closest) return;
                for (var i = 0; i < taps.length; i++) {
                    var rule = taps[i], b = t.closest(rule.match);
                    if (!b || (rule.text && b.textContent.trim() !== rule.text)) continue;
                    if (pending) { e.preventDefault(); e.stopImmediatePropagation(); return; }
                    var card = rule.card(b);
                    if (!card) return;
                    e.preventDefault();
                    e.stopImmediatePropagation();
                    start(rule, b, card);
                    return;
                }
            } catch (err) {}
        }, true);

        try {
            if (GAME === 'world') {
                // The Christmas card's save button builds the game's own 1080 × 1440 picture and hands it to pop().
                if (typeof window.pop === 'function') {
                    var pop0 = window.pop;
                    window.pop = function (o) {
                        try {
                            var img = o && o.k === '保存到相册' && o.extra;
                            if (img && img.tagName === 'IMG' && img.classList.contains('xcard__img') && picture('world.xmas-save', String(img.src || ''), null)) {
                                return Promise.resolve(false);
                            }
                        } catch (e) {}
                        return pop0.apply(this, arguments);
                    };
                }
                // The daily sign game draws its picture on a canvas and shows it in a pop-up with a demo line under it.
                var sign = function (popup) {
                    var cv = popup.querySelector('.mg-poster canvas.mg-poster__cv'), demo = popup.querySelector('.mg-demo');
                    if (!cv || !demo || pending) return;
                    var after = function () { demo.remove(); }, url = '';
                    try { url = cv.toDataURL('image/png'); } catch (e) { url = ''; }
                    if (picture('world.sign', url, after)) return;
                    // A canvas the page may not read is taken as a snapshot once the pop-up has grown in.
                    setTimeout(function () { if (!pending && cv.isConnected) start({id: 'world.sign', kind: 'save', demo: null}, null, cv, after); }, 450);
                };
                var ph = document.getElementById('ph');
                if (ph && window.MutationObserver) {
                    new MutationObserver(function (records) {
                        try {
                            records.forEach(function (r) {
                                for (var i = 0; i < r.addedNodes.length; i++) {
                                    var n = r.addedNodes[i];
                                    if (n.nodeType === 1 && n.classList.contains('mg-popw')) sign(n);
                                }
                            });
                        } catch (e) {}
                    }).observe(ph, {childList: true});
                }
            }
        } catch (e) {}
    })
    """#
}

#if canImport(WebKit)
/// Receives `cheinPicture` messages for one game web view.
@MainActor
final class L19GamePictureRelay: NSObject, WKScriptMessageHandler {
    let game: String
    var report: (CheinCopy, CheinHaptic?) -> Void
    private var busy = false

    init(game: String, report: @escaping (CheinCopy, CheinHaptic?) -> Void) {
        self.game = game
        self.report = report
    }

    /// Adds the page script and this handler; call before `L19GameGuard.install` loads the page.
    func attach(to configuration: WKWebViewConfiguration) {
        guard let source = L19GamePicture.script(game: game) else { return }
        configuration.userContentController.addUserScript(WKUserScript(
            source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true
        ))
        configuration.userContentController.add(self, name: L19GamePicture.channel)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == L19GamePicture.channel, message.frameInfo.isMainFrame, let web = message.webView,
              let id = L19GamePicture.messageID(message.body) else { return }
        // One picture at a time; a second tap only finishes on the page.
        guard !busy else {
            answer(web, id)
            return
        }
        guard let request = L19GamePicture.decode(message.body, game: game) else {
            answer(web, id)
            report(L19GamePicture.failed, .error)
            return
        }
        #if os(iOS)
        take(request, from: web)
        #else
        answer(web, id)
        #endif
    }

    private func answer(_ web: WKWebView, _ id: Int) {
        web.evaluateJavaScript(L19GamePicture.doneScript(id: id), completionHandler: nil)
    }

    #if os(iOS)
    private func take(_ request: L19GamePicture.Request, from web: WKWebView) {
        busy = true
        switch request.source {
        case .image(let data):
            answer(web, request.id)
            deliver(request, image: UIImage(data: data), web: web, area: nil)
        case .snapshot(let area, let viewport):
            guard let frame = L19GamePicture.snapshotRect(area, viewport: viewport, bounds: web.bounds.size) else {
                answer(web, request.id)
                deliver(request, image: nil, web: web, area: nil)
                return
            }
            let configuration = WKSnapshotConfiguration()
            configuration.rect = frame
            configuration.afterScreenUpdates = true
            // Taken while the card is still open and its buttons are hidden; the page restores it on done(id).
            web.takeSnapshot(with: configuration) { [weak self, weak web] image, _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if let web { self.answer(web, request.id) }
                    self.deliver(request, image: image, web: web, area: frame)
                }
            }
        }
    }

    private func deliver(_ request: L19GamePicture.Request, image: UIImage?, web: WKWebView?, area: CGRect?) {
        // Re-encoded to PNG: only pixels go out, no metadata from the page or the device.
        guard let png = image?.pngData(), let clean = UIImage(data: png) else {
            busy = false
            report(L19GamePicture.failed, .error)
            return
        }
        switch request.kind {
        case .share:
            busy = false
            guard let web, let presenter = Self.presenter(for: web) else {
                report(L19GamePicture.failed, .error)
                return
            }
            let sheet = UIActivityViewController(activityItems: [clean], applicationActivities: nil)
            if let popover = sheet.popoverPresentationController {
                popover.sourceView = web
                popover.sourceRect = area ?? CGRect(x: web.bounds.midX, y: web.bounds.midY, width: 1, height: 1)
            }
            presenter.present(sheet, animated: true)
        case .save:
            Task { @MainActor [weak self] in
                let saved = await L19GamePicture.save(png)
                guard let self else { return }
                self.busy = false
                let note = L19GamePicture.note(for: saved)
                self.report(note.copy, note.haptic)
            }
        }
    }

    private static func presenter(for web: WKWebView) -> UIViewController? {
        var top = web.window?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }
    #endif
}
#endif
