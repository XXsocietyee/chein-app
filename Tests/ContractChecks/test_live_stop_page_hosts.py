"""games-1223 repair 4: the live stop page (dice check, appeal, sound, map) starts again.

Each loader sits on a view that is always there. Inside a List, a view that draws no row never runs `.task`,
and on a Group the label's onDisappear cleared the player or map model that had just been made.
"""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def struct_body(source, decl):
    start = source.index(decl)
    nxt = re.search(r'\n(?:@MainActor )?(?:private )?(?:struct|final class|enum|extension) ', source[start + len(decl):])
    return source[start:start + len(decl) + (nxt.start() if nxt else len(source))]


class LiveStopPageHosts(unittest.TestCase):
    def test_journey_check_and_narrative_follow_accepted_journey_capabilities(self):
        session = read('App/AppSession.swift')
        check = session.split('func journeyCheck(scope: PlaySessionScope', 1)[1].split('\n    func ', 1)[0]
        self.assertIn('let accepted = runtimeDependencyFactory?.accepted, accepted.journeyReads, accepted.journeyChecks', check)
        narrative = session.split('func journeyNarrative(scope: PlaySessionScope', 1)[1].split('\n    private var ', 1)[0]
        self.assertIn('factory.accepted?.journeyReads == true else { return nil }', narrative)
        # Nothing is switched on: the live player configuration still leaves every journey capability off.
        leases = read('App/ReviewedPlayerWriteLeases.swift')
        live = leases.split('private func playConfiguration(_ context: RuntimeDependencyContext)', 1)[1].split('\n    }\n', 1)[0]
        for capability in ['journeyReads', 'journeyChecks', 'journeyAsks', 'journeyCollect']:
            self.assertNotIn(capability, live)
        tests = read('Tests/AppUnitTests/PlayReadCompositionTests.swift')
        self.assertIn('func testJourneyCheckAndNarrativeFollowAcceptedJourneyCapabilities()', tests)
        # The full play screen's 旅程记录 section is not left as a bare header when every narrative is nil.
        view = read('App/PlayExperienceView.swift')
        self.assertIn('model.hasCurrentMediaSnapshot, narrativeModel?(.casebook) != nil {\n                    Section("journey.record.title") {', view)

    def test_check_loader_lives_on_the_stop_list_host(self):
        gap = read('App/PlayRuntimeGapViews.swift')
        section = struct_body(gap, '@MainActor struct PlayCheckRuntimeSection: View {')
        self.assertNotIn('.task', section)
        self.assertNotIn('Group {', section)
        self.assertNotIn('@Environment(\\.playRuntimeGap)', section)
        loader = struct_body(gap, '@MainActor enum PlayCheckRuntimeLoader {')
        self.assertIn('let binding: ObjectIdentifier?', loader)
        view = read('App/PlayExperienceView.swift')
        self.assertIn('PlayCheckRuntimeSection(runtime: checkRuntime, nodeDone: nodeDone)', view)
        host = view.split('private func nodeWithOutcomes(context: PlayInteractionContext?) -> some View {', 1)[1].split('\n    @ViewBuilder', 1)[0]
        self.assertIn('.task(id: PlayCheckRuntimeLoader.id(nodeID: nodeID, routeSessionID: model.phase == .loading ? nil : model.snapshot?.route?.sessionID,', host)
        self.assertIn('binding: journey == nil ? runtimeGap : nil)', host)
        # QA-482: the server offers a check only after arrival, so both check sources ask again then.
        self.assertIn('arrived: reachedForCheck,', host)
        self.assertIn('isDone(node) == true, arrived: reachedForCheck)', host)
        self.assertIn('guard !Task.isCancelled else { return }', host)
        # A new route version cancels the page's task, not the question in flight.
        self.assertIn('await checkAsk.ask(for: journey, arrived: reachedForCheck) {\n                        await journey?.probe(', host)
        self.assertIn('@Environment(\\.playRuntimeGap) private var runtimeGap', view)
        # The page still sets the binding the loader reads.
        self.assertIn('.environment(\\.playRuntimeGap, PlayRuntimeGapBridge.binding(session: session, scope: scope, topicID: model.snapshot?.result.topicID))', view)

    def test_appeal_loader_and_sheet_live_on_a_stable_host(self):
        tail = read('App/PlayCreatorTailViews.swift')
        section = struct_body(tail, '@MainActor struct PlayGuardAppealSection: View {')
        for forbidden in ['.task', '.cySheet', 'Group {', '@State']:
            self.assertNotIn(forbidden, section)
        hosting = struct_body(tail, '@MainActor struct PlayGuardAppealHosting: ViewModifier {')
        self.assertIn('.task(id: PlayGuardAppealHost.loadKey(service: service, scope: scope, reference: reference))', hosting)
        self.assertIn('.cySheet(isPresented: $host.composing)', hosting)
        # Submit closes the sheet first; the flow alone decides whether a submit is allowed.
        self.assertIn('let text = host.reason; host.composing = false', hosting)
        self.assertIn("host.flow?.canSubmit != true", hosting)
        view = read('App/PlayExperienceView.swift')
        host = view.split('private func nodeWithOutcomes(context: PlayInteractionContext?) -> some View {', 1)[1].split('\n    @ViewBuilder', 1)[0]
        self.assertIn('.playGuardAppealHost(guardAppeal, scope: model.scope, reference: guardReference)', host)
        self.assertIn('PlayGuardAppealSection(scope: model.scope, nodeID: nodeID, reference: guardReference, host: guardAppeal)', view)
        punch = read('App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift')
        self.assertIn('host: guardAppeal)', punch)
        self.assertIn('.playGuardAppealHost(guardAppeal, scope: model.scope,', punch)
        tests = read('Tests/AppUnitTests/PlayReadCompositionTests.swift')
        self.assertIn('func testGuardAppealHostLoadsFromNothingAndAgainWhenTheServiceArrives()', tests)
        self.assertIn('func testLiveStopCheckLoaderStartsEmptyAndRunsAgainWhenTheBindingArrives()', tests)

    def test_sound_and_map_hosts_keep_lifecycle_on_the_stack_that_stays(self):
        source = read('App/PlatformConsumerViews.swift')
        audio = struct_body(source, '@MainActor struct PlatformAudioHost: View {')
        self.assertNotIn('Group {', audio)
        self.assertIn('if hasSound {\n            VStack(alignment: .leading, spacing: 0) {', audio)
        stack = audio.split('VStack(alignment: .leading, spacing: 0) {', 1)[1]
        # Modifiers follow the stack's closing brace, not the label inside it.
        self.assertRegex(stack, r'\n            \}\n            \.onAppear \{ if model == nil \{ model = makeModel\?\(\) \} \}')
        self.assertIn('.onChange(of: scope) { _, _ in model?.dispose(); model = makeModel?() }', stack)
        # Leaving the page still disposes the player.
        self.assertIn('.onDisappear { model?.dispose(); model = nil }', stack)
        self.assertIn('.id(ObjectIdentifier(model))', stack)
        maps = struct_body(source, '@MainActor struct PlatformExternalMapHost: View {')
        self.assertNotIn('Group {', maps)
        self.assertRegex(maps, r'VStack\(alignment: \.leading, spacing: 0\) \{\n.*\n.*\n        \}\n        \.onAppear \{ if model == nil \{ model = makeModel\?\(\) \} \}')
        self.assertIn('.onChange(of: scope) { _, _ in model?.invalidate(); model = makeModel?() }', maps)
        self.assertIn('.onDisappear { model?.invalidate() }', maps)
        self.assertIn('.id(ObjectIdentifier(model))', maps)
        # The player view itself still stops on leave.
        consumer = struct_body(source, '@MainActor struct PlatformAudioConsumerView: View {')
        self.assertIn('.onDisappear { review = false; model.dispose() }', consumer)


if __name__ == '__main__':
    unittest.main()
