# G11-profile: finish, 我的, square, messages, club and team pages on the design system

Branch `parity/g11-profile`, from `origin/parity/g11-ds` (`74c868fba`, has `feat(ds): G11 设计系统 API v1`). Brief: `docs/parity-g11/briefs/profile.md` on `parity/g1-briefs`. Spec: `docs/design-ref/DESIGN-SYSTEM.md` (§6 read, with `refs-1201/sheetA.jpg` and `edgeglow.jpg`), usage guide `docs/design-system.md`.

This lane changes the system only. No copy, flow, page or route changed. Nothing here was compiled (no macOS toolchain in this container and no workflow triggers on this branch).

`feat(ds): G11 设计系统 v2` was not on `origin/parity/g11-ds` when this was written (last fetch: head still `74c868fba`). The §6 rules that need the v2 components are listed in §5 as waiting.

## 1. Screens

Lint count = hits of `tools/check_design_lint.py` (system button style, custom button style, light background) in the area's files, on `parity/g11-ds` and now.

| Screen area | Files | Lint before | Lint after |
|---|---|---|---|
| Finish / settle / report / ranking / rating / share | 22 | 84 | 0 |
| Passport / 我的 / profile | 56 | 194 | 0 |
| Badges / stamps / object cards / growth | 9 | 22 | 0 |
| Wallet / membership / coupons / invoices | 37 | 138 | 0 |
| Settings / sign-in / safety | 19 | 84 | 0 |
| Messages / friends / channels | 46 | 153 | 0 |
| Square | 10 | 49 | 0 |
| Club and team pages | 67 | 260 | 0 |
| **Total** | 266 | 984 | 0 |

| Screen area | Before | After |
|---|---|---|
| Finish / settle / report / ranking / rating / share | System buttons with `.controlSize`; rating tags and the ranking "more" pill selected by tint; pages took the route look when opened from theme play; system confirms | DS buttons; selected = primary pill; `JourneyReportHost`, `JourneySettleHost`, `CityOrientationFinishSummaryView`, `RoamFinishReportView` carry `.cyPlainPlayer()`; settlement and roam finish fire the screen edge glow once (§6.10, city orientation already did); confirms are dialog sheets |
| Passport / 我的 / profile | System buttons; member card `⋯` was a bordered circle; order card buttons sized by a container `.controlSize(.large)`; system confirms and alerts | DS buttons; `⋯` is `CYGlassIconLabel`; order card cancel is the destructive kind; dialog sheets |
| Badges / stamps / object cards / growth | System buttons; time-capsule presets selected by tint; system confirms | DS buttons; presets are primary / secondary pills; dialog sheets |
| Wallet / membership / coupons / invoices / bundles / workshop | System buttons; QR codes on a raw white background; system confirms | DS buttons; QR codes use `cyQRQuietZone()`; dialog sheets |
| Settings / sign-in / safety | System buttons; toggles took the white accent as their on-colour | DS buttons; toggles tinted `CYDS.Tone.success`; dialog sheets |
| Messages / friends / channels | System buttons; inline row actions borderless; friend accept / reject by tint; report, recall, block as system dialogs | DS buttons; row and icon actions `.plain`; reject = destructive, accept = primary; dialog sheets |
| Square | System buttons; action bars borderless with `.tint(.primary)`; delete and block as system dialogs / alerts | DS buttons; action bars `.plain`; comment delete is the destructive pill; dialog sheets |
| Club and team pages | System buttons; follow / chip capsules via `.buttonBorderShape(.capsule)`; inline governance actions borderless; join / leave, discard, ban, remove as system dialogs / alerts | DS buttons; inline governance actions `.plain`, destructive ones red; dialog sheets |

## 2. What changed, by rule

