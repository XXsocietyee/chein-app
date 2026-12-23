import Foundation

/// 东西和零件的样子。网页是立体模型、没有现成的图，这里按同一份尺寸画正面，等正式的图来换。
/// 一行一笔：r 方块（中心 x、底 y、宽、高、圆角），o 椭圆（中心、半径），p 多边形，l 折线（粗细、各点），g 圆环（中心、半径、粗细）。
/// @spin @hand @key @open @shake 后面的几笔会动，两个数是绕着转的那一点；@ 回到不动的。单位和场地一样，脚底正中是 0，向上是正。
public struct SRPetModeArt: Equatable, Sendable {
    public enum Move: String, Sendable { case still, spin, hand, key, open, shake }
    public enum Shape: Equatable, Sendable {
        case block(x: Double, y: Double, width: Double, height: Double, radius: Double)
        case oval(x: Double, y: Double, rx: Double, ry: Double)
        case polygon([SRPetModePoint]), line([SRPetModePoint], width: Double), ring(x: Double, y: Double, r: Double, width: Double)
    }
    public struct Stroke: Equatable, Sendable { public var shape: Shape, color: String, move: Move, pivot: SRPetModePoint }
    public var strokes: [Stroke]

    static let colors: [Character: String] = [
        "b": "#d9a441", "i": "#2b2f36", "c": "#f2e6c8", "w": "#6d3f20", "s": "#d2c5a4", "k": "#9a4634", "g": "#1f6b45", "r": "#b3261e",
        "n": "#17181b", "t": "#5b6168", "z": "#17406e", "y": "#ffcf66", "l": "#7f9a3e", "m": "#b98a4f", "h": "#fbf4e2", "q": "#9fc0c4"
    ]

    /// 认不出的一笔就跳过，不崩。
    public init(_ text: String) {
        var out: [Stroke] = [], move = Move.still, pivot = SRPetModePoint(0, 0)
        for raw in text.split(whereSeparator: { $0 == ";" || $0 == "\n" }) {
            let words = raw.split(separator: " ").map { String($0) }
            guard let head = words.first else { continue }
            if head.hasPrefix("@") {
                move = Move(rawValue: String(head.dropFirst())) ?? .still
                pivot = words.count > 2 ? SRPetModePoint(Double(words[1]) ?? 0, Double(words[2]) ?? 0) : SRPetModePoint(0, 0)
                continue
            }
            guard words.count > 2, let key = words[1].first, let color = words[1].hasPrefix("#") ? words[1] : Self.colors[key] else { continue }
            let rest = words.dropFirst(2), n = rest.compactMap { Double($0) }
            let points: [SRPetModePoint] = rest.compactMap { w in let p = w.split(separator: ",").compactMap { Double($0) }; return p.count == 2 ? SRPetModePoint(p[0], p[1]) : nil }
            let shape: Shape
            switch head {
            case "r" where n.count >= 4: shape = .block(x: n[0], y: n[1], width: n[2], height: n[3], radius: n.count > 4 ? n[4] : 0.12)
            case "o" where n.count == 4: shape = .oval(x: n[0], y: n[1], rx: n[2], ry: n[3])
            case "g" where n.count == 4: shape = .ring(x: n[0], y: n[1], r: n[2], width: n[3])
            case "p" where points.count > 2: shape = .polygon(points)
            case "l" where points.count > 1 && !n.isEmpty: shape = .line(points, width: n[0])
            default: continue
            }
            out.append(Stroke(shape: shape, color: color, move: move, pivot: pivot))
        }
        strokes = out
    }

    /// 只拆一次，每帧直接用。
    private static let things: [SRPetModeThing: SRPetModeArt] = Dictionary(uniqueKeysWithValues: SRPetModeThing.allCases.map { ($0, SRPetModeArt(text($0))) })
    private static let parts: [SRPetModePart: SRPetModeArt] = Dictionary(uniqueKeysWithValues: SRPetModePart.allCases.map { ($0, SRPetModeArt(text($0))) })
    public static func of(_ thing: SRPetModeThing) -> SRPetModeArt { things[thing] ?? SRPetModeArt("") }
    public static func of(_ part: SRPetModePart) -> SRPetModeArt { parts[part] ?? SRPetModeArt("") }

