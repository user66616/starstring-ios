import CoreMotion
import SwiftUI

/// Optional tilt-gravity controller using iPhone accelerometer/device motion.
final class TiltGravityController {
    private let motionManager = CMMotionManager()
    private(set) var tiltVector: CGVector = .zero
    private(set) var isActive: Bool = false

    func setEnabled(_ enabled: Bool) {
        guard enabled != isActive else { return }
        isActive = enabled

        if enabled {
            guard motionManager.isDeviceMotionAvailable else { return }
            motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
            motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                guard let gravity = motion?.gravity else { return }
                self?.tiltVector = CGVector(dx: gravity.x, dy: -gravity.y)
            }
        } else {
            motionManager.stopDeviceMotionUpdates()
            tiltVector = .zero
        }
    }

    deinit {
        motionManager.stopDeviceMotionUpdates()
    }
}

/// Core orbital physics, constellation string plucking, and particle simulation engine.
@MainActor
final class CosmosEngine: ObservableObject {
    @Published var scale: MusicalScale = .trajectoryA
    @Published var activeTool: InteractionTool = .launchPlanet
    @Published var selectedPlanetKind: PlanetKind = .crystal
    @Published var activePreset: GalaxyPreset = .guijiSong
    @Published var songSectionIndex: Int = 0
    @Published var timeScale: Double = 1.0
    @Published var isPaused: Bool = false
    @Published var isMuted: Bool = false {
        didSet { audioEngine.isMuted = isMuted }
    }
    @Published var tiltGravityEnabled: Bool = false {
        didSet { tiltController.setEnabled(tiltGravityEnabled) }
    }
    // Updated on simulation frames (read inside TimelineView without triggering objectWillChange)
    var notesPlayedCount: Int = 0
    var lastNoteLabel: String = ""
    var lastNoteFlash: Double = 0

    // Orbital song sequencer state (for 《轨迹》 preset)
    var isSongMode: Bool { activePreset == .guijiSong }
    var songBeat: Double = -0.35
    var songInnerRadius: CGFloat = 100
    var songOuterRadius: CGFloat = 160
    var songMelodyPlanet: OrbitPlanet?
    var songChordPlanet: OrbitPlanet?
    var songSectionLabel: String {
        guard TrajectorySong.sections.indices.contains(songSectionIndex) else { return "" }
        return TrajectorySong.sections[songSectionIndex].title
    }

    // Simulation state (mutated at 60-120Hz and rendered directly by Canvas)
    var stars: [GravityStar] = []
    var planets: [OrbitPlanet] = []
    var strings: [StarStringLine] = []
    var sparks: [SparkParticle] = []
    var ripples: [ShockwaveRipple] = []
    var backgroundStars: [BackgroundStar] = []

    // Active drag gesture state
    var dragStart: CGPoint?
    var dragCurrent: CGPoint?
    var predictedOrbitPath: [CGPoint] = []

    private let audioEngine = CosmicAudioEngine()
    private let tiltController = TiltGravityController()
    private var lastFrameDate: Date?
    private var elapsedTime: TimeInterval = 0
    private var currentCanvasSize: CGSize = .zero
    private var hasInitializedPreset = false

    // Tuned gravitational constant for screen-space points
    private let gravityConstant: Double = 320_000.0
    private let softeningSquared: Double = 900.0

    init() {
        generateStarfield()
    }

    private func generateStarfield() {
        backgroundStars = (0..<95).map { _ in
            BackgroundStar(
                normalizedPosition: CGPoint(
                    x: CGFloat.random(in: 0...1),
                    y: CGFloat.random(in: 0...1)
                ),
                size: CGFloat.random(in: 1.0...2.6),
                baseOpacity: Double.random(in: 0.18...0.72),
                twinkleSpeed: Double.random(in: 0.8...2.8),
                twinkleOffset: Double.random(in: 0...(2 * .pi))
            )
        }
    }

    func ensureInitialized(for size: CGSize) {
        guard size.width > 40, size.height > 40 else { return }
        currentCanvasSize = size
        if !hasInitializedPreset {
            hasInitializedPreset = true
            loadPreset(.guijiSong, in: size)
        }
    }

