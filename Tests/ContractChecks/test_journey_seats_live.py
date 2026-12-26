"""batch 28: journey-seats (开局大厅) on live data. The native page wraps the old seats model: no new call, the seat
link only from the adapter into the share sheet, a companion's name and phone only in the form and the call, and
`registrationId` as plain digits through the root filter. Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ADAPTER = 'App/CheinDataL05JourneySeatsLive.swift'
MODEL = 'App/PlayerJourneyReadBindings.swift'
DATA = 'CheinUI/Sources/L05Journey/L05JourneySeatsData.swift'
PAGE = 'CheinUI/Sources/L05Journey/JourneySeatsLive.swift'
SAMPLE = 'CheinUI/Sources/L05Journey/L05JourneyLiveSample.swift'
HOST_STATES = 'CheinUI/Sources/L05Journey/host-states.txt'
CATALOG = 'CheinUI/Sources/L05Journey/Catalog.swift'
LOG = re.compile(r'\b(print|debugPrint|NSLog|os_log|dump)\s*\(|\bLogger\b|\.(log|debug|info|notice|error|fault|trace)\s*\(')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(path):
    """Source without comments, so a note may name what the code must not do."""
    text = re.sub(r'/\*.*?\*/', '', read(path), flags=re.S)
    return '\n'.join(line.split('//', 1)[0] for line in text.splitlines())


class JourneySeatsLiveTests(unittest.TestCase):
    def test_the_adapter_wraps_the_old_model_and_adds_no_call(self):
        adapter = code(ADAPTER)
        self.assertIn('PlayerJourneySeatsModel(registrationID: registrationID, source: source, token:', adapter)
        for call in ('.seats(', '.seatInvite(', '.seatCancel(', '.seatTransferPhone(', '.topicInfo(', '.choices(',
                     '.playerProfile(', 'URLRequest', 'URLSession', 'transport'):
            self.assertNotIn(call, adapter, call)
        # The writes go through the model's own entry points only.
        for entry in ('model.requestInvite()', 'model.cancelInvitation(invitationID)', 'model.transferSeat',
                      'model.inviteShared()', 'model.reloadOnShow()', 'model.load()'):
            self.assertIn(entry, adapter, entry)

    def test_no_second_write_while_one_is_on_its_way(self):
        model = code(MODEL)
        for name in ('invite', 'cancel'):
            body = model.split('private func %s(' % name, 1)[1].split('\n    }', 1)[0]
            self.assertIn('guard !writing', body, name)
            self.assertIn('defer { writing = false }', body, name)
        adapter = code(ADAPTER)
        self.assertIn('guard !model.writing', adapter)

    def test_the_seat_link_stays_out_of_params_logs_and_pictures(self):
        for path in (ADAPTER, DATA, PAGE):
            self.assertIsNone(LOG.search(code(path)), path)
        page = code(PAGE)
        # The link is read once, inside the share sheet, and handed to the kit's share targets.
        self.assertEqual(page.count('l05InviteLink'), 1)
        self.assertIn('if content.hasInviteLink, let link = lobby?.l05InviteLink {', page)
        self.assertIn('CheinShareTargets(title: card.title.text(lang), text: card.line.text(lang), link: link)', page)
        # The saved card is drawn from the lobby's names and counts only.
        card = page.split('struct L05SeatsInviteCard: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertNotIn('link', card.lower())
        self.assertNotIn('token', page)
        self.assertNotIn('token', code(DATA))

    def test_name_and_phone_live_only_in_the_form(self):
        page = code(PAGE)
        sheet = page.split('struct L05SeatsTransferSheet: View {', 1)[1]
        self.assertIn('@State private var name = ""', sheet)
        self.assertIn('@State private var phone = ""', sheet)
        self.assertIn('lobby.l05Transfer(seat: seat, name: sentName, phone: sentPhone)', sheet)
        # Outside the sheet the page never holds them.
        outside = page.split('struct L05SeatsTransferSheet: View {', 1)[0]
        self.assertNotRegex(outside, r'\bphone\b')
        # The form clears when it closes and when the account changes.
        self.assertIn('.onDisappear {\n            name = ""\n            phone = ""', sheet)
        self.assertIn('covers.removeAll()', outside.split('private func accountChanged(', 1)[1].split('\n    }', 1)[0])
        adapter = code(ADAPTER)
        self.assertNotRegex(adapter, r'(UserDefaults|Keychain|write\(to|FileManager)')

    def test_a_refused_or_unclear_hand_over_reads_the_lobby_again(self):
        page = code(PAGE)
        answer = page.split('private func handedOver(', 1)[1].split('\n    }', 1)[0]
        # Any answer reads again, but only for the lobby it was asked on.
        self.assertLess(answer.index('ObjectIdentifier(asked) else { return }'), answer.index('asked.l05Load()'))
        self.assertLess(answer.index('asked.l05Load()'), answer.index('if sent {'))
        sheet = page.split('struct L05SeatsTransferSheet: View {', 1)[1]
        self.assertEqual(sheet.count('onRefused('), 2)
        # 查询结果 asks the server also when a read since then no longer lists the seat.
        transfer = code(ADAPTER).split('func l05Transfer(', 1)[1].split('\n    }', 1)[0]
        self.assertIn('unclearSeat == seat ||', transfer)
        self.assertEqual(transfer.count('unclearSeat = nil'), 2)
        self.assertEqual(transfer.count('unclearSeat = seat'), 1)

    def test_another_account_gets_a_new_lobby(self):
        page = code(PAGE)
        changed = page.split('private func accountChanged(', 1)[1].split('\n    }', 1)[0]
        self.assertLess(changed.index('kept = nil'), changed.index('openLobby()'))
        self.assertNotIn('l05Load()', changed)
        opened = page.split('private func openLobby() {', 1)[1].split('\n    }', 1)[0]
        self.assertLess(opened.index('provider.l05Lobby(registrationID: $0)'), opened.index('lobby?.l05Load()'))

    def test_another_account_never_gets_the_request_memory(self):
        adapter = code(ADAPTER)
        keep = adapter.split('private func keepRequests(for account: Int?) {', 1)[1].split('\n    }', 1)[0]
        # An expired sign-in keeps the memory; only another account drops it.
        self.assertLess(keep.index('guard let account else { return }'), keep.index('last != account { source = nil }'))
        self.assertIn('sourceAccount = account', keep)
        changed = adapter.split('static func accountChanged(_ session: AppSession) {', 1)[1].split('\n    }', 1)[0]
        self.assertLess(changed.index('seats.keepRequests(for: session.account?.id)'), changed.index('seats.l05SeatsAccount ='))
        # The source is made once and kept nowhere else.
        self.assertEqual(adapter.count('playerJourneySource()'), 1)

    def test_back_from_another_app_reads_again(self):
        page = code(PAGE)
        # The phase before `.active` is `.inactive` on iOS: the page remembers that it was left.
        self.assertNotIn('was == .background', page)
        back = page.split('.onChange(of: scenePhase)', 1)[1].split('\n        }', 1)[0]
        self.assertIn('if now == .background { left = true }', back)
        self.assertLess(back.index('now == .active && left'), back.index('l05ReloadOnShow()'))

    def test_seat_rows_stack_at_the_accessibility_sizes(self):
        page = code(PAGE)
        self.assertIn('AnyLayout(VStackLayout(alignment: .leading', page)
        self.assertEqual(page.count('            rowLayout {'), 2)

    def test_registration_id_is_plain_digits(self):
        data = code(DATA)
        self.assertIn('public static let paramKeys = ["registrationId"]', data)
        self.assertIn('paramKeys.contains($0.key) && L05LandingIDs.plain($0.value)', data)
        adapter = code(ADAPTER)
        self.assertIn('guard l05SeatsPlainID(registrationID)', adapter)

    def test_every_live_outcome_has_a_picture_state(self):
        states = read(HOST_STATES).split()
        catalog = read(CATALOG)
        for state in ('live', 'live-unknown', 'live-refused', 'live-signed-out', 'live-denied', 'live-error', 'live-missing'):
            self.assertIn('journey-seats@' + state, states, state)
            self.assertIn('"%s"' % state, catalog.split('id: "journey-seats"', 1)[1].split('CheinPageSpec', 1)[0], state)
        sample = read(SAMPLE)
        self.assertTrue(sample.lstrip().startswith('#if DEBUG'))
        self.assertTrue(sample.rstrip().endswith('#endif'))


    def test_the_ways_in_open_the_native_lobby_with_digits_only(self):
        intake = code('App/NativeSessionLinkIntake.swift')
        branch = intake.split('let request = L05JourneySeatsLive.request(for: link)', 1)[1].split('} else if', 1)[0]
        self.assertIn('open = request', branch)
        adapter = code(ADAPTER)
        request = adapter.split('static func request(for link: MiniProgramPageLink) -> CheinOpenRequest? {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('link.page == "subpackageJourney/pages/seats/index"', request)
        self.assertIn('l05SeatsPlainID(id)', request)
        self.assertIn('CheinOpenRequest(page: "journey-seats", params: ["registrationId": id])', request)
        root = code('CheinUI/Sources/CheinApp/CheinAppRoot.swift')
        self.assertIn('case .journey where id == "journey-seats": AnyView(L05JourneyFlow(pageID: id, state: state, params: L05SeatsAsk.params(params)))', root)
        flow = code('CheinUI/Sources/L05Journey/Flow.swift')
        self.assertIn('JourneySeatsLivePage(provider: seats, registrationID: L05SeatsAsk.registration(params))', flow)
        # The order detail opens it only for a live order the old rule allows (`seatsOpen`), where the lobby can open.
        orders = code('App/CheinDataL13OrdersLive.swift')
        self.assertIn('if row.seatsOpen, let seats = CheinData.resolve(L05JourneySeatsData.self) as? L05JourneySeatsLive, seats.opens {', orders)
        detail = code('CheinUI/Sources/L13Orders/OrderDetailView.swift')
        self.assertIn('session.go("journey-seats", params: ["registrationId": registration])', detail)
        self.assertNotIn('MPParityDeepLinkEntry', adapter)


    def test_review_8885_withdraw_stale_lobby_and_refresh(self):
        page = code(PAGE)
        # 撤回 is disabled only while its write is on its way; the read after it decides the line.
        self.assertIn('.disabled(current?.writing == true && withdrawing == row.id)', page)
        self.assertIn('.onChange(of: reads) { _, _ in withdrawalRead() }', page)
        self.assertIn('结果未确认，请重试', page)
        # A kept lobby (read failed or on its way) reads again and says 加载失败 instead of acting.
        self.assertIn('live == .failed || live == .loading', page)
        self.assertEqual(page.count('stale()'), 5)
        # Pull to refresh ends with the answer: the model's own read, awaited.
        self.assertIn('await lobby?.l05Refresh()', page)
        self.assertNotIn('Task.sleep', page.split('private func refresh() async {', 1)[1].split('\n    }', 1)[0])
        self.assertIn('func l05Refresh() async { await model.refresh() }', code(ADAPTER))
        model = code(MODEL)
        self.assertIn('func refresh() async {\n        await reload()\n    }', model)
        # The 房主 chip is black, white or grey.
        for path in (PAGE, 'CheinUI/Sources/L05Journey/JourneySeats.swift'):
            self.assertNotIn('CheinColor.warning', code(path), path)


if __name__ == '__main__':
    unittest.main()
