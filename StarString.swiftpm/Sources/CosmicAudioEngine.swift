import AVFoundation
import CoreHaptics
import os
import UIKit

/// Pure-Swift polyphonic cosmic synthesizer + haptic feedback engine.
/// Requires zero external audio files — every pluck is synthesized in real time.
final class CosmicAudioEngine {
    private struct SynthVoice {
        var frequency: Double
        var phase: Double = 0
        var overtonePhase: Double = 0
        var subPhase: Double = 0
        var elapsed: Double = 0
        var duration: Double
        var amplitude: Double
        var kind: PlanetKind
        var pan: Double // -1.0 (left) to +1.0 (right)
    }

    private let engine = AVAudioEngine()
    private let reverb = AVAudioUnitReverb()
    private let delay = AVAudioUnitDelay()
    private var sourceNode: AVAudioSourceNode?
    private let voiceLock = OSAllocatedUnfairLock(initialState: [SynthVoice]())

    private var hapticEngine: CHHapticEngine?
    private let impactLight = UIImpactFeedbackGenerator(style: .light)
    private let impactSoft = UIImpactFeedbackGenerator(style: .soft)

    private var isStarted = false
    var isMuted: Bool = false
    var hapticsEnabled: Bool = true

    init() {
        setupHaptics()
    }

    func startIfNeeded() {
        guard !isStarted else { return }
        isStarted = true

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Audio session setup may be limited in some preview environments.
        }