| Change | Count | Rule used |
|---|---|---|
| System button style to DS button | 592 | `.borderedProminent` = primary, `.bordered` = secondary, `.borderless` with a text label = text. `.controlSize(.large)` = L, none / `.regular` = M, `.small` / `.mini` = S. `fullWidth: false`, so each button keeps the width its label already asked for |
| `.borderless` on a custom label, icon or a container of row controls to `.plain` | 108 | The label keeps its own font, colour and frame; each control keeps its own hit region |
| Destructive buttons | 21 DS destructive, 9 `.plain` + `CYDS.Tone.danger` | A custom style does not take the system red from `role: .destructive`, so the red is set explicitly |
| Selection shown by `.tint` on a system button | 5 | Selected = primary, unselected = secondary (rating tags, ranking "more", capsule presets, story chapters); friend reject = destructive, accept = primary |
| `.controlSize` / `.buttonBorderShape` removed | all in scope | The DS size and pill shape replace them |
| `ContentUnavailableView` actions wrapped in `CYStateActions` | 44 | `check_design_consistency.py` wants the kit size inside state actions and the design lint forbids `.controlSize` in screens |
| `.confirmationDialog` / `.alert` to `cyDialogSheet` | 62 of 63 | New `App/DesignSystem/CYDSDialogSheet.swift`: same arguments as the system modifiers, presented as a `CYSheet` with the title and message in the body and the buttons pinned at the bottom in the written order. Kind from the button role: destructive red, cancel secondary, other primary. A tap runs the action and closes the sheet. Container id `cy.dialogSheet`, label = the title |
| Toggles tinted `CYDS.Tone.success` | 38 | `docs/design-system.md` §6 |
| `.cyPlainPlayer()` on finish / settle / report roots | 4 | `docs/design-system.md` §1 |
| Screen edge glow on the finish / settlement moment | 2 added (3 screens in all) | `DESIGN-SYSTEM.md` §6.10, existing `motionR2EdgeGlowOnAppear()` |
| QR white quiet zone moved into the DS | 5 call sites | `cyQRQuietZone()` and `cyQRQuietZone(cornerRadius:)` in `CYQRCodeImageCache.swift` |
| Contract tests and checks that pinned the system styles or dialogs | 12 files | Now assert the DS style / `cyDialogSheet`. `test_global_chrome_domain_contract.py` accepts either button style, because `OrderLifecycleView` belongs to another lane. `test_acceptance_r2_club_chat.py` carried the older rule "system confirmation dialog, not a custom sheet" (Design P1 G-032); §6.4 replaces it |
| UI tests that looked for the system dialog | 4 files | `ClubActionFlowTests`, `ModuleFlowTests`, `RoamPassportPrivateToolsFlowTests`, `OpsSafetyFixtureFlowTests` now query `app.otherElements["cy.dialogSheet"]` |

`tools/design_lint_baseline.json` was lowered with `--update`: 551 files / 2,064 hits on `parity/g11-ds`, 285 files / 1,080 hits now. No file was added to it. The project was regenerated for the one new source file.

## 3. Scope taken

The brief lists screens, not files. Files were chosen by name, in three batches:

1. `Account*`, `Passport*`, `Profile*`, `Member*`, `Settings*`, `Growth*`, `Object*`, `Journey*`, `Square*`, `Club*`, `Messag*`, `IM*`, `NativeChannel*`, `NativeFriend*`, `Social*`, `Wallet*`, `Invoice*`, `Coupon*`, `OrientScore*`, stamp and passport files under Roam, and the report / safety sheets.
2. `PlayerJourney*`, `PlayerGap*`, `Pass{Market,Membership}Views`, `RoamHistoryViews`, `MyProjectTabViews`, sign-in (`Login`, `Welcome`, `AuthChannel`, `VerificationCode`, `WeChatAppAuth`).
3. Files no lane's scope names: `Bundle*`, `Workshop*`, `Team*`, `NearbyTeam*`, `Creator*`, `ParticipantFormView`, `RewardCouponSelector`, `ChannelRedeemSheet`, `ModInstallationView`, `VideoBountyView` and five small shared mounts.

Left to other lanes: merchant files (editor), `Activity*`, `Topic*`, `Search*`, `Home*`, `Ticket*`, `Order*`, `Registration*`, `Official*` (home), `Play*`, `Chapter*`, story files (play), game kits (kits), `Roam*`, `City*`, free-explore and map-home files (modes), `Project*`, `Template*`, `Publishing*` (editor). `Cooperation*` was not taken.

## 4. Checks run here

GATES_PLACEHOLDER

## 5. Not done

