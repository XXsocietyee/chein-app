"""The v3-standard scanner (tools/check_v3_standard.py) counts each owner-standard violation and nothing else."""
import textwrap
import unittest

from tools import check_v3_standard as gate


def kinds(files, module_files=None):
    """Scan {rel: swift source} and return {rel: sorted [kind, ...]}."""
    player = [gate.Source(rel, textwrap.dedent(text)) for rel, text in files.items()]
    extra = [gate.Source(rel, textwrap.dedent(text)) for rel, text in (module_files or {}).items()]
    found = gate.scan_sources(player, player + extra)
    return {rel: sorted(kind for _, kind, _ in hits) for rel, hits in found.items()}


def single(text, rel='App/Sample.swift', module_files=None):
    return kinds({rel: text}, module_files).get(rel, [])


class PopupTierTests(unittest.TestCase):
    def test_raw_sheet_without_detents_counts(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var shown = false
                var body: some View {
                    Text("a").sheet(isPresented: $shown) { Text("b") }
                }
            }
        '''), [gate.RAW_SHEET])

    def test_sheet_with_cy_sheet_helper_passes(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var shown = false
                var body: some View {
                    Text("a").sheet(isPresented: $shown) { Text("b").cySheet() }
                }
            }
        '''), [])

    def test_sheet_with_native_detents_needs_grabber(self):
        only_detents = '''
            struct A: View {
                @State private var shown = false
                var body: some View {
                    Text("a").sheet(isPresented: $shown) {
                        Text("b").presentationDetents([.medium])
                    }
                }
            }
        '''
        self.assertEqual(single(only_detents), [gate.RAW_SHEET])
        both = only_detents.replace('.presentationDetents([.medium])',
                                    '.presentationDetents([.medium]).presentationDragIndicator(.visible)')
        self.assertEqual(single(both), [])

    def test_cy_sheet_presenter_is_read_like_sheet(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var shown = false
                var body: some View {
                    Text("a").cySheet(isPresented: $shown) { Text("b") }
                }
            }
        '''), [gate.RAW_SHEET])

    def test_sheet_content_view_type_is_followed(self):
        files = {
            'App/A.swift': '''
                struct A: View {
                    @State private var shown = false
                    var body: some View { Text("a").sheet(isPresented: $shown) { DetailSheet() } }
                }
            ''',
            'App/DetailSheet.swift': '''
                struct DetailSheet: View {
                    var body: some View { Text("d").cySheet(detents: [.medium]) }
                }
            ''',
        }
        self.assertEqual(kinds(files), {})

    def test_same_file_member_is_followed(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var shown = false
                var body: some View { Text("a").sheet(isPresented: $shown) { editor } }
                private var editor: some View { Text("e").cySheet() }
            }
        '''), [])

    def test_full_screen_cover_counts_glass_cover_does_not(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var a = false
                @State private var b = false
                var body: some View {
                    Text("a")
                        .fullScreenCover(isPresented: $a) { Text("x") }
                        .cyFullScreenCover(isPresented: $b) { Text("y") }
                        .cyFullScreenGlassCover(isPresented: $b) { Text("z") }
                }
            }
        '''), [gate.RAW_COVER, gate.RAW_COVER])

    def test_dimmed_overlay(self):
        self.assertEqual(single('''
            struct A: View {
                @Binding var shown: Bool
                var body: some View {
                    ZStack {
                        Color.black.opacity(0.4)
                            .ignoresSafeArea()
                            .onTapGesture { shown = false }
                        Text("popup").accessibilityAddTraits(.isModal)
                    }
                }
            }
        '''), [gate.DIM_OVERLAY, gate.DIM_OVERLAY])

    def test_photo_darkening_without_tap_is_not_a_scrim(self):
        self.assertEqual(single('''
            struct A: View {
                var body: some View {
                    Color.black.opacity(0.4).ignoresSafeArea()
                }
            }
        '''), [])

    def test_hand_drawn_close(self):
        self.assertEqual(single('''
            struct A: View {
                @Environment(\\.dismiss) private var dismiss
                var body: some View {
                    VStack {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                        }
                        CYSheetHeader(title: Text("t"), style: .player, onClose: { dismiss() })
                        CYSheetHeader(title: Text("t"), style: .player)
                    }
                }
            }
        '''), [gate.HAND_CLOSE, gate.HAND_CLOSE])

    def test_toolbar_close_is_the_system_bar(self):
        self.assertEqual(single('''
            struct A: View {
                @Environment(\\.dismiss) private var dismiss
                var body: some View {
                    Text("a").toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button { dismiss() } label: { Label("action.close", systemImage: "xmark") }
                        }
                    }
                }
            }
        '''), [])

    def test_clear_field_xmark_is_not_a_close(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var query: String? = nil
                var body: some View {
                    Button { query = nil } label: { Image(systemName: "xmark.circle.fill") }
                }
            }
        '''), [])

    def test_alert_without_destructive_role(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var a = false
                @State private var b = false
                var body: some View {
                    Text("a")
                        .alert("saved", isPresented: $a) { Button("ok") {} }
                        .alert("delete?", isPresented: $b) { Button("delete", role: .destructive) {} }
                }
            }
        '''), [gate.BARE_ALERT])

    def test_design_system_files_are_not_counted(self):
        self.assertEqual(single('''
            struct CYThing: View {
                @State private var shown = false
                var body: some View { Text("a").fullScreenCover(isPresented: $shown) { Text("b") } }
            }
        ''', rel='App/DesignSystem/CYThing.swift'), [])

    def test_comments_and_previews_are_ignored(self):
        self.assertEqual(single('''
            // .fullScreenCover(isPresented: $x) { Text("b") }
            struct A: View { var body: some View { Text("a") } }
            #Preview {
                Text("p").fullScreenCover(isPresented: .constant(true)) { Text("b") }
            }
        '''), [])


class SwitchingPopupTests(unittest.TestCase):
    def test_segmented_picker_in_sheet(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var shown = false
                @State private var tab = 0
                var body: some View {
                    Text("a").sheet(isPresented: $shown) {
                        Picker("t", selection: $tab) { Text("1").tag(0) }
                            .cyAdaptiveSegmented()
                            .cySheet()
                    }
                }
            }
        '''), [gate.SWITCH_POPUP])

    def test_steps_in_layered_sheet(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var shown = false
                var body: some View {
                    Text("a").cyLayeredSheet(isPresented: $shown) { Wizard() }
                }
            }
            struct Wizard: View {
                @State private var step = 0
                var body: some View { Button("next") { step += 1 } }
            }
        '''), [gate.SWITCH_POPUP])

    def test_card_sheet_is_the_switching_tier(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var shown = false
                var body: some View {
                    Text("a").cyCardSheet(isPresented: $shown) {
                        CYFloatingCard("t") { TabView { Text("1") } } footer: { EmptyView() }
                    }
                }
            }
        '''), [])

    def test_presenter_members_do_not_leak_into_another_type(self):
        files = {
            'App/A.swift': '''
                struct A: View {
                    @State private var shown = false
                    @State private var tab = 0
                    var body: some View {
                        VStack { header }
                            .sheet(isPresented: $shown) { NoteSheet().cySheet() }
                    }
                    private var header: some View { Picker("t", selection: $tab) { Text("1") }.cyAdaptiveSegmented() }
                }
            ''',
            'App/NoteSheet.swift': '''
                struct NoteSheet: View {
                    var body: some View { VStack { header } }
                    private var header: some View { Text("note") }
                }
            ''',
        }
        self.assertEqual(kinds(files), {})


