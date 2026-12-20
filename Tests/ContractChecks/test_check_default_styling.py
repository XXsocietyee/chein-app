"""Unit checks for check_default_styling.py (UI-STANDARD-1220 §2.1 ratchet)."""
import json
import os
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "check_default_styling.py")

BAD = '''
import SwiftUI
struct Bad: View {
    @State var on = false
    @State var text = ""
    var body: some View {
        List {
            Toggle("A", isOn: $on)
            TextField("x", text: $text).textFieldStyle(.roundedBorder)
            Button("Go") {}.buttonStyle(.borderedProminent)
            Picker("p", selection: $on) { Text("a").tag(true) }.pickerStyle(.segmented)
            Link("Terms", destination: URL(string: "https://example.com")!)
            Text("x").foregroundStyle(Color.blue)
        }
        .navigationTitle("Bad")
    }
}
'''

GOOD = '''
import SwiftUI
struct Good: View {
    @State var on = false
    let accentColor = Color.red // a local name, not the system accent
    var body: some View {
        List {
            Toggle("A", isOn: $on).toggleStyle(.chein)
            Toggle(isOn: $on) { Text("B") }
                .tint(CheinColor.accent)
            Link("Terms", destination: URL(string: "https://example.com")!).buttonStyle(.cheinText)
            Text(verbatim: "Color.blue Form {").foregroundStyle(accentColor)
        }
        .cheinListCardRows()
        Form { Text("f") }.cheinListSkin()
    }
    func tone(_ t: Tone) -> Int { switch t { case .blue: return 1; default: return 0 } }
}
'''


def run(files, *extra):
    with tempfile.TemporaryDirectory() as d:
        for name, body in files.items():
            with open(os.path.join(d, name), "w") as fh:
                fh.write(body)
        out = subprocess.run([sys.executable, SCRIPT, d, *extra], capture_output=True, text=True, cwd=d)
        return out.returncode, json.loads(out.stdout) if out.stdout.strip().startswith("{") else out.stdout


class DefaultStylingChecker(unittest.TestCase):
    def test_counts_each_default(self):
        code, summary = run({"Bad.swift": BAD})
        self.assertEqual(code, 0)
        self.assertEqual(summary["totals"], {
            "system_blue": 1, "rounded_border_field": 1, "bordered_button": 1, "default_list_form": 1,
            "untinted_toggle": 1, "segmented_picker": 1, "unstyled_link": 1})

    def test_skinned_code_is_clean(self):
        code, summary = run({"Good.swift": GOOD})
        self.assertEqual(code, 0)
        self.assertEqual(summary["total"], 0, summary["locations"])

    def test_ratchet_per_file(self):
        with tempfile.TemporaryDirectory() as d:
            base = os.path.join(d, "base.json")
            src = os.path.join(d, "src")
            os.mkdir(src)
            with open(os.path.join(src, "A.swift"), "w") as fh:
                fh.write(BAD)
            subprocess.run([sys.executable, SCRIPT, src, "--write-baseline", base], capture_output=True, check=True)
            ok = subprocess.run([sys.executable, SCRIPT, src, "--baseline", base], capture_output=True)
            self.assertEqual(ok.returncode, 0)
            # Moving a hit into a new file fails even though the total stays the same.
            with open(os.path.join(src, "A.swift"), "w") as fh:
                fh.write(BAD.replace('Text("x").foregroundStyle(Color.blue)', ""))
            with open(os.path.join(src, "B.swift"), "w") as fh:
                fh.write("let c = Color.blue\n")
            bad = subprocess.run([sys.executable, SCRIPT, src, "--baseline", base], capture_output=True)
            self.assertEqual(bad.returncode, 1)


if __name__ == "__main__":
    unittest.main()
