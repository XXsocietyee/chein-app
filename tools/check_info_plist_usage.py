#!/usr/bin/env python3
"""Info.plist purpose strings and ATS gate (source only, Linux).

For every protected resource the Release app touches, the matching usage key must be declared
(Config/Info.plist or an INFOPLIST_KEY_ in Config/Base.xcconfig), be specific (long enough, says
what it is used for, no generic boilerplate) and be localised in Resources/InfoPlist.xcstrings for
both en and zh-Hans with the en value equal to the declared base string. A usage key whose API is
no longer used fails too (App Review 5.1.1 asks for no unused permission strings), and App
Transport Security exceptions are not allowed at all.

API use is read from the Release Swift projection (tools/check_release_excludes.py).
Exit 0 on PASS, 1 on any finding.
"""
from __future__ import annotations

import json
import plistlib
import re
import sys
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
ROOT = TOOLS_DIR.parent
sys.path.insert(0, str(TOOLS_DIR))

from check_release_excludes import release_active, release_swift_sources  # noqa: E402

# usage key -> API patterns that need it. `None` means the key is never allowed.
USAGE_APIS: dict[str, str | None] = {
    "NSCameraUsageDescription": r"AVCaptureDevice\b|AVCaptureSession\b|DataScannerViewController|sourceType\s*=\s*\.camera|ARSession\b|ARView\b|ARSCNView\b",
    "NSMicrophoneUsageDescription": r"AVAudioRecorder\b|\.inputNode\b|requestRecordPermission|AVAudioApplication\.requestRecordPermission|\.playAndRecord\b|category\(\.record\b|setCategory\(\.record\b",
    "NSLocationWhenInUseUsageDescription": r"requestWhenInUseAuthorization|CLLocationUpdate\b|startUpdatingLocation|requestLocation\(\)",
    "NSMotionUsageDescription": r"CMPedometer\b|CMMotionActivityManager\b|CMAltimeter\b",
    "NSPhotoLibraryAddUsageDescription": r"requestAuthorization\(for:\s*\.addOnly\)|UIImageWriteToSavedPhotosAlbum|PHAssetCreationRequest|PHAssetChangeRequest",
    "NSPhotoLibraryUsageDescription": r"requestAuthorization\(for:\s*\.readWrite\)|PHAsset\.fetch|PHPhotoLibrary\.requestAuthorization\s*\{",
    "NSSpeechRecognitionUsageDescription": r"SFSpeechRecognizer\b",
    "NSContactsUsageDescription": r"CNContactStore\b",
    "NSCalendarsFullAccessUsageDescription": r"requestFullAccessToEvents|requestAccess\(to:\s*\.event",
    "NSCalendarsWriteOnlyAccessUsageDescription": r"requestWriteOnlyAccessToEvents",
    "NSRemindersFullAccessUsageDescription": r"requestFullAccessToReminders|requestAccess\(to:\s*\.reminder",
    "NSBluetoothAlwaysUsageDescription": r"CBCentralManager\b|CBPeripheralManager\b",
    "NSFaceIDUsageDescription": r"evaluatePolicy\(|deviceOwnerAuthenticationWithBiometrics",
    "NFCReaderUsageDescription": r"NFCNDEFReaderSession\b|NFCTagReaderSession\b",
    "NSHealthShareUsageDescription": r"HKHealthStore\b",
    "NSLocalNetworkUsageDescription": r"NWBrowser\b|NetServiceBrowser\b|MCNearbyServiceBrowser\b|MCNearbyServiceAdvertiser\b|MCSession\b",
    # Background location stays when-in-use (see tools/archive_unsigned.py); Always is never asked.
    "NSLocationAlwaysAndWhenInUseUsageDescription": None,
    "NSLocationAlwaysUsageDescription": None,
    # No tracking (PrivacyInfo.xcprivacy NSPrivacyTracking = false).
    "NSUserTrackingUsageDescription": None,
}
# City play (owner 12-22): features compiled only in Debug (CityPlaySwitch). Their keys are declared only with
# `[config=Debug]` in Config/Base.xcconfig or in Config/Info.Debug.plist, never in the Release Info.plist.
DEBUG_ONLY_KEYS = ("NSSpeechRecognitionUsageDescription", "NSLocalNetworkUsageDescription", "NSBonjourServices")
DEBUG_PLIST_EXTRA = ("NSBonjourServices",)
ATS_KEYS = (
    "NSAppTransportSecurity",
    "NSAllowsArbitraryLoads",
    "NSAllowsArbitraryLoadsForMedia",
    "NSAllowsArbitraryLoadsInWebContent",
    "NSAllowsLocalNetworking",
    "NSExceptionDomains",
    "NSExceptionAllowsInsecureHTTPLoads",
)
GENERIC = re.compile(
    r"^(?:this app|the app|we|app)\s+(?:needs|requires|uses|wants)\s+(?:access\s+to\s+)?(?:your\s+)?\w+\.?$|"
    r"needs? (?:your )?permission\.?$|^\s*(?:camera|microphone|location|photos?)\s*(?:access)?\.?\s*$",
    re.I)
