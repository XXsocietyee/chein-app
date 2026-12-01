# G11-profile: finish, 我的, square, messages and club pages on the design system

Branch `parity/g11-profile`, from `origin/parity/g11-ds` (`74c868fba`, has `feat(ds): G11 设计系统 API v1`). Brief: `docs/parity-g11/briefs/profile.md` on `parity/g1-briefs`. Spec: `docs/design-ref/DESIGN-SYSTEM.md`, usage guide `docs/design-system.md`.

This lane changes the system only. No copy, flow, page or route changed. Nothing here was compiled (no macOS toolchain in this container and no workflow triggers on this branch).

## 1. Screens

Lint count = hits of `tools/check_design_lint.py` (system button style, custom button style, light background) in the area's files, on `parity/g11-ds` and now.

| Screen area | Files | Lint before | Lint after |
|---|---|---|---|
| Finish / settle / report / ranking / rating / share | 22 | 84 | 0 |
| Passport / 我的 / profile | 45 | 171 | 0 |
| Badges / stamps / object cards / growth | 9 | 22 | 0 |
| Wallet / membership / coupons / invoices | 13 | 80 | 0 |
| Settings / sign-in / safety | 19 | 84 | 0 |
| Messages / friends / channels | 46 | 153 | 0 |
| Square | 10 | 49 | 0 |
| Club pages | 60 | 229 | 0 |
| **Total** | 224 | 872 | 0 |

| Screen area | Before | After |
|---|---|---|
| Finish / settle / report / ranking / rating / share | System `.borderedProminent` / `.bordered` / `.borderless` buttons with `.controlSize`; rating tags selected by tint; pages took the route look when opened from theme play | DS buttons (`.buttonStyle(.cy(kind, size))`); rating tags are primary / secondary pills; `JourneyReportHost`, `JourneySettleHost`, `CityOrientationFinishSummaryView` and `RoamFinishReportView` carry `.cyPlainPlayer()` |
| Passport / 我的 / profile | System buttons; member card `⋯` menu was a bordered circle; order card pay / cancel sized by a container `.controlSize(.large)` | DS buttons; `⋯` is `CYGlassIconLabel`; order card buttons are M (44 pt), cancel is the destructive kind |
| Badges / stamps / object cards / growth | System buttons; time-capsule presets selected by tint | DS buttons; presets are primary / secondary pills |
| Wallet / membership / coupons / invoices | System buttons; QR codes on a raw white background | DS buttons; QR codes use `cyQRQuietZone()` (new, in `App/DesignSystem/CYQRCodeImageCache.swift`) |
| Settings / sign-in / safety | System buttons; toggles took the white accent as their on-colour | DS buttons; toggles tinted `CYDS.Tone.success` |
| Messages / friends / channels | System buttons; inline row actions borderless | DS buttons; row and icon actions `.plain` with their own label styling |
| Square | System buttons; like / comment / favourite bars borderless with `.tint(.primary)` | DS buttons; action bars `.plain`; comment delete is the destructive S pill |
| Club pages | System buttons; follow / chip capsules via `.buttonBorderShape(.capsule)`; inline governance actions borderless | DS buttons (pill is the DS shape); inline governance actions `.plain`, destructive ones red through `CYDS.Tone.danger` |

## 2. What changed, by rule

