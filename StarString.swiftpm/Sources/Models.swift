import SwiftUI

// MARK: - Musical Scales

enum MusicalScale: String, CaseIterable, Identifiable {
    case pentatonic = "五声星云"
    case trajectoryA = "轨迹 · A大调"
    case lydian = "梦境利底亚"
    case hirajoshi = "樱花和风"
    case synthwave = "赛博暗夜"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .pentatonic: return "C Major Pentatonic"
        case .trajectoryA: return "A Major · 《轨迹》"
        case .lydian: return "F Lydian Dream"
        case .hirajoshi: return "D Hirajoshi"
        case .synthwave: return "A Minor 9th"
        }
    }

    var accentColor: Color {
        switch self {
        case .pentatonic: return Color(red: 0.45, green: 0.78, blue: 1.0)
        case .trajectoryA: return Color(red: 0.98, green: 0.76, blue: 0.46)
        case .lydian: return Color(red: 0.80, green: 0.56, blue: 1.0)
        case .hirajoshi: return Color(red: 1.0, green: 0.58, blue: 0.74)
        case .synthwave: return Color(red: 0.28, green: 0.96, blue: 0.82)
        }
    }

    /// Semitone offsets across 2+ octaves starting from root MIDI note
    var midiNotes: [Int] {
        switch self {
        case .pentatonic:
            // C4, D4, E4, G4, A4, C5, D5, E5, G5, A5, C6
            return [60, 62, 64, 67, 69, 72, 74, 76, 79, 81, 84]
        case .trajectoryA:
            // A Major: A3, B3, C#4, D4, E4, F#4, G#4, A4, B4, C#5, E5, F#5, A5
            return [57, 59, 61, 62, 64, 66, 68, 69, 71, 73, 76, 78, 81]
        case .lydian:
            // F3, A3, C4, E4, F#4, G4, A4, B4, C5, E5, G5
            return [53, 57, 60, 64, 66, 67, 69, 71, 72, 76, 79]
        case .hirajoshi:
            // D4, E4, F4, A4, Bb4, D5, E5, F5, A5, Bb5, D6
            return [62, 64, 65, 69, 70, 74, 76, 77, 81, 82, 86]
        case .synthwave:
            // A3, C4, E4, G4, B4, C5, D5, E5, G5, B5, A5
            return [57, 60, 64, 67, 71, 72, 74, 76, 79, 83, 81]
        }
    }

    /// Maps normalized string length (0 = very short, 1 = very long) to a frequency in Hz.
    /// Shorter strings produce higher pitches, just like a real harp.
    func frequency(forNormalizedLength t: Double, octaveShift: Int = 0) -> Double {
        let clamped = max(0.0, min(1.0, t))
        let inverted = 1.0 - clamped
        let notes = midiNotes
        let index = Int(round(inverted * Double(notes.count - 1)))
        let midi = notes[max(0, min(notes.count - 1, index))] + (octaveShift * 12)
        return 440.0 * pow(2.0, Double(midi - 69) / 12.0)
    }
}

// MARK: - Planet Timbre Types

enum PlanetKind: String, CaseIterable, Identifiable {
    case crystal = "冰晶"
    case marimba = "熔岩"
    case pulsar = "脉冲"
    case comet = "彗星"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .crystal: return "sparkles"
        case .marimba: return "flame.fill"
        case .pulsar: return "waveform.circle.fill"
        case .comet: return "wind"
        }
    }

    var color: Color {
        switch self {
        case .crystal: return Color(red: 0.44, green: 0.86, blue: 1.0)
        case .marimba: return Color(red: 1.0, green: 0.62, blue: 0.34)
        case .pulsar: return Color(red: 0.78, green: 0.48, blue: 1.0)
        case .comet: return Color(red: 0.36, green: 0.96, blue: 0.76)
        }
    }

    var radius: CGFloat {
        switch self {
        case .crystal: return 8.5
        case .marimba: return 11.0
        case .pulsar: return 13.5
        case .comet: return 6.5
        }
    }

    var octaveShift: Int {
        switch self {
        case .crystal: return 1
        case .marimba: return 0
        case .pulsar: return -1
        case .comet: return 1
        }
    }

    var maxTrailLength: Int {
        switch self {
        case .crystal: return 42
        case .marimba: return 36
        case .pulsar: return 28
        case .comet: return 75
        }
    }
}

// MARK: - Interaction Mode

enum InteractionTool: String, CaseIterable, Identifiable {
    case launchPlanet = "发射星球"
    case drawString = "绘制星弦"
    case placeAttractor = "引力星核"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .launchPlanet: return "circle.dashed"
        case .drawString: return "line.diagonal"
        case .placeAttractor: return "sun.max.fill"
        }
    }
}

// MARK: - Preset Galaxies

enum GalaxyPreset: String, CaseIterable, Identifiable {
    case guijiSong = "轨迹 · 周杰伦"
    case musicBox = "银河八音盒"
    case binaryDance = "双星共鸣"
    case meteorHarp = "流星竖琴"
    case emptyVoid = "空白宇宙"

    var id: String { rawValue }
}

// MARK: - Simulation Entities

struct GravityStar: Identifiable {
    let id = UUID()
    var position: CGPoint
    var mass: Double
    var radius: CGFloat
    var pulsePhase: Double = 0
}

struct OrbitPlanet: Identifiable {
    let id = UUID()
    var position: CGPoint
    var previousPosition: CGPoint
    var velocity: CGVector
    var kind: PlanetKind
    var trail: [CGPoint] = []
    var glowIntensity: Double = 0
}

struct StarStringLine: Identifiable {
    let id = UUID()
    var start: CGPoint
    var end: CGPoint
    var vibrationAmplitude: Double = 0
    var vibrationPhase: Double = 0
    var pluckPointT: Double = 0.5
    var flashIntensity: Double = 0
    var lastPluckedTime: TimeInterval = -10
    var lastColor: Color = .white
    /// Optional fixed MIDI note & metadata for orbital song sequencer strings
    var fixedMidi: Int? = nil
    var fixedVelocity: Double = 0.85
    var fixedTimbre: PlanetKind? = nil
    var songBeat: Double? = nil
    var isAccompaniment: Bool = false

    var length: CGFloat {
        hypot(end.x - start.x, end.y - start.y)
    }
}

struct SparkParticle: Identifiable {
    let id = UUID()
    var position: CGPoint
    var velocity: CGVector
    var color: Color
    var size: CGFloat
    var life: Double
    var maxLife: Double
}

struct ShockwaveRipple: Identifiable {
    let id = UUID()
    var center: CGPoint
    var radius: CGFloat
    var maxRadius: CGFloat
    var color: Color
    var opacity: Double
}

struct BackgroundStar: Identifiable {
    let id = UUID()
    let normalizedPosition: CGPoint
    let size: CGFloat
    let baseOpacity: Double
    let twinkleSpeed: Double
    let twinkleOffset: Double
}