    func updateCanvasSize(_ size: CGSize) {
        guard size.width > 40, size.height > 40 else { return }
        if !hasInitializedPreset {
            ensureInitialized(for: size)
            return
        }
        let oldCenter = CGPoint(x: currentCanvasSize.width / 2, y: currentCanvasSize.height / 2)
        let newCenter = CGPoint(x: size.width / 2, y: size.height / 2)
        let dx = newCenter.x - oldCenter.x
        let dy = newCenter.y - oldCenter.y
        if abs(dx) > 1 || abs(dy) > 1 {
            for i in stars.indices {
                stars[i].position.x += dx
                stars[i].position.y += dy
            }
            for i in planets.indices {
                planets[i].position.x += dx
                planets[i].position.y += dy
                planets[i].previousPosition.x += dx
                planets[i].previousPosition.y += dy
                planets[i].trail = planets[i].trail.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
            }
            for i in strings.indices {
                strings[i].start.x += dx
                strings[i].start.y += dy
                strings[i].end.x += dx
                strings[i].end.y += dy
            }
            if isSongMode {
                currentCanvasSize = size
                rebuildSongSectionStrings()
                return
            }
        }
        currentCanvasSize = size
    }

    // MARK: - Presets

    func selectSongSection(_ index: Int) {
        guard TrajectorySong.sections.indices.contains(index) else { return }
        songSectionIndex = index
        songBeat = -0.2
        rebuildSongSectionStrings()
    }

