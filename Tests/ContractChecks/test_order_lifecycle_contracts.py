"""Static source assertions; no Swift execution or live service acceptance."""
import json,pathlib,re,unittest
ROOT=pathlib.Path(__file__).resolve().parents[2]
class OrderLifecycleSourceTests(unittest.TestCase):
 def read(self,path):return (ROOT/path).read_text()
 def test_exact_read_only_routes(self):
  s=self.read('Core/OrderLifecycleService.swift')
  self.assertEqual(set(re.findall(r'"(api/[^" ]+)"',s)),{'api/registration/info','api/coupon/status'})
 def test_default_adapter_disabled_before_transport(self):
  s=self.read('Core/OrderLifecycleDormantAdapter.swift')
  self.assertIn('private var fixtureOnly = false',s)
  self.assertIn('isProductionDispatchEnabled: Bool { false }',s)
  self.assertIn('guard fixtureOnly else { throw OrderLifecycleFailure.notDispatched }',s)
  self.assertRegex(s,r'#if DEBUG\s+public init\(fixtureConfiguration:')
  self.assertNotIn('OrderLifecycleDormantAdapter(',self.read('App/AppSession.swift'))
 def test_cancel_refund_contracts_and_no_fabricated_idempotency_field(self):
  s=self.read('Core/OrderLifecycleCoordinator.swift')
  self.assertIn('case .cancel: return "api/registration/cancel"',s)
  self.assertIn('case .refund: return "api/registration/cancel-refund"',s)
  adapter=self.read('Core/OrderLifecycleDormantAdapter.swift')
  self.assertNotIn('"requestId":',adapter);self.assertNotIn('"quoteSign":',adapter)
 def test_immutable_review_session_and_target_guards(self):
  s=self.read('Core/OrderLifecycleCoordinator.swift')
  for guard in ['detail.id == orderID','review.scope == reader.scope','review.accountID == reader.accountID','review.detail == detail','now() < review.expiresAt','!isAttemptBlocking(review.action, orderID: review.detail.id)','outcomeUnknown']:
   self.assertIn(guard,s)
  self.assertIn('if let pending = try dispatcher.capturedReservation(for: review)',s)
  self.assertIn('catch { records[key] = .outcomeUnknown',s)
 def test_ui_has_no_credentials_provider_or_scanner_dispatch(self):
  s='\n'.join(self.read('App/'+file) for file in ['OrderLifecycleView.swift','OrderPassPreviewView.swift'])
  for value in ['AsyncImage','openURL','UIPasteboard','AVCaptureSession','qrcodeUrl','quoteSign','nonceStr']:
   self.assertNotIn(value,s)
 def test_refund_truth_and_team_source_identity(self):
  s=self.read('Core/OrderLifecycleContracts.swift')
  self.assertIn('case 1, 4: return result(.refunded',s)
  self.assertIn('guard paymentStatus == 2',s)
  team=self.read('Core/OrderLifecycleTeamContext.swift')
  for value in ['registrationID: id','ownerType == 2','registrationStatus == 2','teamMode == 2','teamMaxMembers']:
   self.assertIn(value,team)
 def test_session_owned_and_isolated_fixture_mounting(self):
  app=self.read('App/AppSession.swift');self.assertIn('self.currentOrderLifecycleSession == captured',app)
  self.assertIn('OrderLifecycleCoordinator(reader: orderLifecycleReader,',app)
  self.assertIn('production: { [weak self] in self?.makeOrderLifecycleDispatcher() }',app)
  # The old root mount of the fixture was retired with the Questify root (2e431d2a3): the flag now appears once, in
  # the DEBUG launch block that skips the production session; the fixture host is mounted by the DEBUG design fixtures.
  root=self.read('App/QuestifyApp.swift')
  self.assertEqual(root.count('--uitesting-order-lifecycle-fixture'),1)
  at=root.index('--uitesting-order-lifecycle-fixture')
  self.assertGreater(at,root.rindex('#if DEBUG',0,at));self.assertLess(root.rfind('#endif',0,at),root.rindex('#if DEBUG',0,at))
  self.assertTrue(root[at:].split('{',1)[1].lstrip().startswith('session=nil\n            return'))
  fixtures=self.read('App/DesignFixtures/OrdersWalletFixtures.swift')
  self.assertTrue(fixtures.startswith('#if DEBUG\n'));self.assertTrue(fixtures.rstrip().endswith('#endif'))
  self.assertIn('case "order-detail": return wrap(OrderLifecycleFixtureHostView())',fixtures)
  self.assertTrue(self.read('App/OrderLifecycleFixtureSupport.swift').startswith('#if DEBUG\n'))
  self.assertIn('lifecycleCoordinator: orderLifecycleCoordinator',self.read('App/TicketWalletView.swift'))
 def test_payment_timeout_and_cancellation_cannot_become_paid(self):
  s=self.read('Core/OrderPaymentVerifier.swift')
  for value in ['currentScope()', 'systemUptime','case unknown','generation','OrderPaymentReadRace','guard !finished else { return }']:
   self.assertIn(value,s)
  self.assertNotIn('WechatPayOutcome',s)
 def test_bilingual_catalog_matches_owned_entries(self):
  entries=json.loads(self.read('docs/order-lifecycle-localizations.json'));self.assertEqual(len(entries),111)
  cat=json.loads(self.read('Resources/Localizable.xcstrings'))['strings']
  # Copy reworded on purpose after the doc was written (MP wording, no '服务端显示' prefix); pinned exactly here.
  reworded={
   ('orderLifecycle.payment.paid','zh-Hans'):'支付已完成',
   ('orderLifecycle.payment.failed','zh-Hans'):'支付未完成或订单已关闭',
   ('orderLifecycle.timeline.refunded','zh-Hans'):'退款已完成',
   ('orderLifecycle.review.cancel','en'):'Cancel order',
   ('orderLifecycle.review.cancel','zh-Hans'):'取消订单',
   ('orderLifecycle.review.refund','en'):'Cancel and refund',
   ('orderLifecycle.review.refund','zh-Hans'):'取消并退款',
   ('orderLifecycle.verification.reportedRedeemed','en'):'Sample result: redeemed',
   ('orderLifecycle.verification.reportedRedeemed','zh-Hans'):'示例结果：已核销',
   ('orderLifecycle.state.refunding','zh-Hans'):'正在退款',
   ('orderLifecycle.explanation.refunded','zh-Hans'):'退款已原路退回',
   ('orderLifecycle.explanation.manualProcessing','zh-Hans'):'原路退款异常，平台正在人工处理',
   ('orderLifecycle.explanation.manualReview','zh-Hans'):'人工退款已处理，等待复核确认',
   ('orderLifecycle.explanation.refundReview','zh-Hans'):'退款申请已提交，等待平台审核',
   ('orderLifecycle.explanation.refundApproved','zh-Hans'):'退款已批准，正在提交原路退款',
   ('orderLifecycle.explanation.refundPolicy','zh-Hans'):'请查看最新退款规则及截止时间。',
  }
  keys={entry['key'] for entry in entries}
  for key,lang in reworded:self.assertIn(key,keys)
  for entry in entries:
   for lang in ['en','zh-Hans']:self.assertEqual(reworded.get((entry['key'],lang),entry[lang]),cat[entry['key']]['localizations'][lang]['stringUnit']['value'])
 def test_station_choice_never_uses_unrelated_station_id(self):
  s=self.read('Core/OrderVerificationContracts.swift')
  self.assertIn('let id = value.registrationMerchantId, id > 0',s)
  self.assertIn('code == 401',s);self.assertIn('needChapterChoice == true',s)
if __name__=='__main__':unittest.main()
