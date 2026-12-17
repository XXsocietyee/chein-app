"""Portable UI source regressions; not Apple compilation, XCTest, or visual evidence."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class WorkbenchUINavigationChecks(unittest.TestCase):
    def text(self, path):
        return (ROOT / path).read_text()

    def test_enrollment_ticket_identifier_does_not_replace_descendant_routes(self):
        source = self.text('App/ClubEnrollmentView.swift')
        # The id stays a leaf on the ticket title (restyled with cardTitle tokens), not on the whole row.
        # Native restyle R2 (owner-approved): the title uses the system `.headline` style with its default primary color.
        self.assertIn('title(ticket.name, fallback: "club.enroll.unnamedTicket")\n'
                      '            .font(.headline)\n'
                      '            .fixedSize(horizontal: false, vertical: true)\n'
                      '            .accessibilityIdentifier("club.enroll.ticket.\\(ticket.id)")', source)
        self.assertNotIn('}.padding(.vertical, 6).accessibilityIdentifier("club.enroll.ticket.', source)
        for identifier in ['club.enroll.profile.', 'club.enroll.checkin.']:
            self.assertIn('.accessibilityIdentifier("' + identifier, source)
        self.assertIn('identity == reader.identity, identity == access.identity', source)
        self.assertIn('.onDisappear { reader.suspend() }', source)

    def test_nearby_application_preserves_its_withdraw_control(self):
        source = self.text('App/NearbyTeamViews.swift')
        self.assertIn('}.accessibilityElement(children: .contain)\n'
                      '                        .accessibilityIdentifier("nearby.application.', source)
        self.assertIn('if application.status == .pending { expiry(application.applyExpireTime); actionButton(.withdraw(application.id)) }', source)
        self.assertIn('.disabled(model.running || !coordinator.allowed(action))', source)


if __name__ == '__main__':
    unittest.main()