    func loadPreset(_ preset: GalaxyPreset, in size: CGSize? = nil) {
        let canvas = size ?? currentCanvasSize
        guard canvas.width > 20, canvas.height > 20 else { return }

        activePreset = preset
        stars.removeAll()
        planets.removeAll()
        strings.removeAll()
        sparks.removeAll()
        ripples.removeAll()
        songMelodyPlanet = nil
        songChordPlanet = nil

        let cx = canvas.width * 0.5
        let cy = canvas.height * 0.48
        let minDim = min(canvas.width, canvas.height)

        switch preset {
        case .guijiSong:
            scale = .trajectoryA
            songSectionIndex = 0
            songBeat = -0.25
            let sun = GravityStar(position: CGPoint(x: cx, y: cy), mass: 12.0, radius: 22)
            stars = [sun]
            songInnerRadius = minDim * 0.255
            songOuterRadius = minDim * 0.405
            let startPosInner = CGPoint(x: cx, y: cy - songInnerRadius)
            let startPosOuter = CGPoint(x: cx, y: cy - songOuterRadius)
            songMelodyPlanet = OrbitPlanet(position: startPosInner, previousPosition: startPosInner, velocity: .zero, kind: .crystal)
            songChordPlanet = OrbitPlanet(position: startPosOuter, previousPosition: startPosOuter, velocity: .zero, kind: .marimba)
            rebuildSongSectionStrings()

        case .musicBox:
            let sun = GravityStar(position: CGPoint(x: cx, y: cy), mass: 12.0, radius: 22)
            stars = [sun]

            // Radiant fan of 5 star strings spanning different lengths for rich harmonics
            let radii: [(CGFloat, CGFloat, Double)] = [
                (minDim * 0.14, minDim * 0.34, -0.35),
                (minDim * 0.16, minDim * 0.39, 0.28),
                (minDim * 0.18, minDim * 0.43, 1.05),
                (minDim * 0.15, minDim * 0.36, 2.05),
                (minDim * 0.20, minDim * 0.44, 3.35)
            ]
            for (r1, r2, angle) in radii {
                let p1 = CGPoint(x: cx + CGFloat(cos(angle)) * r1, y: cy + CGFloat(sin(angle)) * r1)
                let p2 = CGPoint(x: cx + CGFloat(cos(angle + 0.42)) * r2, y: cy + CGFloat(sin(angle + 0.42)) * r2)
                strings.append(StarStringLine(start: p1, end: p2))
            }

            // Three concentric planets with resonant orbital periods
            addCircularOrbitPlanet(radius: minDim * 0.21, angle: 0.4, kind: .crystal, around: sun, clockwise: false)
            addCircularOrbitPlanet(radius: minDim * 0.31, angle: 2.3, kind: .marimba, around: sun, clockwise: false)
            addCircularOrbitPlanet(radius: minDim * 0.40, angle: 4.4, kind: .pulsar, around: sun, clockwise: true)

        case .binaryDance:
            let sep = minDim * 0.16
            let leftStar = GravityStar(position: CGPoint(x: cx - sep, y: cy), mass: 9.0, radius: 18)
            let rightStar = GravityStar(position: CGPoint(x: cx + sep, y: cy), mass: 9.0, radius: 18)
            stars = [leftStar, rightStar]

            // Vertical & horizontal harp strings weaving around the twin suns
            let span = minDim * 0.36
            strings = [
                StarStringLine(start: CGPoint(x: cx, y: cy - span), end: CGPoint(x: cx, y: cy - minDim * 0.08)),
                StarStringLine(start: CGPoint(x: cx, y: cy + minDim * 0.08), end: CGPoint(x: cx, y: cy + span)),
                StarStringLine(start: CGPoint(x: cx - span * 0.85, y: cy - span * 0.55), end: CGPoint(x: cx + span * 0.85, y: cy - span * 0.55)),
                StarStringLine(start: CGPoint(x: cx - span * 0.75, y: cy + span * 0.58), end: CGPoint(x: cx + span * 0.75, y: cy + span * 0.58))
            ]

            // Figure-8 / wide weaving planets
            let p1 = CGPoint(x: cx, y: cy - minDim * 0.26)
            planets.append(OrbitPlanet(
                position: p1,
                previousPosition: p1,
                velocity: CGVector(dx: 165, dy: 28),
                kind: .comet
            ))
            let p2 = CGPoint(x: cx, y: cy + minDim * 0.28)
            planets.append(OrbitPlanet(
                position: p2,
                previousPosition: p2,
                velocity: CGVector(dx: -158, dy: -22),
                kind: .crystal
            ))
            let p3 = CGPoint(x: cx - minDim * 0.38, y: cy)
            planets.append(OrbitPlanet(
                position: p3,
                previousPosition: p3,
                velocity: CGVector(dx: 0, dy: -162),
                kind: .pulsar
            ))

        case .meteorHarp:
            let sun = GravityStar(position: CGPoint(x: cx, y: cy), mass: 13.5, radius: 22)
            stars = [sun]

            // Horizontal harp ladder above and below the sun
            let widths: [CGFloat] = [0.22, 0.30, 0.38, 0.44]
            for (idx, wFactor) in widths.enumerated() {
                let sign: CGFloat = (idx % 2 == 0) ? -1.0 : 1.0
                let yOffset = sign * (minDim * (0.14 + CGFloat(idx) * 0.065))
                let halfW = minDim * wFactor * 0.55
                strings.append(StarStringLine(
                    start: CGPoint(x: cx - halfW, y: cy + yOffset),
                    end: CGPoint(x: cx + halfW, y: cy + yOffset)
                ))
            }

            // Elliptical comets swooping through the harp
            let speeds: [(CGFloat, Double, PlanetKind)] = [
                (minDim * 0.38, 0.72, .comet),
                (minDim * 0.30, 0.78, .crystal),
                (minDim * 0.43, 0.68, .marimba)
            ]
            for (idx, item) in speeds.enumerated() {
                let angle = Double(idx) * 2.1 + 0.3
                let pos = CGPoint(x: cx + CGFloat(cos(angle)) * item.0, y: cy + CGFloat(sin(angle)) * item.0)
                let circularSpeed = sqrt((gravityConstant * sun.mass) / Double(item.0)) * item.1
                let vel = CGVector(dx: -sin(angle) * circularSpeed, dy: cos(angle) * circularSpeed)
                planets.append(OrbitPlanet(position: pos, previousPosition: pos, velocity: vel, kind: item.2))
            }

        case .emptyVoid:
            stars = [GravityStar(position: CGPoint(x: cx, y: cy), mass: 12.0, radius: 22)]
        }
    }

    func clearEntities(keepCenterStar: Bool = true) {
        planets.removeAll()
        strings.removeAll()
        sparks.removeAll()
        ripples.removeAll()
        if !keepCenterStar || stars.isEmpty {
            let cx = currentCanvasSize.width * 0.5
            let cy = currentCanvasSize.height * 0.48
            stars = [GravityStar(position: CGPoint(x: cx, y: cy), mass: 12.0, radius: 22)]
        }
    }

    func undoLast() {
        switch activeTool {
        case .launchPlanet:
            if !planets.isEmpty { planets.removeLast() }
        case .drawString:
            if !strings.isEmpty { strings.removeLast() }
        case .placeAttractor:
            if stars.count > 1 { stars.removeLast() }
        }
    }

