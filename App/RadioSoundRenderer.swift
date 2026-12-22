import AVFoundation

/// Only authored sound effects can enter the mix. No audio input, story text or player data.
enum RadioSound: Equatable, Sendable {
    enum Ambience: String, CaseIterable, Sendable {
        case wind = "风吹树叶", rain = "雨落窗边", traffic = "远处的车"
    }
    enum Lead: Sendable { case paper, relay }
    enum Finish: Sendable { case broadcast, letter }

    case monitor
    case ambience(Ambience)
    case ending(Ambience, Lead, Finish)

    static let rate = 24_000
    static let seconds = 17

    /// The passband keeps the 620 Hz test pulses. Opening the filter lets the
    /// static back through. Use the same good interval as the game, including its edges.
    static func cutoff(at position: Double, band: ClosedRange<Double>) -> Float {
        guard position.isFinite else { return 9_000 }
        let distance = max(0, band.lowerBound - position, position - band.upperBound)
        return Float(900 + 8_100 * min(1, distance / 45))
    }

    static func attachReceiver(to graph: AVAudioEngine, source: AVAudioPlayerNode,
                               format: AVAudioFormat) -> AVAudioUnitEQFilterParameters {
        let eq = AVAudioUnitEQ(numberOfBands: 1)
        graph.attach(eq)
        graph.connect(source, to: eq, format: format)
        graph.connect(eq, to: graph.mainMixerNode, format: format)
        let band = eq.bands[0]
        band.filterType = .lowPass
        band.frequency = 900
        band.bypass = false
        return band
    }

    func render() -> [Float] {
        var tape = Tape(seconds: self == .monitor ? 3 : Self.seconds)
        switch self {
        case .ambience(let ambience):
            tape.environment(ambience)
        case .monitor:
            tape.staticNoise()
            // An audible calibration signal, never a loop of the private message.
            for start in [0.12, 0.56, 1.0, 1.62, 2.06, 2.5] {
                tape.pip(start, duration: 0.23, level: 0.095)
            }
        case .ending(let ambience, let lead, let finish):
            tape.environment(ambience)
            switch lead {
            case .paper:
                tape.rustle(0.1, duration: 0.34)
                tape.rustle(0.42, duration: 0.14)
            case .relay:
                tape.knock(0.18, frequency: 410, level: 0.45)
                tape.knock(0.29, frequency: 720, level: 0.33)
            }
            switch finish {
            case .broadcast:
                for start in [0.85, 1.85, 2.85] {
                    tape.pip(start, duration: start < 2 ? 0.14 : 0.39, level: 0.18)
                }
            case .letter:
                // Short pencil strokes followed by the closing flap.
                for (index, start) in [1.1, 1.29, 1.62, 2.04, 2.3, 2.47, 2.84].enumerated() {
                    tape.rustle(start, duration: index.isMultiple(of: 2) ? 0.11 : 0.19)
                }
                tape.rustle(14.7, duration: 0.57)
                tape.knock(15.34, frequency: 230, level: 0.25)
            }
        }
        tape.fadeEdges(seconds: self == .monitor ? 0.007 : 0.09)
        return tape.samples
    }

    static func buffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(samples.count)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let output = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        samples.withUnsafeBufferPointer { source in
            if let base = source.baseAddress { output.update(from: base, count: samples.count) }
        }
        return buffer
    }

    private struct Tape {
        var samples: [Float]
        private var seed: UInt32 = 0x2317
        private static let radians = 2 * Double.pi / Double(rate)

        init(seconds: Int) {
            samples = .init(repeating: 0, count: seconds * rate)
        }

        // Replaying the same bookmark reproduces the same gusts and drops.
        private mutating func noise() -> Float {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Float(Int32(bitPattern: seed)) / 2_147_483_648
        }

        mutating func staticNoise() {
            var previous: Float = 0
            for i in samples.indices {
                let current = noise()
                samples[i] = 0.25 * (current - previous)
                previous = current
            }
        }

        mutating func environment(_ ambience: Ambience) {
            var slow: Float = 0, fast: Float = 0
            var phase = 0.0
            for i in samples.indices {
                let t = Double(i) / Double(rate)
                let white = noise()
                slow += 0.042 * (white - slow)
                fast += 0.41 * (white - fast)
                switch ambience {
                case .wind:
                    let gust = 0.58 + 0.22 * sin(1.27 * t) + 0.14 * sin(2.68 * t) + 0.06 * sin(7.4 * t)
                    samples[i] = Float(gust) * (0.6 * slow + 0.065 * fast)
                case .rain:
                    samples[i] = (0.12 * fast + 0.035 * white) * Float(0.85 + 0.15 * sin(1.5 * t))
                case .traffic:
                    // Engine pitch falls as two cars pass and tyre noise recedes.
                    let distance = t < 8 ? t - 4 : t - 12.7
                    let pass = 1 / (1 + distance * distance * 0.65)
                    let frequency = (t < 8 ? 125.0 : 154.0) - 12 * atan(2 * distance)
                    phase += Self.radians * frequency
                    let motor = 0.062 * sin(phase) + 0.025 * sin(phase * 2)
                    samples[i] = 0.22 * slow + Float(pass) * (Float(motor) + 0.17 * fast)
                }
            }
            if ambience == .rain {
                for n in 0..<158 {
                    let time = (Double(n) + 0.5 + 0.49 * Double(noise())) / 9.4
                    let frequency = 1_380 + 870 * Double(noise())
                    let level = 0.12 + 0.09 * noise()
                    knock(time, frequency: frequency, level: level)
                }
            }
        }

        mutating func knock(_ start: Double, frequency: Double, level: Float) {
            let offset = Int(start * Double(rate))
            for i in 0..<min(rate / 10, samples.count - offset) {
                let t = Double(i) / Double(rate)
                let sound = sin(Self.radians * frequency * Double(i)) + 0.23 * Double(noise())
                samples[i + offset] += level * Float(exp(-74 * t) * sound)
            }
        }

        mutating func rustle(_ start: Double, duration: Double) {
            let offset = Int(start * Double(rate))
            let count = Int(duration * Double(rate))
            var prior: Float = 0
            for i in 0..<count {
                let x = Double(i) / Double(count)
                let current = noise()
                let texture = sin(.pi * x) * (0.10 + 0.055 * sin(41 * x))
                samples[offset + i] += Float(texture) * (current - prior)
                prior = current
            }
        }

        mutating func pip(_ start: Double, duration: Double, level: Float) {
            let offset = Int(start * Double(rate))
            let count = Int(duration * Double(rate))
            for i in 0..<count {
                let volume = min(1, Float(min(i, count - 1 - i)) / 190)
                samples[offset + i] += level * volume * Float(sin(Self.radians * 620 * Double(i)))
            }
        }

        mutating func fadeEdges(seconds: Double) {
            let length = Int(seconds * Double(rate))
            for i in 0..<length {
                let factor = Float(i) / Float(length)
                samples[i] *= factor
                samples[samples.count - i - 1] *= factor
            }
        }
    }
}
