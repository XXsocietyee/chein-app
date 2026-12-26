# Known contract failures, sorted (audit 12-26)

Base: `origin/ui/u3-base7-1226` at 8b2835a2a. Suite run the way `tools/ci/contract_ratchet.py` runs it (unittest discover of `Tests/ContractChecks`, cwd = repo root): ran 7718, failures 241, errors 62, skipped 56: **303 failing**, equal to the ratchet (303).
Read-only audit: no Swift file and no test was changed.

Status: **in progress**, 214 of 303 classified.

## 1. Real faults

| # | grade | what is lost | file:line today | failing test | lead | smallest repair | reached in Release 1.0 |
|---|---|---|---|---|---|---|---|
| 75 | P1 | Orphaned Live Activities never ended, plan activity/City island never start; system age check (CheinAgeGateLive.swift:74), personal location share host, data-safety server read and game session wait forever. | `App/ColdStartAfterFirstFrame.swift:36; App/QuestifyApp.swift:47` | `test_k50_r05_cold_start.test_deferred_symbols_are_off_app_init` | ui-1 | Add .modifier(ColdStartDeferredLaunch()) to the WindowGroup root in QuestifyApp.body. | yes: every Release launch (removed from app root in 2e431d2a3) |
| 193 | P3 | Author cannot remove a story block (paragraph, dialogue, image, branch, divider) once added in the old App theme editor. | `App/ProjectEditDetailForms.swift:681` | `test_project_edit_rich_story.test_existing_ui_hosts_new_forms_and_review` | ui-2 | Add a delete row action per story block that removes the block (and its node for .node via cityRemoval.interceptStory) like the old onDelete. | partly: App ProjectEditView only via chein://mp/pages/publish/fabu deep link; signed-in project-edit opens native L18 TopicEditorScreen |

## 2. Defined but never applied (whole-repo sweep, with or without a failing test)

Pending.

## 3. Outdated (does the same or better now at)

