"""allin10-11 (12-26): what the place, map and walk readers take from the server, held at one line of each reader.

A place where the app reads an answer wrongly is in the report of the pull request and is not held here.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class Walk(unittest.TestCase):
    LINES = {
        "Core/RoamContracts.swift": [
            "poiId = try c.decode(Int.self, forKey: .poiId)",
            "type = try c.decodeIfPresent(Int.self, forKey: .type) ?? 1",
        ],
        "Core/RoamService.swift": [
            "if nodeDetail, envelope.code == 410 { throw RoamReadFailure.nodeUnavailable }",
            "guard let need = try c.decodeIfPresent(Bool.self, forKey: .needRedeem) else { throw APIError.malformedResponse }",
        ],
        "Core/RoamMerchant.swift": ["merchant = try c.decode(RoamPublicMerchant.self, forKey: .data)"],
        "Core/RoamNearbyEventsReadAccess.swift": ["guard data.radius == radius, data.items.count <= 200,"],
        "Core/RoamLiveContracts.swift": [
            "guard let id = c.roamInteger(.sessionId), id > 0 else { throw APIError.malformedResponse }",
        ],
        "Core/RoamExperienceContracts.swift": [
            "if state != .notFound, (sessionID ?? 0) <= 0 { throw APIError.malformedResponse }",
            "[tileXp, poiXp, totalXp, newTiles, newPois, tilesEver, sessionShops].allSatisfy { $0 != nil }",
            "nextAfterId = try c.decode(Int.self, forKey: .nextAfterId)",
        ],
        "Core/NearbyTeamContracts.swift": [
            "guard let id = c.nearbyInt(.teamId), id > 0 else { throw NearbyTeamFailure.contract }",
        ],
    }

    def test_the_readers_keep_the_names_and_what_they_require(self):
        for name, lines in self.LINES.items():
            text = (ROOT / name).read_text(encoding="utf-8")
            for line in lines:
                with self.subTest(file=name, line=line[:60]):
                    self.assertIn(line, text)

    def test_the_paths_of_a_walk(self):
        text = (ROOT / "Core/RoamLiveService.swift").read_text(encoding="utf-8")
        for path in ("api/roam/pois", "api/map/nearby"):
            with self.subTest(path=path):
                self.assertIn(f'"{path}"', text)


if __name__ == "__main__":
    unittest.main()
