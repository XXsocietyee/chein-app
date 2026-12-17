"""Run130 route-fixture bottom inset; runtime acceptance remains unproven.

The fixture's bytes have not changed since the 02c68098f import and stay hash-pinned. The UI
journey (Tests/AppUITests/PlayRouteMapFlowTests.swift) and the shared FailureScreenshot helper
were retired with the old App screens in b5040145e, so their pins were removed.
"""
from pathlib import Path
import hashlib,unittest
ROOT=Path(__file__).resolve().parents[2]
REL='App/PlayRouteMapFixture.swift'
BEFORE='f5bfa40f5c95c2a26b5047c49aa5a708a45684a3f077ac8334480e24c9046729'
AFTER='6e25f5e5babf485ec67991503979d68df4ce9bddc8cc5c82e0694e75a29d86ae'
INSERT='                .padding(.bottom, 8)\n'
def verify(source):
    assert hashlib.sha256(source.encode()).hexdigest()==AFTER
    assert source.count(INSERT)==1
    assert hashlib.sha256(source.replace(INSERT,'',1).encode()).hexdigest()==BEFORE
class Run130SourceBoundary(unittest.TestCase):
    def sources(self):return (ROOT/REL).read_text()
    def test_only_the_approved_layout_or_label_line_is_added(self):verify(self.sources())
    def test_removed_or_changed_line_is_rejected(self):
        source=self.sources()
        for value in ['',INSERT+'\n',INSERT.replace('8','80')]:
            with self.subTest(value=value),self.assertRaises(AssertionError):verify(source.replace(INSERT,value,1))
if __name__=='__main__':unittest.main()
