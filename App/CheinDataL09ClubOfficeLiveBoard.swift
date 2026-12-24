import CheinRoute
import Foundation
import L09ClubOffice

/// Live `club-live-board` (队伍状态) for lane L09ClubOffice: the director projection
/// (`api/game/session/view?perspective=CLUB`, the read `PlayDirectorView` and `ClubDirectorTeamSheet` use) mapped to the
/// board. Reads only; every text is the server's, and a field the projection does not carry stays nil (the page then
/// shows "—" or hides the line) instead of a sample value.
extension L09ClubOfficeLive: L09LiveBoardData {
    func l09LiveBoard(activityID: Int) async -> CheinLoad<L09LiveBoard> {
        guard activityID > 0 else { return .failed(message: L09LoadMessage.missingParam) }
        guard let session, let token = session.token, AuthRequestBuilder.isValidToken(token),
              let api = session.regionalConfiguration?.apiConfiguration else {
            return .failed(message: L09LoadMessage.noPermission)
        }
        let service = PlayExperienceService(configuration: api, transport: session.runtimeHTTPTransport, enabled: [.reads])
        do {
            let projection = try await service.directorProjection(activityID: activityID, token: token)
            let board = L09LiveBoardMap.board(projection)
            return board.teams.isEmpty ? .empty : .loaded(board)
        } catch let refusal as PlayDirectorRefusal {
            // Not this event's leader (HTTP 200, code 500, GAME_FORBIDDEN_SCOPE), or 601 not prepared for this person.
            if refusal.reasonCode == "GAME_FORBIDDEN_SCOPE" || refusal.reasonCode == "GAME_SESSION_NOT_PREPARED" || refusal.code == 401 || refusal.code == 403 {
                return .failed(message: L09LoadMessage.noPermission)
            }
            return .failed(message: "")
        } catch PlayExperienceError.unauthorized {
            return .failed(message: L09LoadMessage.noPermission)
        } catch PlayExperienceError.rejected(let code, _) where code == 403 || code == 401 {
            return .failed(message: L09LoadMessage.noPermission)
        } catch {
            return .failed(message: "")
        }
    }
}

enum L09LiveBoardMap {
    static func board(_ projection: PlayDirectorProjection) -> L09LiveBoard {
        let status = projection.status.uppercased()
        let glyphs: [String] = projection.stations.enumerated().map { index, station in
            let name = text(station, ["nodeName", "name", "title"]) ?? ""
            return name.first.map(String.init) ?? String(index + 1)
        }
        let stationCount = projection.stations.isEmpty ? nil : projection.stations.count
        let teams: [L09BoardTeam] = projection.teams.enumerated().map { index, team in
            let teamStatus = (team["status"].text ?? "").uppercased()
            let done = team["completedNodes"].tolerantInteger ?? 0
            let total = team["totalNodes"].tolerantInteger ?? stationCount
            let state: L09BoardTeamState
            switch teamStatus {
            case "COMPLETED", "FINISHED": state = .finished
            case "BLOCKED", "PAUSED", "ERROR": state = .paused
            case "RUNNING":
                let answering = team["answering"].bool == true || (team["phase"].text ?? "").uppercased() == "ANSWERING"
                state = answering ? .answering : .moving
            default: state = done > 0 ? .moving : .notStarted
            }
            let id = team["teamId"].integer.map(String.init) ?? "i\(index)"
            let members = team["memberCount"].tolerantInteger ?? team["members"].array?.count
            let whereText: String?
            switch state {
            case .finished, .notStarted: whereText = text(team, ["currentNodeName", "nodeName"])
            default: whereText = text(team, ["currentNodeName", "nodeName", "stuckNodeName"])
            }
            return L09BoardTeam(
                id: id,
                name: text(team, ["name", "teamName"]) ?? "#\(index + 1)", // the team's place, never the server id
                state: state,
                done: max(0, done),
                total: total,
                whereText: whereText,
                elapsedText: text(team, ["elapsedText", "durationText"]),
                memberCount: members,
                updatedText: text(team, ["updatedText", "lastActiveText"]),
                issue: text(team, ["blockedReason", "issue"])
            )
        }
        let readiness = projection.club["readiness"]
        return L09LiveBoard(
            title: text(projection.club, ["topicName", "activityName", "title", "name"]),
            running: status == "RUNNING",
            ended: ["FINISHED", "ENDED", "CANCELLED", "COMPLETED"].contains(status),
            stopGlyphs: glyphs,
            teams: teams,
            checkedIn: readiness["checkedInMembers"].tolerantInteger ?? readiness["arrived"].tolerantInteger,
            expected: readiness["expectedMembers"].tolerantInteger ?? readiness["expected"].tolerantInteger,
            topicID: (projection.club["topicId"].integer).flatMap { (id: Int) -> Int? in id > 0 ? id : nil },
            stopNames: projection.stations.map { (station: PlayWireValue) -> String in
                text(station, ["nodeName", "name", "title"]) ?? "" // unnamed: the page says 第 n 站
            }
        )
    }

    private static func text(_ value: PlayWireValue, _ keys: [String]) -> String? {
        for key in keys {
            if let text = value[key].text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
        }
        return nil
    }
}
