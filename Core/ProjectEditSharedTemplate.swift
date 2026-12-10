import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// cloud-1209 content-gaps: a gameplay template bound to more than one node
/// (MP `pages/publish/fabu/index.wxml:976-987`, `index.js` `onEditBoundTemplate` / `onCopyBoundTemplate`,
/// `utils/publish/template-binding.js` `sharedSites`).
///
/// Editing the original template changes every node that uses it, so before that the author chooses
/// 仅为本站另存副本 (copy the template, bind only this node to the copy) or 修改原模板 (affects N nodes).
public enum ProjectEditSharedTemplate {
    public struct Site: Identifiable, Equatable, Sendable {
        public let chapterIndex: Int
        public let chapterID: String
        public let nodeID: String
        public let nodeName: String
        public var id: String { chapterID + "/" + nodeID }
    }

    /// Every node of the draft bound to `templateID`, in chapter and node order (the current node included).
    public static func sites(templateID: Int?, in draft: ProjectEditDraft) -> [Site] {
        guard let templateID, templateID > 0 else { return [] }
        var out: [Site] = []
        for (chapterIndex, chapter) in draft.chapters.enumerated() {
            for node in chapter.nodes where node.templateID == templateID {
                out.append(Site(chapterIndex: chapterIndex, chapterID: chapter.id, nodeID: node.id, nodeName: node.name))
            }
        }
        return out
    }

    /// The choice is asked only when another node would be affected.
    public static func isShared(templateID: Int?, in draft: ProjectEditDraft) -> Bool {
        sites(templateID: templateID, in: draft).count > 1
    }

    /// Binds only this node to the saved copy. Nil when the node moved or no longer uses `sourceID`
    /// (MP: 「副本已保存，请到我的玩法确认后重新绑定」). Same cached-field rules as a normal template selection.
    public static func rebinding(chapterID: String, nodeID: String, from sourceID: Int, to copyID: Int,
                                 in draft: ProjectEditDraft) -> ProjectEditDraft? {
        guard copyID > 0, let index = ProjectNodeGameplayRemoval.index(chapterID: chapterID, nodeID: nodeID, in: draft) else { return nil }
        let node = draft.chapters[index.chapter].nodes[index.node]
        guard node.templateID == sourceID else { return nil }
        var next = draft
        next.chapters[index.chapter].nodes[index.node].templateID = copyID
        if node.localMetadata["templateId"] != nil {
            next.chapters[index.chapter].nodes[index.node].localMetadata["templateId"] = .number(Decimal(copyID))
        }
        return next
    }

    /// MP `utils/publish/template-author-fields.js` `COPY_FIELDS`.
    public static let copyFields = [
        "originalTemplateId", "categoryId", "title", "description", "imgUrl", "players",
        "usageLocation", "requiredMaterials", "duration", "difficulty", "isSync",
        "ruleInstructions", "merchantGuide", "rewardRulesJson", "validationMethod", "interactionType",
        "sensorType", "sensorConfig", "questionName", "questionAnswer", "feedbackText",
        "couponId", "medalImg", "medalName", "medalStyle", "questionA", "questionB",
        "questionC", "questionD", "correctAnswer", "questionImg", "questionAudio",
        "questionOptionMediaJson", "preferenceJson", "advancedConfigJson",
        "activityCategoryids", "storyText", "storyImg", "storyJson", "hint1", "hint2",
        "answerReveal", "photoRequireDesc", "photoReview", "audioUrl", "audioDuration"
    ]

    /// MP `copyPayload`: the copy fields present on the source, plus `scope` and `isSync: 0`.
    public static func copyPayload(source: [String: SquareGovernanceJSON], scope: String) -> [String: SquareGovernanceJSON] {
        var payload: [String: SquareGovernanceJSON] = [:]
        for key in copyFields { if let value = source[key] { payload[key] = value } }
        payload["scope"] = .string(scope)
        payload["isSync"] = .integer(0)
        return payload
    }

    public enum CopyFailure: Error, Equatable {
        /// 玩法详情未加载，请重试 — nothing was created.
        case sourceUnavailable
        /// 保存结果未确认，请到我的玩法确认 — a copy may exist; do not retry blindly.
        case unconfirmed
        /// 另存副本失败 — the server refused; nothing was created. Carries the server `msg` when there is one.
        case rejected(String?)
    }
}

extension TemplateAdoptionService {
    public static let templateDraftPath = "api/template/draft"

    /// MP `onCopyBoundTemplate`: read the source with `author-myinfo` (my scope), then `POST /api/template/draft`
    /// with `copyPayload`. Returns the new template id. A transport failure after the draft request is `.unconfirmed`.
    public func copyForNode(sourceID: Int, scope: String) async throws -> Int {
        let source: SquareGovernanceJSON
        do { source = try await authorDetail(templateID: sourceID, myScope: scope) } catch {
            throw ProjectEditSharedTemplate.CopyFailure.sourceUnavailable
        }
        guard case .object(let fields) = source, source["title"].string != nil, fields["advancedConfigJson"] != nil else {
            throw ProjectEditSharedTemplate.CopyFailure.sourceUnavailable
        }
        let request: URLRequest
        do { request = try client.jsonRequest(Self.templateDraftPath, body: ProjectEditSharedTemplate.copyPayload(source: fields, scope: scope)) } catch {
            throw ProjectEditSharedTemplate.CopyFailure.sourceUnavailable
        }
        let saved: SquareGovernanceJSON
        do { saved = try await client.write(request) } catch PlayerCapabilityFailure.rejected(code: _, message: let message) {
            throw ProjectEditSharedTemplate.CopyFailure.rejected(message)
        } catch { throw ProjectEditSharedTemplate.CopyFailure.unconfirmed }
        guard let text = Self.exactID(saved), let id = Int(text), id > 0 else { throw ProjectEditSharedTemplate.CopyFailure.unconfirmed }
        return id
    }
}
