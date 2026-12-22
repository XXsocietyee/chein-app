import Foundation

/// Live source for 我的模板, the gameplay templates a story chapter can pick (studio2-editor's 玩法 block).
/// Templates are made in the games section only; a story refers to one and never edits it. A template taken over
/// from the library is copied into the author's own, so there is no separate saved list.
/// The app registers it (see studio2-editor's PR, "Needs from the app"). With no source the list shows its failed
/// state, never sample rows.
@MainActor
public protocol Studio2TemplatesData: AnyObject {
    /// The signed-in author's own templates, drafts and ones under review included.
    func studio2Templates() async -> CheinLoad<[Studio2GameRef]>
}
