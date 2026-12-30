import SwiftUI

/// Represents a single musical note placed on the circular orbital sequencer.
struct OrbitalSongNote: Identifiable {
    let id = UUID()
    /// Beat position within a 16-beat (4-bar) orbital revolution: [0, 16)
    let beat: Double
    /// Exact MIDI note number (e.g., 69 = A4, 73 = C#5, 76 = E5)
    let midi: Int
    /// Relative pluck strength [0.4, 1.0]
    let velocity: Double
    /// True = outer accompaniment chord ring, False = inner melody ring
    let isAccompaniment: Bool
    /// Timbre to synthesize this note with
    let timbre: PlanetKind
}

/// One 4-bar (16-beat) orbital revolution section of a song.
struct OrbitalSongSection {
    let title: String
    let subtitle: String
    let notes: [OrbitalSongNote]
}

/// Complete orbital arrangement of Jay Chou's "轨迹" (Key of A Major, 4/4, ~70 BPM).
/// Each section maps 4 bars (16 beats) onto one 360-degree clockwise planet orbit.
enum TrajectorySong {
    static let bpm: Double = 70.0
    static let beatsPerOrbit: Double = 16.0

    /// MIDI helper in A Major (1 = A4 = 69)
    /// Scale degrees: 1=A, 2=B, 3=C#, 4=D, 5=E, 5#=E#/F, 6=F#, 7=G#
    private static func aMaj(_ midi: Int, at beat: Double, vel: Double = 0.88, timbre: PlanetKind = .crystal) -> OrbitalSongNote {
        OrbitalSongNote(beat: beat, midi: midi, velocity: vel, isAccompaniment: false, timbre: timbre)
    }

    private static func chord(_ midis: [Int], at beat: Double, spread: Double = 0.08) -> [OrbitalSongNote] {
        midis.enumerated().map { idx, m in
            OrbitalSongNote(
                beat: (beat + Double(idx) * spread).truncatingRemainder(dividingBy: beatsPerOrbit),
                midi: m,
                velocity: idx == 0 ? 0.62 : 0.44,
                isAccompaniment: true,
                timbre: idx == 0 ? .pulsar : .marimba
            )
        }
    }

