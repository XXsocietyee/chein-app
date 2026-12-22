import CheinDesign
import SwiftUI

/// G6: the report-a-game-problem sheet lives in L19Games, which the account lane (关于) cannot import. The app sets
/// `sheet` at launch (`CheinApp.install`); while it is nil (unit tests, a lane on its own) the row is not shown.
@MainActor
public enum CheinGameReportEntry {
    /// `pageID` names the game when one is already chosen; nil asks which game.
    public static var sheet: (@MainActor (_ pageID: String?, _ lang: CheinLang) -> AnyView)?
    /// False while no sender is registered: the row is hidden instead of offering a form that can only fail.
    public static var canSend: @MainActor () -> Bool = { false }
}
