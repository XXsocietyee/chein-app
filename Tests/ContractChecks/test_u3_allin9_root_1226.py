"""allin9 root (12-26): wiring lost when the old app root was retired (2e431d2a3, b5040145e).

One class per repaired point. Each test reads the Swift source the way the other contract checks do.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def code_only(text):
    """Swift source without line comments, so a comment never satisfies a wiring check."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, start):
    """The braced block that opens at the first `{` after `start`."""
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced block after ' + start)


class SignOutNotificationClear(unittest.TestCase):
    """(2) Sign-out and account switch remove the delivered notifications and the badge of the account before."""

    def test_forget_member_runs_the_clear(self):
        session = code_only(read('App/AppSession.swift'))
        forget = body_of(session, 'private func forgetMember()')
        self.assertIn('deliveredNotificationsClear', forget)
        self.assertIn('await clear()', forget)

    def test_forget_member_is_called_only_by_sign_out_and_a_changed_member(self):
        session = code_only(read('App/AppSession.swift'))
        callers = [m.start() for m in re.finditer(r'\bforgetMember\(\)', session)]
        # the definition, logout(), and the changed member in commitNewSession: never bootstrap (cold start)
        self.assertEqual(len(callers), 3)
        self.assertIn('forgetMember()', body_of(session, 'func logout() async'))
        commit = body_of(session, 'func commitNewSession(')
        self.assertRegex(commit, r"old != result\.account\.id \{[^\n]*forgetMember\(\) \}")
        self.assertNotIn('forgetMember', body_of(session, 'func bootstrap() async'))

    def test_only_the_production_root_installs_the_system_clear(self):
        app = code_only(read('App/QuestifyApp.swift'))
        self.assertIn('import L02Discover', app)
        container = body_of(app, 'init(composition: AppCompositionRoot? = nil')
        self.assertIn('if composition == nil { session?.deliveredNotificationsClear = { await U3PushLocalClear.run() } }',
                      container)

    def test_the_local_clear_still_empties_delivered_and_badge(self):
        push = code_only(read('CheinUI/Sources/L02Discover/U3PushNotifications.swift'))
        run = body_of(push, 'public static func run() async')
        self.assertIn('removeAllDeliveredNotifications()', run)
        self.assertIn('setBadgeCount(0)', run)

    def test_unit_tests_cover_cold_start_sign_out_and_switch(self):
        tests = read('Tests/AppUnitTests/SignOutConfirmationIdentityTests.swift')
        for name in ('testColdStartRestoreDoesNotClearNotifications',
                     'testSignOutClearsDeliveredNotificationsOnce',
                     'testAccountSwitchAfterExpiryClearsButSameMemberKeeps'):
            self.assertIn('func ' + name + '()', tests)