| Change | Count | Rule used |
|---|---|---|
| System button style to DS button | 518 | `.borderedProminent` = primary, `.bordered` = secondary, `.borderless` with a text label = text. `.controlSize(.large)` = L, none / `.regular` = M, `.small` / `.mini` = S. `fullWidth: false`, so each button keeps the width its label already asked for |
| `.borderless` on a custom label, icon or a container of row controls to `.plain` | 105 | The label keeps its own font, colour and frame; each control keeps its own hit region |
| Destructive buttons | 17 DS destructive, 8 `.plain` + `CYDS.Tone.danger` | A custom style does not take the system red from `role: .destructive`, so the red is set explicitly |
| `.controlSize` / `.buttonBorderShape` removed | all in scope | The DS size and pill shape replace them |
| `ContentUnavailableView` actions wrapped in `CYStateActions` | 39 | `check_design_consistency.py` wants the kit size inside state actions and the design lint forbids `.controlSize` in screens |
| Toggles tinted `CYDS.Tone.success` | 31 | `docs/design-system.md` §6 |
| `.cyPlainPlayer()` on finish / settle / report roots | 4 | `docs/design-system.md` §1 |
| QR white quiet zone moved into the DS | 4 call sites | `cyQRQuietZone()` and `cyQRQuietZone(cornerRadius:)` |
| Contract tests that pinned the system styles | 5 files | Now assert the DS style. `test_global_chrome_domain_contract.py` accepts either style, because `OrderLifecycleView` belongs to another lane |

`tools/design_lint_baseline.json` was lowered with `--update`: 551 files / 2,064 hits on `parity/g11-ds`, 327 files / 1,192 hits now. No file was added to it.

## 3. Scope taken

The brief lists screens, not files. Files were chosen by name: `Account*`, `Passport*`, `Profile*`, `Member*`, `Settings*`, `Growth*`, `Object*`, `Journey*`, `PlayerJourney*`, `PlayerGap*`, `Square*`, `Club*`, `Messag*`, `IM*`, `NativeChannel*`, `NativeFriend*`, `Social*`, `Wallet*`, `Invoice*`, `Coupon*`, `Pass{Market,Membership}Views`, `OrientScore*`, stamp and passport files under Roam, sign-in (`Login`, `Welcome`, `AuthChannel`, `VerificationCode`, `WeChatAppAuth`), and the report / safety sheets. Merchant files were left to the editor lane; `Order*`, `Team*`, `Bundle*`, `Workshop*`, `Cooperation*`, `Official*` and `Registration*` were left alone because another lane's scope names them or none does.

## 4. Checks run here

| Check | Result |
|---|---|
| `python3 tools/check_design_lint.py` | PASS. Part 1: 0. G11: 0 hits in this lane's 224 files; tree at the lowered baseline. Typography ratchet PASS |
| `python3 tools/check_design_consistency.py` | PASS, nothing added to `allowed` |
| `python3 -B tools/check_scaffold.py` | PASS (269 pages, project equivalence) |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, `PASS_CURRENT_SOURCE_LEDGER` |
| Every `tools/check_*.py`, every `Tests/ContractChecks/*.py` and every `tools/tests/test_*.py` (1,086 scripts), run on `parity/g11-ds` and on this branch | Same result for all 1,086. 175 fail on both trees (present before this lane; their causes were not investigated here); 0 new failures. The first pass found 5 contract tests that pinned the system button styles; they were updated (§2) |
| Bracket balance of the 225 edited Swift files against `parity/g11-ds` | Unchanged in every file |
| Swift build, unit tests, UI tests, screenshots | **Not run** |

## 5. Not done

| Item | Why |
|---|---|
| Swift compile, unit tests, UI tests, screenshots | No macOS here and no workflow runs on this branch. Every edit is a modifier substitution or a wrapper; bracket balance is unchanged in all edited files. A `parity-shots` or `ios-ci` run on this branch is still needed |
| Confirms and secondary actions into `CYSheet` with pinned buttons | 57 `.confirmationDialog` / `.alert` call sites in these files still use the system dialog. Moving them changes view structure and the UI tests that query system alerts, which is not safe without a compiler |
| Cards, rows, section headers, empty / loading / error states rebuilt on `CYCard` / `CYRow` / `CYSectionHeader` / `CYEmptyState` / `CYSkeleton` | Not touched. Screens that already call the shared components draw through the DS since ds-core; screens with hand-built `List` rows and `ContentUnavailableView` states were left as they are |
| Page templates (`cyPageL1` / `cyPageL2` / `cyPageL3`) | Not applied; existing `cyRootHeader` / `cyPushedChrome` chrome kept |
| Destructive buttons styled only by an ancestor in another view | A container-level style reaches buttons in child view types. Those were checked only inside the same file; a destructive inline button in a child type under a `.plain` container would now be white, not red. Menus, alerts and dialogs are not affected |
| `Menu` with a DS button style | 2 sites (`OrientScoreReviewSection`, `MemberHomeHeader`). Needs a visual check that the menu label takes the style |
| IM invite reminder switch | Was `.controlSize(.mini)`; the lint counts that as a button size, so the switch is now regular size |
| Mini-program comparison | Not needed for this pass: no content, copy or flow changed, so the `chengyin` source was not consulted |
| Files in scope by screen but not by name | Any 我的 / club screen whose file name does not match §3 was not migrated |

