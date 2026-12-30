import SwiftUI

/// Represents a single musical note placed on the circular orbital sequencer.
struct OrbitalSongNote: Identifiable {
    let id = UUID()
    /// Beat position within the section's orbital revolution: [0, beats)
    let beat: Double
    /// Exact MIDI note number (e.g., 69 = A4, 73 = C#5, 74 = D5, 76 = E5)
    let midi: Int
    /// Relative pluck strength [0.3, 1.0]
    let velocity: Double
    /// True = outer accompaniment chord ring, False = inner melody ring
    let isAccompaniment: Bool
    /// Timbre to synthesize this note with
    let timbre: PlanetKind
}

/// One orbital revolution section of a song.
struct OrbitalSongSection {
    let title: String
    let subtitle: String
    let beats: Double
    let notes: [OrbitalSongNote]
}

/// Verified note-for-note orbital arrangement of Jay Chou's "轨迹" (Key of A Major, 4/4, 80 BPM).
enum TrajectorySong {
    static let bpm: Double = 80.0

    private static func aMaj(_ midi: Int, at beat: Double, vel: Double = 0.94, timbre: PlanetKind = .crystal) -> OrbitalSongNote {
        OrbitalSongNote(beat: beat, midi: midi, velocity: vel, isAccompaniment: false, timbre: timbre)
    }

    private static func chord(_ midis: [Int], at beat: Double, totalBeats: Double = 32.0, spread: Double = 0.10) -> [OrbitalSongNote] {
        midis.enumerated().map { idx, m in
            OrbitalSongNote(
                beat: (beat + Double(idx) * spread).truncatingRemainder(dividingBy: totalBeats),
                midi: m,
                velocity: idx == 0 ? 0.48 : 0.34,
                isAccompaniment: true,
                timbre: idx == 0 ? .pulsar : .marimba
            )
        }
    }