    private func addCircularOrbitPlanet(
        radius: CGFloat,
        angle: Double,
        kind: PlanetKind,
        around star: GravityStar,
        clockwise: Bool
    ) {
        let pos = CGPoint(
            x: star.position.x + CGFloat(cos(angle)) * radius,
            y: star.position.y + CGFloat(sin(angle)) * radius
        )
        let speed = sqrt((gravityConstant * star.mass) / Double(radius))
        let dir: Double = clockwise ? -1.0 : 1.0
        let vel = CGVector(
            dx: -sin(angle) * speed * dir,
            dy: cos(angle) * speed * dir
        )
        planets.append(OrbitPlanet(position: pos, previousPosition: pos, velocity: vel, kind: kind))
    }

    // MARK: - Gesture Handling

    func handleDragChanged(start: CGPoint, current: CGPoint) {
        audioEngine.startIfNeeded()
        dragStart = start
        dragCurrent = current

        if activeTool == .launchPlanet {
            let vel = launchVelocity(from: start, to: current)
            predictedOrbitPath = simulatePreviewTrajectory(from: start, velocity: vel)
        } else {
            predictedOrbitPath = []
        }
    }

    func handleDragEnded(start: CGPoint, end: CGPoint) {
        defer {
            dragStart = nil
            dragCurrent = nil
            predictedOrbitPath = []
        }

        let dragDist = hypot(end.x - start.x, end.y - start.y)

        switch activeTool {
        case .launchPlanet:
            let velocity: CGVector
            if dragDist < 14 {
                // Quick tap: auto-insert into a graceful circular orbit around the nearest star
                velocity = autoCircularVelocity(at: start)
            } else {
                velocity = launchVelocity(from: start, to: end)
            }
            if planets.count >= 28 {
                planets.removeFirst()
            }
            let planet = OrbitPlanet(
                position: start,
                previousPosition: start,
                velocity: velocity,
                kind: selectedPlanetKind,
                glowIntensity: 1.0
            )
            planets.append(planet)
            spawnRipple(at: start, color: selectedPlanetKind.color, maxRadius: 42)
            spawnSparks(at: start, color: selectedPlanetKind.color, count: 10)

        case .drawString:
            guard dragDist >= 24 else { return }
            if strings.count >= 20 {
                strings.removeFirst()
            }
            var newString = StarStringLine(start: start, end: end)
            newString.vibrationAmplitude = 10
            newString.flashIntensity = 0.8
            newString.lastColor = scale.accentColor
            strings.append(newString)

            // Preview pluck when drawing a new string so the user immediately hears its pitch!
            let normLen = normalizedLength(for: newString.length)
            let freq = scale.frequency(forNormalizedLength: normLen)
            let pan = Double((newString.start.x + newString.end.x) * 0.5 / max(1, currentCanvasSize.width)) * 2.0 - 1.0
            audioEngine.pluck(frequency: freq, kind: selectedPlanetKind, velocityStrength: 0.72, pan: pan)

        case .placeAttractor:
            // Remove an existing star if tapped close to it (keep at least 1 star), otherwise add one
            if let existingIndex = stars.firstIndex(where: { hypot($0.position.x - start.x, $0.position.y - start.y) < 34 }) {
                if stars.count > 1 {
                    stars.remove(at: existingIndex)
                }
            } else {
                if stars.count >= 4 {
                    stars.removeFirst()
                }
                let star = GravityStar(position: start, mass: 11.0, radius: 19)
                stars.append(star)
                spawnRipple(at: start, color: Color(red: 1.0, green: 0.85, blue: 0.45), maxRadius: 68)
            }
        }
    }

    private func launchVelocity(from start: CGPoint, to current: CGPoint) -> CGVector {
        // Slingshot: pull back to launch forward
        let dx = Double(start.x - current.x)
        let dy = Double(start.y - current.y)
        let factor: Double = 2.45
        let maxSpeed: Double = 460
        let rawVx = dx * factor
        let rawVy = dy * factor
        let mag = hypot(rawVx, rawVy)
        if mag > maxSpeed {
            let s = maxSpeed / mag
            return CGVector(dx: rawVx * s, dy: rawVy * s)
        }
        return CGVector(dx: rawVx, dy: rawVy)
    }