    static let sections: [OrbitalSongSection] = [
        // =====================================================================
        // Section 1: 副歌 A (Bars 1-4: A -> E/G# -> F#m -> C#m -> D -> C#m7/F#m -> Bm7 -> E)
        // =====================================================================
        OrbitalSongSection(
            title: "《轨迹》· 副歌 A",
            subtitle: "A 大调 · 70 BPM",
            notes: [
                // Bar 1 (0..4): I (A) -> V/7 (E/G#)
                // Pickup on beat 0.0 / 0.5 -> main downbeat accents
                aMaj(73, at: 0.0, vel: 0.78), // C#5 (3)
                aMaj(76, at: 0.5, vel: 0.85), // E5  (5)
                aMaj(76, at: 1.0, vel: 0.96), // E5  (5)
                aMaj(73, at: 1.75, vel: 0.80), // C#5 (3)
                aMaj(73, at: 2.25, vel: 0.86), // C#5 (3)

                aMaj(73, at: 3.0, vel: 0.76), // C#5 (3)
                aMaj(76, at: 3.5, vel: 0.84), // E5  (5)

                // Bar 2 (4..8): V/7 (E/G#) -> vi (F#m) -> iii (C#m)
                aMaj(76, at: 4.0, vel: 0.94), // E5  (5)
                aMaj(71, at: 4.75, vel: 0.80), // B4  (2)
                aMaj(71, at: 5.25, vel: 0.86), // B4  (2)

                aMaj(71, at: 6.0, vel: 0.78), // B4  (2)
                aMaj(73, at: 6.5, vel: 0.84), // C#5 (3)
                aMaj(78, at: 7.0, vel: 0.92), // F#5 (6)
                aMaj(78, at: 7.5, vel: 0.90), // F#5 (6)

                // Bar 3 (8..12): climax (1' -> 7 -> 5) -> IV (D) -> iii7/vi
                aMaj(81, at: 8.0, vel: 1.00), // A5  (1')
                aMaj(80, at: 8.5, vel: 0.94), // G#5 (7)
                aMaj(76, at: 9.0, vel: 0.92), // E5  (5)

                aMaj(73, at: 10.25, vel: 0.78), // C#5 (3)
                aMaj(74, at: 10.75, vel: 0.84), // D5  (4)
                aMaj(78, at: 11.25, vel: 0.92), // F#5 (6)
                aMaj(78, at: 11.75, vel: 0.86), // F#5 (6)

                // Bar 4 (12..16): IV (D) -> iii7 (C#m7) -> vi (F#m) -> ii7 (Bm7) -> V (E)
                aMaj(78, at: 12.25, vel: 0.88), // F#5 (6)
                aMaj(76, at: 12.75, vel: 0.85), // E5  (5)
                aMaj(76, at: 13.25, vel: 0.88), // E5  (5)
                aMaj(73, at: 13.75, vel: 0.82), // C#5 (3)
                aMaj(73, at: 14.25, vel: 0.84), // C#5 (3)
                aMaj(71, at: 14.75, vel: 0.80), // B4  (2)
                aMaj(73, at: 15.12, vel: 0.82), // C#5 (3)
                aMaj(74, at: 15.50, vel: 0.86)  // D5  (4)
            ]
            + chord([57, 64, 69], at: 1.0)    // A major
            + chord([56, 64, 68], at: 4.0)    // E/G#
            + chord([54, 61, 66], at: 7.0)    // F#m
            + chord([52, 61, 64], at: 9.0)    // C#m/E
            + chord([50, 57, 62], at: 11.25)  // Dmaj7
            + chord([54, 61, 66], at: 13.25)  // F#m
            + chord([59, 62, 66], at: 14.75)  // Bm7
        ),

        // =====================================================================
        // Section 2: 副歌 B (Resolution + C#7 -> F#m -> Bm7 -> E -> A)
        // =====================================================================
        OrbitalSongSection(
            title: "《轨迹》· 副歌 B",
            subtitle: "A 大调 · 柔和收束",
            notes: [
                // Ending of phrase 1 landing on V (E) then launching phrase 2
                aMaj(73, at: 0.0, vel: 0.84), // C#5 (3)
                aMaj(71, at: 0.5, vel: 0.90), // B4  (2) — V chord hold

                aMaj(73, at: 1.75, vel: 0.78), // C#5 (3)
                aMaj(76, at: 2.25, vel: 0.85), // E5  (5)
                aMaj(76, at: 2.75, vel: 0.95), // E5  (5)
                aMaj(73, at: 3.5, vel: 0.80),  // C#5 (3)
                aMaj(73, at: 4.0, vel: 0.86),  // C#5 (3)

                aMaj(73, at: 4.75, vel: 0.76), // C#5 (3)
                aMaj(76, at: 5.25, vel: 0.85), // E5  (5)
                aMaj(76, at: 5.75, vel: 0.94), // E5  (5)
                aMaj(71, at: 6.5, vel: 0.80),  // B4  (2)
                aMaj(71, at: 7.0, vel: 0.86),  // B4  (2)

                aMaj(71, at: 7.75, vel: 0.78), // B4  (2)
                aMaj(73, at: 8.25, vel: 0.84), // C#5 (3)
                aMaj(78, at: 8.75, vel: 0.92), // F#5 (6)
                aMaj(78, at: 9.25, vel: 0.90), // F#5 (6)
                aMaj(81, at: 9.75, vel: 1.00), // A5  (1')
                aMaj(80, at: 10.25, vel: 0.94), // G#5 (7)
                aMaj(76, at: 10.75, vel: 0.92), // E5  (5)

                // Signature C#7 -> F#m -> Bm7 -> E -> A resolution
                aMaj(74, at: 11.75, vel: 0.84), // D5  (4)
                aMaj(78, at: 12.25, vel: 0.90), // F#5 (6)
                aMaj(76, at: 12.75, vel: 0.86), // E5  (5)
                aMaj(77, at: 13.25, vel: 0.92), // E#5 (5# on C#7!)
                aMaj(78, at: 13.75, vel: 0.94), // F#5 (6 on F#m!)
                aMaj(73, at: 14.25, vel: 0.84), // C#5 (3)
                aMaj(71, at: 14.75, vel: 0.84), // B4  (2 on Bm7/E)
                aMaj(69, at: 15.25, vel: 0.92)  // A4  (1 — home!)
            ]
            + chord([52, 59, 64], at: 0.5)    // E major
            + chord([57, 64, 69], at: 2.75)   // A major
            + chord([56, 64, 68], at: 5.75)   // E/G#
            + chord([54, 61, 66], at: 8.75)   // F#m
            + chord([52, 61, 64], at: 10.75)  // C#m/E
            + chord([50, 57, 62], at: 11.75)  // Dmaj7
            + chord([49, 56, 61], at: 13.25)  // C#7
            + chord([54, 61, 66], at: 13.75)  // F#m
            + chord([52, 59, 64], at: 14.75)  // E7
            + chord([57, 61, 64], at: 15.25)  // A major
        ),

        // =====================================================================
        // Section 3: 星河间奏 (Music-box A major arpeggio interlude)
        // =====================================================================
        OrbitalSongSection(
            title: "《轨迹》· 星河间奏",
            subtitle: "八音盒琶音循环",
            notes: [
                aMaj(73, at: 0.0, vel: 0.82, timbre: .comet),
                aMaj(76, at: 1.0, vel: 0.84, timbre: .comet),
                aMaj(81, at: 2.0, vel: 0.88, timbre: .crystal),
                aMaj(80, at: 3.0, vel: 0.82, timbre: .comet),

                aMaj(76, at: 4.0, vel: 0.84, timbre: .comet),
                aMaj(71, at: 5.0, vel: 0.80, timbre: .comet),
                aMaj(76, at: 6.0, vel: 0.86, timbre: .crystal),
                aMaj(73, at: 7.0, vel: 0.82, timbre: .comet),

                aMaj(74, at: 8.0, vel: 0.84, timbre: .comet),
                aMaj(78, at: 9.0, vel: 0.88, timbre: .crystal),
                aMaj(81, at: 10.0, vel: 0.90, timbre: .crystal),
                aMaj(76, at: 11.0, vel: 0.84, timbre: .comet),

                aMaj(74, at: 12.0, vel: 0.82, timbre: .comet),
                aMaj(73, at: 13.0, vel: 0.84, timbre: .comet),
                aMaj(71, at: 14.0, vel: 0.86, timbre: .crystal),
                aMaj(76, at: 15.0, vel: 0.80, timbre: .comet)
            ]
            + chord([57, 64, 69], at: 0.0)   // A
            + chord([56, 64, 68], at: 4.0)   // E/G#
            + chord([50, 57, 62], at: 8.0)   // D
            + chord([52, 59, 64], at: 12.0)  // E
        )
    ]
}