class ButtonTests(unittest.TestCase):
    def test_second_primary_in_one_view(self):
        self.assertEqual(single('''
            struct A: View {
                var body: some View {
                    VStack {
                        Button("a") {}.buttonStyle(.cy(.primary))
                        Button("b") {}.buttonStyle(.cy())
                        Button("c") {}.buttonStyle(.cy(.secondary))
                        CYButton("d", variant: .secondary) {}
                        Button("e") {}.buttonStyle(.borderedProminent)
                    }
                }
            }
        '''), [gate.EXTRA_PRIMARY, gate.EXTRA_PRIMARY, gate.RAW_BUTTON])

    def test_one_primary_per_view_type(self):
        self.assertEqual(single('''
            struct A: View {
                var body: some View { Button("a") {}.buttonStyle(.cy(.primary)) }
            }
            struct B: View {
                var body: some View { Button("b") {}.buttonStyle(.cy(.primary)) }
            }
        '''), [])

    def test_button_styles(self):
        self.assertEqual(single('''
            struct A: View {
                var body: some View {
                    VStack {
                        Button("a") {}.buttonStyle(.plain)
                        Button("b") {}.buttonStyle(.borderless)
                        Button("c") {}.buttonStyle(.cy(.text, fullWidth: false))
                        Button("d") {}.buttonStyle(CYPressableStyle())
                        Button("e") {}.buttonStyle(.bordered)
                        Button("f") {}.buttonStyle(MyCardStyle())
                    }
                }
            }
        '''), [gate.RAW_BUTTON, gate.RAW_BUTTON])

    def test_link_hue(self):
        self.assertEqual(single('''
            struct A: View {
                var body: some View {
                    VStack {
                        Button("a") {}.tint(.blue)
                        Text("b").foregroundStyle(Color.blue)
                        Text("c").foregroundStyle(CYDS.Tone.link)
                    }
                }
            }
        '''), [gate.LINK_HUE, gate.LINK_HUE])


class FormTests(unittest.TestCase):
    def test_form_needs_grouped_dark_surface(self):
        self.assertEqual(single('''
            struct A: View {
                var body: some View {
                    Form { Text("a") }
                        .navigationTitle("t")
                }
            }
        '''), [gate.BARE_FORM])

    def test_form_surface_on_container_counts(self):
        self.assertEqual(single('''
            struct A: View {
                var body: some View {
                    NavigationStack {
                        Form { Text("a") }
                            .navigationTitle("t")
                    }
                    .cyGroupedSurface()
                }
            }
        '''), [])

    def test_toggle_tint_and_style(self):
        self.assertEqual(single('''
            struct A: View {
                @State private var on = false
                var body: some View {
                    VStack {
                        Toggle("a", isOn: $on).tint(.white)
                        Toggle(isOn: $on) { Text("b") }
                            .tint(nil)
                        Toggle("c", isOn: $on).toggleStyle(CheckboxStyle())
                        Toggle("d", isOn: $on).toggleStyle(.switch)
                    }
                }
            }
        '''), [gate.TOGGLE_TINT, gate.TOGGLE_TINT])