    private func autoCircularVelocity(at point: CGPoint) -> CGVector {
        guard let nearest = stars.min(by: {
            hypot($0.position.x - point.x, $0.position.y - point.y) <
            hypot($1.position.x - point.x, $1.position.y - point.y)
        }) else {
            return CGVector(dx: 120, dy: 0)
        }
        let dx = Double(point.x - nearest.position.x)
        let dy = Double(point.y - nearest.position.y)
        let dist = max(36.0, hypot(dx, dy))
        let speed = sqrt((gravityConstant * nearest.mass) / dist)
        // Perpendicular counter-clockwise tangent
        return CGVector(dx: -dy / dist * speed, dy: dx / dist * speed)
    }

    private func simulatePreviewTrajectory(from start: CGPoint, velocity: CGVector) -> [CGPoint] {
        var pos = start
        var vel = velocity
        var points: [CGPoint] = [pos]
        let dt: CGFloat = 0.022
        for _ in 0..<68 {
            let acc = acceleration(at: pos)
            vel.dx += acc.dx * dt
            vel.dy += acc.dy * dt
            pos.x += vel.dx * dt
            pos.y += vel.dy * dt
            points.append(pos)
        }
        return points
    }

    // MARK: - Frame Update

    func step(at date: Date, in size: CGSize) {
        updateCanvasSize(size)

        let rawDt: Double
        if let last = lastFrameDate {
            rawDt = min(0.033, max(0.001, date.timeIntervalSince(last)))
        } else {
            rawDt = 1.0 / 60.0
        }
        lastFrameDate = date

        // Animate star pulsing even while paused
        for i in stars.indices {
            stars[i].pulsePhase += rawDt * 2.2
        }

        // Decay ripples & sparks
        updateEffects(dt: rawDt)
        updateStringVibrations(dt: rawDt)
        lastNoteFlash = max(0, lastNoteFlash - rawDt * 1.8)

        guard !isPaused else { return }

        let simDt = rawDt * timeScale
        elapsedTime += simDt

        if isSongMode {
            stepSongSequencer(simDt: simDt, rawDt: rawDt)
        }

        let substeps = 4
        let subDt = simDt / Double(substeps)

        for _ in 0..<substeps {
            integratePlanets(dt: subDt, bounds: size)
            detectStringCrossings()
        }

        // Append trails once per visual frame
        for i in planets.indices {
            planets[i].trail.append(planets[i].position)
            let maxLen = planets[i].kind.maxTrailLength
            if planets[i].trail.count > maxLen {
                planets[i].trail.removeFirst(planets[i].trail.count - maxLen)
            }
            planets[i].glowIntensity = max(0, planets[i].glowIntensity - rawDt * 2.4)
        }
    }

    private func rebuildSongSectionStrings(forSection explicitIndex: Int? = nil) {
        // Keep any user-drawn strings (those without songBeat), replace song strings
        strings.removeAll { $0.songBeat != nil }
        let idx = explicitIndex ?? songSectionIndex
        guard let sun = stars.first, TrajectorySong.sections.indices.contains(idx) else { return }
        let minDim = min(currentCanvasSize.width, currentCanvasSize.height)
        songInnerRadius = minDim * 0.255
        songOuterRadius = minDim * 0.405

        let section = TrajectorySong.sections[idx]
        let totalBeats = section.beats
        for note in section.notes {
            let angle = -Double.pi * 0.5 + (note.beat / totalBeats) * 2.0 * Double.pi
            let cosA = CGFloat(cos(angle))
            let sinA = CGFloat(sin(angle))

            // Higher pitches map to shorter, tighter radial strings
            let pitchNorm = max(0.0, min(1.0, Double(note.midi - 48) / 36.0))
            let halfSpan: CGFloat = note.isAccompaniment
                ? (16.0 + CGFloat(1.0 - pitchNorm) * 14.0)
                : (14.0 + CGFloat(1.0 - pitchNorm) * 24.0)
            let centerR = note.isAccompaniment ? songOuterRadius : songInnerRadius
            let r1 = max(sun.radius + 14.0, centerR - halfSpan * 0.55)
            let r2 = centerR + halfSpan * 0.65

            var line = StarStringLine(
                start: CGPoint(x: sun.position.x + cosA * r1, y: sun.position.y + sinA * r1),
                end: CGPoint(x: sun.position.x + cosA * r2, y: sun.position.y + sinA * r2)
            )
            line.fixedMidi = note.midi
            line.fixedVelocity = note.velocity
            line.fixedTimbre = note.timbre
            line.songBeat = note.beat
            line.isAccompaniment = note.isAccompaniment
            line.lastColor = note.isAccompaniment ? PlanetKind.marimba.color : PlanetKind.crystal.color
            strings.append(line)
        }
    }

