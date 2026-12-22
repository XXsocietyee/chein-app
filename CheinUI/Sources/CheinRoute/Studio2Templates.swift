import Foundation

/// The gameplay templates a story chapter can pick (studio2-editor's 玩法 block). Templates are made in the games
/// section only; a story refers to one and never edits it.
public enum Studio2TemplateList: String, Sendable, CaseIterable {
    /// 我的模板: the signed-in author's own templates, drafts and ones under review included.
    case mine
    /// 收藏: templates the author saved.
    case saved
}

/// Live source for the template lists. The app registers it (see studio2-editor's PR, "Needs from the app").
/// With no source the list shows its failed state, never sample rows.
@MainActor
public protocol Studio2TemplatesData: AnyObject {
    func studio2Templates(_ list: Studio2TemplateList) async -> CheinLoad<[Studio2GameRef]>
}
