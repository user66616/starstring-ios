import SwiftUI

/// High-frame-rate cosmic rendering canvas driven by TimelineView(.animation).
struct CosmosCanvasView: View {
    @ObservedObject var engine: CosmosEngine

    var body: some View {
        TimelineView(.animation) { timeline in
            GeometryReader { geo in
                let size = geo.size
                Canvas { context, canvasSize in
                    engine.step(at: timeline.date, in: canvasSize)
                    drawBackground(in: &context, size: canvasSize, time: timeline.date.timeIntervalSinceReferenceDate)
                    drawSongOrbitGuides(in: &context)
                    drawRipples(in: &context)
                    drawStrings(in: &context)
                    drawGravityStars(in: &context)
                    drawTrailsAndPlanets(in: &context)
                    drawSparks(in: &context)
                    drawActiveGestureOverlay(in: &context)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            engine.handleDragChanged(start: value.startLocation, current: value.location)
                        }
                        .onEnded { value in
                            engine.handleDragEnded(start: value.startLocation, end: value.location)
                        }
                )
                .onAppear {
                    engine.ensureInitialized(for: size)
                }
            }
        }
    }

    // MARK: - Render Passes

    private func drawBackground(in context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let bgRect = CGRect(origin: .zero, size: size)
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.46)

        // Deep space base gradient
        let baseGradient = Gradient(colors: [
            Color(red: 0.04, green: 0.05, blue: 0.13),
            Color(red: 0.02, green: 0.02, blue: 0.07),
            Color(red: 0.01, green: 0.01, blue: 0.04)
        ])
        context.fill(
            Path(bgRect),
            with: .radialGradient(
                baseGradient,
                center: center,
                startRadius: 20,
                endRadius: max(size.width, size.height) * 0.85
            )
        )

        // Subtle nebula tint matching the current musical scale
        let nebulaGradient = Gradient(colors: [
            engine.scale.accentColor.opacity(0.14),
            engine.scale.accentColor.opacity(0.03),
            .clear
        ])
        context.fill(
            Path(bgRect),
            with: .radialGradient(
                nebulaGradient,
                center: CGPoint(x: size.width * 0.5, y: size.height * 0.45),
                startRadius: 10,
                endRadius: min(size.width, size.height) * 0.62
            )
        )

        // Twinkling starfield
        for star in engine.backgroundStars {
            let twinkle = 0.55 + 0.45 * sin(time * star.twinkleSpeed + star.twinkleOffset)
            let opacity = star.baseOpacity * twinkle
            let pt = CGPoint(
                x: star.normalizedPosition.x * size.width,
                y: star.normalizedPosition.y * size.height
            )
            let rect = CGRect(
                x: pt.x - star.size * 0.5,
                y: pt.y - star.size * 0.5,
                width: star.size,
                height: star.size
            )
            context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(opacity)))
        }
    }

    private func drawGravityStars(in context: inout GraphicsContext) {
        for star in engine.stars {
            let pulse = 1.0 + 0.09 * sin(star.pulsePhase)
            let haloRadius = star.radius * 3.6 * pulse

            // Outer corona glow
            let corona = Gradient(colors: [
                Color(red: 1.0, green: 0.90, blue: 0.62).opacity(0.50),
                Color(red: 1.0, green: 0.64, blue: 0.28).opacity(0.18),
                .clear
            ])
            let haloRect = CGRect(
                x: star.position.x - haloRadius,
                y: star.position.y - haloRadius,
                width: haloRadius * 2,
                height: haloRadius * 2
            )
            context.fill(
                Path(ellipseIn: haloRect),
                with: .radialGradient(corona, center: star.position, startRadius: star.radius * 0.3, endRadius: haloRadius)
            )

            // Faint orbital gravity ring
            let ringRadius = star.radius * 1.65 * pulse
            let ringRect = CGRect(
                x: star.position.x - ringRadius,
                y: star.position.y - ringRadius,
                width: ringRadius * 2,
                height: ringRadius * 2
            )
            context.stroke(
                Path(ellipseIn: ringRect),
                with: .color(Color(red: 1.0, green: 0.88, blue: 0.65).opacity(0.22)),
                lineWidth: 1.0
            )

            // Bright star core
            let coreRect = CGRect(
                x: star.position.x - star.radius,
                y: star.position.y - star.radius,
                width: star.radius * 2,
                height: star.radius * 2
            )
            let coreGradient = Gradient(colors: [
                .white,
                Color(red: 1.0, green: 0.92, blue: 0.68),
                Color(red: 1.0, green: 0.68, blue: 0.32)
            ])
            context.fill(
                Path(ellipseIn: coreRect),
                with: .radialGradient(coreGradient, center: star.position, startRadius: 1, endRadius: star.radius)
            )
        }
    }

    private func drawStrings(in context: inout GraphicsContext) {
        for line in engine.strings {
            let dx = line.end.x - line.start.x
            let dy = line.end.y - line.start.y
            let len = max(1.0, hypot(dx, dy))
            let nx = -dy / len
            let ny = dx / len

            let displacement = sin(line.vibrationPhase) * line.vibrationAmplitude
            let t = CGFloat(line.pluckPointT)
            let control = CGPoint(
                x: line.start.x + dx * t + nx * CGFloat(displacement),
                y: line.start.y + dy * t + ny * CGFloat(displacement)
            )

            var path = Path()
            path.move(to: line.start)
            path.addQuadCurve(to: line.end, control: control)

            let baseColor = line.flashIntensity > 0.05 ? line.lastColor : engine.scale.accentColor

            // Soft outer glow
            context.stroke(
                path,
                with: .color(baseColor.opacity(0.22 + line.flashIntensity * 0.55)),
                style: StrokeStyle(lineWidth: 7.5 + CGFloat(line.flashIntensity) * 6.0, lineCap: .round)
            )

            // Core luminous string
            context.stroke(
                path,
                with: .color(Color.white.opacity(0.55 + line.flashIntensity * 0.45)),
                style: StrokeStyle(lineWidth: 1.6 + CGFloat(line.flashIntensity) * 1.4, lineCap: .round)
            )

            // Glowing anchor pins
            for endpoint in [line.start, line.end] {
                let pinSize: CGFloat = 6.0 + CGFloat(line.flashIntensity) * 2.5
                let pinRect = CGRect(
                    x: endpoint.x - pinSize * 0.5,
                    y: endpoint.y - pinSize * 0.5,
                    width: pinSize,
                    height: pinSize
                )
                context.fill(Path(ellipseIn: pinRect), with: .color(baseColor.opacity(0.5)))
                let innerRect = pinRect.insetBy(dx: 1.6, dy: 1.6)
                context.fill(Path(ellipseIn: innerRect), with: .color(.white))
            }
        }
    }

    private func drawSongOrbitGuides(in context: inout GraphicsContext) {
        guard engine.isSongMode, let sun = engine.stars.first else { return }
        let rings: [(CGFloat, Double)] = [
            (engine.songInnerRadius, 0.24),
            (engine.songOuterRadius, 0.14)
        ]
        for (radius, opacity) in rings {
            let rect = CGRect(
                x: sun.position.x - radius,
                y: sun.position.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(engine.scale.accentColor.opacity(opacity)),
                style: StrokeStyle(lineWidth: 1.1, dash: [4, 6])
            )
        }
    }

    private func drawTrailsAndPlanets(in context: inout GraphicsContext) {
        var allPlanets = engine.planets
        if let chordP = engine.songChordPlanet { allPlanets.append(chordP) }
        if let melodyP = engine.songMelodyPlanet { allPlanets.append(melodyP) }

        for planet in allPlanets {
            // Smooth tapered luminous trail
            if planet.trail.count >= 2 {
                let count = planet.trail.count
                for idx in 1..<count {
                    let progress = Double(idx) / Double(count)
                    var seg = Path()
                    seg.move(to: planet.trail[idx - 1])
                    seg.addLine(to: planet.trail[idx])
                    context.stroke(
                        seg,
                        with: .color(planet.kind.color.opacity(progress * 0.55)),
                        style: StrokeStyle(
                            lineWidth: max(1.0, planet.kind.radius * 0.72 * CGFloat(progress)),
                            lineCap: .round
                        )
                    )
                }
            }

            // Planet outer aura
            let glowBoost = 1.0 + planet.glowIntensity * 0.85
            let auraR = planet.kind.radius * 2.5 * CGFloat(glowBoost)
            let auraRect = CGRect(
                x: planet.position.x - auraR,
                y: planet.position.y - auraR,
                width: auraR * 2,
                height: auraR * 2
            )
            let aura = Gradient(colors: [
                planet.kind.color.opacity(0.55 + planet.glowIntensity * 0.35),
                planet.kind.color.opacity(0.08),
                .clear
            ])
            context.fill(
                Path(ellipseIn: auraRect),
                with: .radialGradient(aura, center: planet.position, startRadius: 1, endRadius: auraR)
            )

            // Planet body
            let r = planet.kind.radius
            let bodyRect = CGRect(
                x: planet.position.x - r,
                y: planet.position.y - r,
                width: r * 2,
                height: r * 2
            )
            let bodyGrad = Gradient(colors: [.white, planet.kind.color])
            context.fill(
                Path(ellipseIn: bodyRect),
                with: .radialGradient(
                    bodyGrad,
                    center: CGPoint(x: planet.position.x - r * 0.25, y: planet.position.y - r * 0.25),
                    startRadius: 1,
                    endRadius: r * 1.1
                )
            )
        }
    }

    private func drawSparks(in context: inout GraphicsContext) {
        for spark in engine.sparks {
            let alpha = max(0, spark.life / max(0.01, spark.maxLife))
            let rect = CGRect(
                x: spark.position.x - spark.size * 0.5,
                y: spark.position.y - spark.size * 0.5,
                width: spark.size,
                height: spark.size
            )
            context.fill(Path(ellipseIn: rect), with: .color(spark.color.opacity(alpha)))
        }
    }

    private func drawRipples(in context: inout GraphicsContext) {
        for ripple in engine.ripples {
            let rect = CGRect(
                x: ripple.center.x - ripple.radius,
                y: ripple.center.y - ripple.radius,
                width: ripple.radius * 2,
                height: ripple.radius * 2
            )
            context.stroke(
                Path(ellipseIn: rect),
                with: .color(ripple.color.opacity(max(0, ripple.opacity * 0.65))),
                lineWidth: 1.8
            )
        }
    }

    private func drawActiveGestureOverlay(in context: inout GraphicsContext) {
        guard let start = engine.dragStart, let current = engine.dragCurrent else { return }

        switch engine.activeTool {
        case .launchPlanet:
            // Draw predicted curved orbital trajectory
            if engine.predictedOrbitPath.count >= 2 {
                var orbitPath = Path()
                orbitPath.move(to: engine.predictedOrbitPath[0])
                for pt in engine.predictedOrbitPath.dropFirst() {
                    orbitPath.addLine(to: pt)
                }
                context.stroke(
                    orbitPath,
                    with: .color(engine.selectedPlanetKind.color.opacity(0.65)),
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round, dash: [5, 6])
                )
            }

            // Draw slingshot pull tether
            var tether = Path()
            tether.move(to: start)
            tether.addLine(to: current)
            context.stroke(
                tether,
                with: .color(Color.white.opacity(0.55)),
                style: StrokeStyle(lineWidth: 1.5, dash: [3, 4])
            )

            // Preview planet at launch origin
            let r = engine.selectedPlanetKind.radius
            let previewRect = CGRect(x: start.x - r, y: start.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: previewRect), with: .color(engine.selectedPlanetKind.color))

        case .drawString:
            var previewLine = Path()
            previewLine.move(to: start)
            previewLine.addLine(to: current)
            context.stroke(
                previewLine,
                with: .color(engine.scale.accentColor.opacity(0.85)),
                style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: [6, 5])
            )
            for pt in [start, current] {
                let rect = CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: rect), with: .color(.white))
            }

        case .placeAttractor:
            let ring = CGRect(x: start.x - 24, y: start.y - 24, width: 48, height: 48)
            context.stroke(
                Path(ellipseIn: ring),
                with: .color(Color(red: 1.0, green: 0.85, blue: 0.45).opacity(0.8)),
                style: StrokeStyle(lineWidth: 1.8, dash: [4, 4])
            )
        }
    }
}