    static func text(_ thing: SRPetModeThing) -> String {
        switch thing {
        case .gramo: "r w 0 0 6.4 .5;r w 0 .5 5.7 3.2;r w 0 3.7 6.2 .4;r #4a2712 0 1.2 4.3 1.9;o b -1.5 2.1 .16 .16;o b 0 2.1 .16 .16;o b 1.5 2.1 .16 .16;o n -.1 4.42 2.35 .34;o r -.1 4.5 .8 .13;l b .42 -2.1,4.1 -2.1,6 -1.6,6.7 -.9,6.8;p b -1.5,6.5 -.6,6.4 .4,7.4 2.5,8.3 3.2,9.9 1.6,11 -1.6,11.1 -3.6,10 -3.4,8.6 -1.9,7.6;o #7a5216 -.2 9.7 2.7 1.05;@spin 2.75 2.3;r b 3.4 2.14 1.3 .32;r b 4.05 .7 .28 1.75;r #5a2f16 4.35 .55 .9 .52 .2"
        case .telegraph: "r w 0 0 9.4 .8;r #5f3518 0 .78 8.8 .2;r #7a2a1c -1.8 .9 1.5 1.9;r b -1.8 2.75 1.72 .16;r #7a2a1c .2 .9 1.5 1.9;r b .2 2.75 1.72 .16;r b 0 .9 .5 2;r b 3.1 .9 .8 .8;r b -3.2 .9 .4 2.3;l n .24 -3.8,.9 -5.4,.4 -6.4,.2;@key 0 2.65;r b 0 2.48 7 .34;r n 3.1 2.85 1.9 .5 .2;o b -3.2 2.4 .24 .24;@open 0 0;o y -3.2 3.6 .5 .5"
        case .clock: "r s 0 0 6.4 1;r s 0 1 5.2 9.2;r #b9ad96 -1.5 1.4 .5 4;r #b9ad96 1.5 1.4 .5 4;r s 0 9.9 6 .6;r s -2.3 10.4 .6 3.2;r s 2.3 10.4 .6 3.2;r #4a4334 0 10.5 4 3;p #4d7f73 -3.3,13.5 3.3,13.5 1.3,15.2 .1,17.4 -.1,17.4 -1.3,15.2;g b 0 7.6 2.4 .4;o h 0 7.6 2.3 2.3;r i 0 9.3 .16 .4;r i 0 5.4 .16 .4;r i 1.9 7.52 .4 .16;r i -1.9 7.52 .4 .16;@shake 0 13.4;p b -.5,13.3 .5,13.3 .9,12 1.4,11.4 -1.4,11.4 -.9,12;@hand 0 7.6;r i 0 7.45 .24 2"
        case .rail: "r s 0 0 17 .7;r s 0 3.75 17 .7;r s -5.7 .7 .8 3;r s -3.8 .7 .8 3;r s -1.9 .7 .8 3;r s 1.9 .7 .8 3;r s 3.8 .7 .8 3;r s 5.7 .7 .8 3;r #c4b692 -7.6 0 1.7 5.2;r #c4b692 0 0 1.7 5.2;r #c4b692 7.6 0 1.7 5.2;r s -7.6 5.05 2.1 .5;r s 0 5.05 2.1 .5;r s 7.6 5.05 2.1 .5;r i -7.6 5.4 .36 3.6;r i 7.6 5.4 .36 3.6;o y -7.6 9.6 .8 .8;o y 7.6 9.6 .8 .8;r i -7.6 10.3 .7 .4;r i 7.6 10.3 .7 .4"
        case .portico: "r s 0 0 16 .5;r s 0 .5 15 .5;r #4a4334 0 1 13.6 8.8;r s -6 1.2 1.6 8.2;r s -2 1.2 1.6 8.2;r s 2 1.2 1.6 8.2;r s 6 1.2 1.6 8.2;r #c4b692 -6 1 2 .5;r #c4b692 -2 1 2 .5;r #c4b692 2 1 2 .5;r #c4b692 6 1 2 .5;r #c4b692 -6 9.1 2.3 .6;r #c4b692 -2 9.1 2.3 .6;r #c4b692 2 9.1 2.3 .6;r #c4b692 6 9.1 2.3 .6;r s 0 9.65 15.4 1.5;p #c4b692 -7.8,11.1 7.8,11.1 0,14.7;l b .24 0,11.4 0,13.7;o b 0 13.9 .3 .3;g b 0 12.3 .42 .16;l b .28 -1.5,13.8 0,13.3 1.5,13.8"
        case .camera: "l w .34 -.5,7 -1.8,0;l w .34 .5,7 1.8,0;l w .34 0,7 0,.2;r w 0 6.8 5 .4;r w 0 7.2 4.6 4.4;r n 0 7.7 3.7 3.4;r w 0 7.45 4 3.9 .2;o b 0 9.4 1.45 1.45;o #0b1420 0 9.4 .95 .95;o #4d7f93 -.3 9.75 .26 .26;r b 2.9 10.6 .24 1.6;o #e9e4d6 2.9 12.2 1 .9;o #ffffff 2.75 12.4 .3 .3"
        case .frame: "l w .4 -1.2,11.5 -3.4,0;l w .4 1.2,11.5 3.4,0;l w .4 0,11 0,.4;r w 0 3.8 9 7.2;r #f2dcb0 0 4.4 7.8 6;r #efc98d 0 6.4 7.8 1.8;r #7fa09c 0 4.4 7.8 1.7;r #8c6d4c 0 6.05 7.8 .5;r #8c6d4c 1.4 6.5 .8 1.5;p #8c6d4c .9,8 1.9,8 1.4,9.1;l h .1 -3,5.2 -2.2,5.2;l h .1 -.6,4.9 .3,4.9;l h .1 1.6,5.3 2.6,5.3;r w 0 3.35 9.6 .5;o b 0 11.3 .3 .3"
        case .mailbox: "r i 0 0 5.6 1 .3;r g 0 .9 4.7 8.6;p g -2.75,9.6 2.75,9.6 2.6,10.4 1.9,11.1 .8,11.6 -.8,11.6 -1.9,11.1 -2.6,10.4;r #185537 0 9.35 5.5 .5;r b 0 2.1 4.76 .2;r b 0 6.9 4.76 .2;r #0d2f1f 0 7.7 3 .75;r b 0 8.5 3.4 .2;r #267a50 0 2.7 2.7 3.8;r c 0 4.75 2.1 1.3;o b .9 3.5 .2 .2"
        case .sign: "r i 0 .3 .6 11;r i 0 0 2.4 .7 .3;o b 0 11.2 .45 .45;@spin 0 9.6;r z 3.2 8.6 8 2;g h 0 9.6 .2 .1;r h 2.4 9.7 3.8 .28;r h 1.9 9.15 2.8 .22;p h 5.4,9.05 6.4,9.6 5.4,10.15"
        case .gate: "r k -5 0 3.4 10;r k 5 0 3.4 10;r k 0 9.9 13.4 2.2;o k 0 12.5 3 3;r s 0 12.05 14 .5;r s -3 0 .7 8.4;r s 3 0 .7 8.4;r #4a4334 0 .3 5.4 8;r s 0 8.2 6.8 .8;r s 0 10.05 4.6 1.1;r s 0 0 6 .5;@open -2.6 0;r #241c17 -1.3 .7 2.6 7.4;@open 2.6 0;r #241c17 1.3 .7 2.6 7.4;@key 0 4.2;g b -.6 4.2 .42 .2;g b .6 4.2 .42 .2"
        case .tree: "p #8b7d64 -1.05,0 1.05,0 .62,7 -.62,7;l #8b7d64 .8 -.2,6.4 -1.9,9.2;l #8b7d64 .8 .2,6.4 2.1,9.4;@shake 0 6;o #5f7f33 1.5 12.7 2.1 2.1;o #b99a34 2.6 9.9 2.4 2.4;o #8aa544 -2.5 9.7 2.3 2.3;o l -1.2 12.6 2.1 2.1;o #6f8f3a 0 11 3 3;o #8aa544 .2 9.4 2.1 1.7"
        case .safe: "r i 0 .15 9.6 .7;r #2f3b3a 0 .7 9 9 .3;r #3d4c4a 0 1.3 7.8 7.8 .3;r b 0 8 3 .8;g b 2.1 5.4 1 .3;l b .18 1.1,5.4 3.1,5.4;l b .18 1.6,4.53 2.6,6.27;l b .18 1.6,6.27 2.6,4.53;@spin -1 5.4;o b -1 5.4 1.7 1.7;o i -1 5.4 1.25 1.25;r c -1 5.65 .24 .9;r i -1 6.75 .1 .28;r i -1 3.75 .1 .28;r i .35 5.35 .28 .1;r i -2.35 5.35 .28 .1"
        case .well: "p #9da39a -3.2,0 3.2,0 3,3 3.3,3.2 3.3,3.7 -3.3,3.7 -3.3,3.2 -3,3;r w -3.4 0 .6 9;r w 3.1 0 .6 9;l #c9b07a .16 0,8 0,4.4;p w -.8,3.2 .8,3.2 1.15,4.8 -1.15,4.8;r i 0 4.1 2.1 .16;p #57311a -4.8,9.4 4.8,9.4 2.6,11.4 -2.6,11.4;r w 0 7.8 6 1.2 .3;r #c9b07a 0 7.75 1.8 1.3 .3;@spin 3.8 8.4;r i 3.8 6.7 .24 1.8;r w 4.3 6.55 1.2 .4 .2"
        case .meter: "r i -1.6 9.6 .8 2.8;r i 1.6 9.6 .8 2.8;r t 0 .2 6.6 9.6 .4;o #dfeaec 0 7 2.9 2.9;g #474c53 0 7 2.95 .5;r h 0 7.2 3.6 1.7;r n -1.44 7.6 .55 .9;r n -.72 7.6 .55 .9;r n 0 7.6 .55 .9;r n .72 7.6 .55 .9;r n 1.44 7.6 .55 .9;r #d8dce0 0 6 3.6 .22;r r .8 6 .5 .22;@spin 0 2.4;o n 0 2.4 .85 .85;r c 0 2.4 .24 .85"
        case .radio: "l b .12 4.2,7.8 5.3,13;r i -4 0 .9 .5;r i 4 0 .9 .5;r w 0 .5 11 7.4 .5;r #3a2110 0 1.1 9.6 6.2 .3;g b -2 4 2.05 .28;o #c9b38a -2 4 2 2;l #8a7448 .12 -3.6,4.6 -.4,4.6;l #8a7448 .12 -3.9,4 -.1,4;l #8a7448 .12 -3.6,3.4 -.4,3.4;r #fff0c4 2.7 4.6 4 1.2;r #d6301f 2.7 4.7 .12 1;@spin 2.9 2.6;o b 2.9 2.6 1.05 1.05;r i 2.9 2.7 .2 .8"
        case .boat: "o #e4ddcc -1.6 13 1.1 .9;o #efe9db -.9 11.6 .8 .7;@shake 0 0;r n -.5 6.4 1.7 4;r r -.5 8.9 1.84 .9;r c .8 6.2 3.4 1.8;r c -.6 3.7 7.4 2.6;r w 0 3.45 13 .3;p #8e2f22 -7.4,3.5 -6.2,.3 5.4,.3 7.2,1.6 8.4,4.1 7.6,3.5;o #2a4a5a -3 5.1 .42 .42;o #2a4a5a -1.4 5.1 .42 .42;o #2a4a5a .2 5.1 .42 .42;o #2a4a5a 1.8 5.1 .42 .42"
        case .seal: "r #2c2f36 0 0 8.4 1 .3;o r 0 1.05 3.5 .3;@key 0 1.4;r r 0 1.15 4.5 .4;p w -2.2,1.5 2.2,1.5 2.2,3 1,3.8 .7,5.8 1.3,6.8 1.4,7.8 .8,8.6 -.8,8.6 -1.4,7.8 -1.3,6.8 -.7,5.8 -1,3.8 -2.2,3"
        case .crate: "r #5a3d1e 0 .5 7.6 4.9;r m 0 .6 8.4 1.4;r m 0 2.3 8.4 1.4;r m 0 4 8.4 1.4;r #a5763e -3.7 .4 .7 5;r #a5763e 3.7 .4 .7 5;r m 0 .1 8 .4;o i -3.7 1.3 .1 .1;o i 3.7 1.3 .1 .1;o i -3.7 4.7 .1 .1;o i 3.7 4.7 .1 .1"
        case .column: "r s 0 0 3 .6;r #c4b692 0 .55 2.8 .5 .2;p s -1.1,.9 1.1,.9 .95,9.8 -.95,9.8;l #b8ab93 .12 -.6,1.1 -.55,9.6;l #b8ab93 .12 -.2,1.1 -.18,9.6;l #b8ab93 .12 .2,1.1 .18,9.6;l #b8ab93 .12 .6,1.1 .55,9.6;p s -1,9.6 1,9.6 1.7,11.2 -1.7,11.2;g #c4b692 -1.3 10.9 .4 .2;g #c4b692 1.3 10.9 .4 .2;r s 0 11.2 3.3 .6"
        case .doll: "r b 0 0 5.5 .3;@shake 0 0;p r -2.5,.2 2.5,.2 3.3,2.6 3.3,4.2 2.76,5.4 -2.76,5.4 -3.3,4.2 -3.3,2.6;o #d8382c 0 7.2 2.76 3.2;r g 0 .2 5 1;r #e8b13a 0 5.15 5.5 .18;o #f3e3bd 0 3.2 1.5 1.4;o #c4261d 0 3.3 .7 .7;o y 0 3.3 .28 .28;o #e8b13a 0 7.4 1.75 2;o #f6dcc0 0 7.3 1.55 1.8;p #3a1d12 -1.4,8 -.9,8.9 0,9.1 .9,8.9 1.4,8 .4,8.4 -.4,8.4;o n -.55 7.3 .2 .26;o n .55 7.3 .2 .26;o #e8907f -.95 6.7 .28 .2;o #e8907f .95 6.7 .28 .2;o #c4261d 0 6.35 .24 .13"
        case .robot: "r r -1.4 0 2.1 .8;r r 1.4 0 2.1 .8;r i -1.4 .7 1.7 2.6;r i 1.4 .7 1.7 2.6;r #4f8fa8 0 3.1 5.4 5;r r 0 5.2 4 2.2;o b -1 6.3 .7 .7;r b 1 6.45 1.4 .3;r b 1 5.75 1.4 .3;r #4f8fa8 -3.3 4 1 3.6 .4;r #4f8fa8 3.3 4 1 3.6 .4;g r -3.3 3.6 .6 .36;g r 3.3 3.6 .6 .36;r i 0 11.7 .18 1;o r 0 13 .36 .36;r #4f8fa8 0 8.3 4.4 3.4 .4;g b -1 10.3 .86 .26;g b 1 10.3 .86 .26;r i 0 8.65 2 .5;@open 0 0;o y -1 10.3 .75 .75;o y 1 10.3 .75 .75;@spin 4.1 5.6;r b 4.3 5.4 1.4 .4;g b 5.2 6.35 .7 .36;g b 5.2 4.85 .7 .36"
        case .projector: "r w .4 2.2 7.4 .6;r i -2.4 0 .6 2.3;r i 3.2 0 .6 2.3;r #39464a .4 2.7 6.4 5.4 .3;r i 1.6 4.9 1.6 1.8;o b -.9 4.2 .35 .35;r b -3.7 4.6 2 2.1;r #bfe0f0 -4.75 4.8 .2 1.6;r i -1.6 7.4 .5 2.8;r i 2.6 7.4 .5 2;g b 3.1 9.6 2.2 .3;o #1a1614 3.1 9.6 2.1 2.1;o b 3.1 9.6 .5 .5;@open 0 0;p #fff0c0 -4.8,6.3 -4.8,4.9 -8.6,3.4 -8.6,7.8;@spin -2.1 10.4;g b -2.1 10.4 2.6 .3;o #1a1614 -2.1 10.4 2.5 2.5;o b -2.1 10.4 .5 .5;o #7a6a4a -.6 10.4 .42 .42;o #7a6a4a -1.64 11.83 .42 .42;o #7a6a4a -3.31 11.28 .42 .42;o #7a6a4a -3.31 9.52 .42 .42;o #7a6a4a -1.64 8.97 .42 .42"
        }
    }