| Item | Why |
|---|---|
| Swift compile, unit tests, UI tests, screenshots | No macOS here and no workflow runs on this branch. Bracket balance is unchanged in all edited files. `CYDSDialogSheet.swift` is new generic SwiftUI code that no compiler has seen; a `parity-shots` or `ios-ci` run on this branch is needed before integration |
| §6.1 one button size (52), blue text links, grey top-right text pills | Waiting for DS v2. M and S sizes are still passed at 380 call sites; when v2 lands they need one sweep to L / link / pill |
| §6.2 native glass, §6.3 floating page primary, §6.4 floating inset sheets with no ✕, §6.5 chips with icons | Waiting for DS v2. `cyDialogSheet` is built on `CYSheet`, so it takes the floating surface when `CYSheet` does; today it still shows the v1 sheet with the ✕ |
| Action lists as one floating list | The former confirmation dialogs with several choices (report reasons, session tools, member choice) show as stacked 52 pt buttons, not as a `CYOptionSheet` list |
| System dialog behaviours not carried over | The system added a Cancel row when a dialog had none; the sheet closes by swipe or ✕ instead. A dialog with `presenting:` data empties its buttons if the data is cleared while it closes |
| UI tests that tap dialog buttons | Only the 4 files that queried `app.sheets` for these screens were updated. A test that relied on the system dialog in another way (an auto Cancel row, a popover on iPad) can still fail |
| One always-on alert | `MemberAreaPopupSurfaces.swift:993` binds `isPresented` to a constant `true`; left as a system alert |
| Dialogs in in-scope files that had no lint hit | `SquareReportView`, `SocialActionViews`, `MessageActionComposer` and similar were not in the file lists, so their system dialogs remain |
| Cards, rows, section headers, empty / loading / error states rebuilt on `CYCard` / `CYRow` / `CYSectionHeader` / `CYEmptyState` / `CYSkeleton` | Not touched. Screens that already call the shared components draw through the DS since ds-core; hand-built `List` rows and `ContentUnavailableView` states were left |
| Page templates (`cyPageL1` / `cyPageL2` / `cyPageL3`) | Not applied; existing `cyRootHeader` / `cyPushedChrome` chrome kept |
| Destructive buttons styled only by an ancestor in another view | Checked inside each file, plus `TeamMemberRow`. A destructive inline button in another child type under a `.plain` container would now be white, not red. Menus are not affected |
| `Menu` with a DS button style | `OrientScoreReviewSection`. Needs a visual check that the menu label takes the style |
| IM invite reminder switch | Was `.controlSize(.mini)`; the lint counts that as a button size, so the switch is now regular size |
| Mini-program comparison | No content, copy or flow changed, so the `chengyin` source was not consulted |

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
| `CloseW5dPageState.swift` | Passport | 1 | 0 |
| `ClubKit/ClubMemberActionKit.swift` | Passport | 1 | 0 |
| `ClubMemberWelcomeSheet.swift` | Passport | 4 | 0 |
| `ClubMembersView.swift` | Passport | 2 | 0 |
| `ClubPostAuthorProfile.swift` | Passport | 2 | 0 |
| `CommunityMemberReportSheet.swift` | Passport | 7 | 0 |
| `ContextualPickers.swift` | Passport | 2 | 0 |
| `CreatorContentViews.swift` | Passport | 4 | 0 |
| `CreatorStudioMount.swift` | Passport | 2 | 0 |
| `MPGap/Member/FreeExploreBundleGapSections.swift` | Passport | 2 | 0 |
| `MPGap/Member/MemberRound4Views.swift` | Passport | 8 | 0 |
| `MPReviewedPageScreen.swift` | Passport | 3 | 0 |
| `MemberAreaPopupSurfaces.swift` | Passport | 6 | 0 |
| `MemberAttributesSection.swift` | Passport | 2 | 0 |
| `MemberHomeHeader.swift` | Passport | 12 | 0 |
| `MemberRecordsSection.swift` | Passport | 2 | 0 |
| `MemberReportProgressDetailView.swift` | Passport | 4 | 0 |
| `MemberScoreAppealListView.swift` | Passport | 3 | 0 |
| `MemberTemplateDetailView.swift` | Passport | 2 | 0 |
| `MyProjectTabViews.swift` | Passport | 2 | 0 |
| `OrphanScreenMounts.swift` | Passport | 1 | 0 |
| `ParticipantFormView.swift` | Passport | 3 | 0 |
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
| `RequestReferenceRow.swift` | Passport | 1 | 0 |
| `RoamHistoryViews.swift` | Passport | 3 | 0 |
| `RoamPassportHistoryView.swift` | Passport | 1 | 0 |
| `RoamPassportPrivateToolsViews.swift` | Passport | 5 | 0 |
| `RoamPassportToolsViews.swift` | Passport | 2 | 0 |
| `SessionOfflineRetrySupport.swift` | Passport | 1 | 0 |
| `SocialAccountComponents.swift` | Passport | 2 | 0 |
| `SocialPublicProfileView.swift` | Passport | 3 | 0 |
| `UsageConsentGateView.swift` | Passport | 4 | 0 |
| `VideoBountyView.swift` | Passport | 3 | 0 |
| `WorkshopCreatorConsentView.swift` | Passport | 2 | 0 |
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
| `BundleAppealView.swift` | Wallet | 2 | 0 |
| `BundleCommerceMount.swift` | Wallet | 1 | 0 |
| `BundleDetailView.swift` | Wallet | 3 | 0 |
| `BundleExitSwapView.swift` | Wallet | 1 | 0 |
| `BundleOrderSummarySheet.swift` | Wallet | 2 | 0 |
| `BundlePayResultView.swift` | Wallet | 4 | 0 |
| `BundleRedeemResultView.swift` | Wallet | 1 | 0 |
| `BundleRefundApplyView.swift` | Wallet | 2 | 0 |
| `BundleReviewComposeView.swift` | Wallet | 1 | 0 |
| `BundleReviewListView.swift` | Wallet | 1 | 0 |
| `BundleShelfView.swift` | Wallet | 1 | 0 |
| `BundleTransferSendView.swift` | Wallet | 6 | 0 |
| `BundleVoucherView.swift` | Wallet | 1 | 0 |
| `ChannelRedeemSheet.swift` | Wallet | 2 | 0 |
| `CouponCodeView.swift` | Wallet | 5 | 0 |
| `CouponManagementFixtureSupport.swift` | Wallet | 1 | 0 |
| `CouponManagementView.swift` | Wallet | 7 | 0 |
| `InvoiceLaunchApplyView.swift` | Wallet | 3 | 0 |
| `InvoiceLaunchHistoryView.swift` | Wallet | 2 | 0 |
| `InvoiceLaunchPresentation.swift` | Wallet | 5 | 0 |
| `InvoiceLaunchTitlesView.swift` | Wallet | 3 | 0 |
| `ModInstallationView.swift` | Wallet | 1 | 0 |
| `PassMarketViews.swift` | Wallet | 37 | 0 |
| `RewardCouponSelector.swift` | Wallet | 1 | 0 |
| `WalletCommerceViews.swift` | Wallet | 9 | 0 |
| `WalletEarningsParity.swift` | Wallet | 2 | 0 |
| `WalletIncomeAnalysisView.swift` | Wallet | 3 | 0 |
| `WithdrawalApplyParitySection.swift` | Wallet | 1 | 0 |
| `WorkshopCommerceView.swift` | Wallet | 2 | 0 |
| `WorkshopLicenseLibraryView.swift` | Wallet | 1 | 0 |
| `WorkshopModUpgradeSheetView.swift` | Wallet | 2 | 0 |
| `WorkshopOwnedLibraryView.swift` | Wallet | 2 | 0 |
| `WorkshopOwnedPackageView.swift` | Wallet | 2 | 0 |
| `WorkshopPaidInstallView.swift` | Wallet | 1 | 0 |
| `WorkshopPaidProfessionalView.swift` | Wallet | 14 | 0 |
| `WorkshopPurchasedLibraryView.swift` | Wallet | 4 | 0 |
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
| `ClubAIDesignFeedbackViews.swift` | Club and team pages | 2 | 0 |
| `ClubActionOriginalRecoveryView.swift` | Club and team pages | 2 | 0 |
| `ClubActionPanel.swift` | Club and team pages | 12 | 0 |
| `ClubActivityReportView.swift` | Club and team pages | 2 | 0 |
| `ClubAndTeamCoopGovernanceSectionView.swift` | Club and team pages | 1 | 0 |
| `ClubCalendarSessionRows.swift` | Club and team pages | 1 | 0 |
| `ClubCheckinRailView.swift` | Club and team pages | 1 | 0 |
| `ClubCommunityFeedSourceEntry.swift` | Club and team pages | 1 | 0 |
| `ClubCommunityViews.swift` | Club and team pages | 7 | 0 |
| `ClubComponents.swift` | Club and team pages | 4 | 0 |
| `ClubDetailR8Mounts.swift` | Club and team pages | 1 | 0 |
| `ClubDirectoryView.swift` | Club and team pages | 7 | 0 |
| `ClubEditionsShareSection.swift` | Club and team pages | 2 | 0 |
| `ClubEnrollmentView.swift` | Club and team pages | 4 | 0 |
| `ClubEventCalendarView.swift` | Club and team pages | 5 | 0 |
| `ClubGovernanceCommandForm.swift` | Club and team pages | 1 | 0 |
| `ClubGovernanceFeedPostView.swift` | Club and team pages | 1 | 0 |
| `ClubGovernanceViews.swift` | Club and team pages | 23 | 0 |
| `ClubGroupCodePresentation.swift` | Club and team pages | 4 | 0 |
| `ClubHomeView.swift` | Club and team pages | 6 | 0 |
| `ClubHostApplicationMaterials.swift` | Club and team pages | 1 | 0 |
| `ClubKit/ClubCreateKit.swift` | Club and team pages | 3 | 0 |
| `ClubKit/ClubGroupCodeSessionStep.swift` | Club and team pages | 2 | 0 |
| `ClubKit/ClubWorkbenchKit.swift` | Club and team pages | 4 | 0 |
| `ClubManagedProjectsSection.swift` | Club and team pages | 5 | 0 |
| `ClubManagementView.swift` | Club and team pages | 15 | 0 |
| `ClubNotificationAudienceView.swift` | Club and team pages | 1 | 0 |
| `ClubOperationsContext.swift` | Club and team pages | 2 | 0 |
| `ClubOperationsViews.swift` | Club and team pages | 13 | 0 |
| `ClubOpsCustomerViews.swift` | Club and team pages | 8 | 0 |
| `ClubOpsEventInlineRoster.swift` | Club and team pages | 3 | 0 |
| `ClubOpsEventView.swift` | Club and team pages | 3 | 0 |
| `ClubOpsGovernanceSections.swift` | Club and team pages | 3 | 0 |
| `ClubOpsJoinNotifyViews.swift` | Club and team pages | 4 | 0 |
| `ClubOwnerRefundFixtureView.swift` | Club and team pages | 3 | 0 |
| `ClubPayoutReceiverView.swift` | Club and team pages | 4 | 0 |
| `ClubPostDiscussion.swift` | Club and team pages | 1 | 0 |
| `ClubPostImageGallery.swift` | Club and team pages | 3 | 0 |
| `ClubPostImagePicker.swift` | Club and team pages | 4 | 0 |
| `ClubPostPlayPreview.swift` | Club and team pages | 1 | 0 |
| `ClubPostReferenceView.swift` | Club and team pages | 1 | 0 |
| `ClubPublicActivityListView.swift` | Club and team pages | 7 | 0 |
| `ClubPublicRosterView.swift` | Club and team pages | 2 | 0 |
| `ClubReadScreen.swift` | Club and team pages | 3 | 0 |
| `ClubRoleAssignmentPicker.swift` | Club and team pages | 1 | 0 |
| `ClubRosterBucketContent.swift` | Club and team pages | 2 | 0 |
| `ClubSeriesLeadPicker.swift` | Club and team pages | 1 | 0 |
| `ClubSeriesOccurrenceBrowser.swift` | Club and team pages | 1 | 0 |
| `ClubSeriesScheduleEditor.swift` | Club and team pages | 1 | 0 |
| `ClubStatsOverviewView.swift` | Club and team pages | 1 | 0 |
| `ClubStoryFixtureHost.swift` | Club and team pages | 1 | 0 |
| `ClubStoryHostAnswer.swift` | Club and team pages | 1 | 0 |
| `ClubTabParityViews.swift` | Club and team pages | 1 | 0 |
| `ClubTerminalSessionView.swift` | Club and team pages | 1 | 0 |
| `ClubTopicDetailRows.swift` | Club and team pages | 4 | 0 |
| `ClubTopicDirectorMount.swift` | Club and team pages | 2 | 0 |
| `MPGap/Club/ClubGapManageExtensions.swift` | Club and team pages | 7 | 0 |
| `MPGap/Club/ClubGapRemainingViews.swift` | Club and team pages | 10 | 0 |
| `MPGap/Club/ClubGapRound4Views.swift` | Club and team pages | 10 | 0 |
| `MPGap/Club/ClubGapTopicDirectorViews.swift` | Club and team pages | 2 | 0 |
| `NearbyTeamCommandRecoveryPanel.swift` | Club and team pages | 2 | 0 |
| `NearbyTeamMapViews.swift` | Club and team pages | 4 | 0 |
| `TeamFixtureSupport.swift` | Club and team pages | 1 | 0 |
| `TeamHomeView.swift` | Club and team pages | 13 | 0 |
| `TeamPageParityViews.swift` | Club and team pages | 3 | 0 |
| `TeamPoolHintSection.swift` | Club and team pages | 4 | 0 |
| `TeamReformFlowViews.swift` | Club and team pages | 4 | 0 |

STATUS_PLACEHOLDER