class OfflineWriteReplay(unittest.TestCase):
    """(3) Writes captured offline go out on reconnect, once, for their own account; no second banner."""

    def setUp(self):
        self.support = code_only(read('App/SessionOfflineRetrySupport.swift'))
        self.replay = body_of(self.support, 'struct SessionOfflineWriteReplay: ViewModifier')

    def test_the_native_services_bind_and_replay_beside_the_native_offline_banner(self):
        services = code_only(read('App/NativeSessionServices.swift'))
        body = body_of(services, 'func body(content: Content) -> some View')
        self.assertEqual(body.count('.modifier(SessionOfflineWriteReplay(reachability: reachability, session: session))'), 1)
        self.assertEqual(body.count('.offlineCapsule(reachability)'), 1)
        # the old drawing stays retired: one offline banner, the native one
        for path in ('App/NativeSessionServices.swift', 'App/QuestifyApp.swift'):
            self.assertNotIn('sessionOfflineBanner(', code_only(read(path)))
            self.assertNotIn('SessionOfflineBannerModifier(', code_only(read(path)))

    def test_the_replay_draws_nothing(self):
        for drawing in ('safeAreaInset', 'overlay', 'CYStatusOfflineBanner', 'fullScreenCover', 'CYGlobalToast', 'sheet('):
            self.assertNotIn(drawing, self.replay)

    def test_bind_on_appear_and_on_a_new_session(self):
        self.assertIn('.environment(\\.offlineWriteSession, WeakAppSessionBox(session))', self.replay)
        self.assertIn('.onAppear { SessionOfflineSyncModel.shared.bind(session: session) }', self.replay)
        self.assertRegex(self.replay, r'\.onChange\(of: session\.sessionRevision\)[^}]*bind\(session: session\)')

    def test_flush_only_on_the_way_back_online(self):
        self.assertIn('.onChange(of: reachability.isOffline) { wasOffline, nowOffline in', self.replay)
        self.assertIn('guard wasOffline, !nowOffline else { return }', self.replay)
        self.assertEqual(self.replay.count('flushIfOnline('), 1)

    def test_flush_drops_entries_older_than_a_day_and_keeps_its_guards(self):
        self.assertIn('static let replayWindow: TimeInterval = 24 * 60 * 60', self.support)
        flush = body_of(self.support, 'func flushIfOnline(')
        self.assertLess(flush.index('dropStaleQueued()'), flush.index('let queued = queue.queuedItems(for: scope)'))
        self.assertIn('guard !isSyncing, isOnline(),', flush)
        self.assertIn('currentScope: { [weak session] in session?.currentOfflineWriteScope }', flush)
        stale = body_of(self.support, 'func dropStaleQueued()')
        self.assertIn('queue.queuedItems(for: scope)', stale)
        self.assertIn('$0.createdAt < oldest', stale)

    def test_the_queue_still_refuses_money_and_replays_only_its_scope(self):
        queue = code_only(read('Core/OfflineIdempotentWriteQueue.swift'))
        flush = body_of(queue, 'public func flushPending(')
        self.assertIn('isMoneyOrCashSensitiveWrite(item.path)', flush)
        self.assertIn('$0.scopeKey == scope.storageKey && $0.status == .queuedOffline', flush)
        self.assertIn('guard currentScope() == scope, isOnline() else { break }', flush)
        self.assertIn('remove(id: item.id)', flush)
        self.assertIn('.waitingExplicitConfirmation', flush)

    def test_unit_test_covers_once_own_account_and_one_day(self):
        tests = read('Tests/AppUnitTests/OfflineBannerPackage63Tests.swift')
        self.assertIn('func testQueuedWriteReplaysOnceForItsOwnAccountWithinOneDay()', tests)
        self.assertIn('SessionOfflineSyncModel(directory: dir, now: { clock.now })', tests)


class IslandWithoutWindow(unittest.TestCase):
    """(4) No island window in 1.0: App toasts and foreground pushes take the visible fallback; Live Activities run."""

    def test_the_island_presents_only_with_its_window(self):
        center = code_only(read('App/NativeR2/Island/IslandCenter.swift'))
        self.assertIn('static var isEnabled: Bool { NativeR2Flags.island && IslandWindowRegistry.hasWindow }', center)
        window = code_only(read('App/NativeR2/Island/IslandWindow.swift'))
        self.assertIn('static var hasWindow: Bool { windows.values.contains { $0.windowScene != nil } }', window)
        installer = body_of(window, 'struct IslandRootModifier: ViewModifier')
        self.assertIn('if NativeR2Flags.island {', installer)

    def test_the_old_window_stays_retired(self):
        for path in ('App/QuestifyApp.swift', 'App/NativeSessionServices.swift'):
            source = code_only(read(path))
            self.assertNotIn('.islandRoot()', source)
            self.assertNotIn('IslandRootModifier()', source)

    def test_toasts_and_foreground_push_fall_back_when_the_island_is_off(self):
        shared = code_only(read('App/DesignSystem/CYSharedStates.swift'))
        self.assertGreaterEqual(shared.count('if IslandCenter.isEnabled {'), 2)
        self.assertGreaterEqual(shared.count('pill(content: content)'), 2)
        push = code_only(read('App/MPParityDeepLinkEntry.swift'))
        self.assertIn('guard IslandCenter.isEnabled else { completionHandler([.banner, .list, .sound, .badge]); return }', push)

    def test_live_activities_follow_the_flag_not_the_window(self):
        for path in ('App/QuestPlanActivityCenter.swift', 'App/QuestLiveActivityCenter.swift'):
            source = code_only(read(path))
            self.assertIn('guard NativeR2Flags.island else { return }', source)
            self.assertNotIn('IslandCenter.isEnabled', source)
        city = code_only(read('App/CityIslandModel.swift'))
        refresh = body_of(city, 'private func refresh()')
        self.assertIn('guard NativeR2Flags.island else { return }', refresh)
        self.assertIn('if IslandCenter.isEnabled { mirror(next) }', refresh)
        self.assertIn('send(next)', refresh)
        self.assertNotIn('guard IslandCenter.isEnabled', refresh)
        media = code_only(read('App/NativeR2/Island/IslandSources.swift'))
        bridge = body_of(media, 'static func stateChanged(_ state: PlatformAudioState')
        self.assertIn('guard NativeR2Flags.island else { return }', bridge)
        self.assertIn('QuestLiveActivityCenter.shared.storyAudio(title: title, isPlaying: playing)', bridge)


