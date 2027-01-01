"""Run with python3 CheinUI/Checks/wire/linux.py path/to/chengyinhub-xcx (Swift 6.3)."""
from pathlib import Path
import os
import subprocess as sp
import sys
import tempfile

here = Path(__file__).resolve().parent
root = here.parents[2]
ui = root / 'CheinUI/Sources'
lane = ui / 'L19Games'
story = ui / 'L22StoryRun'
logic = story / 'StoryRunLogic'
mp = Path(sys.argv[1]).resolve()
os.chdir(root)


def check(*args, **opts):
    sp.run(args, check=True, **opts)


def source(path):
    return path.read_text()


def part(path, start, end):
    s = source(path)
    i = s.index(start)
    return s[i:s.index(end, i)]


def link(label, *links):
    for path, *claims in links:
        text = source(path)
        for claim in claims:
            if claim not in text:
                raise AssertionError(f'{label} disconnected at {path.name}: {claim}')
    print('PASS', label, flush=True)


host = lane / 'L19StoryRunHost.swift'
reader = story / 'Host/StoryRunView.swift'
live = root / 'App/CheinDataL19GamesLive.swift'
question = lane / 'L19QuestionPage.swift'
chapter = lane / 'L19Chapter.swift'
link('A1 live chapter and replay', (lane / 'L19Root.swift', '.modifier(L19StoryRunFork())'),
     (live, 'PlayLiveChapters.read('), (root / 'App/PlayLiveFinish.swift', 'includeCompletedStops: true'),
     (host, 'Self.plainStory(host.store.snapshot', 'L19StoryRunScreen(host: host)', 'StoryRunView(source: host',
      'L19ChapterFlow.blocks(', 'result.readable = chapter.open', 'detail.runStartMode = info.mode'),
     (reader, 'StoryPageView(chapter: StoryTrail.visible', 'StoryTrail('))
link('A2 live question and receipt', (host, 'L19QuestionRoute.of(', 'L19QuestionDesk.open(', 'await open.desk.submit(request)'),
     (reader, 'QZQuestionScreen(question:', 'await source.submit(', 'await checkNode('),
     (question, 'await data.l19SubmitQuestion('), (live, 'PlayQuestionKit.current(state)'))
link('A3 station fallback', (reader, 'source.openOther(id)'), (host, 'model.liveStationPage(stationID)', 'L19LiveKitSheet(page: page)'),
     (lane / 'L19Model.swift', '.l19StationPage('), (live, 'let page = PlayLiveStationPage(', 'AnyView(page.modifier(L19StationAudio()))', 'guard L19StoryTrail.active('),
     (root / 'App/PlayAdvancedView.swift', 'Self.halfSheetKinds.contains(kind)', 'else { fullKit = sheet }'))
link('A4 server dice route', (host, 'RemoteRunService(', 'store: host.store'),
     (reader, 'StoryHostDuel(spot:', 'StoryHostHeal('), (live, 'await runCall(scope, request)'),
     (story / 'Host/StoryHostDuel.swift', 'SRRunScene(', 'SRDuelMemory.line('))
link('A5 settlement and wallet', (live, 'read.tripNodes[stop.id]', 'usedHints: extra?.hintRecord'),
     (host, 'L19FinishedPassport.bind(', 'home: openWallet', 'model.go("ticket-wallet")'),
     (reader, 'StoryTrip(tools,', 'StorySouvenirView(trip:', 'sessionID: keepsake.page.run', 'wallet: actions.home'),
     (story / 'Passport/StorySouvenirView.swift', 'if flow.finish() { wallet() }'),
     (lane / 'L19Root.swift', 'CheinRoutedPage(id: frame.pageID'), (ui / 'L13Orders/Screen.swift', 'CheinLink.to("ticket-wallet")'))
link('A6 cast and walking audio', (live, 'L19StoryToolsPerson.roster(', 'CorridorVoiceEngine(beats:', 'engine?.update(fix)',
     'read.completedChapters', 'L19WalkingVoice.preference', 'sound.setVoice(enabled)'),
     (host, 'finder?.walkingVoice(', 'read.walkingVoice = voice', 'host.finder?.setAudio(enabled)',
     'StoryToolsSheet(kind: .bag, data: host.page.tools'), (reader, '.storyItemNotices(page.tools'),
     (story / 'Story/Tools/StoryItemNotice.swift', 'StoryWalkingVoiceView('),
     (story / 'Story/Tools/StoryToolsSheet.swift', 'StoryAudioSwitch()'))
link('A7 authoring and preview', (ui / 'L18Publish/TopicEditorScreen.swift', 'L18StoryPreviewButton(', 'L18ChapterPeople('),
     (ui / 'L18Publish/L18StoryPreview.swift', 'provider.storyPreview(chapter, members: members'),
     (root / 'App/CheinDataL18TopicSendLive.swift', 'extension L18PublishLive: L18StoryPreviewProviding', 'func storyPreview('))

link('A9 reader events, pickup and old audio',
     (reader, 'roadStore: isCarrying', 'petFace: nil'),
     (story / 'Story/Page/StoryPageView.swift', 'StoryItemGains.readPast(', 'StoryReachedLines.self', 'StoryReachedItems.self'),
     (story / 'Story/Page/StoryHistory.swift', 'StoryBagBlockView(album, visible: true, readOnly: true)'),
     (story / 'Story/Tools/StoryItemNotice.swift', 'journal.receive(', 'gains.takeConfirmed(', 'store.takePart(', 'inbox.road.dig('),
     (lane / 'L19Narration.swift', 'StoryWalkingVoice.preference'),
     (root / 'App/PlatformConsumerViews.swift', 'if hasSound && audioEnabled'))