    private func stepSongSequencer(simDt: Double, rawDt: Double) {
        guard let sun = stars.first, TrajectorySong.sections.indices.contains(songSectionIndex) else { return }
        let totalBeats = TrajectorySong.sections[songSectionIndex].beats
        let prevBeat = songBeat
        let beatsPerSecond = TrajectorySong.bpm / 60.0
        var nextBeat = prevBeat + simDt * beatsPerSecond

        var wrapped = false
        if nextBeat >= totalBeats {
            nextBeat -= totalBeats
            wrapped = true
        }
        songBeat = nextBeat

        // Update positions of synchronized inner (melody) & outer (chord) planets
        let nextSectionIdx = (songSectionIndex + 1) % TrajectorySong.sections.count
        let activeTotal = wrapped ? TrajectorySong.sections[nextSectionIdx].beats : totalBeats
        let clampedBeat = max(0.0, nextBeat)
        let angle = -Double.pi * 0.5 + (clampedBeat / activeTotal) * 2.0 * Double.pi
        let cosA = CGFloat(cos(angle))
        let sinA = CGFloat(sin(angle))

        let innerPos = CGPoint(x: sun.position.x + cosA * songInnerRadius, y: sun.position.y + sinA * songInnerRadius)
        let outerPos = CGPoint(x: sun.position.x + cosA * songOuterRadius, y: sun.position.y + sinA * songOuterRadius)

        if var mp = songMelodyPlanet {
            mp.previousPosition = mp.position
            mp.position = innerPos
            mp.trail.append(innerPos)
            if mp.trail.count > 44 { mp.trail.removeFirst(mp.trail.count - 44) }
            mp.glowIntensity = max(0, mp.glowIntensity - rawDt * 2.8)
            songMelodyPlanet = mp
        }
        if var cp = songChordPlanet {
            cp.previousPosition = cp.position
            cp.position = outerPos
            cp.trail.append(outerPos)
            if cp.trail.count > 34 { cp.trail.removeFirst(cp.trail.count - 34) }
            cp.glowIntensity = max(0, cp.glowIntensity - rawDt * 2.6)
            songChordPlanet = cp
        }

        if !wrapped {
            triggerSongStrings { beat in beat > prevBeat && beat <= nextBeat }
        } else {
            // Finish any tail notes of the current section before switching to the next section
            triggerSongStrings { beat in beat > prevBeat }
            let nextSection = (songSectionIndex + 1) % TrajectorySong.sections.count
            rebuildSongSectionStrings(forSection: nextSection)
            triggerSongStrings { beat in beat >= 0 && beat <= nextBeat }
            DispatchQueue.main.async { [weak self] in
                self?.songSectionIndex = nextSection
            }
        }
    }

    private func triggerSongStrings(matching predicate: (Double) -> Bool) {
        for sIdx in strings.indices {
            guard let beat = strings[sIdx].songBeat, predicate(beat), let midi = strings[sIdx].fixedMidi else {
                continue
            }
            let timbre = strings[sIdx].fixedTimbre ?? .crystal
            let freq = 440.0 * pow(2.0, Double(midi - 69) / 12.0)
            let midPt = CGPoint(
                x: (strings[sIdx].start.x + strings[sIdx].end.x) * 0.5,
                y: (strings[sIdx].start.y + strings[sIdx].end.y) * 0.5
            )
            let pan = Double(midPt.x / max(1, currentCanvasSize.width)) * 2.0 - 1.0

            strings[sIdx].lastPluckedTime = elapsedTime
            strings[sIdx].vibrationAmplitude = strings[sIdx].isAccompaniment ? 10.0 : 16.0
            strings[sIdx].vibrationPhase = 0
            strings[sIdx].pluckPointT = 0.5
            strings[sIdx].flashIntensity = 1.0
            strings[sIdx].lastColor = timbre.color

            if strings[sIdx].isAccompaniment {
                songChordPlanet?.glowIntensity = 0.9
            } else {
                songMelodyPlanet?.glowIntensity = 1.0
                lastNoteLabel = noteName(forFrequency: freq)
                lastNoteFlash = 1.0
            }

            audioEngine.pluck(
                frequency: freq,
                kind: timbre,
                velocityStrength: strings[sIdx].fixedVelocity,
                pan: pan
            )
            notesPlayedCount += 1
            spawnSparks(at: midPt, color: timbre.color, count: strings[sIdx].isAccompaniment ? 5 : 11)
            if !strings[sIdx].isAccompaniment {
                spawnRipple(at: midPt, color: timbre.color, maxRadius: 42)
            }
        }
    }