## 6. Per-file lint counts

| File (under `App/`) | Area | Before | After |
|---|---|---|---|
| `CatalogShareCardView.swift` | Finish | 4 | 0 |
| `ClubFEReferenceSettlementHost.swift` | Finish | 1 | 0 |
| `ClubSettlementDetail.swift` | Finish | 4 | 0 |
| `ContextualReviewComposer.swift` | Finish | 3 | 0 |
| `GroupPollOriginalResultView.swift` | Finish | 1 | 0 |
| `GroupPollViews.swift` | Finish | 1 | 0 |
| `HostTipViews.swift` | Finish | 2 | 0 |
| `JourneyLandingViews.swift` | Finish | 8 | 0 |
| `JourneyNarrativeView.swift` | Finish | 4 | 0 |
| `JourneyReportViews.swift` | Finish | 11 | 0 |
| `JourneyRoleViewSection.swift` | Finish | 8 | 0 |
| `JourneySeatTransferSheet.swift` | Finish | 1 | 0 |
| `MPGap/Club/ClubGapReferenceSettlementView.swift` | Finish | 4 | 0 |
| `MPGap/Member/OrientScoreGapViews.swift` | Finish | 3 | 0 |
| `ModSettlementViews.swift` | Finish | 1 | 0 |
| `NativeR2/CityOrientation/CityOrientationFinishSummaryView.swift` | Finish | 1 | 0 |
| `OrientScoreReviewSection.swift` | Finish | 3 | 0 |
| `OrientScoreSettlementControls.swift` | Finish | 3 | 0 |
| `OrientScoreView.swift` | Finish | 1 | 0 |
| `PlayerGapViews.swift` | Finish | 8 | 0 |
| `PlayerJourneyViews.swift` | Finish | 5 | 0 |
| `RoamFinishReportView.swift` | Finish | 7 | 0 |
| `AccountCollectionCouponsView.swift` | Passport | 2 | 0 |
| `AccountCollectionFavoritesView.swift` | Passport | 1 | 0 |
| `AccountComplianceViews.swift` | Passport | 13 | 0 |
| `AccountDeregistrationImpactSection.swift` | Passport | 2 | 0 |
| `ClubKit/ClubMemberActionKit.swift` | Passport | 1 | 0 |
| `ClubMemberWelcomeSheet.swift` | Passport | 4 | 0 |
| `ClubMembersView.swift` | Passport | 2 | 0 |
| `ClubPostAuthorProfile.swift` | Passport | 2 | 0 |
| `CommunityMemberReportSheet.swift` | Passport | 7 | 0 |
| `MPGap/Member/FreeExploreBundleGapSections.swift` | Passport | 2 | 0 |
| `MPGap/Member/MemberRound4Views.swift` | Passport | 8 | 0 |
| `MemberAreaPopupSurfaces.swift` | Passport | 6 | 0 |
| `MemberAttributesSection.swift` | Passport | 2 | 0 |
| `MemberHomeHeader.swift` | Passport | 12 | 0 |
| `MemberRecordsSection.swift` | Passport | 2 | 0 |
| `MemberReportProgressDetailView.swift` | Passport | 4 | 0 |
| `MemberScoreAppealListView.swift` | Passport | 3 | 0 |
| `MemberTemplateDetailView.swift` | Passport | 2 | 0 |
| `MyProjectTabViews.swift` | Passport | 2 | 0 |
| `PassMembershipViews.swift` | Passport | 5 | 0 |
| `PassportView.swift` | Passport | 4 | 0 |
| `PersonalLocationShareView.swift` | Passport | 1 | 0 |
| `ProfileAuthorPostsSection.swift` | Passport | 1 | 0 |
| `ProfileAvatarDraftSection.swift` | Passport | 2 | 0 |
| `ProfileComplaintPreparationView.swift` | Passport | 8 | 0 |
| `ProfileCurrentMediaPreview.swift` | Passport | 5 | 0 |
| `ProfileEditView.swift` | Passport | 9 | 0 |
| `ProfileInviteHistoryIssueView.swift` | Passport | 3 | 0 |
| `ProfileInviteRewardReviewSection.swift` | Passport | 1 | 0 |
| `ProfileLocalCoverSection.swift` | Passport | 3 | 0 |
| `ProfileOrderFilterSection.swift` | Passport | 1 | 0 |
| `ProfileOrderMeetingPointView.swift` | Passport | 4 | 0 |
| `ProfileOrdersView.swift` | Passport | 9 | 0 |
| `ProfileParticipantsView.swift` | Passport | 8 | 0 |
| `ProfilePreferenceRemovalEditor.swift` | Passport | 1 | 0 |
| `ProfileReadScreen.swift` | Passport | 4 | 0 |
| `ProfileSelfMedalsSection.swift` | Passport | 2 | 0 |
| `ProfileWeeklyPointsSection.swift` | Passport | 3 | 0 |
| `RoamHistoryViews.swift` | Passport | 3 | 0 |
| `RoamPassportHistoryView.swift` | Passport | 1 | 0 |
| `RoamPassportPrivateToolsViews.swift` | Passport | 5 | 0 |
| `RoamPassportToolsViews.swift` | Passport | 2 | 0 |
| `SocialAccountComponents.swift` | Passport | 2 | 0 |
| `SocialPublicProfileView.swift` | Passport | 3 | 0 |
| `UsageConsentGateView.swift` | Passport | 4 | 0 |
| `ClubBadgeManagementView.swift` | Badges | 4 | 0 |
| `GrowthCenterView.swift` | Badges | 1 | 0 |
| `NativeR2/FreeExplore/NativeStampAlbumView.swift` | Badges | 3 | 0 |
| `NativeR2/FreeExplore/NativeStampCaptureView.swift` | Badges | 5 | 0 |
| `ObjectBadgeViews.swift` | Badges | 1 | 0 |
| `ObjectCardViews.swift` | Badges | 2 | 0 |
| `PlayRewardBadgeViews.swift` | Badges | 2 | 0 |
| `RoamReceivedStampSectionView.swift` | Badges | 1 | 0 |
| `RoamStampViews.swift` | Badges | 3 | 0 |
| `BankWithdrawalView.swift` | Wallet | 2 | 0 |
| `CouponCodeView.swift` | Wallet | 5 | 0 |
| `CouponManagementFixtureSupport.swift` | Wallet | 1 | 0 |
| `CouponManagementView.swift` | Wallet | 7 | 0 |
| `InvoiceLaunchApplyView.swift` | Wallet | 3 | 0 |
| `InvoiceLaunchHistoryView.swift` | Wallet | 2 | 0 |
| `InvoiceLaunchPresentation.swift` | Wallet | 5 | 0 |
| `InvoiceLaunchTitlesView.swift` | Wallet | 3 | 0 |
| `PassMarketViews.swift` | Wallet | 37 | 0 |
| `WalletCommerceViews.swift` | Wallet | 9 | 0 |
| `WalletEarningsParity.swift` | Wallet | 2 | 0 |
| `WalletIncomeAnalysisView.swift` | Wallet | 3 | 0 |
| `WithdrawalApplyParitySection.swift` | Wallet | 1 | 0 |
| `AuthChannelView.swift` | Settings | 3 | 0 |
| `CommunityTrustPlayerViews.swift` | Settings | 4 | 0 |
| `LoginView.swift` | Settings | 7 | 0 |
| `NativeBlacklistView.swift` | Settings | 1 | 0 |
| `NativeMotionReminderViews.swift` | Settings | 14 | 0 |
| `NativeProgressPrivacyView.swift` | Settings | 1 | 0 |
| `NativeWebhookDeliveryLogView.swift` | Settings | 1 | 0 |
| `NativeWebhookManagementEntry.swift` | Settings | 4 | 0 |
| `NativeWebhookOneTimeCredentialView.swift` | Settings | 4 | 0 |
| `OpsSafetyViews.swift` | Settings | 2 | 0 |
| `SettingsAboutView.swift` | Settings | 1 | 0 |
| `SettingsLegalDocumentView.swift` | Settings | 4 | 0 |
| `SettingsPostGovernanceView.swift` | Settings | 5 | 0 |
| `SettingsPrivacyLocationView.swift` | Settings | 4 | 0 |
| `SettingsSupportSections.swift` | Settings | 2 | 0 |
| `TeamReportReasonSheet.swift` | Settings | 5 | 0 |
| `VerificationCodeView.swift` | Settings | 9 | 0 |
| `WeChatAppAuthSection.swift` | Settings | 4 | 0 |
| `WelcomeView.swift` | Settings | 9 | 0 |
| `ClubChannelMessagingView.swift` | Messages | 14 | 0 |
| `IMCardPreviewViews.swift` | Messages | 1 | 0 |
| `IMConversationReadAllView.swift` | Messages | 4 | 0 |
| `IMConversationRowActionsView.swift` | Messages | 6 | 0 |
| `IMConversationSafetyViews.swift` | Messages | 8 | 0 |
| `IMCoopInviteStripView.swift` | Messages | 1 | 0 |
| `IMDriftEntries.swift` | Messages | 2 | 0 |
| `IMExpandedViews.swift` | Messages | 6 | 0 |
| `IMFlowPresentation.swift` | Messages | 2 | 0 |
| `IMStaticLocationCardView.swift` | Messages | 2 | 0 |
| `IMVoiceViews.swift` | Messages | 10 | 0 |
| `MessageActionComposer.swift` | Messages | 2 | 0 |
| `MessagingComponents.swift` | Messages | 4 | 0 |
| `MessagingHistoryView.swift` | Messages | 7 | 0 |
| `MessagingHomeView.swift` | Messages | 2 | 0 |
| `NativeChannelAttachmentPreviewEntry.swift` | Messages | 2 | 0 |
| `NativeChannelChainView.swift` | Messages | 1 | 0 |
| `NativeChannelCheckinView.swift` | Messages | 2 | 0 |
| `NativeChannelFlowPresentation.swift` | Messages | 1 | 0 |
| `NativeChannelInlineMediaViews.swift` | Messages | 2 | 0 |
| `NativeChannelManagementPermissionsView.swift` | Messages | 1 | 0 |
| `NativeChannelManagementViews.swift` | Messages | 3 | 0 |
| `NativeChannelMessageBubbleView.swift` | Messages | 4 | 0 |
| `NativeChannelMessageContextView.swift` | Messages | 1 | 0 |
| `NativeChannelMessageHostDestination.swift` | Messages | 1 | 0 |
| `NativeChannelMessagePinsView.swift` | Messages | 1 | 0 |
| `NativeChannelMessageRevisionView.swift` | Messages | 1 | 0 |
| `NativeChannelMessageSearchView.swift` | Messages | 2 | 0 |
| `NativeChannelOnboardingView.swift` | Messages | 3 | 0 |
| `NativeChannelReportRecoveryEntry.swift` | Messages | 1 | 0 |
| `NativeChannelScreenPresentation.swift` | Messages | 2 | 0 |
| `NativeChannelTextComposer.swift` | Messages | 3 | 0 |
| `NativeClubNotificationDefaultView.swift` | Messages | 1 | 0 |
| `NativeFriendChannelInviteEntry.swift` | Messages | 3 | 0 |
| `NativeFriendChannelSourceEntry.swift` | Messages | 5 | 0 |
| `NativeFriendDirectoryView.swift` | Messages | 2 | 0 |
| `NativeFriendHomeView.swift` | Messages | 7 | 0 |
| `NativeFriendMetadataView.swift` | Messages | 1 | 0 |
| `NativeFriendPickerView.swift` | Messages | 2 | 0 |
| `NativeFriendTeamInviteEntry.swift` | Messages | 4 | 0 |
| `NativeR2/Social/CYPeopleComponents.swift` | Messages | 7 | 0 |
| `NativeR2/Social/MessagingCardAnswers.swift` | Messages | 9 | 0 |
| `SocialGuideTemplateSection.swift` | Messages | 2 | 0 |
| `SocialGuideViews.swift` | Messages | 4 | 0 |
| `SocialMessageMediaView.swift` | Messages | 2 | 0 |
| `SocialRoamMounts.swift` | Messages | 2 | 0 |
| `SquareBrowserView.swift` | Square | 3 | 0 |
| `SquareCloudComposerView.swift` | Square | 4 | 0 |
| `SquareCloudFeedViews.swift` | Square | 6 | 0 |
| `SquareComponents.swift` | Square | 5 | 0 |
| `SquareDeletionViews.swift` | Square | 1 | 0 |
| `SquareDetailView.swift` | Square | 20 | 0 |
| `SquarePostLocalMediaPresentation.swift` | Square | 1 | 0 |
| `SquareRelatedTopicView.swift` | Square | 1 | 0 |
| `SquareReportProgressView.swift` | Square | 2 | 0 |
| `SquareWorkspaceView.swift` | Square | 6 | 0 |
| `ClubAIDesignFeedbackViews.swift` | Club pages | 2 | 0 |
| `ClubActionOriginalRecoveryView.swift` | Club pages | 2 | 0 |
| `ClubActionPanel.swift` | Club pages | 12 | 0 |
| `ClubActivityReportView.swift` | Club pages | 2 | 0 |
| `ClubAndTeamCoopGovernanceSectionView.swift` | Club pages | 1 | 0 |
| `ClubCalendarSessionRows.swift` | Club pages | 1 | 0 |
| `ClubCheckinRailView.swift` | Club pages | 1 | 0 |
| `ClubCommunityFeedSourceEntry.swift` | Club pages | 1 | 0 |
| `ClubCommunityViews.swift` | Club pages | 7 | 0 |
| `ClubComponents.swift` | Club pages | 4 | 0 |
| `ClubDetailR8Mounts.swift` | Club pages | 1 | 0 |
| `ClubDirectoryView.swift` | Club pages | 7 | 0 |
| `ClubEditionsShareSection.swift` | Club pages | 2 | 0 |
| `ClubEnrollmentView.swift` | Club pages | 4 | 0 |
| `ClubEventCalendarView.swift` | Club pages | 5 | 0 |
| `ClubGovernanceCommandForm.swift` | Club pages | 1 | 0 |
| `ClubGovernanceFeedPostView.swift` | Club pages | 1 | 0 |
| `ClubGovernanceViews.swift` | Club pages | 23 | 0 |
| `ClubGroupCodePresentation.swift` | Club pages | 4 | 0 |
| `ClubHomeView.swift` | Club pages | 6 | 0 |
| `ClubHostApplicationMaterials.swift` | Club pages | 1 | 0 |
| `ClubKit/ClubCreateKit.swift` | Club pages | 3 | 0 |
| `ClubKit/ClubGroupCodeSessionStep.swift` | Club pages | 2 | 0 |
| `ClubKit/ClubWorkbenchKit.swift` | Club pages | 4 | 0 |
| `ClubManagedProjectsSection.swift` | Club pages | 5 | 0 |
| `ClubManagementView.swift` | Club pages | 15 | 0 |
| `ClubNotificationAudienceView.swift` | Club pages | 1 | 0 |
| `ClubOperationsContext.swift` | Club pages | 2 | 0 |
| `ClubOperationsViews.swift` | Club pages | 13 | 0 |
| `ClubOpsCustomerViews.swift` | Club pages | 8 | 0 |
| `ClubOpsEventInlineRoster.swift` | Club pages | 3 | 0 |
| `ClubOpsEventView.swift` | Club pages | 3 | 0 |
| `ClubOpsGovernanceSections.swift` | Club pages | 3 | 0 |
| `ClubOpsJoinNotifyViews.swift` | Club pages | 4 | 0 |
| `ClubOwnerRefundFixtureView.swift` | Club pages | 3 | 0 |
| `ClubPayoutReceiverView.swift` | Club pages | 4 | 0 |
| `ClubPostDiscussion.swift` | Club pages | 1 | 0 |
| `ClubPostImageGallery.swift` | Club pages | 3 | 0 |
| `ClubPostImagePicker.swift` | Club pages | 4 | 0 |
| `ClubPostPlayPreview.swift` | Club pages | 1 | 0 |
| `ClubPostReferenceView.swift` | Club pages | 1 | 0 |
| `ClubPublicActivityListView.swift` | Club pages | 7 | 0 |
| `ClubPublicRosterView.swift` | Club pages | 2 | 0 |
| `ClubReadScreen.swift` | Club pages | 3 | 0 |
| `ClubRoleAssignmentPicker.swift` | Club pages | 1 | 0 |
| `ClubRosterBucketContent.swift` | Club pages | 2 | 0 |
| `ClubSeriesLeadPicker.swift` | Club pages | 1 | 0 |
| `ClubSeriesOccurrenceBrowser.swift` | Club pages | 1 | 0 |
| `ClubSeriesScheduleEditor.swift` | Club pages | 1 | 0 |
| `ClubStatsOverviewView.swift` | Club pages | 1 | 0 |
| `ClubStoryFixtureHost.swift` | Club pages | 1 | 0 |
| `ClubStoryHostAnswer.swift` | Club pages | 1 | 0 |
| `ClubTabParityViews.swift` | Club pages | 1 | 0 |
| `ClubTerminalSessionView.swift` | Club pages | 1 | 0 |
| `ClubTopicDetailRows.swift` | Club pages | 4 | 0 |
| `ClubTopicDirectorMount.swift` | Club pages | 2 | 0 |
| `MPGap/Club/ClubGapManageExtensions.swift` | Club pages | 7 | 0 |
| `MPGap/Club/ClubGapRemainingViews.swift` | Club pages | 10 | 0 |
| `MPGap/Club/ClubGapRound4Views.swift` | Club pages | 10 | 0 |
| `MPGap/Club/ClubGapTopicDirectorViews.swift` | Club pages | 2 | 0 |

STATUS: PARTIAL, NOT COMPILED - 224 files across finish / settle / report, 我的 / passport, badges and stamps, wallet and membership, settings and sign-in, messages, square and club pages use only the DS button sizes and kinds; the G11 lint is at 0 in those files (872 hits removed, baseline lowered to 1,192); finish, settle and report roots are plain player black; toggles, destructive actions and QR quiet zones use DS tokens. Python gates match the base branch. Not done: moving 57 system confirms and alerts into DS sheets, rebuilding cards / rows / states on the DS components, and the page templates (§5). Unverified: Swift compile, tests and screenshots (no macOS here, no CI on this branch).
