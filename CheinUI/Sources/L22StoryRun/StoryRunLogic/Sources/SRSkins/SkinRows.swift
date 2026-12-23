import SRCore

// 二十套的数值。每一格都由 SkinTests 和 web-skins.json 逐项比对，要改先改网页再重读。
extension Skin {
    struct Row {
        var ground: UInt32, ink: UInt32, dim: UInt32, mute: UInt32, accent: UInt32, accent2: UInt32, line: RGBA, glass: RGBA
        var card: UInt32, panel: UInt32, control: UInt32, proceed: UInt32, isLight: Bool
        var die: Die, won: Die, lost: Die, unlit: UInt32, shade: Double
        var floor: Floor, sky: [UInt32]
    }

    static func row(_ look: Look, _ palette: Palette) -> Row {
        switch (look, palette) {
        case (.stardust, .standard): Row(
            ground: 0x0a0a0a, ink: 0xf2f2f0, dim: 0xb1b1b0, mute: 0x9aa0aa, accent: 0xe9e2d0, accent2: 0x9aa0aa, line: RGBA(0xf2f2f0, 0.14), glass: RGBA(0xf2f2f0, 0.08),
            card: 0x1d1d1c, panel: 0x2a2a2a, control: 0x343433, proceed: 0xf5f5f4, isLight: false,
            die: Die(0xe6e9ef, 0xffffff, 0xffffff, 0xd5d9e1, 0x8d95a6), won: Die(0xe6e9ef, 0x12883b, 0x7acc9a, 0xd5d9e1, 0x7acc9a), lost: Die(0xe6e9ef, 0xe0251b, 0xf48986, 0xd5d9e1, 0xf48986), unlit: 0xffffff, shade: 0.555,
            floor: Floor(0x131416, lit: 0xeeeae0, ink: 0xf2f2f0, pool: 0.27, isLight: false), sky: [0x0c0c0c, 0x161719, 0x1b1c1f, 0x131315, 0x101011])
        case (.stardust, .red): Row(
            ground: 0x2a0e12, ink: 0xfff4f5, dim: 0xc3b4b5, mute: 0xe0aab1, accent: 0xffb8ac, accent2: 0xe0aab1, line: RGBA(0xfff4f5, 0.14), glass: RGBA(0xfff4f5, 0.08),
            card: 0x3b2024, panel: 0x482e32, control: 0x50373b, proceed: 0xfff7f8, isLight: false,
            die: Die(0xb3322b, 0xffeadf, 0xffb9a4, 0xbf534d, 0xffb9a4), won: Die(0xf3f1ed, 0x12883b, 0x80cf99, 0xe0e0e0, 0x80cf99), lost: Die(0xf3f1ed, 0xe0251b, 0xfa8d85, 0xe0e0e0, 0xfa8d85), unlit: 0xffeadf, shade: 0.8,
            floor: Floor(0x31171d, lit: 0xffd6d1, ink: 0xfff4f5, pool: 0.27, isLight: false), sky: [0x2c1014, 0x33191f, 0x371f26, 0x31171d, 0x2f1418])
        case (.stardust, .yellow): Row(
            ground: 0x2a2208, ink: 0xfffbef, dim: 0xc3beae, mute: 0xdfcd9a, accent: 0xf2d58a, accent2: 0xdfcd9a, line: RGBA(0xfffbef, 0.14), glass: RGBA(0xfffbef, 0.08),
            card: 0x3b331a, panel: 0x484028, control: 0x504932, proceed: 0xfffcf3, isLight: false,
            die: Die(0xe2ad35, 0x2b1d05, 0xfff0bf, 0xe7ba55, 0xfff0bf), won: Die(0xf3f1ed, 0x12883b, 0x80cf99, 0xe0e0e0, 0x80cf99), lost: Die(0xf3f1ed, 0xe0251b, 0xfa8d85, 0xe0e0e0, 0xfa8d85), unlit: 0x2b1d05, shade: 0.8,
            floor: Floor(0x312a14, lit: 0xf9e8bd, ink: 0xfffbef, pool: 0.27, isLight: false), sky: [0x2c240a, 0x332d16, 0x37311d, 0x312a13, 0x2f270f])
        case (.stardust, .blue): Row(
            ground: 0x0e1914, ink: 0xf2f4ef, dim: 0xb5c1b9, mute: 0xa6b4ab, accent: 0xdce8d2, accent2: 0xa6b4ab, line: RGBA(0xf2f4ef, 0.14), glass: RGBA(0xf2f4ef, 0.08),
            card: 0x202b26, panel: 0x2d3732, control: 0x37413c, proceed: 0xf5f7f3, isLight: false,
            die: Die(0x1f6a5a, 0xe6fff6, 0x9fe3cf, 0x438274, 0x9fe3cf), won: Die(0xf3f1ed, 0x12883b, 0x80cf99, 0xe0e0e0, 0x80cf99), lost: Die(0xf3f1ed, 0xe0251b, 0xfa8d85, 0xe0e0e0, 0xfa8d85), unlit: 0xe6fff6, shade: 0.8,
            floor: Floor(0x17221f, lit: 0xe7eee1, ink: 0xf2f4ef, pool: 0.27, isLight: false), sky: [0x101b16, 0x192421, 0x1e2928, 0x17221f, 0x141f1a])
        case (.stardust, .white): Row(
            ground: 0xf5f6f8, ink: 0x111318, dim: 0x515357, mute: 0x575e6c, accent: 0x111318, accent2: 0x575e6c, line: RGBA(0x111318, 0.14), glass: RGBA(0x111318, 0.08),
            card: 0xe3e4e6, panel: 0xd5d6d9, control: 0xcccdd0, proceed: 0x0e0e0f, isLight: true,
            die: Die(0x1b1c21, 0xffffff, 0x8a8f9c, 0x3f4045, 0x8a8f9c), won: Die(0x1b1c21, 0x22b455, 0x1f703e, 0x3f4045, 0x1f703e), lost: Die(0x1b1c21, 0xff3b30, 0x982d29, 0x3f4045, 0x982d29), unlit: 0xffffff, shade: 0.8,
            floor: Floor(0xe6e8eb, lit: 0xfffcf4, ink: 0x111318, pool: 0.22, isLight: true), sky: [0xf3f4f6, 0xe8e9ec, 0xe1e2e6, 0xeaebee, 0xeeeff1])
        case (.paper, .standard): Row(
            ground: 0x1c1a18, ink: 0xeee6d2, dim: 0xc8bfa8, mute: 0xbdb299, accent: 0xd9a93f, accent2: 0xa89c80, line: RGBA(0xeee6d2, 0.14), glass: RGBA(0xeee6d2, 0.08),
            card: 0x2a2724, panel: 0x302c28, control: 0x3a3631, proceed: 0xf2ecdd, isLight: false,
            die: Die(0x17130f, 0xe4b850, 0xb98f35, 0x3c3935, 0xb98f35), won: Die(0x17130f, 0x22b455, 0x1d6c36, 0x3c3935, 0x1d6c36), lost: Die(0x17130f, 0xff3b30, 0x972921, 0x3c3935, 0x972921), unlit: 0xe4b850, shade: 0.8,
            floor: Floor(0x262421, lit: 0xffce8a, ink: 0xeee6d2, pool: 0.27, isLight: false), sky: [0x232120, 0x272623, 0x292724, 0x252321, 0x252321])
        case (.paper, .red): Row(
            ground: 0xf2ead8, ink: 0x2a2420, dim: 0x5e554e, mute: 0x5d524c, accent: 0xb02c24, accent2: 0x5d524c, line: RGBA(0xb02c24, 0.22), glass: RGBA(0x2a2420, 0.06),
            card: 0xf6f0e2, panel: 0xf7f1e4, control: 0xe4dccb, proceed: 0x1a1613, isLight: true,
            die: Die(0xb23a2a, 0xfff1dc, 0xffc7ae, 0xbe5a4c, 0xffc7ae), won: Die(0xf3f1ed, 0x12883b, 0x80cf99, 0xe0e0e0, 0x80cf99), lost: Die(0xf3f1ed, 0xe0251b, 0xfa8d85, 0xe0e0e0, 0xfa8d85), unlit: 0xfff1dc, shade: 0.8,
            floor: Floor(0xe8e1d0, lit: 0xfffcf4, ink: 0x2a2420, pool: 0.22, isLight: true), sky: [0xeee6d5, 0xede5d5, 0xeae2d2, 0xe6decd, 0xe5decd])
        case (.paper, .yellow): Row(
            ground: 0xe4d0a6, ink: 0x2e2416, dim: 0x55462e, mute: 0x47381f, accent: 0x8a2b1c, accent2: 0x55442b, line: RGBA(0x2e2416, 0.16), glass: RGBA(0x2e2416, 0.08),
            card: 0xead8b2, panel: 0xedddba, control: 0xd6c196, proceed: 0x1b160e, isLight: true,
            die: Die(0xf6ebcf, 0x5a2c16, 0xa9824f, 0xe2dbc7, 0xa9824f), won: Die(0xf6ebcf, 0x12883b, 0x81cd8c, 0xe2dbc7, 0x81cd8c), lost: Die(0xf6ebcf, 0xe0251b, 0xfb8a78, 0xe2dbc7, 0xfb8a78), unlit: 0x5a2c16, shade: 0.8,
            floor: Floor(0xd8c7a2, lit: 0xfffcf4, ink: 0x2e2416, pool: 0.22, isLight: true), sky: [0xdbc9a3, 0xddcba7, 0xddcba7, 0xd9c8a3, 0xd6c59f])
        case (.paper, .blue): Row(
            ground: 0xd2b286, ink: 0x1e140a, dim: 0x2a1e12, mute: 0x2a1e12, accent: 0x8e2a1e, accent2: 0x2a1e12, line: RGBA(0x2a1e12, 0.16), glass: RGBA(0x2a1e12, 0.08),
            card: 0xbc9a70, panel: 0xc2a27a, control: 0xa5845c, proceed: 0x140f09, isLight: true,
            die: Die(0x27405f, 0xf3e7cd, 0xa9bcd2, 0x4a5f79, 0xa9bcd2), won: Die(0x27405f, 0x22b455, 0x24805a, 0x4a5f79, 0x24805a), lost: Die(0x27405f, 0xff3b30, 0x9e3d45, 0x4a5f79, 0x9e3d45), unlit: 0xf3e7cd, shade: 0.8,
            floor: Floor(0xccaf87, lit: 0xfffcf4, ink: 0x1e140a, pool: 0.22, isLight: true), sky: [0xcfb187, 0xd0b289, 0xd0b38a, 0xccae86, 0xc8ab83])
        case (.paper, .white): Row(
            ground: 0xf4f0e6, ink: 0x1f1c18, dim: 0x5a554d, mute: 0x5f5950, accent: 0xb0302a, accent2: 0x5f5950, line: RGBA(0x1f1c18, 0.12), glass: RGBA(0x1f1c18, 0.06),
            card: 0xf8f5ee, panel: 0xfaf7f1, control: 0xe6e1d6, proceed: 0x15120f, isLight: true,
            die: Die(0x26231f, 0xf4ecdb, 0xa59a86, 0x494643, 0xa59a86), won: Die(0x26231f, 0x22b455, 0x24733d, 0x494643, 0x24733d), lost: Die(0x26231f, 0xff3b30, 0x9d3028, 0x494643, 0x9d3028), unlit: 0xf4ecdb, shade: 0.8,
            floor: Floor(0xe5e1d9, lit: 0xfffcf4, ink: 0x1f1c18, pool: 0.22, isLight: true), sky: [0xece8df, 0xebe7df, 0xe8e5dd, 0xe5e1d9, 0xe2ded6])
        case (.survival, .standard): Row(
            ground: 0x0e1012, ink: 0xe4e7e9, dim: 0xd2d5d7, mute: 0xcaced2, accent: 0xff8a3d, accent2: 0x8e959a, line: RGBA(0xe4e7e9, 0.14), glass: RGBA(0xe4e7e9, 0.08),
            card: 0x1f2123, panel: 0x2c2e30, control: 0x353739, proceed: 0xebedef, isLight: false,
            die: Die(0x373c43, 0xffd54a, 0x98a1ab, 0x575b61, 0x98a1ab), won: Die(0x373c43, 0x22b455, 0x2b7e4d, 0x575b61, 0x2b7e4d), lost: Die(0x373c43, 0xff3b30, 0xa53b39, 0x575b61, 0xa53b39), unlit: 0xffd54a, shade: 0.8,
            floor: Floor(0x0c111f, lit: 0xd1ddea, ink: 0xe4e7e9, pool: 0.22, isLight: false, wet: 1, rain: 1), sky: [0x38425a, 0x20283b, 0x0e1424, 0x0b101e, 0x090d18])
        case (.survival, .red): Row(
            ground: 0x1c0a0a, ink: 0xf3e3e0, dim: 0xead9d6, mute: 0xead9d6, accent: 0x7fe6c4, accent2: 0xb08a86, line: RGBA(0xf3e3e0, 0.14), glass: RGBA(0xf3e3e0, 0.08),
            card: 0x2d1b1b, panel: 0x3a2828, control: 0x433131, proceed: 0xf6eae8, isLight: false,
            die: Die(0x9a4a28, 0xffe6c9, 0xe9a37b, 0xaa674a, 0xe9a37b), won: Die(0xf3f1ed, 0x12883b, 0x80cf99, 0xe0e0e0, 0x80cf99), lost: Die(0xf3f1ed, 0xe0251b, 0xfa8d85, 0xe0e0e0, 0xfa8d85), unlit: 0xffe6c9, shade: 0.8,
            floor: Floor(0x384f67, lit: 0xd9dbe6, ink: 0xf3e3e0, pool: 0.22, isLight: false, wet: 0.8, rain: 0.55), sky: [0x97a4b3, 0x677a8e, 0x405871, 0x384f66, 0x31475d])
        case (.survival, .yellow): Row(
            ground: 0x2a1d0c, ink: 0xfff2dc, dim: 0xede0cb, mute: 0xf0dfc3, accent: 0x8fd3ff, accent2: 0xcdb38a, line: RGBA(0xfff2dc, 0.14), glass: RGBA(0xfff2dc, 0.08),
            card: 0x3b2e1d, panel: 0x483b29, control: 0x504331, proceed: 0xfff5e5, isLight: false,
            die: Die(0xc98f45, 0x23170a, 0xffe0ad, 0xd2a163, 0xffe0ad), won: Die(0xf3f1ed, 0x12883b, 0x80cf99, 0xe0e0e0, 0x80cf99), lost: Die(0xf3f1ed, 0xe0251b, 0xfa8d85, 0xe0e0e0, 0xfa8d85), unlit: 0x0b0804, shade: 0.8,
            floor: Floor(0x4f6e9c, lit: 0xdfe2e4, ink: 0xfff2dc, pool: 0.22, isLight: false, wet: 0.25, sun: 1), sky: [0x5776a2, 0x3c6196, 0x395e92, 0x52719e, 0x6a83a8])
        case (.survival, .blue): Row(
            ground: 0x111a14, ink: 0xeaf0e6, dim: 0xd6ddd2, mute: 0xd1d9cd, accent: 0xffb35c, accent2: 0x95a392, line: RGBA(0xeaf0e6, 0.14), glass: RGBA(0xeaf0e6, 0.08),
            card: 0x232b25, panel: 0x2f3831, control: 0x38413a, proceed: 0xeff4ec, isLight: false,
            die: Die(0x27475f, 0xeef8ff, 0x9cc3dc, 0x4a6479, 0x9cc3dc), won: Die(0x27475f, 0x22b455, 0x24835a, 0x4a6479, 0x24835a), lost: Die(0x27475f, 0xff3b30, 0x9e4045, 0x4a6479, 0x9e4045), unlit: 0xeef8ff, shade: 0.8,
            floor: Floor(0x465870, lit: 0xd4e1e9, ink: 0xeaf0e6, pool: 0.22, isLight: false, snow: 1), sky: [0xbfc6d0, 0x919cac, 0x4f6077, 0x46576f, 0x3e5068])
        case (.survival, .white): Row(
            ground: 0xe3e9ee, ink: 0x14202b, dim: 0x4b555f, mute: 0x3b4753, accent: 0xd4561e, accent2: 0x475663, line: RGBA(0x14202b, 0.14), glass: RGBA(0x14202b, 0.08),
            card: 0xd2d9de, panel: 0xc6cdd3, control: 0xbec5cb, proceed: 0x101418, isLight: true,
            die: Die(0xa3a9ac, 0x14181a, 0xe8ecee, 0xb2b7b9, 0xe8ecee), won: Die(0xf3f1ed, 0x12883b, 0x80cf99, 0xe0e0e0, 0x80cf99), lost: Die(0xf3f1ed, 0xe0251b, 0xfa8d85, 0xe0e0e0, 0xfa8d85), unlit: 0x14181a, shade: 0.8,
            floor: Floor(0xacafac, lit: 0xfffcf4, ink: 0xffffff, pool: 0.22, isLight: true, wet: 0.45), sky: [0xb7b5ab, 0xb6b6af, 0xb5b7b3, 0xa9aca9, 0xa3a9a5])
        case (.cyber, .standard): Row(
            ground: 0x0b0b0f, ink: 0xecebe4, dim: 0xbebebf, mute: 0xbebebf, accent: 0xf3e600, accent2: 0x24e0e8, line: RGBA(0xecebe4, 0.14), glass: RGBA(0xecebe4, 0.08),
            card: 0x1d1d20, panel: 0x2b2a2d, control: 0x1d1d20, proceed: 0xf1f0eb, isLight: false,
            die: Die(0x12151d, 0xff7bcb, 0x5fe3ff, 0x383a41, 0x5fe3ff), won: Die(0x12151d, 0x22b455, 0x1b6c3c, 0x383a41, 0x1b6c3c), lost: Die(0x12151d, 0xff3b30, 0x942a27, 0x383a41, 0x942a27), unlit: 0xff7bcb, shade: 0.8,
            floor: Floor(0x07080c, lit: 0xb0e8e5, ink: 0xecebe4, pool: 0.22, isLight: false, wet: 1, neon: 1), sky: [0x07070b, 0x07080c])
        case (.cyber, .red): Row(
            ground: 0x2a2442, ink: 0xfff1ec, dim: 0xe4d2d8, mute: 0xe4d2d8, accent: 0xff9e7a, accent2: 0x8fb8ff, line: RGBA(0xfff1ec, 0.14), glass: RGBA(0xfff1ec, 0.08),
            card: 0x352e52, panel: 0x3f3860, control: 0x352e52, proceed: 0xfff5f1, isLight: false,
            die: Die(0x331628, 0xff9dba, 0xff5f8f, 0x543b4a, 0xff5f8f), won: Die(0x331628, 0x22b455, 0x2a6d41, 0x543b4a, 0x2a6d41), lost: Die(0x331628, 0xff3b30, 0xa32a2c, 0x543b4a, 0xa32a2c), unlit: 0xff9dba, shade: 0.8,
            floor: Floor(0x181629, lit: 0xdde0f2, ink: 0xfff1ec, pool: 0.22, isLight: false, wet: 0.7, neon: 0.7), sky: [0x171527, 0x181629])
        case (.cyber, .yellow): Row(
            ground: 0x2a1712, ink: 0xffebdd, dim: 0xe9c8b6, mute: 0xe9c8b6, accent: 0xffb347, accent2: 0xff6583, line: RGBA(0xffebdd, 0.14), glass: RGBA(0xffebdd, 0.08),
            card: 0x3a231c, panel: 0x462c24, control: 0x3a231c, proceed: 0xfff0e6, isLight: false,
            die: Die(0x35200f, 0xffbe57, 0xff8a3c, 0x554435, 0xff8a3c), won: Die(0x35200f, 0x22b455, 0x2b7136, 0x554435, 0x2b7136), lost: Die(0x35200f, 0xff3b30, 0xa42f21, 0x554435, 0xa42f21), unlit: 0xffbe57, shade: 0.8,
            floor: Floor(0x150d0e, lit: 0xffc3c2, ink: 0xffebdd, pool: 0.22, isLight: false, wet: 0.6, neon: 0.7), sky: [0x140d0d, 0x150d0e])
        case (.cyber, .blue): Row(
            ground: 0x1c2128, ink: 0xeef2f6, dim: 0xc9d0d8, mute: 0xc9d0d8, accent: 0x9fd0ff, accent2: 0x99a2ad, line: RGBA(0xeef2f6, 0.14), glass: RGBA(0xeef2f6, 0.08),
            card: 0x262c34, panel: 0x2e353e, control: 0x262c34, proceed: 0xf2f5f8, isLight: false,
            die: Die(0x16263c, 0x86d8ff, 0x4aa8e0, 0x3b495b, 0x4aa8e0), won: Die(0x16263c, 0x22b455, 0x1d744a, 0x3b495b, 0x1d744a), lost: Die(0x16263c, 0xff3b30, 0x963235, 0x3b495b, 0x963235), unlit: 0x86d8ff, shade: 0.8,
            floor: Floor(0x10141a, lit: 0xd5dae0, ink: 0xeef2f6, pool: 0.22, isLight: false, wet: 0.8, neon: 0.4), sky: [0x0f1319, 0x10141a])
        case (.cyber, .white): Row(
            ground: 0x1a2230, ink: 0xffffff, dim: 0xe1e6ec, mute: 0xe1e6ec, accent: 0xff3b4e, accent2: 0x00c2d1, line: RGBA(0xffffff, 0.16), glass: RGBA(0xffffff, 0.1),
            card: 0x243042, panel: 0x2c384b, control: 0x243042, proceed: 0xffffff, isLight: false,
            die: Die(0xf4f5f8, 0xe6256b, 0xff8fb8, 0xe1e3e9, 0xff8fb8), won: Die(0xf4f5f8, 0x12883b, 0x81d19e, 0xe1e3e9, 0x81d19e), lost: Die(0xf4f5f8, 0xe0251b, 0xfa8f8a, 0xe1e3e9, 0xfa8f8a), unlit: 0x8a1740, shade: 0.8,
            floor: Floor(0x0c111a, lit: 0xb3edf1, ink: 0xffffff, pool: 0.22, isLight: false, wet: 0.2, neon: 0.18), sky: [0x0c1018, 0x0c111a])
        }
    }
}

extension Skin.Die {
    init(_ body: UInt32, _ number: UInt32, _ edge: UInt32, _ facet: UInt32, _ outline: UInt32) {
        self.init(body: RGBA(body), number: RGBA(number), edge: RGBA(edge), facet: RGBA(facet), outline: RGBA(outline))
    }
}

extension Skin.Floor {
    init(_ base: UInt32, lit: UInt32, ink: UInt32, pool: Double, isLight: Bool, wet: Double = 0, rain: Double = 0, snow: Double = 0, sun: Double = 0, neon: Double = 0) {
        self.init(base: RGBA(base), lit: RGBA(lit), ink: RGBA(ink), pool: pool, isLight: isLight, wet: wet, rain: rain, snow: snow, sun: sun, neon: neon)
    }
}