        let mainMixer = engine.mainMixerNode
        let outputFormat = engine.outputNode.inputFormat(forBus: 0)
        let sampleRate = outputFormat.sampleRate > 0 ? outputFormat.sampleRate : 44_100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            return
        }

        let lock = voiceLock
        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let dt = 1.0 / sampleRate

            lock.withLock { voices in
                guard !voices.isEmpty else {
                    for buffer in ablPointer {
                        if let data = buffer.mData {
                            memset(data, 0, Int(buffer.mDataByteSize))
                        }
                    }
                    return
                }

                let leftPtr = ablPointer[0].mData?.assumingMemoryBound(to: Float.self)
                let rightPtr = ablPointer.count > 1
                    ? ablPointer[1].mData?.assumingMemoryBound(to: Float.self)
                    : leftPtr

                for frame in 0..<Int(frameCount) {
                    var mixL = 0.0
                    var mixR = 0.0

                    for idx in voices.indices {
                        var v = voices[idx]
                        let t = v.elapsed
                        let attack = 0.008
                        let attackEnv = t < attack ? (t / attack) : 1.0
                        let decayRate: Double
                        switch v.kind {
                        case .crystal: decayRate = 2.6
                        case .marimba: decayRate = 4.2
                        case .pulsar:  decayRate = 1.8
                        case .comet:   decayRate = 3.2
                        }
                        let env = attackEnv * exp(-t * decayRate)

                        let sample: Double
                        switch v.kind {
                        case .crystal:
                            // Crystalline celesta/bell with subtle FM shimmer
                            let mod = sin(v.overtonePhase) * 0.45 * exp(-t * 5.5)
                            let main = sin(v.phase + mod)
                            let bell = sin(v.overtonePhase * 2.756) * 0.22 * exp(-t * 6.0)
                            sample = (main + bell) * env

                        case .marimba:
                            // Warm woody marimba/kalimba tone
                            let fundamental = sin(v.phase)
                            let fourth = sin(v.overtonePhase * 4.0) * 0.25 * exp(-t * 16.0)
                            sample = (fundamental + fourth) * env

                        case .pulsar:
                            // Deep velvet sub-bass & warm fifth overtone
                            let warm = sin(v.phase) + 0.35 * sin(v.subPhase) + 0.15 * sin(v.overtonePhase * 1.5)
                            sample = tanh(warm * 0.85) * env

                        case .comet:
                            // Plucked cosmic harp with gentle 2nd & 3rd harmonics
                            let h1 = sin(v.phase)
                            let h2 = sin(v.phase * 2.0) * 0.35 * exp(-t * 4.5)
                            let h3 = sin(v.phase * 3.0) * 0.15 * exp(-t * 7.0)
                            sample = (h1 + h2 + h3) * env
                        }

                        let scaled = sample * v.amplitude
                        let panAngle = (v.pan + 1.0) * 0.25 * .pi
                        mixL += scaled * cos(panAngle)
                        mixR += scaled * sin(panAngle)

                        let twoPi = 2.0 * Double.pi
                        v.phase += twoPi * v.frequency * dt
                        if v.phase > twoPi { v.phase -= twoPi }
                        v.overtonePhase += twoPi * v.frequency * dt
                        if v.overtonePhase > twoPi { v.overtonePhase -= twoPi }
                        v.subPhase += twoPi * (v.frequency * 0.5) * dt
                        if v.subPhase > twoPi { v.subPhase -= twoPi }
                        v.elapsed += dt
                        voices[idx] = v
                    }

                    // Soft limiter to prevent clipping when many strings ring together
                    leftPtr?[frame] = Float(tanh(mixL * 0.9))
                    rightPtr?[frame] = Float(tanh(mixR * 0.9))
                }

                voices.removeAll { $0.elapsed >= $0.duration }
            }

            return noErr
        }

        sourceNode = node
        engine.attach(node)
        engine.attach(delay)
        engine.attach(reverb)

        delay.delayTime = 0.28
        delay.feedback = 28
        delay.lowPassCutoff = 4200
        delay.wetDryMix = 20

        reverb.loadFactoryPreset(.largeHall2)
        reverb.wetDryMix = 34

        engine.connect(node, to: delay, format: format)
        engine.connect(delay, to: reverb, format: format)
        engine.connect(reverb, to: mainMixer, format: format)
        mainMixer.outputVolume = 0.85

        do {
            try engine.start()
        } catch {
            isStarted = false
        }
    }

    func pluck(frequency: Double, kind: PlanetKind, velocityStrength: Double, pan: Double) {
        if hapticsEnabled {
            triggerHaptic(strength: velocityStrength, kind: kind)
        }
        guard !isMuted else { return }
        startIfNeeded()

        let clampedAmp = max(0.08, min(0.32, velocityStrength * 0.28))
        let clampedPan = max(-0.85, min(0.85, pan))
        let duration: Double = (kind == .pulsar) ? 2.6 : 2.1

        let voice = SynthVoice(
            frequency: frequency,
            duration: duration,
            amplitude: clampedAmp,
            kind: kind,
            pan: clampedPan
        )

        voiceLock.withLock { voices in
            if voices.count >= 24 {
                voices.removeFirst()
            }
            voices.append(voice)
        }
    }

    // MARK: - CoreHaptics

    private func setupHaptics() {
        impactLight.prepare()
        impactSoft.prepare()

        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.resetHandler = { [weak self] in
                try? self?.hapticEngine?.start()
            }
            try engine.start()
            self.hapticEngine = engine
        } catch {
            hapticEngine = nil
        }
    }

    private func triggerHaptic(strength: Double, kind: PlanetKind) {
        let clamped = Float(max(0.25, min(1.0, strength)))
        if let hapticEngine {
            let sharpness: Float
            switch kind {
            case .crystal: sharpness = 0.85
            case .marimba: sharpness = 0.45
            case .pulsar:  sharpness = 0.20
            case .comet:   sharpness = 0.72
            }
            let intensityParam = CHHapticEventParameter(parameterID: .hapticIntensity, value: clamped * 0.7)
            let sharpnessParam = CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [intensityParam, sharpnessParam],
                relativeTime: 0
            )
            if let pattern = try? CHHapticPattern(events: [event], parameters: []),
               let player = try? hapticEngine.makePlayer(with: pattern) {
                try? player.start(atTime: 0)
                return
            }
        }
        DispatchQueue.main.async {
            if kind == .pulsar {
                self.impactSoft.impactOccurred(intensity: CGFloat(clamped))
            } else {
                self.impactLight.impactOccurred(intensity: CGFloat(clamped * 0.75))
            }
        }
    }
}
