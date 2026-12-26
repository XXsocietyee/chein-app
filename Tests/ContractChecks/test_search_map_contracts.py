"""Source inspection and offline structure, never Swift execution."""
import json, pathlib, subprocess, sys, unittest
ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT.parent / 'app-audit'
class SearchMapSourceChecks(unittest.TestCase):
    def text(self, path): return (ROOT/path).read_text()
    def test_standalone_structural_checks(self):
        subprocess.run([sys.executable,str(ROOT/'tools/check_search_map.py'),'--root',str(ROOT)],check=True,capture_output=True)
    def test_source_backing_when_flutter_available(self):
        if not (SOURCE/'lib/feature/search/search_controller.dart').is_file(): self.skipTest('Preserved Flutter source not present')
        subprocess.run([sys.executable,str(ROOT/'tools/check_search_map.py'),'--root',str(ROOT),'--flutter',str(SOURCE)],check=True,capture_output=True)
    def test_distinct_home_global_entry_and_fixture(self):
        fixture=self.text('App/ModuleFixtureSupport.swift')
        # PR #179 (be3b3ed6c) took the global-search block off the old App home. The home's one global entry is now the
        # native home-feed 搜索 button to the native `search` page (native when live); the App search view that is
        # still pushed elsewhere keeps its own scope identity.
        home=self.text('App/SessionHomeFeedView.swift')
        self.assertNotIn('homeFeed.openGlobalSearch',home);self.assertNotIn('SessionGlobalSearchView(',home)
        native=self.text('CheinUI/Sources/L02Discover/HomeFeed.swift')
        self.assertEqual(native.count('session.open(CheinLink.to("search"))'),1)
        route=self.text('CheinUI/Sources/CheinRoute/CheinRoute.swift')
        live=route.split('public static let nativeWhenLive: Set<String> = [',1)[1].split(']',1)[0]
        self.assertIn('"search",',live)
        self.assertIn('if CheinData.liveFlag, nativeWhenLive.contains(id) { return nil }',route)
        view=self.text('App/SessionGlobalSearchView.swift')
        self.assertIn('GlobalSearchView(reader: session.searchMapReader,',view)
        self.assertIn('.id(session.searchMapReader.scope)',view);self.assertIn('case .searchMap: SearchMapFixtureHostView()',fixture)
    def test_configuration_and_captured_auth_scope(self):
        session=self.text('App/AppSession.swift')
        self.assertIn('if let scope, let regional, let configuration=regional.apiConfiguration',session)
        self.assertIn('searchMapService=composition.reviewed?.reads.isDisjoint(with: [.homeAndSearch, .manualMap, .publicMapLayers]) == false ? SearchMapService(configuration:configuration,transport:transport.scopedForManualMap(searchMapSelection)) : nil',session)
        self.assertIn('self.currentSearchMapContext == captured',session)
        self.assertIn('storageScope.service + ".search."',session)
    def test_typed_destinations_do_not_open_internal_merchant_console(self):
        app=self.text('App/SessionGlobalSearchView.swift')
        for view in ['ActivityDetailView','TopicDetailView','ClubDetailView','SearchMapMerchantDetailView','SearchMapCityDetailView']:self.assertIn(view,app)
        self.assertNotIn('MerchantHomeView',app)
        self.assertNotIn('templateID',app)
    def test_city_node_related_destination_has_explicit_builder_and_merchant_only_boundary(self):
        # Source regression only: the generic stored closure is not itself a ViewBuilder.
        app=self.text('App/SessionGlobalSearchView.swift')
        self.assertIn('SearchMapCityDetailView(id: id, reader: session.searchMapReader, destination: cityNodeRelatedDestination)',app)
        marker='@ViewBuilder private func cityNodeRelatedDestination(_ related: SearchMapDestination) -> some View {'
        self.assertIn(marker,app)
        helper=app.split(marker,1)[1]
        self.assertIn('if case .merchant(let merchantID) = related {',helper)
        self.assertIn('SearchMapMerchantDetailView(id: merchantID, reader: session.searchMapReader)',helper)
        # With no else branch, unsupported related destinations remain empty.
        for forbidden in ['else', 'destination(', '.activity', '.topic', '.club', '.cityNode', 'templateID']:
            self.assertNotIn(forbidden,helper)
    def test_no_location_permission_or_provider_actions(self):
        search_files = list((ROOT/'App').glob('*Search*swift'))
        app = '\n'.join(p.read_text() for p in search_files)
        for action in ['CLLocationManager','requestWhenInUseAuthorization','startUpdatingLocation','MKDirections(','openInMaps(']:self.assertNotIn(action,app)
        for p in search_files:
            if p.name == 'MapSearchPlayerViews.swift':
                self.assertIn('"maps://?ll=', p.read_text())
            elif p.name == 'GlobalSearchView.swift':
                # 887a4ecfc: the map explorer hands a place to Apple Maps the same way; that is its only openURL call.
                source = p.read_text()
                self.assertEqual(source.count('openURL('), 1, p.name)
                helper = source.split('private func openMapExplorerPlaceInMaps(_ place: SearchMapPlaceItem) {', 1)[1].split('\n    }\n', 1)[0]
                self.assertIn('guard let url = URL(string: "maps://?ll=\\(place.latitude),\\(place.longitude)&q=\\(encoded)") else { return }\n        openURL(url)', helper)
            else:
                self.assertNotIn('openURL(', p.read_text(), p.name)
        self.assertIn('if offline {',self.text('App/SearchMapCanvas.swift'))
    def test_authored_adversarial_tests_are_retained(self):
        core=self.text('Tests/CoreTests/SearchMapTests.swift')
        for name in ['testAccountTokenEpochAndGuestTransitionsDropStaleSuccessAndUnauthorized','testGuestCitySearchKeepsActivitiesAndDoesNotCallPrivateNodes','testCurrentAggregate401ExpiresOnlySignedInContext','testTypedDestinationAndMerchantIDDoNotUseMemberID','testReverseFailureDoesNotHideNearbyButAuthenticated401IsNotSwallowed']:self.assertIn(name,core)
    def test_global_category_forwarding_uses_existing_json_and_form_contracts(self):
        service=self.text('Core/SearchMapService.swift')
        self.assertIn('self.clubRows(query, token: token)',service)
        self.assertIn('self.merchantRows(query, token: token)',service)
        self.assertNotIn('Rows(query.keyword, token: token)',service)
        for route in ['api/club/list','api/merchant/list']:
            self.assertIn(f'json("{route}", fields: nameCategoryFields(query), token: token)',service)
        fields=service.split('private func nameCategoryFields(',1)[1].split('private func unique',1)[0]
        self.assertIn('var fields: [String: Any] = ["name": query.keyword]',fields)
        self.assertIn('if let id = query.categoryID { fields["categoryId"] = id }',fields)
        self.assertNotIn('String(id)',fields)
        self.assertIn('if let id = query.categoryID { fields["category_id"] = String(id) }',service)
        core=self.text('Tests/CoreTests/SearchMapTests.swift')
        for method in ['testCategoryOnlySearchForwardsAllDomainsWithoutKeywordOrSort',
                       'testChangingAndClearingCategoryPreservesUnfilteredWireShape',
                       'testCategoryAggregateRejectsAccountChangeAndCancellationBeforeUnauthorizedExpiry']:
            self.assertIn(method,core)
    def test_global_category_apply_clear_invalidates_before_starting_new_work(self):
        app=self.text('App/GlobalSearchView.swift')
        self.assertIn('var next = filter; next.categoryID = category.id; applyFilter(next)',app)
        self.assertIn('filter = next; invalidate(); Task { await search() }',app)
        self.assertIn('guard reader.isConfigured else { return }',app)
        self.assertIn('guard query.canSearch else {',app)
        self.assertIn('filter == query',app)
        fixture=self.text('App/SearchMapFixtureSupport.swift')
        self.assertIn('pendingGlobalSearches.remove(at: index).continuation.resume()',fixture)
        self.assertIn('pendingGlobalSearches.remove(at: index).continuation.resume(throwing: CancellationError())',fixture)
        catalog=json.loads(self.text('Resources/Localizable.xcstrings'))['strings']
        text=catalog['searchMap.clientFilters']['localizations']['en']['stringUnit']['value']
        self.assertIn('Date and price filters apply to topics and activities already loaded.',text)
        self.assertIn('Results without a date or price still appear.',text)
    def test_catalog_matches_fragment_and_has_no_language_based_region(self):
        entries=json.loads(self.text('docs/search-map-localizations.json'));catalog=json.loads(self.text('Resources/Localizable.xcstrings'))['strings']
        for key, values in entries.items():
            for language,text in values.items():self.assertEqual(catalog[key]['localizations'][language]['stringUnit']['value'],text)
        self.assertNotIn('AppleLanguages',self.text('Core/SearchMapService.swift'))
if __name__=='__main__':unittest.main()
