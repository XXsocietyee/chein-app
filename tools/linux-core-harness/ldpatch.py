import re
STUBS={
 "public static func relative(": 'return "\\(Int(value.timeIntervalSince(reference)))s"',
 "public static func duration(seconds": 'guard seconds.isFinite, seconds >= 0 else { return nil }; return "\\(Int(seconds) / 60) min"',
 "public static func distance(meters": 'guard meters.isFinite, meters >= 0 else { return nil }; return "\\(Int(meters)) m"',
 "public static func radius(meters": 'guard meters.isFinite, meters >= 0 else { return nil }; return "\\(Int(meters / 1000)) km"',
 "public static func speed(metersPerSecond": 'guard metersPerSecond.isFinite, metersPerSecond >= 0 else { return nil }; return "\\(metersPerSecond) m/s"',
 "public static func list(": 'items.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: ", ")',
 "public static func personName(": '[family, given].compactMap { $0 }.joined()',
}
def patch(text):
    for head, body in STUBS.items():
        i=text.find(head)
        if i<0: continue
        b=text.index("{\n", i)+2
        e=text.index("\n    }\n", b)
        text=text[:b]+"        // Linux harness stub (Darwin-only formatter)\n        "+body+text[e:]
    return text