    /// 零件画在 2.4 见方里，中心是 0。
    static func text(_ part: SRPetModePart) -> String {
        switch part {
        case .crank: "r b -.5 .38 1.1 .24;r b 0 -.65 .22 1.3;r #5a2f16 .42 -.76 .8 .42 .18"
        case .knob: "r b 0 -.8 .32 1.1;p n -.65,.05 .65,.05 .8,.45 -.8,.45;r n 0 .4 1.5 .2;o #3a3d45 0 .58 .62 .1"
        case .hand: "l i .22 .75,-.6 -.7,1;g i .42 -.55 .24 .16;p i -.45,.45 -1,1.25 -.2,.85;o b .42 -.55 .1 .1"
        case .rope: "g #b9935a 0 -.15 .72 .26;g #a37f49 .02 .02 .68 .22;g #b9935a 0 .18 .7 .24;l #b9935a .22 .6,.3 1,.5 .6,.85 .9,1.1"
        case .wing: "o b -.35 -.6 .24 .24;l b .24 -.3,-.5 -.5,.95;l b .24 -.25,-.5 0,.85;l b .24 -.2,-.5 .42,.65;l b .24 -.15,-.5 .75,.35;l b .24 -.15,-.55 .95,0"
        case .film: "r #3a2a1c .75 -.5 1.1 1;r h .45 .3 .14 .1;r h .75 .3 .14 .1;r h 1.05 .3 .14 .1;r h .45 -.4 .14 .1;r h .75 -.4 .14 .1;r h 1.05 -.4 .14 .1;r #d7a52c -.15 -.65 1.2 1.3;r i -.15 .6 1.32 .16;r i -.15 -.76 1.32 .16;r i -.15 .75 .32 .26"
        case .lens: "o b 0 0 .95 .95;o i 0 0 .8 .8;o #1d4460 0 0 .68 .68;o #5f9ab8 -.22 .24 .2 .14"
        case .stamp: "r h 0 -.65 1.95 1.3;r #2f7d6b 0 -.5 1.65 1;o #f7e7b4 0 0 .38 .38;g #2f7d6b 0 0 .22 .09"
        case .key: "g b -.55 .6 .42 .22;l b .22 -.3,.3 .8,-.9;l b .2 .8,-.9 1.1,-.6;l b .2 .5,-.55 .75,-.3"
        case .ring: "o b 0 .6 .36 .36;g b 0 -.15 .62 .22"
        case .leaf: "p #c9862c -.5,-.85 .3,-.7 .85,-.05 .8,.6 .5,1 0,.85 -.7,.45 -.95,-.2;l #7a4a16 .08 -.7,-1.1 .4,.8;l #7a4a16 .05 -.2,-.25 .5,-.1;l #7a4a16 .05 0,.15 -.55,.25"
        case .bulb: "o y 0 .35 .68 .68;o #fff6d8 -.2 .55 .2 .2;p #fff2c0 -.4,-.1 .4,-.1 .3,-.3 -.3,-.3;r #b9bec4 0 -.75 .62 .5;r #8e949b 0 -.62 .66 .08;r #8e949b 0 -.45 .66 .08;r i 0 -.9 .26 .16"
        case .bucket: "g i 0 .5 .72 .08;p w -.5,-.75 .5,-.75 .78,.55 -.78,.55;r i 0 .1 1.36 .12;r i 0 -.5 1.12 .12"
        case .brush: "l w .22 .85,1.1 -.25,-.2;p n -.4,-.05 -.12,-.3 -.55,-.75 -1,-1.05 -.7,-.45"
        case .coin: "o b 0 0 .85 .85;o #b9862c 0 0 .7 .7;o b 0 0 .64 .64;r i 0 -.18 .36 .36"
        case .windkey: "r b 0 -1.2 .26 1.4;g b -.42 .45 .42 .24;g b .42 .45 .42 .24"
        case .needle: "l #c9ced3 .1 .15,.1 -.55,-1;r b .3 .1 .6 .55 .1"
        }
    }
}
