// City Orienteering draws a round ◐ button at the right (`.sidebtn`, "外观与章节"). Inside the app the game keeps the panel it
// opens hidden (`html.embedded .side`), so the button does nothing and lies on the text of the photo stop and the chapter cover.
// Owner, 12-24: hide it in the app. The owner's file is not changed: one display rule is added to the page when it opens.
// The app's channel or 队伍 button takes its place (L19GameColumn).
// Owner, 12-25 (QA-500): on the page with the theme tickets the app also hides 组件库, a gallery for makers, and the line
// "11 人正在玩这条线", a number the page works out from the theme's id.
enum L19GameTidy {
    /// ◐, 组件库 and the player number, by their classes in proto/games/world/index.html.
    static let hidden = ".sidebtn,.tkh__lib,.tkh__live"

    /// The page script (WKUserScript, document start, main frame; L19GameBackRelay.attach). Everything is in `try`, so an
    /// error never reaches the game.
    static let shim = """
    (function(){try{var s=document.createElement('style');s.textContent='\(hidden){display:none!important}';\
    (document.head||document.documentElement).appendChild(s);}catch(e){}})();
    """
}