class PhotoCardTests(unittest.TestCase):
    def test_title_over_photo_needs_card_blur(self):
        self.assertEqual(single('''
            struct A: View {
                let url: URL?
                var body: some View {
                    AsyncImage(url: url)
                        .frame(height: 200)
                        .overlay(alignment: .bottomLeading) {
                            Text("title")
                        }
                }
            }
        '''), [gate.PHOTO_BLUR])

    def test_card_blur_passes(self):
        self.assertEqual(single('''
            struct A: View {
                let url: URL?
                var body: some View {
                    ZStack(alignment: .bottomLeading) {
                        CYProgressiveCardBlur(start: 0.4) { AsyncImage(url: url) }
                        Text("title")
                    }
                }
            }
        '''), [])

    def test_photo_without_title_passes(self):
        self.assertEqual(single('''
            struct A: View {
                let url: URL?
                var body: some View {
                    AsyncImage(url: url).overlay(alignment: .bottomTrailing) { Image(systemName: "heart") }
                }
            }
        '''), [])


class DarkRootTests(unittest.TestCase):
    def test_hosting_controller_needs_dark(self):
        self.assertEqual(single('''
            final class Host {
                func make() -> UIViewController {
                    let host = UIHostingController(rootView: Overlay())
                    return host
                }
            }
            struct Overlay: View { var body: some View { Text("o") } }
        '''), [gate.DARK_ROOT])

    def test_hosting_controller_with_override_passes(self):
        self.assertEqual(single('''
            final class Host {
                func make() -> UIViewController {
                    let host = UIHostingController(rootView: Overlay())
                    host.overrideUserInterfaceStyle = .dark
                    return host
                }
            }
            struct Overlay: View { var body: some View { Text("o") } }
        '''), [])

    def test_window_group_with_player_root_passes(self):
        self.assertEqual(single('''
            struct App1: App {
                var body: some Scene { WindowGroup { RootView() } }
            }
            struct RootView: View { var body: some View { Text("r").cyPlayerRoot() } }
        '''), [])

    def test_forced_light_outside_light_domain(self):
        self.assertEqual(single('''
            struct A: View { var body: some View { Text("a").preferredColorScheme(.light) } }
        '''), [gate.DARK_ROOT])
        self.assertEqual(single('''
            struct A: View { var body: some View { Text("a").preferredColorScheme(.light).cyCreatorAuthoringRoot() } }
        '''), [])


class RatchetTests(unittest.TestCase):
    def hits(self, *kinds_):
        return [(i + 1, kind, 'code') for i, kind in enumerate(kinds_)]

    def test_counts_above_baseline_fail_and_below_ratchet(self):
        found = {'App/A.swift': self.hits(gate.RAW_SHEET, gate.RAW_SHEET), 'App/B.swift': self.hits(gate.RAW_COVER)}
        data = {'allowed': {}, 'baseline': {'App/A.swift': {gate.RAW_SHEET: 1}, 'App/B.swift': {gate.RAW_COVER: 2}}}
        result = gate.evaluate(found, data)
        self.assertEqual([(f[0], f[1], f[2], f[3]) for f in result['failures']], [('App/A.swift', gate.RAW_SHEET, 2, 1)])
        self.assertEqual(result['below'], 1)
        lowered = gate.updated_baseline(data, result['current'], allow_increase=False)
        self.assertEqual(lowered, {'App/A.swift': {gate.RAW_SHEET: 1}, 'App/B.swift': {gate.RAW_COVER: 1}})
        raised = gate.updated_baseline(data, result['current'], allow_increase=True)
        self.assertEqual(raised['App/A.swift'], {gate.RAW_SHEET: 2})

    def test_allowed_kinds_are_skipped_and_stale_rows_reported(self):
        found = {'App/A.swift': self.hits(gate.RAW_COVER)}
        data = {'allowed': {'App/A.swift': {gate.RAW_COVER: 'camera picker needs a cover'},
                            'App/C.swift': {gate.BARE_FORM: 'gone'}}, 'baseline': {}}
        result = gate.evaluate(found, data)
        self.assertEqual(result['failures'], [])
        self.assertEqual(result['allowed_hits'], 1)
        self.assertEqual(result['stale'], ['App/C.swift: ' + gate.BARE_FORM])

    def test_baseline_file_is_valid(self):
        data = gate.load_baseline()
        for rel, row in data['baseline'].items():
            self.assertTrue(rel.startswith('App/'), rel)
            for kind, value in row.items():
                self.assertIn(kind, gate.KINDS)
                self.assertGreater(value, 0)


if __name__ == '__main__':
    unittest.main()
