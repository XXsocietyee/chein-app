import Combine
import Foundation
#if canImport(WebKit)
import WebKit
#endif

// City Orienteering draws its own back arrow in a chapter, on its maps and in the component gallery, in the same place as
// the app's back button (approved page: proto/pages/core/zz-games.js, `.gm-back`). One arrow at a time: the page says when
// its own is there, and the app's button goes until it is gone. A tap on the game's arrow leads to the theme list, a tap on
// the app's leaves the game. The page also says when one of its sheets is up (navigation, photo stop, players, share card) or its
// 外观与章节 panel can be seen: the app's round button would lie on their texts and buttons (QA-348). So does a chapter cover
// (`section.gate`, full screen, 开始阅读 at the bottom), from `on` until the game takes it away (QA-418).
// Inside the app the game keeps that panel hidden (`html.embedded .side`), and the app hides the button that opens it (L19GameTidy).
// The owner's file is read, never changed: Tests/ContractChecks/test_city_shell.py checks that the names used here exist in it.

/// What the game shows where the app's buttons are.
struct L19GameChrome: Equatable {
    /// The game's own back arrow, top left.
    var ownBack = false
    /// One of the game's own sheets, its panel from the bottom, or a chapter cover (QA-418).
    var panel = false
}

/// Where the app's one round button stands over City Orienteering: in the place of the game's own round button (`.sidebtn`:
/// 46 pt, 12 from the right, 96 from the bottom), which the app hides (L19GameTidy). Bottom left lies on the pet's text field.
enum L19GameColumn {
    static let size: CGFloat = 46
    static let trailing: CGFloat = 12
    static let bottom: CGFloat = 96
}

enum L19GameBack {
    static let channel = "cheinBack"

    /// The three pages that run the owner's world game.
    static func applies(pageID: String) -> Bool {
        pageID == "play-session" || pageID == "orienteering" || pageID == "orient-world"
    }

    static func chrome(from body: Any) -> L19GameChrome? {
        guard let dict = body as? [String: Any], let back = dict["back"] as? Bool, let panel = dict["panel"] as? Bool else { return nil }
        return L19GameChrome(ownBack: back, panel: panel)
    }

    /// The page script (WKUserScript, document start, main frame). The arrow is the round button at the left of the game's
    /// first row; its label differs from screen to screen (返回主题, 返回, 退出这个玩法, 换一座城). It looks again for 1.2 s after a change, because a new
    /// screen of the game slides in. Everything is in `try`, so an error never reaches the game.
    static let shim = """
    (function(){try{var w=window.webkit,h=w&&w.messageHandlers&&w.messageHandlers.cheinBack;if(!h||window.__cheinBack)return;\
    var last='',timer=0,until=0;\
    var back=function(){var all=document.querySelectorAll('.tophd>.cb');\
    for(var i=0;i<all.length;i++){var r=all[i].getBoundingClientRect();if(r.width>0&&r.left<70&&r.bottom>40&&r.top<110)return true;}return false;};\
    var panel=function(){var s=document.getElementById('side');if(s&&s.classList.contains('open')&&s.offsetHeight>0)return true;\
    return !!document.querySelector('.shw.on,.pvpop.on,.sheetw,.gate.on');};\
    var tell=function(){timer=0;try{var b=back(),p=panel(),key=b+':'+p;if(key!==last){last=key;h.postMessage({back:b,panel:p});}\
    if(Date.now()<until)timer=setTimeout(tell,200);}catch(e){}};\
    var soon=function(){until=Date.now()+1200;if(!timer)timer=setTimeout(tell,60);};\
    Object.defineProperty(window,'__cheinBack',{value:function(){last='';tell();},enumerable:false});\
    var start=function(){try{new MutationObserver(soon).observe(document.body,{childList:true,subtree:true});\
    var s=document.getElementById('side');if(s)new MutationObserver(soon).observe(s,{attributes:true,attributeFilter:['class']});\
    document.addEventListener('scroll',soon,{capture:true,passive:true});tell();}catch(e){}};\
    if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start);else start();\
    }catch(e){}})();
    """

    /// A continued game says again what it shows.
    static let askAgain = "window.__cheinBack&&window.__cheinBack()"
}

@MainActor
final class L19GameBackState: ObservableObject {
    static let shared = L19GameBackState()

    @Published private(set) var now = L19GameChrome()

    func show(_ chrome: L19GameChrome) {
        if now != chrome { now = chrome }
    }
}

#if canImport(WebKit)
/// Receives `cheinBack` from the main frame. Added next to L19GameMapsRelay, removed with it.
@MainActor
final class L19GameBackRelay: NSObject, WKScriptMessageHandler {
    static func attach(to controller: WKUserContentController, pageID: String) {
        guard L19GameBack.applies(pageID: pageID) else { return }
        controller.addUserScript(WKUserScript(source: L19GameBack.shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: L19GameTidy.shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.addUserScript(WKUserScript(source: L19GameBars.shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.add(L19GameBackRelay(), name: L19GameBack.channel)
        // The next turn of the main queue: a SwiftUI update must not publish. The page itself answers later.
        DispatchQueue.main.async { MainActor.assumeIsolated { L19GameBackState.shared.show(L19GameChrome()) } }
    }

    /// The paused game goes on: what it shows may differ from the game before it.
    static func continued(_ web: WKWebView) {
        web.evaluateJavaScript(L19GameBack.askAgain, completionHandler: nil)
    }

    /// Safe to call when nothing was attached.
    static func detach(from controller: WKUserContentController) {
        controller.removeScriptMessageHandler(forName: L19GameBack.channel)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == L19GameBack.channel, message.frameInfo.isMainFrame,
              let chrome = L19GameBack.chrome(from: message.body) else { return }
        L19GameBackState.shared.show(chrome)
    }
}
#endif