MIN_EN, MIN_ZH = 40, 15
# A plain-http literal to a real host would need an ATS exception.
HTTP_LITERAL = re.compile(r'"http://(?!localhost\b|127\.|invalid\.example\b|www\.w3\.org/|tmp/|usr/)[A-Za-z0-9]')


def declared_usage(root: Path) -> dict[str, str]:
    keys: dict[str, str] = {}
    info = plistlib.loads((root / "Config/Info.plist").read_bytes())
    for key, value in info.items():
        if key.endswith("UsageDescription") or key in USAGE_APIS:
            keys[key] = value
    for line in (root / "Config/Base.xcconfig").read_text(encoding="utf-8").splitlines():
        m = re.match(r"\s*INFOPLIST_KEY_(\w+)\s*=\s*(.*)$", line)
        if m and (m.group(1).endswith("UsageDescription") or m.group(1) in USAGE_APIS):
            keys[m.group(1)] = m.group(2).strip()
    return keys


def debug_only_failures(root: Path, catalog: dict) -> list[str]:
    """Debug-only keys stay out of the Release Info.plist; the Debug plist adds only what it is allowed to."""
    failures: list[str] = []
    info = plistlib.loads((root / "Config/Info.plist").read_bytes())
    base = (root / "Config/Base.xcconfig").read_text(encoding="utf-8")
    debug_values: dict[str, str] = {}
    for line in base.splitlines():
        m = re.match(r"\s*INFOPLIST_KEY_(\w+)(\[config=Debug\])?\s*=\s*(.*)$", line)
        if m and m.group(1) in DEBUG_ONLY_KEYS:
            if not m.group(2):
                failures.append(f"{m.group(1)} is Debug only: declare it with [config=Debug] in Config/Base.xcconfig")
            else:
                debug_values[m.group(1)] = m.group(3).strip()
    for key in DEBUG_ONLY_KEYS:
        if key in info:
            failures.append(f"{key} is Debug only and must not be in Config/Info.plist (the Release Info.plist)")
    debug_plist = root / "Config/Info.Debug.plist"
    if debug_plist.is_file():
        debug_info = plistlib.loads(debug_plist.read_bytes())
        extra = {k: v for k, v in debug_info.items() if k not in info}
        if set(extra) - set(DEBUG_PLIST_EXTRA):
            failures.append(f"Config/Info.Debug.plist adds keys that are not Debug only: {sorted(set(extra) - set(DEBUG_PLIST_EXTRA))}")
        if {k: v for k, v in debug_info.items() if k in info} != info or len(debug_info) - len(extra) != len(info):
            failures.append("Config/Info.Debug.plist must be Config/Info.plist plus the Debug-only keys (it drifted)")
        if "INFOPLIST_FILE[config=Debug] = Config/Info.Debug.plist" not in base:
            failures.append("Config/Base.xcconfig must point only the Debug configuration at Config/Info.Debug.plist")
    for key, value in sorted(debug_values.items()):
        entry = catalog.get(key, {}).get("localizations", {})
        for lang, minimum in (("en", MIN_EN), ("zh-Hans", MIN_ZH)):
            text = entry.get(lang, {}).get("stringUnit", {}).get("value", "")
            if len(text) < minimum or GENERIC.search(text):
                failures.append(f"{key}: Debug text needs a specific {lang} localisation in Resources/InfoPlist.xcstrings")
        if entry.get("en", {}).get("stringUnit", {}).get("value") not in (None, value):
            failures.append(f"{key}: en catalog value differs from the Debug base string")
    return failures


