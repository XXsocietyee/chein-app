import Foundation
#if canImport(MapKit)
import MapKit
#endif
#if canImport(WebKit)
import WebKit
#endif

// G5 (docs/games/GAME-HOST-1222.md): City Orienteering's 导航去这里 opens Apple Maps with walking directions to the stop.
//
// The world game's `openInMaps(st)` (proto/games/world/index.html) calls `wx.openLocation({latitude, longitude, name,
// address, scale})` when `wx` exists, and otherwise shows the demo notice `将打开地图 App：…`. The page gets a `wx` with
// `openLocation` and nothing else, on the orienteering pages only; it posts the stop to `cheinMaps` and the app opens
// it in Apple Maps. The page has already converted mainland coordinates to GCJ-02 (Hong Kong and Macau stay WGS-84);
// the app hands them to MapKit unchanged, as `App/CityKit/CityPropertySheet.swift` does for its places.
// The address, scale and anything else the page passes are never read. Nothing is logged.

/// One stop to open in Apple Maps: a checked coordinate and a short name.
public struct L19MapStop: Sendable, Equatable {
    public let latitude: Double
    public let longitude: Double
    /// Trimmed, at most `L19GameMaps.nameLimit` characters; nil when the page sent none.
    public let name: String?

    public init(latitude: Double, longitude: Double, name: String?) {
        self.latitude = latitude
        self.longitude = longitude
        self.name = name
    }
}

public enum L19GameMaps {
    public static let channel = "cheinMaps"
    public static let nameLimit = 80
    /// A second tap within this time does not open Maps again.
    public static let repeatInterval: TimeInterval = 1.5

    /// The pages whose world game gets `wx.openLocation`. play-session runs the same file for real plays and keeps
    /// the game's own behaviour (brief rule 7).
    public static func applies(pageID: String) -> Bool {
        pageID == "orienteering" || pageID == "orient-world"
    }

    /// The page script (WKUserScript, document start, main frame). It defines `wx` only when the page has none and
    /// the `cheinMaps` handler exists, so any other host keeps the game's demo notice. A script error never reaches
    /// the game: everything is in `try`.
    public static let shim = """
    (function(){try{var w=window.webkit,h=w&&w.messageHandlers&&w.messageHandlers.cheinMaps;if(!h)return;\
    if(typeof window.wx!=='undefined')return;\
    var num=function(v){var n=Number(v);return (typeof v==='number'||typeof v==='string')&&isFinite(n)?n:null;};\
    var api={};Object.defineProperty(api,'openLocation',{enumerable:true,value:function(o){try{o=o||{};\
    h.postMessage({latitude:num(o.latitude),longitude:num(o.longitude),name:String(o.name==null?'':o.name).slice(0,\(nameLimit))});\
    }catch(e){}}});Object.freeze(api);\
    Object.defineProperty(window,'wx',{value:api,configurable:true,enumerable:false,writable:false});\
    }catch(e){}})();
    """

    /// The stop in a `cheinMaps` message, or nil when anything is off: not a dictionary, a coordinate that is missing,
    /// not a number, a boolean, not finite or out of range.
    public static func stop(from body: Any) -> L19MapStop? {
        guard let dict = body as? [String: Any],
              let latitude = number(dict["latitude"]), let longitude = number(dict["longitude"]),
              (-90.0...90.0).contains(latitude), (-180.0...180.0).contains(longitude) else { return nil }
        return L19MapStop(latitude: latitude, longitude: longitude, name: name(dict["name"]))
    }

    /// Trimmed, control characters removed, at most `nameLimit` characters; nil when nothing is left.
    public static func name(_ raw: Any?) -> String? {
        guard let text = raw as? String else { return nil }
        let kept: String.UnicodeScalarView = text.unicodeScalars.filter { (scalar: Unicode.Scalar) -> Bool in
            !CharacterSet.controlCharacters.contains(scalar)
        }
        let printable = String(kept)
        let trimmed = printable.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let short = String(trimmed.prefix(nameLimit)).trimmingCharacters(in: .whitespacesAndNewlines)
        return short.isEmpty ? nil : short
    }

    /// True when a tap at `now` may open Maps after the last one at `last`.
    public static func mayOpen(now: Date, last: Date?) -> Bool {
        guard let last else { return true }
        let gap = now.timeIntervalSince(last)
        return gap < 0 || gap >= repeatInterval
    }

    private static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }

    #if canImport(MapKit)
    /// Apple Maps, walking directions to the stop.
    @MainActor
    public static func openInAppleMaps(_ stop: L19MapStop) {
        let coordinate = CLLocationCoordinate2D(latitude: stop.latitude, longitude: stop.longitude)
        guard CLLocationCoordinate2DIsValid(coordinate) else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = stop.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
    #endif
}

#if canImport(WebKit)
/// Receives `cheinMaps` from the main frame and opens the stop. Added in `makeUIView`/`makeNSView` before
/// `L19GameGuard.install`, removed in `dismantleUIView`/`dismantleNSView`.
@MainActor
final class L19GameMapsRelay: NSObject, WKScriptMessageHandler {
    private var last: Date?

    /// Adds the script and the handler for the orienteering pages; other pages are left as they are.
    static func attach(to controller: WKUserContentController, pageID: String) {
        guard L19GameMaps.applies(pageID: pageID) else { return }
        controller.addUserScript(WKUserScript(source: L19GameMaps.shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        controller.add(L19GameMapsRelay(), name: L19GameMaps.channel)
    }

    /// Safe to call when nothing was attached.
    static func detach(from controller: WKUserContentController) {
        controller.removeScriptMessageHandler(forName: L19GameMaps.channel)
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == L19GameMaps.channel, message.frameInfo.isMainFrame,
              let stop = L19GameMaps.stop(from: message.body) else { return }
        let now = Date()
        guard L19GameMaps.mayOpen(now: now, last: last) else { return }
        last = now
        #if canImport(MapKit)
        L19GameMaps.openInAppleMaps(stop)
        #endif
    }
}
#endif
