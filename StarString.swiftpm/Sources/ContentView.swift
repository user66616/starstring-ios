import SwiftUI

struct ContentView: View {
    @StateObject private var engine = CosmosEngine()
    @State private var showGuideBanner = true
    @State private var showHelpSheet = false

    var body: some View {
        ZStack {
            // Full-bleed interactive cosmos canvas
            CosmosCanvasView(engine: engine)
                .ignoresSafeArea()

            // Floating HUD Overlay
            VStack(spacing: 10) {
                topBar

                if engine.isSongMode {
                    songSectionBar
                        .transition(.move(edge: .top).combined(with: .opacity))
                } else if showGuideBanner {
                    guideTipPill
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Spacer()

                bottomControlDock
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showHelpSheet) {
            helpSheetView
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 7.5) {
                withAnimation(.easeOut(duration: 0.5)) {
                    showGuideBanner = false
                }
            }
        }
    }

    // MARK: - Top Floating Bar

    private var topBar: some View {
        HStack(spacing: 8) {
            // Title & Preset Menu
            Menu {
                ForEach(GalaxyPreset.allCases) { preset in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            engine.loadPreset(preset)
                        }
                    } label: {
                        Label(
                            preset.rawValue,
                            systemImage: engine.activePreset == preset ? "checkmark.circle.fill" : "sparkles"
                        )
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "sparkle")
                        .foregroundStyle(engine.scale.accentColor)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("星弦 StarString")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text(engine.activePreset.rawValue)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.68))
                    }
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
            }

            Spacer()

            // Musical Scale Picker
            Menu {
                ForEach(MusicalScale.allCases) { scale in
                    Button {
                        engine.scale = scale
                    } label: {
                        Label(
                            "\(scale.rawValue) · \(scale.subtitle)",
                            systemImage: engine.scale == scale ? "checkmark" : "music.note"
                        )
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(engine.scale.accentColor)
                        .frame(width: 7, height: 7)
                    Text(engine.scale.rawValue)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
            }

            // Tilt Gravity Toggle (CoreMotion on real iPhone)
            iconButton(
                systemName: engine.tiltGravityEnabled ? "gyroscope" : "gyroscope",
                isActive: engine.tiltGravityEnabled,
                accent: .cyan,
                accessibilityLabel: "重力感应"
            ) {
                engine.tiltGravityEnabled.toggle()
            }

            // Mute Toggle
            iconButton(
                systemName: engine.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                isActive: !engine.isMuted,
                accent: engine.scale.accentColor,
                accessibilityLabel: "音效开关"
            ) {
                engine.isMuted.toggle()
            }

            // Help Button
            iconButton(
                systemName: "questionmark",
                isActive: false,
                accent: .white,
                accessibilityLabel: "玩法说明"
            ) {
                showHelpSheet = true
            }
        }
    }

    private var songSectionBar: some View {
        HStack(spacing: 6) {
            ForEach(Array(TrajectorySong.sections.enumerated()), id: \.offset) { idx, section in
                let active = engine.songSectionIndex == idx
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        engine.selectSongSection(idx)
                    }
                } label: {
                    Text(section.title.replacingOccurrences(of: "《轨迹》· ", with: ""))
                        .font(.caption2.weight(active ? .semibold : .regular))
                        .foregroundStyle(active ? .black : .white.opacity(0.8))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            active ? engine.scale.accentColor : Color.white.opacity(0.07),
                            in: Capsule()
                        )
                }
            }
        }
        .padding(3)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
    }

    private var guideTipPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.draw.fill")
                .font(.caption)
                .foregroundStyle(engine.scale.accentColor)
            Text(currentToolHint)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.9))
            Button {
                withAnimation { showGuideBanner = false }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 0.8))
    }

    private var currentToolHint: String {
        switch engine.activeTool {
        case .launchPlanet:
            return "轻点自动入轨，或按住拖拽弹射星球"
        case .drawString:
            return "在星空中拖动绘制星弦，越短音高越高"
        case .placeAttractor:
            return "点击空白处放置新恒星，点击已有恒星移除"
        }
    }

    // MARK: - Bottom Control Dock

    private var bottomControlDock: some View {
        VStack(spacing: 10) {
            // Planet timbre selector (shown in Launch Planet mode)
            if engine.activeTool == .launchPlanet {
                HStack(spacing: 8) {
                    ForEach(PlanetKind.allCases) { kind in
                        let selected = engine.selectedPlanetKind == kind
                        Button {
                            engine.selectedPlanetKind = kind
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(kind.color)
                                    .frame(width: 8, height: 8)
                                Text(kind.rawValue)
                                    .font(.caption.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? .white : .white.opacity(0.72))
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(
                                selected
                                    ? kind.color.opacity(0.28)
                                    : Color.white.opacity(0.06),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().strokeBorder(
                                    selected ? kind.color.opacity(0.85) : .white.opacity(0.12),
                                    lineWidth: 1
                                )
                            )
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            // Main tool bar + transport controls
            HStack(spacing: 8) {
                // Tool Mode Switcher
                HStack(spacing: 4) {
                    ForEach(InteractionTool.allCases) { tool in
                        let active = engine.activeTool == tool
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                engine.activeTool = tool
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: tool.icon)
                                    .font(.caption.weight(.semibold))
                                Text(tool.rawValue)
                                    .font(.caption.weight(active ? .semibold : .medium))
                            }
                            .foregroundStyle(active ? .black : .white.opacity(0.85))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                active ? Color.white : Color.clear,
                                in: Capsule()
                            )
                        }
                    }
                }
                .padding(3)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))

                Spacer(minLength: 4)

                // Speed cycle button (0.5x / 1.0x / 1.6x)
                Button {
                    if engine.timeScale < 0.8 {
                        engine.timeScale = 1.0
                    } else if engine.timeScale < 1.3 {
                        engine.timeScale = 1.6
                    } else {
                        engine.timeScale = 0.5
                    }
                } label: {
                    Text(String(format: "%.1fx", engine.timeScale))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 34)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 0.8))
                }

                // Play / Pause
                iconButton(
                    systemName: engine.isPaused ? "play.fill" : "pause.fill",
                    isActive: !engine.isPaused,
                    accent: engine.scale.accentColor,
                    accessibilityLabel: "播放或暂停"
                ) {
                    engine.isPaused.toggle()
                }

                // Undo
                iconButton(
                    systemName: "arrow.uturn.backward",
                    isActive: false,
                    accent: .white,
                    accessibilityLabel: "撤销"
                ) {
                    engine.undoLast()
                }

                // Clear
                iconButton(
                    systemName: "trash",
                    isActive: false,
                    accent: .red,
                    accessibilityLabel: "清空"
                ) {
                    engine.clearEntities()
                }
            }
        }
    }

    private func iconButton(
        systemName: String,
        isActive: Bool,
        accent: Color,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isActive ? accent : .white.opacity(0.85))
                .frame(width: 34, height: 34)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(
                    Circle().strokeBorder(
                        isActive ? accent.opacity(0.65) : .white.opacity(0.14),
                        lineWidth: 0.9
                    )
                )
        }
        .accessibilityLabel(accessibilityLabel)
    }

    // MARK: - Help Sheet

    private var helpSheetView: some View {
        NavigationStack {
            List {
                Section("核心玩法") {
                    Label("发射星球：轻点自动生成圆形轨道，或拖拽弹射任意椭圆轨道。", systemImage: "circle.dashed")
                    Label("绘制星弦：拉出发光琴弦，星球穿过即自动拨响，弦越短音高越高。", systemImage: "line.diagonal")
                    Label("引力星核：放置多颗恒星，打造双星混沌或 8 字形轨道。", systemImage: "sun.max.fill")
                }
                Section("四大音色星球") {
                    ForEach(PlanetKind.allCases) { kind in
                        HStack {
                            Circle().fill(kind.color).frame(width: 10, height: 10)
                            Text(kind.rawValue).fontWeight(.medium)
                            Spacer()
                            Text(timbreDescription(for: kind))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Section("iPhone 特色体验") {
                    Label("实时音频合成器：零音频资源包，全实时混响与立体声延迟。", systemImage: "waveform")
                    Label("CoreHaptics 触感：每次拨弦都会随星球速度触发细腻震动。", systemImage: "iphone.radiowaves.left.and.right")
                    Label("重力感应：开启右上角陀螺仪按钮后，倾斜手机即可扰动星轨。", systemImage: "gyroscope")
                }
            }
            .navigationTitle("星弦 StarString")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("开始演奏") { showHelpSheet = false }
                }
            }
        }
    }

    private func timbreDescription(for kind: PlanetKind) -> String {
        switch kind {
        case .crystal: return "清脆钢片琴 / 高音钟声"
        case .marimba: return "温暖木质马林巴"
        case .pulsar:  return "深沉丝绒低音脉冲"
        case .comet:   return "轻盈长尾竖琴泛音"
        }
    }
}