    private func acceleration(at pos: CGPoint) -> CGVector {
        var ax = 0.0
        var ay = 0.0

        for star in stars {
            let dx = Double(star.position.x - pos.x)
            let dy = Double(star.position.y - pos.y)
            let distSq = dx * dx + dy * dy + softeningSquared
            let invDist = 1.0 / sqrt(distSq)
            let forceMag = (gravityConstant * star.mass) / distSq
            ax += dx * invDist * forceMag
            ay += dy * invDist * forceMag
        }

        if tiltGravityEnabled {
            ax += Double(tiltController.tiltVector.dx) * 220.0
            ay += Double(tiltController.tiltVector.dy) * 220.0
        }

        return CGVector(dx: ax, dy: ay)
    }

    private func integratePlanets(dt: Double, bounds: CGSize) {
        let margin: CGFloat = 140
        let cgDt = CGFloat(dt)
        for i in planets.indices {
            planets[i].previousPosition = planets[i].position
            let acc = acceleration(at: planets[i].position)

            // Symplectic Euler (conserves orbital energy far better than explicit Euler)
            planets[i].velocity.dx += acc.dx * cgDt
            planets[i].velocity.dy += acc.dy * cgDt

            // Clamp runaway speeds
            let speed = hypot(planets[i].velocity.dx, planets[i].velocity.dy)
            if speed > 620 {
                let s = 620 / speed
                planets[i].velocity.dx *= s
                planets[i].velocity.dy *= s
            }

            planets[i].position.x += planets[i].velocity.dx * cgDt
            planets[i].position.y += planets[i].velocity.dy * cgDt

            // Gentle cosmic boundary reflection so planets stay in play
            if planets[i].position.x < -margin {
                planets[i].position.x = -margin
                planets[i].velocity.dx = abs(planets[i].velocity.dx) * 0.85
            } else if planets[i].position.x > bounds.width + margin {
                planets[i].position.x = bounds.width + margin
                planets[i].velocity.dx = -abs(planets[i].velocity.dx) * 0.85
            }
            if planets[i].position.y < -margin {
                planets[i].position.y = -margin
                planets[i].velocity.dy = abs(planets[i].velocity.dy) * 0.85
            } else if planets[i].position.y > bounds.height + margin {
                planets[i].position.y = bounds.height + margin
                planets[i].velocity.dy = -abs(planets[i].velocity.dy) * 0.85
            }
        }
    }

    private func detectStringCrossings() {
        for sIdx in strings.indices {
            guard elapsedTime - strings[sIdx].lastPluckedTime > 0.14 else { continue }
            let a = strings[sIdx].start
            let b = strings[sIdx].end

            for pIdx in planets.indices {
                let p0 = planets[pIdx].previousPosition
                let p1 = planets[pIdx].position

                if let hit = segmentIntersection(p0, p1, a, b) {
                    let planet = planets[pIdx]
                    let speed = Double(hypot(planet.velocity.dx, planet.velocity.dy))
                    let strength = max(0.35, min(1.0, speed / 260.0))

                    strings[sIdx].lastPluckedTime = elapsedTime
                    strings[sIdx].vibrationAmplitude = min(22.0, 9.0 + strength * 13.0)
                    strings[sIdx].vibrationPhase = 0
                    strings[sIdx].pluckPointT = hit.tOnSecond
                    strings[sIdx].flashIntensity = 1.0
                    strings[sIdx].lastColor = planet.kind.color
                    planets[pIdx].glowIntensity = 1.0

                    let freq: Double
                    if let fixedMidi = strings[sIdx].fixedMidi {
                        freq = 440.0 * pow(2.0, Double(fixedMidi - 69) / 12.0)
                    } else {
                        let normLen = normalizedLength(for: strings[sIdx].length)
                        freq = scale.frequency(
                            forNormalizedLength: normLen,
                            octaveShift: planet.kind.octaveShift
                        )
                    }
                    let pan = Double(hit.point.x / max(1, currentCanvasSize.width)) * 2.0 - 1.0

                    audioEngine.pluck(
                        frequency: freq,
                        kind: planet.kind,
                        velocityStrength: strength,
                        pan: pan
                    )

                    notesPlayedCount += 1
                    lastNoteLabel = noteName(forFrequency: freq)
                    lastNoteFlash = 1.0

                    spawnSparks(at: hit.point, color: planet.kind.color, count: 12)
                    spawnRipple(at: hit.point, color: planet.kind.color, maxRadius: 48)
                    break
                }
            }
        }
    }

