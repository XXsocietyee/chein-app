// City Orienteering draws a round ◐ button at the right (`.sidebtn`, "外观与章节"). Inside the app the game keeps the panel it
// opens hidden (`html.embedded .side`), so the button does nothing and lies on the text of the photo stop and the chapter cover.
// Owner, 12-24: hide it in the app. The owner's file is not changed: one display rule is added to the page when it opens.
// The app's channel or 队伍 button takes its place (L19GameColumn).
enum L19GameTidy {
    /// The game's own round button, by its class in proto/games/world/index.html.
    static let hidden = ".sidebtn"

    /// The page script (WKUserScript, document start, main frame; L19GameBackRelay.attach). Everything is in `try`, so an
    /// error never reaches the game.
    static let shim = """
    (function(){try{var s=document.createElement('style');s.textContent='\(hidden){display:none!important}';\
    (document.head||document.documentElement).appendChild(s);}catch(e){}})();
    """
}