class LiveActivityTokensStayOut(unittest.TestCase):
    """(5) The token route passes no Release gate in 1.0: no registration, and nothing waits for ever."""

    def test_the_route_stands_in_no_release_gate(self):
        for path in ('Core/ChinaReviewedRouteCapability.swift', 'Core/ReleaseReviewedRouteAdmission.swift',
                     'App/ReviewedProductionRoutes.swift'):
            self.assertNotIn('live-activity', read(path))

    def test_no_root_installs_the_registration(self):
        for path in ('App/QuestifyApp.swift', 'App/NativeSessionServices.swift'):
            self.assertNotIn('questPlanTokenRegistration(', code_only(read(path)))
            self.assertNotIn('setRegistrar(', code_only(read(path)))

    def test_a_token_without_a_sender_is_dropped(self):
        center = code_only(read('App/QuestPlanActivityCenter.swift'))
        self.assertIn('static let tokenRegistrationAdmitted = false', center)
        deliver = body_of(center, 'private func deliver(_ request: QuestPlanActivityTokenRequest)')
        guard_at = deliver.index('guard Self.tokenRegistrationAdmitted else { return }')
        self.assertLess(guard_at, deliver.index('queued.append(request)'))
        self.assertLess(deliver.index('guard let registrar else {'), guard_at)


class SessionPhotoPickerPresenter(unittest.TestCase):
    """(8) The session photo picker needs its presenter in the signed-in shell (lost with the old root)."""

    def test_the_native_services_mount_the_session_presenter_once(self):
        services = code_only(read('App/NativeSessionServices.swift'))
        body = body_of(services, 'func body(content: Content) -> some View')
        line = 'if session.account != nil { RetainedImagePresenterHost(host: session.retainedImagePickerHost).frame(width: 0, height: 0) }'
        self.assertEqual(body.count(line), 1)
        everywhere = sum(code_only(p.read_text()).count('RetainedImagePresenterHost(host: session.retainedImagePickerHost)')
                         for p in (ROOT / 'App').rglob('*.swift'))
        self.assertEqual(everywhere, 1)

    def test_a_picker_without_a_presenter_fails(self):
        host = code_only(read('App/RetainedImagePresenterHost.swift'))
        self.assertIn('let controller = self.controller,', host)
        picker = code_only(read('App/RetainedNativeImagePicker.swift'))
        self.assertIn('if !present(picker) { finish(.failure(RetainedImageFailure.disabled)) }', picker)

    def test_the_native_profile_photo_uses_the_session_host(self):
        profile = code_only(read('App/CheinDataL15AccountProfileLive.swift'))
        self.assertIn('let host: RetainedImagePickerHost = dependencies.pickerHost', profile)
        avatar = code_only(read('App/AppSession+ProfileAvatar.swift'))
        self.assertIn('pickerHost: retainedImagePickerHost', avatar)


if __name__ == '__main__':
    unittest.main()
