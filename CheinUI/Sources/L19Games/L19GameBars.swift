// City Orienteering draws the bars of a sample phone (9:41, signal, battery, home line) and hides them on a real phone only
// up to 520 px wide (`@media (pointer:coarse) and (max-width:520px)`). Turned sideways, or on an iPad, they came back under
// the real ones. The same rule without the width; the owner's file is not changed. Its island is part of the game and stays.
enum L19GameBars {
    /// The names the game's own rule uses in proto/games/world/index.html.
    static let hidden = ".sb>span,.sb__r,.home-ind"

    /// The page script (WKUserScript, document start, main frame; L19GameBackRelay.attach). Everything is in `try`, so an
    /// error never reaches the game.
    static let shim = """
    (function(){try{var s=document.createElement('style');s.textContent='\(hidden){visibility:hidden!important}';\
    (document.head||document.documentElement).appendChild(s);}catch(e){}})();
    """
}