def used_apis(root: Path) -> dict[str, list[str]]:
    patterns = {k: re.compile(v) for k, v in USAGE_APIS.items() if v}
    hits: dict[str, list[str]] = {k: [] for k in patterns}
    sources, _ = release_swift_sources(root)
    for rel in sources:
        path = root / rel
        if not path.is_file():
            continue
        active, _ = release_active(path.read_text(encoding="utf-8", errors="replace"))
        for number, code, _raw in active:
            for key, pattern in patterns.items():
                if len(hits[key]) < 3 and pattern.search(code):
                    hits[key].append(f"{rel}:{number}")
    return {k: v for k, v in hits.items() if v}


def check(root: Path = ROOT) -> list[str]:
    failures: list[str] = []
    declared = declared_usage(root)
    used = used_apis(root)
    catalog = json.loads((root / "Resources/InfoPlist.xcstrings").read_text(encoding="utf-8"))["strings"]
    failures.extend(debug_only_failures(root, catalog))

    for key, where in sorted(used.items()):
        if key not in declared:
            failures.append(f"{key} is missing but the API is used at {', '.join(where)}")
    for key, value in sorted(declared.items()):
        if USAGE_APIS.get(key, "") is None:
            failures.append(f"{key} must not be declared")
            continue
        if key in USAGE_APIS and key not in used:
            failures.append(f"{key} is declared but no Release code uses the matching API (unused permission string)")
        if len(value) < MIN_EN or GENERIC.search(value) or "$(" in value:
            failures.append(f"{key}: base string is empty, generic or too short to say what it is used for: {value!r}")
        entry = catalog.get(key, {}).get("localizations", {})
        for lang, minimum in (("en", MIN_EN), ("zh-Hans", MIN_ZH)):
            unit = entry.get(lang, {}).get("stringUnit", {})
            text = unit.get("value", "")
            if not text:
                failures.append(f"{key}: no {lang} localisation in Resources/InfoPlist.xcstrings")
            elif unit.get("state") not in (None, "translated") or len(text) < minimum or GENERIC.search(text):
                failures.append(f"{key}: {lang} localisation is not a finished, specific translation: {text!r}")
        en = entry.get("en", {}).get("stringUnit", {}).get("value")
        if en and en != value:
            failures.append(f"{key}: en catalog value differs from the declared base string")

    # ATS: no exception keys anywhere the Info.plist is assembled from.
    blobs = {
        "Config/Info.plist": (root / "Config/Info.plist").read_text(encoding="utf-8"),
        **({"Config/Info.Debug.plist": (root / "Config/Info.Debug.plist").read_text(encoding="utf-8")}
           if (root / "Config/Info.Debug.plist").is_file() else {}),
        "Questify.xcodeproj/project.pbxproj": (root / "Questify.xcodeproj/project.pbxproj").read_text(encoding="utf-8"),
    }
    for p in sorted((root / "Config").glob("*.xcconfig")):
        blobs[str(p.relative_to(root))] = p.read_text(encoding="utf-8")
    for p in (root / "LiveActivityWidget/Info.plist",):
        if p.exists():
            blobs[str(p.relative_to(root))] = p.read_text(encoding="utf-8")
    for name, text in blobs.items():
        for key in ATS_KEYS:
            if key in text:
                failures.append(f"{name}: App Transport Security exception {key} is not allowed")

    sources, _ = release_swift_sources(root)
    for rel in sources:
        path = root / rel
        if not path.is_file():
            continue
        active, _ = release_active(path.read_text(encoding="utf-8", errors="replace"))
        for number, code, _raw in active:
            if HTTP_LITERAL.search(code):
                failures.append(f"{rel}:{number}: plain-http URL literal in Release code would need an ATS exception")
    return failures


def main() -> int:
    failures = check(ROOT)
    if failures:
        print("FAIL Info.plist usage strings / ATS:")
        for item in failures:
            print("  -", item)
        return 1
    keys = ", ".join(sorted(k.replace("UsageDescription", "") for k in declared_usage(ROOT)))
    print(f"PASS Info.plist usage strings: {keys} each used, specific and localised en + zh-Hans; no ATS exceptions")
    return 0


if __name__ == "__main__":
    sys.exit(main())