| # | test | why | now at |
|---|---|---|---|
| 1 | `nearby_team_source.test_identity_bridge` | Roam nearby query radius was moved on purpose from 1000 to defaultRadius 20000 (commit 85b25a733, open nearby at 20 km); 1000 stays in radii list. | `Core/NearbyTeamIntegration.swift:31` |
| 2 | `profile_read_failure_raw.test_complete_original_xctest_bytes_remain_before_append` | Freeze-hash of XCTest file prefix; the test file has been edited since. Pins bytes, not behaviour. | `Tests/CoreTests/ProfileEditTests.swift:1` |
| 3 | `profile_read_failure_raw.test_literal_app_presentation_and_reload_draft_retention_remain` | Remote message still shown, reformatted to a multi-line block with styling; draft reload line still present at :495. | `App/ProfileEditView.swift:1056` |
| 4 | `test_acceptance_r2_club_chat.test_single_confirmation_sheet_on_membership_button` | Leave confirmation still one cyDialogSheet presenter; apply form became a cySheet (839e2c8da) and the leave hint became a toast on purpose (6e10ef0fe). | `App/ClubActionPanel.swift:170` |
| 5 | `test_acceptance_r2_club_chat.test_history_pins_composer_with_bottom_safe_area_inset` | Composer is still pinned in .safeAreaInset(edge:.bottom, spacing: 0) (spacing arg added); composer is now CYTelegramMessageComposer; scrollDismissesKeyboard kept at :586. | `App/MessagingHistoryView.swift:305` |
| 6 | `test_accessibility_hardening_wave.test_search_entry_is_the_system_search_field` | Old App home search block removed on purpose (PR #179 be3b3ed6c); home-feed/search are native CheinUI pages when live (nativeWhenLive). | `CheinUI/Sources/L02Discover/Search.swift:1` |
| 7 | `test_accessibility_hardening_wave.test_jump_pill_uses_tokens` | Jump pill now uses the design-system .buttonStyle(.cy(.primary)) with minHeight 44; no raw accent/white literals. | `App/ClubChannelMessagingView.swift:762` |
| 8 | `test_accessibility_hardening_wave.test_reduce_motion_gates_animations` | All 4 withAnimation calls are reduce-motion gated, 3 via CYMotion.token(.snappy, reduceMotion:) helper rather than the literal ternary. | `App/ClubChannelMessagingView.swift:614` |
| 9 | `test_accessibility_hardening_wave.test_sheets_have_detent_and_indicator_and_labelled_close` | Registration sheet follows v3 sec.7 layered native sheets (grabber/detents); dismiss is a Done button, not action.close. | `App/RegistrationSheetView.swift:243` |
| 10 | `test_accessibility_hardening_wave.test_no_fixed_system_size_fonts` | No .system(size:) in either file; growth values moved to MP metric rows (GrowthCenterMetricRow mp:true), so data2XL token no longer used. Growth is native when live. | `App/GrowthCenterView.swift:349` |
| 12 | `test_activity_design_structure.test_detail_sections_prioritize_real_summary_then_description_map_tickets` | Old App activity detail was rebuilt on purpose (cd5a5c63a full-bleed hero, ca5d68c11 MP card structure); the native activity-detail page is L11Checkout. | `CheinUI/Sources/L11Checkout/Catalog.swift:246` |
| 13 | `test_activity_design_structure.test_primary_action_preserves_allowed_detail_and_registration_gate` | Footer layout changed (no bottom safeAreaInset), but the sign-up footer is still gated: showsFooter guards registrationEnabled (default false at :120). | `App/ActivityDetailView.swift:884` |
| 14 | `test_activity_design_structure.test_semantic_type_wraps_and_shared_motion_respects_reduce_motion` | List cards were restyled to the design-system .cy / .plain button styles on purpose (3d8c4652b); QuestifyCardButtonStyle is retired. activity-list is native when live. | `App/ActivityBrowserView.swift:149` |
| 15 | `test_activity_publishing_wizard.test_untouched_publishing_slices_and_activity_handoff` | Freeze-hash of a source slice of QuickPublishingView; the slice has been edited since (style passes). Pins bytes, not behaviour. | `App/PublishingModesViews.swift:1` |
| 16 | `test_activity_registration_parity_w2_06.test_meta_rows_follow_cancellation_and_precede_about` | Detail body was restructured (grouped cards; hero/meta tokens renamed); cancelled notice, about, people, plays, tickets order still present in detailContent. | `App/ActivityDetailView.swift:483` |
| 17 | `test_activity_reviews.test_reviews_are_read_from_allowed_detail_and_mounted_after_tickets` | Reviews still mounted right after the tickets card; ticket header is now CYGroupedSectionCard("activity.tickets") instead of E1IconHeader. | `App/ActivityDetailView.swift:533` |
| 18 | `test_auth_entry_parity.test_sign_in_channels_require_current_agreement` | Consent gate kept for phone (:109) and Apple (AuthChannelAppleButton.swift:54); Apple config guard at :145. WeChat sign-in was dropped from this sheet on purpose (PR #198, 77fef10e1). | `App/LoginView.swift:109` |
| 19 | `test_branch_history_fixture_lifetime.test_hosted_reconstruction_removal_reentry_and_reads_are_authored` | XCTest assertion was rewritten on purpose (816151204) to count history reads only, tolerating the MP team-progress probe; test still pins the old literal. | `Tests/AppUnitTests/PlayBranchHistoryFixtureHandshakeTests.swift:230` |
| 23 | `test_chapter_audio_current_selection.test_source_content_and_original_disabled_host_are_preserved` | Chapter text is still rendered from source, now via NR2NarrationText / legacyStoryText with line entrance; host makeModel lines intact. | `App/ChapterStoryView.swift:1112` |
| 24 | `test_club_application_message.test_bounds_apply_at_all_boundaries` | Bound is still enforced at all three boundaries via ClubApplicationMessage.isValid; limit changed on purpose to 60 trimmed characters (MP) instead of UTF-16 count. | `Core/ClubActionContracts.swift:18` |
| 25 | `test_club_channel_roster_moderation_confirm.test_ban_needs_a_typed_reason` | Ban warning copy moved to the catalog key club.channel.ban.message (cde5fc10b, bilingual), same text; typed-reason gate kept. | `App/ClubChannelMessagingView.swift:1640` |
| 26 | `test_club_customer_clear_filters.test_empty_action_is_scoped_to_a_successful_matching_customer_query` | Show-all action is still gated on a successful empty filtered customer read; only its button size arg changed (.cy(.text, fullWidth:false)). | `App/ClubGovernanceViews.swift:2426` |
| 27 | `test_club_customer_clear_filters.test_normal_customer_inputs_keep_all_four_filters_and_explicit_search` | Segmented Picker replaced on purpose by MP pill chips on the same binding (vf 12-11); four filters at ClubOpsCustomerViews.swift:171; keyword search modifier at :850. | `App/ClubGovernanceViews.swift:801` |
| 28 | `test_club_customer_permissions.test_existing_production_fixture_changes_only_allow_evidence` | Byte-restore check of an XCTest fixture file (ClubGovernanceProductionTests.swift); the fixture payload line was edited since. Pins test bytes, not app behaviour. | `Tests/CoreTests/ClubGovernanceProductionTests.swift:1` |
| 29 | `test_club_detail_page_ready.test_model_keeps_states_unknown_dash_and_debug_fixture` | /api/club/channels was re-marked .missing on purpose (a1fc77109: no backend controller; production admission denies it). Safer than liveInProduction; other checks pass. | `Core/ChinaReviewedRouteCapability.swift:1201` |
| 30 | `test_club_detail_tabs.test_detail_view_gates_every_tab_section` | Old club detail tab bar was rebuilt (scrollTabBar + tabs.landingTab, vf-clubs PR #299); sections are still gated per tab (manage :1156/:1161, overview :1171). | `App/ClubDetailView.swift:344` |
| 32 | `test_club_host_application_materials.test_only_host_pending_materials_gate_review_and_prepare` | Host-apply submit (now one-tap 成为俱乐部主理人, CLB-apply-03) is still disabled without hostMaterialsReady and canReview; prepare() keeps the full ready gate at :1126. | `App/ClubGovernanceCommandForm.swift:608` |
| 33 | `test_club_leaderboard_member_navigation.test_prior_customer_product_spans_are_exact_published_bytes` | Freeze-hash of a source span of ClubGovernanceViews (customer section); edited since by deliberate restyles (chips at :801). Pins bytes, not behaviour. | `App/ClubGovernanceViews.swift:798` |
| 34 | `test_club_notification_audience.test_counts_are_strict_optional_display_values` | Counts stay strict optionals (never ?? 0); a missing count now shows nothing instead of an em dash, per MP row layout (count, then 已选/选择). | `App/ClubNotificationAudienceView.swift:230` |
| 35 | `test_club_notification_audience.test_normal_form_uses_existing_local_binding_and_review_pipeline` | Notify 预览受众 button keeps !notificationAudienceReady in its disabled gate; the identifier just moved to its own line. prepare() re-checks it at :1126. | `App/ClubGovernanceCommandForm.swift:641` |
| 36 | `test_club_ops_join_notify.test_notify_denial_has_no_retry` | Forbidden audience read still shows a no-permission state with no retry (MP wxml no-permission), now a ContentUnavailableView; retry only for non-forbidden failures (:165). | `App/ClubNotificationAudienceView.swift:187` |
| 37 | `test_club_ops_join_reason_notify.test_notify_wiring_keeps_existing_gates` | Count is only projected for enabled options (:82) and shown when present (:230); the audienceCount(option) helper was inlined in the MP row restyle. | `App/ClubNotificationAudienceView.swift:82` |
| 38 | `test_club_review_refresh.test_role_revision_is_threaded_from_session` | viewerRevision is still threaded into ClubManagementView; only spacing changed ('viewerRevision: management.viewerRevision'). Session revision checks remain. | `App/ClubDetailView.swift:493` |
| 39 | `test_club_story_navigation.test_fragment_is_bilingual_and_covers_all_display_keys` | Key club.story.answer.failed.detail is present and translated (en+zh) in the main Localizable.xcstrings; only missing from the per-feature fragment file. | `Resources/Localizable.xcstrings:1` |
| 40 | `test_club_story_runtime_boundary.test_gameplay_card_identifier_is_a_leaf_and_does_not_replace_title_identifier` | Title is still its own leaf Text with club.gov.fact.title and the meta line keeps club.story.play id; title now follows MP rule (blank stays blank) instead of untitledPlay fallback. | `App/ClubStoryViews.swift:252` |
| 41 | `test_community_media_integration.test_club_public_entry_is_outside_governance` | Only the '// V2 governance' marker comment is gone; postsFeed (:131) still precedes the governance rows (:168+), and ClubHomeView still uses the public feed. | `App/ClubDetailView.swift:131` |
| 43 | `test_cooperation_structure.test_native_accessibility_controls_and_no_custom_motion_or_fake_actions` | Only motion hit is two .animation calls through CYMotion.token(.smooth, reduceMotion:), the shared reduce-motion-aware design token added in a later motion pass. | `App/CooperationBrowserView.swift:114` |
| 46 | `test_creator_content_contracts.test_authoring_inventory` | Counts XCTest methods exactly (27); the suite now has 28, i.e. one test was added. Inventory pin, no app behaviour. | `Tests/CoreTests/CreatorContentTests.swift:1` |
| 47 | `test_design_system_component_contracts.test_app_outside_design_system_has_no_unratcheted_raw_color_hex_or_corner_radius` | Style-lint ratchet: raw Color()/purple hex came in with deliberate MP visual-fidelity passes (generated CYMPTokens from the mini-program, MP chrome). Not a functional fault. | `App/DesignSystem/CYMPTokens.generated.swift:1` |
| 48 | `test_e2e_20261113_r12_r13.test_post_review_unavailable_note_follows_the_write_grant` | Offline note (permitsInjectedWrites != true) still precedes Confirm; Confirm is now CYSubmitButton("club.community.confirm", ...) instead of Button { Text(...) }. | `App/ClubCommunityViews.swift:1` |
| 49 | `test_entity_card_reference.test_club_and_topic_use_shared_entity_component` | Old App home cards were replaced on purpose by a unified tall progressive-blur card (69ed82a7c); home-feed is a native CheinUI page when live (nativeWhenLive). | `CheinUI/Sources/L02Discover/HomeFeed.swift:1` |
| 50 | `test_entity_card_reference.test_full_bleed_gradient_has_no_outline_or_reference_asset` | White text became the token CYDS.Tone.onMedia in the light-mode tokenise pass (3a765ccd8); same on-artwork contrast. | `App/QuestifyImageEntityCard.swift:69` |
| 51 | `test_g2_pages_player.test_member_order_invoice_points_routes` | Zero-point rows are still hidden, now via the signed delta (guard let delta = pointsDelta(row), delta != 0), rewritten in PR #96 (64dc60f08). points-history is native when live. | `App/WalletCommerceViews.swift:720` |
| 62 | `test_growth_normal_entry.test_existing_score_semantics_are_preserved_and_hold_is_separate` | Hold view still shown for notConfigured, line reworded into scoreCardDetails; signed-in growth is native CheinUI (growth in nativeWhenLive). | `App/GrowthCenterView.swift:225-233` |
| 63 | `test_growth_source_contract.test_route_allowlist_matches_audited_flutter_reads` | Anonymous leaderboard has no backend controller; deliberately marked .missing (a1fc77109); production uses legacy api/growth/leaderboard. | `Core/ChinaReviewedRouteCapability.swift:1411; Core/RePoint04GrowthLeaderboard.swift:9` |
| 64 | `test_home_city_location_consent.test_row_17_wires_the_existing_card_without_a_second_search_or_a_new_order` | Search field removed on purpose from old home (PR #179 be3b3ed6c); consent card still wired; signed-in home is native (home-feed in nativeWhenLive). | `App/SessionHomeFeedView.swift:76` |
| 65 | `test_i03_notification_blacklist_closeout.testSettingsIncludesIndependentOSAndExistingServiceEntries` | Both entries still in Settings under notification.global.title, only wrapped in ProfileSettingsMPCellList (indent changed); native notify-settings also has them. | `App/SettingsView.swift:517-523; App/QuestifyApp.swift:648` |
| 66 | `test_im_conversation_read_all.test_loaded_snapshot_is_frozen_before_explicit_confirmation` | 全部已读 toolbar button removed on purpose (c6eb621d9); im-list is native when live (CheinUI L06 U3ImListView). | `CheinUI/Sources/L06Messages/U3ImListView.swift:192` |
| 67 | `test_im_conversation_row_actions.test_acknowledgment_invalidates_snapshot_for_actual_reread` | Refresh now keeps rows while reloading (PR #110 02f0dfc7e); guard reworded. Native im-list replaces this screen when live. | `App/MessagingComponents.swift; CheinUI/Sources/L06Messages/U3ImListView.swift:192` |
| 68 | `test_im_conversation_row_actions.test_normal_list_has_native_swipe_and_accessible_alternative` | Context menu dropped when list aligned to mini-program (ddd29eb88); swipe kept; native list has swipe and context menu. | `App/MessagingHomeView.swift:214; CheinUI/Sources/L06Messages/U3ImListView.swift:192,341` |
| 70 | `test_journey_narrative_workflows.test_new_display_keys_are_bilingual` | journey.record.reading is only an accessibility identifier; the visible text is bilingual verbatim (正在读取/Reading). | `App/JourneyNarrativeView.swift:23-26` |
| 71 | `test_k12_merchant_entry_points.test_every_player_merchant_entry_is_gated` | All merchant entries still gated: Welcome choice is a constant false, denied-state actions moved to NativeSessionServices, member/participation gates reworded; MemberRound4Views retired 12-16. | `App/WelcomeView.swift:19; App/NativeSessionServices.swift:182; App/MemberHomeHeader.swift:680; App/PlayerJourneyViews.swift:943` |
| 72 | `test_k40_ada_behaviour.test_new_haptics_use_a_named_transition` | Split marker .cyHaptic(...sealSuccess) is gone (haptic moved into cySuccessBounce), so the slice spans the whole file; no untyped closure added. | `App/JourneyReportViews.swift:1286; App/DesignSystem/CYMotionCatalog.swift:221-225` |
| 73 | `test_k40_ada_behaviour.test_p39_celebrations_haptic_once_and_burst_respects_reduce_motion` | Seal success haptic now fires via cySuccessBounce (also under Reduce Motion); Stripe paid haptic now via kit cyHaptic so the haptics toggle is obeyed (95ddc3644). | `App/JourneyReportViews.swift:1286; App/RegistrationStripePaySection.swift:93` |
| 74 | `test_k50_r04_release_crashes.test_every_release_reachable_site_has_a_proof` | All 12 listed force-unwraps are guarded or on constants (glyphs["0"], stylePools["STARDUST"], isEmpty/isFinite checks, guard-let activityID, WK delegate signatures); proof list not updated. | `App/TeamSocialViews.swift:88-89; Core/MistGame.swift:384` |
| 107 | `test_merchant_club_accessible_controls.test_unavailable_title_does_not_override_retry_identifier` | Message and retry keep separate identifiers; only the button style changed (.bordered -> .cy(.secondary)). | `App/ClubHomeView.swift:351-355` |
| 108 | `test_merchant_club_discovery.test_current_scope_is_consulted_during_render_and_each_completion` | An extra cancellation guard was added; scope checks unchanged. | `App/ClubHomeView.swift:387-390` |
| 109 | `test_merchant_club_discovery.test_merchant_owned_joined_create_are_presentation_hidden_only` | Joined rows still listed; call gained arrivalBase for the page-arrival motion (f273806e5). | `App/ClubHomeView.swift:178-180` |
| 124 | `test_merchant_station_live_code.test_exact_two_shared_file_inverse_proves_no_unrelated_edits` | Byte-hash pin of App/MerchantContentViews.swift; file re-edited since. Live-code mount still present (sibling tests pass). Merchant side is DEBUG/TEST-only (PlayerLaunch). | `App/MerchantContentViews.swift:221` |
| 125 | `test_merchant_station_live_code.test_existing_requests_grants_writes_journal_and_other_authors_are_byte_exact` | SHA256 pins of 15 shared files (Core, xcstrings, pbxproj) break on any edit; not a behaviour check. Merchant center off in Release (Core/PlayerLaunch.swift:13). | `Core/PlayerLaunch.swift:13` |
| 126 | `test_merchant_station_submission_import.test_exact_single_editor_inverse_preserves_every_other_hunk` | Whole-file SHA pin of MerchantContentEditor after hunk swap; file re-edited on purpose (repinned repeatedly per comments). Import view mount remains; merchant off in Release. | `App/MerchantContentEditor.swift` |
| 127 | `test_merchant_station_submission_import.test_existing_services_commands_journal_and_scanners_unchanged` | SHA pins of Core merchant files; changed since. Not behavioural. Merchant center off in Release. | `Core/PlayerLaunch.swift:13` |
| 128 | `test_merchant_template_field_review.test_independent_form_buttons_have_real_tap_regression` | Button size .s dropped in design-system sizing pass (f3db2eed5/afc2c7346); 3 row buttons still .cy(.text). UI test file removed in retire b5040145e. Merchant off in Release. | `App/MerchantTemplateSuggestionReviewPanel.swift:33` |
| 129 | `test_mine_b_records_row.test_order_card_records_tabs` | Old 我的 page redesigned on purpose to MP layout (800e8908c) dropping records/identity sections; tabs remain. | `App/AccountView.swift:76` |
| 130 | `test_mine_b_share_invite_copy.test_share_only_when_ready` | ShareLink(item: qr) replaced by camera-scannable share card sheet (7bbd81429); share shown when scan URL is ready. | `App/PlayerGapViews.swift:702` |
| 131 | `test_mp_nav_square_try_play.test_play_card_pushes_play_when_the_session_supplies_it` | Call rewritten as onSelectTopic: { openPlay($0) }; other three tokens present. | `App/SquareDetailView.swift:355` |
| 132 | `test_mylike_page_ready.test_note_lists_missing_keys_and_leaves_the_view_alone` | Gap note test asserts copy still missing; 收藏帖文加载失败 has since been added (gap closed). | `App/AccountCollectionFavoritesView.swift:457` |
| 133 | `test_native_app_compile_contracts.test_unconfigured_npc_image_realm_stays_optional` | imageRealm still optional (?.baseURL); approvedImageHosts now a real host set instead of []. | `App/AppSession.swift:765` |
| 134 | `test_native_channel_appeal_localization.testActionHandlersStillUseTheOriginalPermissionAndRecoveryGuards` | confirmationDialog replaced by cyFloatingDialog (Liquid Dark 2baf46ac6); retry still confirmed then retryOriginal. | `App/NativeChannelAppealEntry.swift:77` |
| 135 | `test_native_channel_appeal_localization.testAllDirectDynamicAndFactKeysResolveInBothLanguages` | retry.confirm/confirmation now used via appealText(key) for the floating dialog; test regex only reads Text(...) calls. Keys exist in table. | `App/NativeChannelAppealEntry.swift:80` |
| 136 | `test_native_channel_appeal_localization.testOriginalValuesAreNotTranslatedOrFormatted` | String(localized:) added for floating dialog with explicit table+app locale; server values still verbatim. | `App/NativeChannelAppealEntry.swift:95` |
| 137 | `test_native_design_motion.test_content_animation_is_local_and_not_a_refresh_success` | withAnimation now uses CYMotion.token(.smooth, reduceMotion:) - local and reduce-motion aware. | `App/HomeFeedView.swift:129` |
| 138 | `test_native_design_motion.test_navigation_scope_pagination_and_duplicate_rows_stay_explicit` | Filter var removed; ForEach over snapshot.tickets by offset, detail link in walletTicketCard with same args. | `App/TicketWalletView.swift:99` |
| 139 | `test_native_design_motion.test_new_copy_is_bilingual_and_does_not_require_catalog_write` | Flagged keys are accessibilityIdentifier args (identifier:), not visible copy; regex only strips .accessibilityIdentifier(...). | `App/HomeFeedView.swift:330` |
| 140 | `test_native_design_motion.test_press_is_interruptible_native_feedback_and_respects_reduce_motion` | Reduce-motion fallback moved to token: resolved(reduceMotion:) { reduceMotion ? reduced : animation }. | `App/DesignSystem/CYMotion.swift:135` |
| 141 | `test_native_design_motion.test_titles_resolve_explicit_locale` | Home title moved to root header chrome cyRootHeader(.home)/hero chrome (de796391e); wallet uses cyLargePageTitle. | `App/HomeFeedView.swift:742` |
| 142 | `test_native_presentation_reuse.test_camera_and_scanner_remain_full_screen_and_cancelable` | cyFullScreenCover renamed cyFullScreenGlassCover (Liquid Dark f2f8d25d6); scanner still full screen with onDismiss and cancel. | `App/RoamPosterScanView.swift:72` |
| 143 | `test_native_presentation_reuse.test_participation_nested_destinations_keep_current_stack` | Same NavigationLink pushes kept; argument renamed id->templateID. | `App/PlayerJourneyViews.swift:820` |
| 144 | `test_native_presentation_reuse.test_settings_still_has_one_language_owner_and_read_only_region` | Settings Form replaced by ScrollView in redesign; one language owner, region still read-only text. | `App/SettingsView.swift:533` |
| 145 | `test_native_repair_batch_integration.test_debug_hosts_do_not_construct_production_session` | Old root fixture switch retired (2e431d2a3); flag now appears once in DEBUG block that sets session=nil (no production session). | `App/QuestifyApp.swift:130` |
| 146 | `test_native_repair_batch_integration.test_new_catalog_keys_match_fragments` | Catalog copy for objects.* reworded on purpose; fragment json is stale. Both languages present. | `Resources/Localizable.xcstrings` |
| 147 | `test_object_badge_wall_layout.test_existing_detail_and_route_lifetimes_are_byte_identical` | SHA pin of badge detail/route source; file edited by later look/a11y passes. Wall still passes captured identity (other asserts). | `App/ObjectBadgeWallView.swift` |
| 148 | `test_official_action_contracts.test_fixture_bypasses_production_session` | OfficialActionFixtureHost retired with old screens (b5040145e); flag still in DEBUG-only block setting session=nil. | `App/QuestifyApp.swift:126` |
| 149 | `test_official_detail_parity_w2_06.test_view_uses_core_presentation_in_source_order` | Detail redesigned to full-bleed hero + ScrollView (f20cadc18); OfficialEventCard/List gone, remaining sections keep MP order. | `App/OfficialEventDetailView.swift:527` |
| 150 | `test_official_detail_signup_recovery_top.test_recovery_is_first_list_row` | List replaced by ScrollView/LazyVStack (f20cadc18); signupRecovery() still drawn first after the hero photo. | `App/OfficialEventDetailView.swift:530` |
| 151 | `test_official_event_contracts.test_common_card_and_no_unbounded_animations` | QuestifyCardButtonStyle card replaced by CYPhotoCard/.cy styles in MP parity pass; no unbounded animations remain. | `App/OfficialEventsBrowserView.swift:246` |
| 152 | `test_official_event_contracts.test_integrated_entry_scope_fixture_and_catalog` | Home official-events entry removed on purpose (PR #179 be3b3ed6c: home drops blocks not live in MP); scope reset still wired. | `App/SessionHomeFeedView.swift:38` |
| 153 | `test_official_event_information_warning.test_warning_is_not_an_availability_or_action_input` | recruitmentBlocked is only used to show the info-gap row in the card (moved into browser file); not an action/availability input. | `App/OfficialEventsBrowserView.swift:261` |
| 154 | `test_ops_safety_contracts.test_fixture_is_debug_only` | Fixture host still #if DEBUG; QuestifyApp no longer mounts it since old root switch retired (2e431d2a3). | `App/OpsSafetyViews.swift:116` |
| 155 | `test_order_lifecycle_contracts.test_bilingual_catalog_matches_owned_entries` | 16 order-lifecycle strings reworded on purpose (e.g. 服务端显示支付已完成 -> 支付已完成, Cancel order); doc json not updated. Both languages present. | `Resources/Localizable.xcstrings` |
| 156 | `test_order_lifecycle_contracts.test_session_owned_and_isolated_fixture_mounting` | Old root fixture switch retired (2e431d2a3); flag once in DEBUG block setting session=nil; wallet still passes lifecycleCoordinator. | `App/QuestifyApp.swift:129` |
| 157 | `test_pages_activity_baoming_baoming.test_string_catalog_has_english_chinese_and_accessibility_identifiers` | Round x close removed on purpose (860ab8ce5, G11 half-sheet: swipe-down dismiss); flow.leave() still runs on disappear. | `App/RegistrationSheetView.swift:2638` |
| 158 | `test_personal_theme_backpack_contract.test_native_review_is_required_before_confirm` | Review sheet Form replaced by ScrollView (Liquid Dark fa9fcaf07); cySheet(item:) and begin-before-confirm kept. | `App/PlayThemeBackpackView.swift:461` |
| 159 | `test_pkg12_merchant_customer_paid_card.test_unit_tests_cover_paid_card_states` | Unit test now expects ¥42.00 (currency display changed); paid-card states still tested. Merchant side DEBUG/TEST-only. | `Tests/AppUnitTests/MerchantCustomerDetailSectionsTests.swift:35` |
| 160 | `test_pkg19_login_deletion_chain.test_sign_out_entry_requires_confirmation` | Settings is native (settings in nativeWhenLive); sign-out row opens LaneDanger confirm, logout(matching:) runs only on confirm. | `CheinUI/Sources/L15Account/SettingsScreen.swift:378` |
| 161 | `test_play_director_prefab_contracts.test_new_ui_is_localized_and_has_accessible_controls` | Key is bilingual in Resources/Localizable.xcstrings (be03291de); only the docs json list is stale. | `App/PlayPrefabRuntimeView.swift:771` |
| 162 | `test_play_experience_return_mount.test_disabled_identifier_stays_on_leaf_instead_of_parent_override` | A .transition line was inserted between frame and accessibilityIdentifier; id still on the skeleton leaf. | `App/PlayExperienceView.swift:201` |
| 163 | `test_play_player_leaderboard.test_all_labels_have_exact_bilingual_resource_entries` | Rank/score header labels dropped on purpose to match live play page (PR #194 21faea498); fragment keeps old keys. | `App/PlayPlayerLeaderboardView.swift:28` |
| 164 | `test_play_player_leaderboard.test_keeps_only_four_public_fields_and_renders_name_verbatim` | Name still rendered verbatim, now Text(verbatim: displayName) in name(_:) helper. | `App/PlayPlayerLeaderboardView.swift:50` |
| 165 | `test_play_player_leaderboard.test_visibility_is_explicit_and_checked_before_entries` | case .hidden: and EmptyView() now on separate lines; same behaviour. | `App/PlayPlayerLeaderboardView.swift:12` |
| 166 | `test_play_player_submission_status.test_bilingual_fragment_covers_every_display_key` | playerSubmission.number no longer shown (MP parity 58bbad227: players do not see verification number); fragment stale. | `App/PlayPlayerSubmissionStatusView.swift:18` |
| 167 | `test_play_player_submission_status.test_private_reason_only_in_rejected_and_pending_number_only_pending` | Pending verification number removed on purpose (58bbad227, MP f945f086); rejected reason still verbatim. | `App/PlayPlayerSubmissionStatusView.swift:19` |
| 168 | `test_playkit_camera_presentation.test_permission_inactivity_does_not_destroy_sensor_child` | Same background reset now also clears cooldown: if phase == .background { childReset = UUID(); cooldown.clear() }. | `App/PlayKitScreen.swift:120` |
| 169 | `test_profile_avatar.test_locale_fragment_covers_all_new_user_labels` | profile.avatar.current is an accessibilityIdentifier, not a user label; regex picks it up. All real labels are bilingual. | `App/ProfileEditView.swift:1544` |
| 170 | `test_profile_case_picture_removal.test_description_editor_reflects_pending_removal_not_original_gallery` | Staged notice now drawn by noticeCard(key, identifier:) with the same id; staged-only branch kept. | `App/ProfileTextFieldEditor.swift:146` |
| 171 | `test_profile_case_picture_removal.test_empty_state_has_no_destructive_action_and_total_count_is_visible` | Count row restyled from LabeledContent to CYCardRow with Text(verbatim: imageCount); empty branch still has no button. | `App/ProfileCasePictureRemovalEditor.swift:36` |
| 172 | `test_profile_case_picture_removal.test_main_entry_and_review_are_connected_without_arbitrary_text_editor` | Entry is now Button { model.beginTextEdit(.casePictures) } label: {...} (v33 restyle 819a2a408); editor and confirm still wired. | `App/ProfileEditView.swift:841` |
| 173 | `test_profile_case_portfolio.test_ui_uses_unique_editor_scope_and_existing_disabled_default_reader` | Apply gate moved to applyDisabled property covering contactQR and nil caseIntroduction (and more). | `App/ProfileTextFieldEditor.swift:77` |
| 174 | `test_profile_complaint_preparation.test_no_write_share_copy_or_store_dependency` | Only hit is a doc comment mentioning MP index.js submit(); submission is now wired on purpose (test itself notes this). | `Core/ProfileComplaintPreparation.swift:553` |
| 175 | `test_profile_complaint_preparation.test_retire_clears_ephemeral_data` | retire() clears the same fields plus issueServerMessage. | `Core/ProfileComplaintPreparation.swift:148` |
| 176 | `test_profile_contact_qr_removal.test_editor_routes_actions_with_unique_scope_and_no_raw_input` | ProfileContactQRSection replaced by contactQRRow in minimal edit rows (819a2a408); opens contactQR editor. | `App/ProfileEditView.swift:915` |
| 177 | `test_profile_local_cover.test_seventh_live_posts_entry_is_preserved` | Posts section still present, now wrapped in UGCBlockedFilterContainer (line break moved). | `App/SocialPublicProfileView.swift:367` |
| 178 | `test_profile_participant_validation.test_does_not_add_visible_data_fields` | Name field now CYRevolutField (rev-forms 4b33e93a9) and bound phone a disabled read-only CYRevolutField; still only name + phone. | `App/ParticipantFormView.swift:357` |
| 179 | `test_profile_preference_removal.test_entry_routes_dedicated_editor_and_existing_catalogue_picker_is_retained` | Entry is Button { model.beginTextEdit(.preferences) } label: {...}; dedicated editor and catalogue picker still mounted. | `App/ProfileEditView.swift:1018` |
| 180 | `test_profile_preference_removal.test_sheet_is_local_removal_undo_cancel_and_clear_without_catalogue` | Clear is CYSecondaryButton(destructive:) { selection = [] }; apply is CYTextPill { confirm(selection) }; same local behaviour. | `App/ProfilePreferenceRemovalEditor.swift:36` |
| 181 | `test_profile_read_failure_remote_admission.test_raw_positive_gates_do_not_depend_on_historical_projection` | Nested suite fails on SHA pin of old XCTest bytes and a one-line Text(verbatim: remote) that is now multi-line with styling. | `App/ProfileEditView.swift:1056` |
| 182 | `test_profile_self_edit_return.test_existing_social_and_public_about_preserved` | DM entry moved to SocialProfileInlineStartChatButton (462e09b2d, MP de13d8e3); about fields still present. | `App/SocialPublicProfileView.swift:316` |
| 183 | `test_profile_self_medals.test_normal_account_injection_and_tab` | Self medals section still injected under if let selfMedalsReader; only indentation changed. | `App/SocialPublicProfileView.swift:388` |
| 184 | `test_profile_text_field_edit.test_cancel_and_interactive_dismissal_are_scoped_to_presented_id` | Editor restyled (4b33e93a9) and no longer uses a focus state; cancel button still calls cancel(). | `App/ProfileTextFieldEditor.swift:194` |
| 185 | `test_profile_text_field_edit.test_main_form_opens_local_editors_instead_of_direct_draft_bindings` | Rows now dividerTextFieldRow(.name/.introduction, title:, value: model.displayed...) in minimal edit rows. | `App/ProfileEditView.swift:764` |
| 186 | `test_project_chapter_compiler_boundaries.test_structure_keeps_captured_lease_guards_routes_and_environment_locale` | Chapter list became a card VStack; lease is still captured in body (l.421) and recaptured at tap time on purpose in createDefaultChapter; delete goes through chapterRemoval.open. | `App/ProjectEditView.swift:1580` |
| 187 | `test_project_chapter_removal.test_real_chapter_delete_callback_opens_review_instead_of_mutating` | List .onDelete replaced by row actions: delete only offered when removalCapture exists and routes to chapterRemoval.open (review sheet), no direct mutation. | `App/ProjectEditView.swift:1622` |
| 188 | `test_project_city_story_node_removal.test_rendered_route_never_falls_through` | Story list lost onDelete in Trip Way redesign (7255eeca2); node blocks no longer deletable there, node delete routes to cityRemoval.openNodes. interceptStory unused but no fall-through. | `App/ProjectEditDetailForms.swift:1019` |
| 189 | `test_project_cloud_draft_intent.test_cloud_and_unknown_receipts_remain_outside_detail_dependency` | Locked/cloud-saved/committed receipts moved into overviewRecoveryAndLoadingModules (deeper indent), still rendered outside the snapshot!=nil gate; receipt facts and my-projects link kept. | `App/ProjectEditView.swift:1059` |
| 190 | `test_project_cloud_draft_intent.test_three_choices_keep_existing_busy_and_lease_fences` | Two primary buttons use .disabled(!canPublish) where canPublish = model.canReview && !aiPrecheck.isRunning; save-cloud keeps .disabled(!model.canReview). Same fence, reworded. | `App/ProjectEditView.swift:1264` |
| 191 | `test_project_edit_contracts.test_catalog_bilingual_and_all_static_user_keys` | Only flagged key projectEdit.capturePlace is an accessibility identifier passed as a parameter (ProjectPlaceCaptureButton identifier:), not user copy; regex misses the indirection. | `App/ProjectStoryFabuParity.swift:160` |
| 192 | `test_project_edit_review_availability.test_button_uses_same_side_effect_free_lease_as_action` | canEdit/canReview and lease fences unchanged; only the review button text changed: Trip Way capsule with .disabled(!canPublish), canPublish = canReview && !aiPrecheck.isRunning. | `App/ProjectEditView.swift:1309` |
| 194 | `test_project_edit_starter.test_opening_node_guard_is_at_mutation_boundary_and_actual_button_action` | Add-stop button reworded to Button(action: addNode) with a glass pill; addNode still guards exists/fullEdit and calls try current.addNode. | `App/ProjectEditDetailForms.swift:959` |
| 195 | `test_project_node_duration.test_ordinary_node_entry_only` | Duration row still single and gated by allowExtensions (= allowsGameplayRemoval ?? (chapterOverride == nil && starterLease == nil)); layout moved into glass config rows. | `App/ProjectEditDetailForms.swift:1469` |
| 196 | `test_project_node_place_picker.test_10_current_saved_node_mount` | Place picker still mounted once, gated by allowExtensions (same expression as allowsGameplayRemoval ?? ...), now inside a CYGlassConfigRow. | `App/ProjectEditDetailForms.swift:1323` |
| 197 | `test_project_original_request_recovery.test_original_recovery_and_continuation_do_not_require_detail_snapshot` | isLocked and acknowledgedContinuation cards moved into overviewRecoveryAndLoadingModules, called outside the snapshot!=nil gate, so recovery still needs no detail snapshot. | `App/ProjectEditView.swift:1144` |
| 198 | `test_public_template_totals.test_shelf_and_detail_share_total_presentation_without_zero_gate` | Deliberate MP parity (1df6369db): template detail stat row is now chapters/nodes/total time from chapter nodes; route total-stops row removed. Shelf keeps TopicTotalStops. | `App/DiscoveryTemplateDetailView.swift:902` |
| 199 | `test_publisher_pricing_lifetime.test_leave_account_and_form_changes_retire_reviews` | invalidate() reworded: review=nil first, then generation=UUID(); message/busy/loadFailed reset; review check now `review.session == client.session && review.action == currentAction`. | `App/PublisherLifecycleViews.swift:598` |
| 200 | `test_publisher_pricing_lifetime.test_queued_work_and_late_results_are_scoped` | Preview load now fenced by isPreviewCurrent (3 guards, previewKey so slider moves keep preview) + isCurrent (5); defers reset busy on generation==stamp. Same scoping. | `App/PublisherLifecycleViews.swift:633` |
| 201 | `test_publisher_pricing_lifetime.test_server_price_and_original_writer_are_preserved` | Same MP start-price rule, reworded with a floorDecimal local and keeping a touched price at/above floor; server pricing, prepare and confirm calls unchanged. | `App/PublisherLifecycleViews.swift:829` |
| 202 | `test_publishing_ai_prompt_suggestions.test_normal_host_entry_and_stable_form_lifetime` | G11 design-system cleanup (afc2c7346) dropped the explicit .s size: chip is .buttonStyle(.cy(.secondary, fullWidth: false)); lifetime and host unchanged. | `App/PublishingAIPromptControls.swift:63` |
| 204 | `test_reasoning_feedback_lifecycle.test_background_preserves_reasoning_draft_and_feedback_identity` | Background still resets only childReset (now also clears the wrong-answer cooldown, MP parity 345678c7a); lifetime/reasoningFeedback untouched. | `App/PlayKitScreen.swift:120` |
| 206 | `test_reference_chat_task.test_history_preserves_authority_and_pagination_anchor` | Telegram-style chat (7125ef7fc) replaced MessageActionComposer with CYTelegramMessageComposer on the same MessageActionCoordinator; authority, anchor and identity tokens all still present. | `App/MessagingHistoryView.swift:334` |
| 207 | `test_reference_chat_task.test_shared_bubble_is_presentation_only` | Chat history now draws CYTelegramMessageBubble/MessagingBubble (7125ef7fc); ChatMessageBubble still used by merchant NPC, NPCChatBubble by shop NPC. | `App/MessagingHistoryView.swift:1010` |
| 208 | `test_reference_map_layouts.test_map_selection_and_query_gates_do_not_enable_location` | MP parity (c04337411, 地图找局直开): the map now opens directly (mapEnabled starts true); map shows only result pins, no location permission or user location. | `App/SearchMapExplorerView.swift:18` |
| 209 | `test_registration_waitlist_composition.test_destructive_button_only_prepares_and_alert_dispatches` | Leave-waitlist review moved from confirmationDialog to the shared CheinAlertHost; destructive 退出候补 alone calls flow.cancelWaitlist(); button only prepares. | `App/RegistrationSheetView.swift:602` |
| 211 | `test_remaining_native_clients.test_npc_avatar_uses_typed_scope_bridge` | Safety fix fe928387f replaced the empty approvedImageHosts list (avatars could never load) with the reviewed play-artwork hosts; typed scope bridge unchanged. | `App/AppSession.swift:765` |
| 212 | `test_remaining_native_clients.test_wechat_shared_commit_preserves_existing_sync` | Phone sign-in step moved into openPhone(): weChatAuth.cancel(); password=""; path.append(.phone), now with a duplicate-push guard. Same clean-up. | `App/LoginView.swift:297` |
| 213 | `test_roam_anniversary_navigation.test_both_production_entries_forward_a_destination` | PR #213 (77bb2cd1d) aligned the roam hub menu with the live roam page; tools left the hub, anniversary destination goes via history. Signed-in tools-anniversary is native. | `App/RoamExperienceHubView.swift:62` |
| 214 | `test_roam_anniversary_navigation.test_no_play_start_or_new_api_or_permission` | Hub settings page only reads CLLocationManager().authorizationStatus to show the current state; no requestWhenInUseAuthorization, no play start. Not a new permission ask. | `App/RoamExperienceHubView.swift:191` |
| 215 | `test_roam_anniversary_navigation.test_tool_destinations_are_hoisted_off_the_list_rows` | Hub no longer hosts the tools list (PR #213); RoamHomeTabsView still hoists .roamPassportToolsDestinations off the rows. Signed-in tools pages are native CheinUI. | `App/RoamHomeTabsView.swift:486` |
| 216 | `test_roam_camera_context.test_loading_error_and_empty_states_do_not_unmount_results` | Config/identity/area gates moved from body into browserHome (start tab); loading/error/empty stay inside resultsList, and loads guard the same three facts. | `App/RoamBrowserView.swift:211` |
| 218 | `test_roam_experience_contracts.test_new_roam_surface_has_no_device_permission_or_share_calls` | Only hit is the hub settings page reading CLLocationManager().authorizationStatus to show location state (PR #213); no permission request, picker or share call added. | `App/RoamExperienceHubView.swift:191` |
| 219 | `test_roam_history_live_entry.test_prior_record_detail_navigation_statistics_and_share_remain` | Record detail share now opens RoamSessionShareSheet (image card, save to album) via walk-share, per MP subpackageRoam/session; stats and detail navigation remain. | `App/RoamHistoryViews.swift:604` |
| 220 | `test_roam_private_tools.test_reviewed_source_contracts_all_pass` | 29 of 31 checker contracts pass; the 2 misses are hub layout: PR #213 hub menu has a direct goals link, capsule moved to RoamHomeTabsView. Private links still reachable. | `App/RoamExperienceHubView.swift:69` |
| 221 | `test_roam_route_replay.test_detail_read_masks_and_task_key_have_mutation_controls (guard='share_current')` | Share sheet still shows only currentRecord; the one-line marker was split by a comment and RoamSessionShareSheet (MP parity). Same guard. | `App/RoamHistoryViews.swift:601` |
| 222 | `test_roam_route_replay.test_raw_shipping_sources_satisfy_forward_contracts` | Only missing contract is share_current, the same reformatted .cySheet(isPresented: $showShare) { ... if let record = currentRecord ... } block. | `App/RoamHistoryViews.swift:604` |

## 4. Closed in 1.0

| # | test | why | how we know |
|---|---|---|---|
| 11 | `test_account_marketing_entry_integration.test_fixture_root_never_constructs_production_session` | DEBUG-only fixture switches; the second use (old root branch) was retired with the Questify root in 2e431d2a3. Flag still forces session=nil. | `App/QuestifyApp.swift:157` |
| 22 | `test_cb50_error_catalog.test_catalog_is_bilingual_and_app_has_no_localized_string_literal` | Bare String(localized:) only in App/DesignFixtures (Release-excluded) and old MPGap project editor; project-edit is nativeWhenLive, topic-pricing/publish-map are native L18Publish pages. | `CheinUI/Sources/L18Publish/Catalog.swift:74` |
| 31 | `test_club_governance_contracts.test_fixture_does_not_construct_production_session` | DEBUG-only: ClubGovernanceFixtureHost and its root switch were retired with the old root (2e431d2a3). Flag still forces session=nil. | `App/QuestifyApp.swift:127` |
| 42 | `test_community_media_integration.test_debug_roots_bypass_production_session` | DEBUG-only fixture switches; the second use (old root branch) was retired with the Questify root in 2e431d2a3. Flag still forces session=nil. ClubCommunityFixture.swift is still #if DEBUG. | `App/QuestifyApp.swift:157` |
| 44 | `test_coupon_management_integration.test_fixture_does_not_construct_real_session` | DEBUG-only fixture switches; the second use (old root branch) was retired with the Questify root in 2e431d2a3. Flag still forces session=nil. | `App/QuestifyApp.swift:157` |
| 45 | `test_coupon_runtime_safety.test_normal_root_fixture_uses_composition_and_disk` | DEBUG coupon fixture still builds its session from its own composition (:114); SessionRootView was the old root, retired in 2e431d2a3. | `App/QuestifyApp.swift:114` |
| 61 | `test_group_polls.test_fixture_has_no_transport_and_excludes_production_session` | DEBUG-only fixture switches; the second use (old root branch) was retired with the Questify root in 2e431d2a3. Flag still forces session=nil. GroupPollFixture.swift is still #if DEBUG. | `App/QuestifyApp.swift:157` |
| 69 | `test_im_expanded_integration.test_fixture_bypasses_production_session` | --im-expanded-fixture is a DEBUG-only launch fixture; now one combined check in the #if DEBUG block. | `App/QuestifyApp.swift:124` |
| 76 | `test_merchant_aftercare_decision_change.test_exact_inverse_preserves_note_correction_review_and_other_editor_code` | Byte fence on merchant aftercare editor (workbench). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessEditor.swift` |
| 77 | `test_merchant_aftercare_evidence_flow.test_exact_inverse_preserves_frozen_decision_filter_note_and_all_other_shared_file_bytes` | Byte fence on merchant aftercare evidence flow. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessEditor.swift` |
| 78 | `test_merchant_aftercare_evidence_flow.test_existing_services_grants_journals_picker_and_root_config_are_unchanged` | Hash fence on merchant engagement/business core files. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `Core/MerchantEngagementCoordinator.swift` |
| 79 | `test_merchant_ai_commerce_contracts.test_fixture_is_debug_only_and_catalog_is_complete` | DEBUG-only merchant AI commerce fixture host deleted with old screens (b5040145e, 12-16). | `Core/PlayerLaunch.swift:13` |
| 80 | `test_merchant_business_access_lifetime.test_aftercare_adapter_rejects_mutation_duplication_missing_block_and_home_edits` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 81 | `test_merchant_business_access_lifetime.test_aftercare_exact_inverse_leaves_home_and_all_other_code_unchanged` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 82 | `test_merchant_business_access_lifetime.test_cancelled_late_entry_is_rejected_before_all_load_mutation` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 83 | `test_merchant_business_access_lifetime.test_context_drift_finish_does_not_retire_visible_appearance_before_change` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 84 | `test_merchant_business_access_lifetime.test_customer_exact_inverse_preserves_all_existing_layers` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 85 | `test_merchant_business_access_lifetime.test_customer_inverse_rejects_missing_duplicate_and_unrelated_edits` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 86 | `test_merchant_business_access_lifetime.test_exact_inverse_preserves_all_business_source_outside_home` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 87 | `test_merchant_business_access_lifetime.test_existing_bilingual_keys_are_reused` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 88 | `test_merchant_business_access_lifetime.test_fence_mutations_and_unknown_source_fail_closed` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 89 | `test_merchant_business_access_lifetime.test_live_projection_does_not_reuse_stale_grants` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 90 | `test_merchant_business_access_lifetime.test_no_new_endpoint_mutation_journal_or_privacy_side_effect` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 91 | `test_merchant_business_access_lifetime.test_one_view_owned_task_consumes_captured_request` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 92 | `test_merchant_business_access_lifetime.test_original_entry_permissions_labels_and_queries_remain` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 93 | `test_merchant_business_access_lifetime.test_queued_refresh_has_full_admission_before_clearing_new_owner` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 94 | `test_merchant_business_access_lifetime.test_retired_appearance_never_reactivates` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 95 | `test_merchant_business_access_lifetime.test_review_pages_exact_inverse_preserves_all_previous_layers` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 96 | `test_merchant_business_access_lifetime.test_review_pages_inverse_rejects_missing_duplicate_moved_or_unrelated_bytes` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 97 | `test_merchant_business_access_lifetime.test_roster_exact_inverse_preserves_all_four_existing_layers` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 98 | `test_merchant_business_access_lifetime.test_roster_inverse_rejects_missing_duplicate_and_unrelated_edits` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 99 | `test_merchant_business_access_lifetime.test_route_retains_original_dependencies_and_current_context` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 100 | `test_merchant_business_access_lifetime.test_settlement_exact_inverse_preserves_both_existing_layers` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 101 | `test_merchant_business_access_lifetime.test_settlement_inverse_rejects_missing_duplicate_changed_gate_and_unrelated_edits` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 102 | `test_merchant_business_access_lifetime.test_stable_destination_host_is_outside_conditional_access_rows` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 103 | `test_merchant_business_access_lifetime.test_stale_disappearance_cannot_clear_replacement` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 104 | `test_merchant_business_access_lifetime.test_success_error_and_cleanup_use_same_ticket_context_and_owner` | Byte-inverse fence on merchant workbench home (MerchantBusinessViews). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift; Core/PlayerLaunch.swift:13` |
| 105 | `test_merchant_business_fixture_ownership.test_all_ten_existing_ui_methods_remain_byte_identical` | Merchant business UI test file deleted with old screens (b5040145e); workbench off in Release. | `Core/PlayerLaunch.swift:13` |
| 106 | `test_merchant_business_fixture_ownership.test_production_home_owns_its_access_model_and_route_guards_remain_exact` | Hash fence on MerchantBusinessAccessModel (workbench). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessAccessModel.swift` |
| 110 | `test_merchant_customer_contact.test_only_one_compact_customer_insertion_preserves_every_original_byte` | Byte fence on merchant customer record view. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessRecordViews.swift` |
| 111 | `test_merchant_customer_empty_recovery.test_exact_inverse_preserves_all_previous_product_bytes` | Hash fence on merchant customer empty recovery. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift` |
| 112 | `test_merchant_discovery_redemption_contracts.test_normal_search_and_permission_checked_workbench_entries` | Fails on workbench verify-entry inverse helper; player search part is fine. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift` |
| 113 | `test_merchant_list_tools.test_filters_are_presentation_only_and_pagination_is_unfiltered` | Merchant workbench list filter bindings. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift` |
| 114 | `test_merchant_operator_invitation_receipt.test_coordinator_inverse_preserves_entire_original_dispatch_and_journal` | Hash fence on merchant operator invitation coordinator/views. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `Core/MerchantBusinessCoordinator.swift; Core/PlayerLaunch.swift:75` |
| 115 | `test_merchant_operator_invitation_receipt.test_services_authority_mutations_recipients_and_editors_unchanged` | Hash fence on merchant operator invitation coordinator/views. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `Core/MerchantBusinessCoordinator.swift; Core/PlayerLaunch.swift:75` |
| 116 | `test_merchant_operator_invitation_receipt.test_view_inverse_preserves_every_other_merchant_hunk` | Hash fence on merchant operator invitation coordinator/views. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `Core/MerchantBusinessCoordinator.swift; Core/PlayerLaunch.swift:75` |
| 117 | `test_merchant_operator_roster.test_every_display_string_is_bilingual_and_scope_is_loaded_not_global` | Merchant operator roster strings (workbench). Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantOperatorRosterSections.swift` |
| 118 | `test_merchant_project_browser.test_existing_read_path_and_authorization_remain_byte_exact` | Hash fence on merchant project browser/MerchantService. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `Core/MerchantService.swift` |
| 119 | `test_merchant_redemption_filter.test_exact_picker_hunk_preserves_every_other_merchant_view_byte` | Merchant workbench redemption filter picker. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift` |
| 120 | `test_merchant_redemption_filter.test_only_explicit_known_changed_selection_reloads_page_one` | Merchant workbench redemption filter picker. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift` |
| 121 | `test_merchant_redemption_filter.test_unknown_value_stays_selected_and_cannot_silently_remap` | Merchant workbench redemption filter picker. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `App/MerchantBusinessViews.swift` |
| 122 | `test_merchant_review_draft_return.test_core_journal_transport_and_sensitive_features_unchanged` | Hash fence on merchant review/business core files. Workbench off in Release: Core/PlayerLaunch.swift:13 flag false; route gated QuestifyApp.swift:557. | `Core/MerchantBusinessCoordinator.swift` |
| 123 | `test_merchant_review_draft_return.test_exact_existing_file_inverses_preserve_invitation_gallery_and_other_forms` | Needs DEBUG fixture App/ClubGovernanceFixtureHost.swift deleted with old screens (b5040145e); subject is merchant review draft (workbench off). | `Core/PlayerLaunch.swift:13` |
| 203 | `test_publishing_modes.test_fixture_does_not_construct_production_session` | DEBUG-only fixture flag; still skips the production session (session=nil) under #if DEBUG. Its root mount was removed in 2e431d2a3 (old Questify root retired). | `App/QuestifyApp.swift:124` |
| 205 | `test_recovered_module_integration.test_fixture_flags_also_bypass_restore` | DEBUG-only fixture flags; still bypass session in AppSessionContainer under #if DEBUG; second mention (old root mount) removed in 2e431d2a3 when the old root was retired. | `App/QuestifyApp.swift:124` |
| 210 | `test_remaining_native_clients.test_fixture_roots_skip_production_session` | DEBUG-only fixture flags; container still sets session=nil for them under #if DEBUG; the root-side mount was removed in 2e431d2a3 (old Questify root retired). | `App/QuestifyApp.swift:124` |
| 217 | `test_roam_experience_contracts.test_fixture_excludes_production_session_and_has_no_remote_assets` | DEBUG-only roam fixture; RoamExperienceFixtureHostView.selected still skips session under #if DEBUG; root mount removed in 2e431d2a3 (old root retired). | `App/QuestifyApp.swift:136` |
| 236 | `test_square_journey_chat_integration.test_new_debug_fixtures_bypass_production_session` | DEBUG-only square/shop fixtures; still bypass session under #if DEBUG; second (root mount) mention removed in 2e431d2a3 (old Questify root retired). | `App/QuestifyApp.swift:124` |

## 5. Environment only

| # | test | why | missing here |
|---|---|---|---|
| 20 | `test_c07_fulfillment_projections.test_forbidden_files_untouched` | git diff against base commit 76ce1b31 fails (exit 128): the commit is not in this clone. (Diff-whitelist task check, not app behaviour.) | `Tests/ContractChecks/test_c07_fulfillment_projections.py:12` |
| 21 | `test_c07_fulfillment_projections.test_git_diff_names_equal_whitelist` | git diff against base commit 76ce1b31 fails (exit 128): the commit is not in this clone. (Diff-whitelist task check, not app behaviour.) | `Tests/ContractChecks/test_c07_fulfillment_projections.py:67` |

## 6. Unsure

| # | test | why | question |
|---|---|---|---|
| – | none | | |

## Not yet classified

| # | test |
|---|---|
| 52 | `test_g4_known_gaps.test_kg09_ticket_rows_explain_cancelled_expired_unknown` |
| 53 | `test_g8_pages_activity.test_official_list_rules` |
| 54 | `test_g8_pages_club.test_detail_header_and_overview_follow_mp` |
| 55 | `test_g8_pages_messages_square.test_chat_times_states_and_send_blocked_copy` |
| 56 | `test_g8_pages_messages_square.test_square_detail_time_and_head` |
| 57 | `test_g8_pages_wallet_orders.test_order_detail_sections_follow_mp` |
| 58 | `test_global_chrome_domain_contract.test_creator_studio_and_topic_editor_use_topic_editor_domain` |
| 59 | `test_global_chrome_domain_contract.test_merchant_and_coop_screens_use_merchant_light_domain_not_player_dark` |
| 60 | `test_global_chrome_domain_contract.test_pinned_footer_bars_use_cy_footer_bar` |
| 223 | `test_roam_share_photo_save.test_source_rechecks_exact_owner_and_complete_record` |
| 224 | `test_run129_host_diagnostics.test_creator_actions_assertions_wait_helpers_and_all_other_methods_are_unchanged` |
| 225 | `test_run130_creator_scene.test_three_host_changes_restore_every_original_assertion_action_wait_and_probe` |
| 226 | `test_run130_topic_media_source_adapter.test_chapter_feature_mutation_cannot_hide_behind_historical_reversal` |
| 227 | `test_run130_topic_media_source_adapter.test_club_lead_feature_cannot_hide_behind_historical_reversal` |
| 228 | `test_run130_topic_media_source_adapter.test_exact_current_feature_contract_precedes_reversal` |
| 229 | `test_run130_topic_media_source_adapter.test_new_host_hunk_change_removal_duplication_or_relocation_is_rejected` |
| 230 | `test_search_map_contracts.test_distinct_home_global_entry_and_fixture` |
| 231 | `test_search_map_contracts.test_no_location_permission_or_provider_actions` |
| 232 | `test_search_map_contracts.test_standalone_structural_checks` |
| 233 | `test_second_registration_w10.test_fixture_is_debug_only_and_marked_test` |
| 234 | `test_social_account_contracts.test_bilingual_keys_fixture_isolation_and_real_guide_tab_mapping` |
| 235 | `test_square_detail_page_ready.test_note_lists_missing_keys_and_leaves_the_view_alone` |
| 237 | `test_square_journey_chat_integration.test_normal_square_route_observes_session` |
| 238 | `test_square_journey_chat_integration.test_real_bilingual_catalog_contains_all_packet_entries` |
| 239 | `test_square_report_contracts.test_reason_keyboard_cancel_localizations_and_synthetic_capture_hooks` |
| 240 | `test_subpackage_member_invoice_titles_index.test_missing_keys_are_listed_and_existing_title_keys_stay_translated` |
| 241 | `test_team_contracts.test_all_team_localizations_exist_in_both_languages` |
| 242 | `test_team_contracts.test_no_invitation_sharing_or_financial_operations` |
| 243 | `test_team_create_size_refresh.test_new_eligibility_preserves_valid_choice_and_only_uses_existing_sizes` |
| 244 | `test_team_create_size_refresh.test_review_remains_locked_for_unmatched_draft_capacity` |
| 245 | `test_team_invitation_expiry_label.test_only_expiry_semantics_in_wallet_team_detail` |
| 246 | `test_team_owned_read_provenance.test_home_list_and_nearby_entry_use_current_identity_projection` |
| 247 | `test_template_authoring_contracts.test_bilingual_catalog_and_literal_ui_keys` |
| 248 | `test_template_authoring_contracts.test_production_factory_stays_disabled_and_scoped` |
| 249 | `test_template_authoring_repair.test_all_new_labels_are_bilingual` |
| 250 | `test_template_configured_rehearsal_preview.test_normal_legacy_question_route_reuses_complete_attempt_page` |
| 251 | `test_template_configured_rehearsal_preview.test_stable_sheet_owner_and_observed_lazy_buttons` |
| 252 | `test_template_hotspot_placement.test_localization_and_registration_fragments` |
| 253 | `test_template_hotspot_placement.test_top_level_entry_and_supported_only_field_delegation` |
| 254 | `test_template_image_crop.test_bounded_local_host_has_no_upload_or_target_mutation` |
| 255 | `test_template_intro_experience.test_begin_and_skip_share_real_exit_without_data_gate` |
| 256 | `test_template_legacy_hints.test_new_bindings_are_fenced_before_mutation_and_commit_immediately` |
| 257 | `test_template_metadata_selectors.test_ui_is_mounted_in_production_and_fixture_reads_are_separate` |
| 258 | `test_template_narration_audio_clear.test_existing_voice_module_has_one_explicit_guarded_clear_action` |
| 259 | `test_template_narration_audio_preview.test_existing_voice_module_mounts_preview_and_preserves_clear` |
| 260 | `test_template_photo_frame.test_exact_frame_entry_and_generic_legacy_fallback` |
| 261 | `test_template_picture_choices.test_precise_destination_keeps_generic_fallback` |
| 262 | `test_template_prediction_plan.test_real_draft_entry_and_existing_hotspot_retained` |
| 263 | `test_template_reward_kinds.test_all_three_types_offer_enable_edit_disable_in_the_existing_reward_section` |
| 264 | `test_template_reward_kinds.test_feedback_row_only_for_templates_that_already_have_text` |
| 265 | `test_template_reward_medal_clear.test_clear_action_is_in_the_existing_reward_module` |
| 266 | `test_template_rule_editor.test_editor_is_mounted_instead_of_unrestricted_text_field` |
| 267 | `test_template_saved_library_flow.test_normal_root_is_one_additive_observation_and_node_branch_is_excluded` |
| 268 | `test_template_scan_response.test_mount_filters_only_managed_fields_and_preserves_hotspot` |
| 269 | `test_template_venue_selection.test_ordinary_editor_uses_selector_instead_of_unscoped_text_binding` |
| 270 | `test_three_document_master_crosswalk.test_batch9_to_batch11_views_use_text_verbatim_without_bare_localized_text` |
| 271 | `test_ticket_wallet_read_lifetime.test_refresh_stays_inside_the_current_read_permit` |
| 272 | `test_ticket_wallet_team.test_existing_host_factory_only_flows_to_fresh_ticket_section` |
| 273 | `test_ticket_wallet_team.test_localizations_cover_new_literal_keys_bilingually` |
| 274 | `test_topic_creator_attribution.test_person_label_is_omitted_while_club_and_existing_routes_remain` |
| 275 | `test_topic_reviews.test_summary_uses_loaded_detail_and_keeps_existing_composer_and_scope` |
| 276 | `test_topic_template_name_search.test_one_capsule_opens_global_search_without_a_local_field_or_post` |
| 277 | `test_u3_dead_ends_b_1224.test_join_club_opens_the_organisers_club_or_is_not_drawn` |
| 278 | `test_ugc_1_2_completeness.test_blocked_content_filtering_and_safety_menus_wired_across_surfaces` |
| 279 | `test_w2_04_member_tools.test_page_specific_failure_and_empty_states` |
| 280 | `test_w2_04_orders.test_detail_source_sections_are_read_only_and_ordered` |
| 281 | `test_w2_04_orders.test_detail_state_card_and_sections` |
| 282 | `test_w2_04_p2_member_tools.test_complaint_load_failure_copy_keeps_native_line_and_retry` |
| 283 | `test_w2_04_p2_orders_participation.test_discover_cta_prefers_closure_then_root_switch_to_home` |
| 284 | `test_w2_04_p2_orders_participation.test_start_falls_back_to_ticket_wallet_route` |
| 285 | `test_w2_04_participation.test_cancel_visibility_is_display_only` |
| 286 | `test_w2_04_participation.test_detail_header_stats_and_fixed_rules` |
| 287 | `test_w2_04_participation.test_status_projection_keeps_shared_summary_unchanged` |
| 288 | `test_w2_04_ticket_wallet.test_hint_and_title_are_presentation_only` |
| 289 | `test_w2_07_pricing_apply_parity.test_pricing_keeps_dormant_review_and_identifiers` |
| 290 | `test_w2_07_square_parity.test_detail_action_row_reuses_reviewed_editors` |
| 291 | `test_w2_07_topic_parity.test_existing_identifiers_and_read_call_are_kept` |
| 292 | `test_w2_11_play_template.test_localizations_are_bilingual` |
| 293 | `test_wallet_commerce_integration.test_fixture_skips_real_session` |
| 294 | `test_wechat_app_auth.test_existing_channels_preserved` |
| 295 | `test_wechat_app_auth.test_mini_program_note_is_not_authorization` |
| 296 | `test_workshop_paid_reentry_closure.test_upgrade_button_matches_existing_single_request_guard_without_style_dependency` |
| 297 | `test_workshop_purchased_localization.test_all_nonliteral_resource_arguments_use_explicit_localization_values_or_the_typed_shared_helper` |
| 298 | `test_x01_existing_entry_ui_closeout.testTopicMenuKeepsLoadedOnlyAndRetainsOutOfPageSelection` |
| 299 | `unittest.test_branch_history_fixture_handshake` |
| 300 | `unittest.test_category_roam_registration` |
| 301 | `unittest.test_club_customer_directory_remote_admission` |
| 302 | `unittest.test_global_search_category_recovery` |
| 303 | `unittest.test_merchant_project_workspace_entry` |

## 7. Counts

| class | tests |
|---|---|
| Real fault | 2 |
| Outdated | 152 |
| Closed | 58 |
| Environment | 2 |
| Unsure | 0 |
| Not yet classified | 89 |
| **Total** | **303** (failing: 303) |

Real faults by grade: P1 1, P2 0, P3 1.

## Method

- Test ids are numbered 1–303 in sorted order. A test that only fails because CI discovery leaves the repo root off `sys.path` counts as Environment.
- Reachability: native pages listed in `nativeWhenLive` (`CheinUI/Sources/CheinRoute/CheinRoute.swift:163`); old `App/` screens were retired on 12-16; `PlayerLaunch.merchantCenterEnabled` is false in Release (`Core/PlayerLaunch.swift:13`).
- Leads: L01/L03/L04/L05/L15/L16/L20/CheinDesign = ui-1; L08/L09/L10/L18/L19, clubs, teams, publishing = ui-2; L02/L06/L11/L12/L13/L14/L17 = ui-3; Core and networking = backend; games = games; workflows and project file = build.
