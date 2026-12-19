#!/usr/bin/env python3
"""Static source check for QA-015 (SwiftUI trap in NavigationColumnState.boundPathChange): a CheinUI lane never
builds its own NavigationStack, because lanes are shown inside other lanes' stacks. Lanes use CheinLaneStack /
CheinNavigationRoot; a raw stack is allowed only inside a system sheet. Same rule as CheinRouteTests."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI/Sources'
SHEET_ONLY = {'CheinRoute/CheinLaneStack.swift', 'L07Discord/Chrome.swift', 'L03RoamLive/RoamWalkLiveView.swift'}
RAW = re.compile(r'NavigationStack\s*(\(|\{)')

offenders = []
for path in sorted(SOURCES.rglob('*.swift')):
    relative = path.relative_to(SOURCES).as_posix()
    if relative in SHEET_ONLY:
        continue
    for number, line in enumerate(path.read_text().splitlines(), 1):
        code = line.strip()
        if not code.startswith('//') and RAW.search(code):
            offenders.append(f'{relative}:{number}')
assert not offenders, 'Use CheinLaneStack / CheinNavigationRoot: ' + ', '.join(offenders)

app = (ROOT / 'App/QuestifyApp.swift').read_text()
assert 'CheinNavigationRoot { destination }' in app, 'App session pages must not nest a stack inside a lane stack'
home = (ROOT / 'App/SessionHomeFeedView.swift').read_text()
assert 'CheinLaneStack(path:$router.homePath)' in home, 'the home feed joins the host stack when it is hosted'
print('no nested NavigationStack: ok')