    static let sections: [OrbitalSongSection] = [
        // Section 1: 副歌 A (32 quarter-note beats = 8 bars)
        OrbitalSongSection(
            title: "《轨迹》· 副歌 A",
            subtitle: "A 大调 · 80 BPM",
            beats: 32.0,
            notes: [
                aMaj(74, at: 0.5, vel: 0.88), aMaj(73, at: 1.0, vel: 0.98), aMaj(73, at: 2.5, vel: 0.88), aMaj(73, at: 3.0, vel: 0.90), aMaj(73, at: 4.0, vel: 0.94),
                aMaj(74, at: 4.5, vel: 0.88), aMaj(73, at: 5.0, vel: 0.96), aMaj(74, at: 6.5, vel: 0.90), aMaj(73, at: 6.75, vel: 0.86), aMaj(71, at: 7.0, vel: 0.95),
                aMaj(71, at: 8.0, vel: 0.86), aMaj(73, at: 8.5, vel: 0.90), aMaj(69, at: 9.0, vel: 0.96), aMaj(69, at: 10.5, vel: 0.88), aMaj(73, at: 11.0, vel: 0.94), aMaj(76, at: 12.0, vel: 1.00), aMaj(76, at: 13.0, vel: 0.98),
                aMaj(76, at: 16.5, vel: 0.92), aMaj(76, at: 17.0, vel: 0.98), aMaj(74, at: 18.5, vel: 0.90), aMaj(74, at: 19.0, vel: 0.94), aMaj(73, at: 20.0, vel: 0.92),
                aMaj(71, at: 20.5, vel: 0.88), aMaj(74, at: 21.0, vel: 0.96), aMaj(73, at: 22.5, vel: 0.90), aMaj(71, at: 23.0, vel: 0.92), aMaj(69, at: 23.5, vel: 0.94),
                aMaj(69, at: 24.5, vel: 0.88), aMaj(69, at: 25.0, vel: 0.94), aMaj(71, at: 26.5, vel: 0.90), aMaj(73, at: 27.0, vel: 0.96), aMaj(71, at: 28.0, vel: 0.92), aMaj(69, at: 28.5, vel: 0.88), aMaj(71, at: 29.0, vel: 0.96)
            ]
            + chord([57, 61, 64], at: 1.0)
            + chord([57, 64, 69], at: 3.0)
            + chord([56, 59, 64], at: 5.0)
            + chord([56, 64, 68], at: 7.0)
            + chord([54, 61, 66], at: 9.0)
            + chord([54, 61, 69], at: 11.0)
            + chord([52, 61, 64], at: 13.0)
            + chord([61, 64, 69], at: 16.0)
            + chord([50, 57, 62], at: 17.0)
            + chord([50, 62, 66], at: 19.0)
            + chord([52, 61, 68], at: 21.0)
            + chord([54, 61, 66], at: 23.0)
            + chord([59, 62, 66], at: 25.0)
            + chord([59, 62, 66], at: 27.0)
            + chord([52, 59, 64], at: 29.0)
        ),

        // Section 2: 副歌 B (32 quarter-note beats = 8 bars)
        OrbitalSongSection(
            title: "《轨迹》· 副歌 B",
            subtitle: "A 大调 · 柔和收束",
            beats: 32.0,
            notes: [
                aMaj(74, at: 0.5, vel: 0.88), aMaj(73, at: 1.0, vel: 0.98), aMaj(73, at: 2.5, vel: 0.88), aMaj(73, at: 3.0, vel: 0.90), aMaj(73, at: 4.0, vel: 0.94),
                aMaj(74, at: 4.5, vel: 0.88), aMaj(73, at: 5.0, vel: 0.96), aMaj(74, at: 6.5, vel: 0.90), aMaj(73, at: 6.75, vel: 0.86), aMaj(71, at: 7.0, vel: 0.95),
                aMaj(71, at: 8.0, vel: 0.86), aMaj(73, at: 8.5, vel: 0.90), aMaj(69, at: 9.0, vel: 0.96), aMaj(69, at: 10.5, vel: 0.88), aMaj(73, at: 11.0, vel: 0.94), aMaj(76, at: 12.0, vel: 1.00), aMaj(76, at: 13.0, vel: 0.98),
                aMaj(76, at: 16.5, vel: 0.92), aMaj(76, at: 17.0, vel: 0.98), aMaj(74, at: 18.5, vel: 0.90), aMaj(74, at: 19.0, vel: 0.94), aMaj(73, at: 20.0, vel: 0.92),
                aMaj(71, at: 20.5, vel: 0.88), aMaj(74, at: 21.0, vel: 0.96), aMaj(73, at: 22.5, vel: 0.90), aMaj(71, at: 23.0, vel: 0.92), aMaj(69, at: 23.5, vel: 0.94),
                aMaj(73, at: 24.5, vel: 0.90), aMaj(73, at: 25.0, vel: 0.96), aMaj(74, at: 26.5, vel: 0.94), aMaj(71, at: 27.0, vel: 0.96), aMaj(69, at: 28.5, vel: 0.92), aMaj(69, at: 29.0, vel: 0.98)
            ]
            + chord([57, 61, 64], at: 1.0)
            + chord([57, 64, 69], at: 3.0)
            + chord([56, 59, 64], at: 5.0)
            + chord([56, 64, 68], at: 7.0)
            + chord([54, 61, 66], at: 9.0)
            + chord([54, 61, 69], at: 11.0)
            + chord([52, 61, 64], at: 13.0)
            + chord([61, 64, 69], at: 16.0)
            + chord([50, 57, 62], at: 17.0)
            + chord([50, 62, 66], at: 19.0)
            + chord([49, 61, 68], at: 21.0)
            + chord([54, 61, 66], at: 23.0)
            + chord([59, 62, 66], at: 25.0)
            + chord([52, 59, 64], at: 27.0)
            + chord([57, 61, 64], at: 29.0)
        ),

        // Section 3: 经典前奏 (24 quarter-note beats = 6 bars)
        OrbitalSongSection(
            title: "《轨迹》· 经典前奏",
            subtitle: "电钢经典旋律",
            beats: 24.0,
            notes: [
                aMaj(64, at: 0.0, vel: 0.80, timbre: .comet),
                aMaj(69, at: 1.0, vel: 0.90), aMaj(69, at: 2.0, vel: 0.90), aMaj(71, at: 3.0, vel: 0.92),
                aMaj(73, at: 4.0, vel: 0.95), aMaj(71, at: 5.0, vel: 0.90), aMaj(69, at: 6.0, vel: 0.90),
                aMaj(71, at: 7.0, vel: 0.92), aMaj(73, at: 8.0, vel: 0.96),
                aMaj(71, at: 11.0, vel: 0.88), aMaj(69, at: 12.0, vel: 0.90),
                aMaj(76, at: 13.0, vel: 0.96), aMaj(74, at: 15.0, vel: 0.92), aMaj(73, at: 15.75, vel: 0.86),
                aMaj(71, at: 16.5, vel: 0.88), aMaj(69, at: 16.75, vel: 0.85), aMaj(71, at: 17.0, vel: 0.92),
                aMaj(69, at: 18.0, vel: 0.86), aMaj(76, at: 18.5, vel: 0.94), aMaj(71, at: 19.0, vel: 0.90),
                aMaj(69, at: 20.0, vel: 0.86), aMaj(69, at: 22.0, vel: 0.86), aMaj(73, at: 22.5, vel: 0.90)
            ]
            + chord([57, 64], at: 1.0, totalBeats: 24.0)
            + chord([61, 64], at: 2.0, totalBeats: 24.0)
            + chord([57, 64], at: 5.0, totalBeats: 24.0)
            + chord([61, 64], at: 6.0, totalBeats: 24.0)
            + chord([57, 61], at: 9.0, totalBeats: 24.0)
            + chord([62, 66], at: 13.0, totalBeats: 24.0)
            + chord([59, 66], at: 15.0, totalBeats: 24.0)
            + chord([59, 64, 68], at: 17.0, totalBeats: 24.0)
            + chord([59, 64], at: 21.0, totalBeats: 24.0)
            + chord([57, 64], at: 23.0, totalBeats: 24.0)
        )
    ]
}
