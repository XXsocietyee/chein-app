"""Run129 UI65 AX-role contract on the alternative map list; no locator fallback or business-authority change.

The original check reconstructed the run129 bytes of App/QuestifyDensityMap.swift through
tools/map_readonly_inverse.py. 8f196dac0 (L3 P-038, MapKit Markers in the density map) and
f73e88a3e (design P1 L2 search) rewrote both files, so the byte inverse no longer applies. The
behavior it protected is asserted directly on the current list-pin control (its UI journey file was
retired with the legacy App screens).
"""
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
INSERT='                        .accessibilityAddTraits(.isButton)\n'
REQUIRED=['.accessibilityAddTraits(pin.id == selectedID ? .isSelected : [])',
          '.disabled(onSelect == nil)',
          '.accessibilityLabel(Text(verbatim: pin.title))',
          '.accessibilityIdentifier("mapList.pin.\\(pin.id)")']
def pin_control(view):
    start=view.index('.accessibilityLabel(Text(verbatim: pin.title))')
    start=view.rindex('}.buttonStyle(.plain)',0,start)
    end=view.index('.disabled(onSelect == nil)',start)+len('.disabled(onSelect == nil)')
    return view[start:end]
def verify(view):
    assert view.count(INSERT)==1, 'Exactly one explicit button role on the list pin'
    control=pin_control(view)
    assert INSERT in control+'\n', 'The button role belongs to the list pin control'
    for marker in REQUIRED:
        assert marker in control, marker
class Run129MapButtonRole(unittest.TestCase):
    def source(self):
        return (ROOT/'App/QuestifyDensityMap.swift').read_text()
    def test_only_explicit_button_role_added_to_the_original_control(self):verify(self.source())
    def test_button_selected_disabled_and_label_cannot_be_dropped_or_replaced(self):
        view=self.source()
        for old,new in [(INSERT,''),('.accessibilityAddTraits(.isButton)','.accessibilityAddTraits(.isStaticText)'),('.disabled(onSelect == nil)','.disabled(false)'),('                        .accessibilityAddTraits(pin.id == selectedID ? .isSelected : [])\n                        .accessibilityIdentifier','                        .accessibilityAddTraits([])\n                        .accessibilityIdentifier'),('.accessibilityLabel(Text(verbatim: pin.title))','.accessibilityLabel(Text("Short title"))')]:
            self.assertIn(old,view)
            with self.subTest(old=old),self.assertRaises((AssertionError,ValueError)):verify(view.replace(old,new,1))
if __name__=='__main__':unittest.main()
