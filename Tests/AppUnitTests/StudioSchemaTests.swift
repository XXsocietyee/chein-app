#if DEBUG
import XCTest
@testable import Questify

final class StudioSchemaTests: XCTestCase {
    private typealias Object = [String: Any]

    func testOnlyExactAuthenticatedVersionQueriesAreAccepted() throws {
        let base = try XCTUnwrap(URL(string: "https://schema.invalid/base/"))
        for version in StudioSchemaRoute.allCases {
            let request = try version.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.url?.absoluteString, base.absoluteString + "api/studio/preview/schema?version=\(version.rawValue)")
            XCTAssertTrue(StudioSchemaRoute.accepts(request, baseURL: base))
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertFalse(request.httpShouldHandleCookies)
            XCTAssertThrowsError(try version.request(baseURL: base, token: ""))
            for suffix in ["", "?version=0", "?version=02", "?version=3", "?version=%31",
                           "?version=1&version=2", "?version=1&memberId=1", "?version=1#extra"] {
                var copy = request
                copy.url = URL(string: base.absoluteString + "api/studio/preview/schema" + suffix)
                XCTAssertFalse(StudioSchemaRoute.accepts(copy, baseURL: base))
            }
            var copy = request
            copy.httpBody = Data("{}".utf8)
            XCTAssertFalse(StudioSchemaRoute.accepts(copy, baseURL: base))
            copy = request
            copy.httpMethod = "POST"
            XCTAssertFalse(StudioSchemaRoute.accepts(copy, baseURL: base))
            copy = request
            copy.setValue("foreign", forHTTPHeaderField: "Cookie")
            XCTAssertFalse(StudioSchemaRoute.accepts(copy, baseURL: base))
        }
    }

    @MainActor private func document(_ schema: Object) throws -> StudioSchemaDocument {
        let body = try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "test", "data": schema])
        try StudioSchemaDocument.validateEnvelope(body)
        return try StudioRemoteAPI.decode((body, 200))
    }

    @MainActor func testExportedSchemaTracksRealLocalManuscriptsAndUnversionedAdapterNames() throws {
        for route in StudioSchemaRoute.allCases {
            var story = StudioStory.ferry()
            if route == .v2 {
                let source = try XCTUnwrap(story.scenes.first(where: { $0.game == .fork })?.id)
                let last = story.scenes.count - 1
                story.scenes[last].echo = .init(source: source, first: "纸船靠岸", second: "灯已点亮")
            }
            let raw = try story.encodedFile()
            XCTAssertEqual(try StudioStory.decodeDocument(raw), story)
            let manuscript = try XCTUnwrap(JSONSerialization.jsonObject(with: raw) as? Object)
            let script = try XCTUnwrap(manuscript["story"] as? Object)
            let scenes = try XCTUnwrap(script["scenes"] as? [Object])
            let expected = try route.contract()
            let file = try document(expected)
            XCTAssertEqual(file.route, route)
            let schema = try XCTUnwrap(JSONSerialization.jsonObject(with: file.bytes) as? Object)
            XCTAssertEqual(try ContentDraftJSON.parse(String(decoding: file.bytes, as: UTF8.self)),
                           try ContentDraftJSON.parse(String(decoding: JSONSerialization.data(withJSONObject: expected), as: UTF8.self)))
            XCTAssertEqual(schema["$schema"] as? String, "https://json-schema.org/draft/2020-12/schema")
            XCTAssertEqual(schema["x-chein-maxBytes"] as? Int, StudioStory.fileLimit)
            let names = try XCTUnwrap(schema["x-chein-capabilities"] as? [String])
            XCTAssertEqual(names.count, 59)
            XCTAssertEqual(names.map { $0 + "@1" }.sorted(), StudioDirectoryRoute.supported)
            let definitions = try XCTUnwrap(schema["$defs"] as? Object)
            let scene = try XCTUnwrap(definitions["scene"] as? Object)
            let properties = try XCTUnwrap(scene["properties"] as? Object)
            let required = try XCTUnwrap(scene["required"] as? [String])
            XCTAssertEqual(Set(properties.keys), Set(scenes.flatMap(\.keys)))
            XCTAssertEqual(Set(required), Set(scenes[0].keys))
            XCTAssertEqual(properties["echo"] != nil, route == .v2)
            XCTAssertEqual(definitions["echo"] != nil, route == .v2)
            let root = try XCTUnwrap(schema["properties"] as? Object)
            XCTAssertEqual((root["format"] as? Object)?["const"] as? String, manuscript["format"] as? String)
            XCTAssertNil(schema["data"])
            XCTAssertNil(schema["msg"])
            XCTAssertThrowsError(try StudioStory.decodeDocument(file.bytes))
        }
    }

    @MainActor func testRejectsCapabilityDriftExternalRefsAndChangedSceneRules() throws {
        var schema = try StudioSchemaRoute.v2.contract()
        for (name, value) in [
            ("x-chein-capabilities", ["field.clip"]), ("x-chein-maxBytes", 524_289),
            ("$ref", "https://schema.invalid/rules"), ("$id", "urn:chein:studio:1"),
            ("$schema", "https://schema.invalid/v2"), ("additionalProperties", true),
            ("script", "run")
        ] as [(String, Any)] {
            var altered = schema
            altered[name] = value
            XCTAssertThrowsError(try document(altered))
        }
        var defs = try XCTUnwrap(schema["$defs"] as? Object)
        let scene = try XCTUnwrap(defs["scene"] as? Object)
        for key in ["allOf", "dependentSchemas", "required", "additionalProperties"] {
            var changed = scene
            changed[key] = nil
            defs["scene"] = changed
            schema["$defs"] = defs
            XCTAssertThrowsError(try document(schema))
        }
        XCTAssertThrowsError(try StudioSchemaDocument.validateEnvelope(Data(#"{"code":200,"data":{"x":1,"\u0078":2}}"#.utf8)))
        XCTAssertThrowsError(try StudioSchemaDocument.validateEnvelope(Data(#"{"code":200,"data":{"maxItems":128.00000000000000001}}"#.utf8)))
        XCTAssertThrowsError(try StudioSchemaDocument.validateEnvelope(Data(repeating: 32, count: 96 * 1024 + 1)))
    }
}
#endif