    private func updateStringVibrations(dt: Double) {
        for i in strings.indices {
            if strings[i].vibrationAmplitude > 0.05 {
                strings[i].vibrationPhase += dt * 42.0
                strings[i].vibrationAmplitude *= exp(-dt * 4.2)
            } else {
                strings[i].vibrationAmplitude = 0
            }
            if strings[i].flashIntensity > 0.005 {
                strings[i].flashIntensity = max(0, strings[i].flashIntensity - dt * 2.2)
            }
        }
    }

    private func updateEffects(dt: Double) {
        let cgDt = CGFloat(dt)
        let drag = CGFloat(exp(-dt * 2.4))
        for i in sparks.indices {
            sparks[i].position.x += sparks[i].velocity.dx * cgDt
            sparks[i].position.y += sparks[i].velocity.dy * cgDt
            sparks[i].velocity.dx *= drag
            sparks[i].velocity.dy *= drag
            sparks[i].life -= dt
        }
        sparks.removeAll { $0.life <= 0 }

        for i in ripples.indices {
            let factor = CGFloat(min(1.0, dt * 6.5))
            ripples[i].radius += (ripples[i].maxRadius - ripples[i].radius) * factor + CGFloat(dt * 24.0)
            ripples[i].opacity -= dt * 1.65
        }
        ripples.removeAll { $0.opacity <= 0 }
    }

    private func spawnSparks(at point: CGPoint, color: Color, count: Int) {
        for _ in 0..<count {
            let angle = Double.random(in: 0...(2 * .pi))
            let speed = Double.random(in: 35...145)
            let life = Double.random(in: 0.35...0.75)
            sparks.append(SparkParticle(
                position: point,
                velocity: CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed),
                color: color,
                size: CGFloat.random(in: 1.8...3.8),
                life: life,
                maxLife: life
            ))
        }
        if sparks.count > 160 {
            sparks.removeFirst(sparks.count - 160)
        }
    }

    private func spawnRipple(at point: CGPoint, color: Color, maxRadius: CGFloat) {
        ripples.append(ShockwaveRipple(
            center: point,
            radius: 4,
            maxRadius: maxRadius,
            color: color,
            opacity: 0.85
        ))
    }

    private func normalizedLength(for length: CGFloat) -> Double {
        let minLen: CGFloat = 55
        let maxLen: CGFloat = max(240, min(currentCanvasSize.width, currentCanvasSize.height) * 0.78)
        return Double((length - minLen) / max(1, maxLen - minLen))
    }

    private func noteName(forFrequency freq: Double) -> String {
        let names = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
        let midi = Int(round(69.0 + 12.0 * log2(max(20.0, freq) / 440.0)))
        let name = names[((midi % 12) + 12) % 12]
        let octave = (midi / 12) - 1
        return "\(name)\(octave)"
    }

    private struct SegmentHit {
        let point: CGPoint
        let tOnSecond: Double
    }

    private func segmentIntersection(
        _ p1: CGPoint, _ p2: CGPoint,
        _ p3: CGPoint, _ p4: CGPoint
    ) -> SegmentHit? {
        let rX = Double(p2.x - p1.x)
        let rY = Double(p2.y - p1.y)
        let sX = Double(p4.x - p3.x)
        let sY = Double(p4.y - p3.y)

        let denom = rX * sY - rY * sX
        guard abs(denom) > 1e-6 else { return nil }

        let qpX = Double(p3.x - p1.x)
        let qpY = Double(p3.y - p1.y)

        let t = (qpX * sY - qpY * sX) / denom
        let u = (qpX * rY - qpY * rX) / denom

        guard t >= 0, t <= 1, u >= 0, u <= 1 else { return nil }
        let hitPoint = CGPoint(x: p1.x + CGFloat(t * rX), y: p1.y + CGFloat(t * rY))
        return SegmentHit(point: hitPoint, tOnSecond: u)
    }
}