link('A9 author game route', (root / 'App/CheinDataL18TopicSendLive.swift',
     'L18StoryRehearsal(prompt:', 'PlayKitQuestionLetterPoolView(', 'PlayKitReasoningForm(', 'NativeGameTimedKit('))

# Compile production declarations with their real SR modules. No SwiftUI or dummy views.
build = Path(os.environ.get('A8_BUILD', logic / '.build')).resolve()
args = ['swift', 'build', '--package-path', logic, '--scratch-path', build]
check(*args, '-j', '2')
out = Path(sp.check_output([*args, '--show-bin-path'], text=True).strip())
objects = [obj for name in ['SRStory', 'SRCore', 'SRSkins', 'SRQuestions', 'SRSamples']
           for obj in (out / f'{name}.build').glob('*.swift.o')]
with tempfile.TemporaryDirectory() as temp:
    d = Path(temp)
    def run(code, stdin=None, env=None):
        (d / 'main.swift').write_text(code)
        check('swiftc', '-I', out / 'Modules', d / 'main.swift', *objects, '-Xlinker', '-l_FoundationICU', '-o', d / 'suite')
        check(d / 'suite', input=stdin, env=env)

    data = lane / 'L19GamesData.swift'
    chunks = [
        'import Foundation\nimport SRCore\nimport SRStory\nimport SRQuestions\nimport SRSamples',
        source(lane / 'L19FinishedPassport.swift'),
        part(lane / 'L19Narration.swift', 'public struct L19ChapterNarration', '/// The one narration player'),
        part(chapter, 'public enum L19ChapterPiece', '/// One chapter of the live run'),
        part(chapter, 'public struct L19PlayChapter', '\n}\n') + '\n}',
        part(data, 'public enum L19PlayMode', '    /// The station\'s place') + '\n}',
        part(question, 'enum L19QuestionRoute:', '\n}\n') + '\n}',
        'enum L19QuestionDesk {' + part(question, '    nonisolated static func baseKit', '    nonisolated static func forkKit') + '}',
        'enum Live {' + part(host, '    static func numbers(', '    private var numbers:')
        + part(host, '    private static func text(', '    private func blocks(').replace('private static', 'static')
        + part(host, '    static func plainStory(', '    func body(content:') + '}',
        source(here / 'Live.swift')]
    run('\n'.join(chunks))
    run(source(story / 'checks/StoryParity.swift'), sp.check_output(['node', story / 'checks/story-parity.cjs', mp]))
    expected = d / 'expected.json'
    expected.write_bytes(sp.check_output(['node', story / 'checks/ending/compare.cjs', mp,
                                          logic / 'Sources/SRSamples/Resources/samples.json']))
    # The combined package includes both A6's journal and A5's trip types.
    run(source(story / 'Dice/Shared/Logic/SRWrap.swift') + '\n' +
        source(story / 'Route/Logic/SRRouteMap.swift') + '\n' + source(story / 'checks/ending/MiniProgramTests.swift') +
        '\nXCTMain([testCase([("labels", MiniProgramTests.testRouteLabels), ("ending", MiniProgramTests.testEndingAgainstMiniProgram)])])',
        env={**os.environ, 'A5_ORACLE': str(expected)})

    # Pass --core after fetching the repository's Linux Swift Crypto dependency.
    if '--core' in sys.argv:
        check('swift', 'build', '--target', 'QuestifyCore', '-j', '3')
        core = Path(sp.check_output(['swift', 'build', '--show-bin-path'], text=True).strip())
        modules = 'QuestifyCore LinuxPrelude CryptoKit Combine os Crypto CryptoBoringWrapper CCryptoBoringSSL CXKCP CXKCPShims SwiftASN1'
        core_objects = [obj for name in modules.split() for obj in (core / f'{name}.build').rglob('*.o')]
        bridge = ['@testable import QuestifyCore', *chunks[:5],
                  'enum L19GamesLive {' + part(live, '    nonisolated static func storyJSON(', '    private func readStoryTools') + '}',
                  part(root / 'App/PlayLiveFinish.swift', '@MainActor enum PlayLiveChapters', '/// What is kept of a free exploration'),
                  part(root / 'App/CheinDataL18TopicSendLive.swift', 'struct L18Rehearsal {', '/// Owned template detail'),
                  source(here / 'Transport.swift'), source(here / 'Finish.swift')]
        (d / 'main.swift').write_text('\n'.join(bridge))
        check('swiftc', '-use-ld=lld', '-I', out / 'Modules', '-I', core / 'Modules', '-I', 'Tests/LinuxShims/zlib', d / 'main.swift',
              *objects, *core_objects, '-lz', '-Xlinker', '-lstdc++', '-Xlinker', '-l_FoundationICU', '-o', d / 'bridge')
        oracle = """const {toTimestamp} = require(process.argv[1])
        const cases = [null, true, 0, 1700000000, 1700000000123, '1700000000', '1700000000123',
          '2026-01-01 00:00:00', '2026/1/1 0:00', '2026-02-30', '2026-01-01T00:00:00.125Z',
          '2026-01-01T08:00:00+08:00', '']
        console.log(JSON.stringify(cases.map(x => [x, toTimestamp(x)])))"""
        fixture = d / 'finish.json'
        fixture.write_bytes(sp.check_output(['node', here / 'finish.cjs', mp]))
        check(d / 'bridge', fixture, input=sp.check_output(['node', '-e', oracle, mp / 'utils/datetime.js']))
