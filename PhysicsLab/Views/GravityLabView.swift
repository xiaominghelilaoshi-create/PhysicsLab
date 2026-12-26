import SwiftUI
import UIKit

struct GravityLabView: View {
    @ObservedObject var engine: GravityEngine
    @State private var dragStart: CGPoint?
    @State private var dragCurrent: CGPoint?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.02, green: 0.025, blue: 0.055)

                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        engine.step(at: timeline.date)
                        drawUniverse(context: &context, size: size)
                    }
                    .overlay(alignment: .topLeading) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(engine.isPaused ? Color.orange : Color.cyan)
                                .frame(width: 7, height: 7)
                            Text("天体 \(engine.totalBodyCount)")
                                .font(.caption2.monospacedDigit().weight(.bold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.65))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                        .padding(.leading, 12)
                        .padding(.top, 8)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if dragStart == nil {
                                dragStart = value.startLocation
                            }
                            dragCurrent = value.location
                        }
                        .onEnded { value in
                            let start = dragStart ?? value.startLocation
                            engine.launch(from: start, to: value.location)
                            dragStart = nil
                            dragCurrent = nil
                        }
                )

                VStack(spacing: 0) {
                    topBar
                    Spacer()
                    Text("按住并向反方向拖拽，弹弓发射天体进入轨道")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                        .padding(.bottom, 6)
                    bottomTools
                }
            }
            .onAppear { engine.updateCanvasSize(geo.size) }
            .onChange(of: geo.size) { _, newSize in
                engine.updateCanvasSize(newSize)
            }
        }
    }

    private func drawUniverse(context: inout GraphicsContext, size: CGSize) {
        // Subtle background grid
        let gridStep: CGFloat = 44
        var gridPath = Path()
        var x: CGFloat = 0
        while x < size.width {
            gridPath.move(to: CGPoint(x: x, y: 0))
            gridPath.addLine(to: CGPoint(x: x, y: size.height))
            x += gridStep
        }
        var y: CGFloat = 0
        while y < size.height {
            gridPath.move(to: CGPoint(x: 0, y: y))
            gridPath.addLine(to: CGPoint(x: size.width, y: y))
            y += gridStep
        }
        context.stroke(gridPath, with: .color(Color.white.opacity(0.035)), lineWidth: 0.5)

        // Draw particle trails & glowing bodies
        for p in engine.particles {
            let color = Color(hue: p.hue.truncatingRemainder(dividingBy: 1.0), saturation: 0.82, brightness: 1.0)
            if engine.showTrails && p.trail.count > 1 {
                var trailPath = Path()
                trailPath.move(to: p.trail[0])
                for pt in p.trail.dropFirst() {
                    trailPath.addLine(to: pt)
                }
                context.stroke(trailPath, with: .color(color.opacity(0.42)), lineWidth: max(1.0, p.size * 0.45))
            }
            let r = CGFloat(p.size)
            let rect = CGRect(x: p.x - p.size, y: p.y - p.size, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: rect), with: .color(color))
        }

        // Draw attractors (Stars / Black Holes / White Holes)
        for a in engine.attractors {
            let center = CGPoint(x: a.x, y: a.y)
            let r = CGFloat(a.radius)
            if a.isBlackHole {
                // Accretion halo
                let haloRect = CGRect(x: center.x - r * 2.1, y: center.y - r * 2.1, width: r * 4.2, height: r * 4.2)
                context.fill(
                    Path(ellipseIn: haloRect),
                    with: .radialGradient(
                        Gradient(colors: [Color.purple.opacity(0.75), Color.orange.opacity(0.35), Color.clear]),
                        center: center,
                        startRadius: r * 0.7,
                        endRadius: r * 2.1
                    )
                )
                let coreRect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: coreRect), with: .color(.black))
                context.stroke(Path(ellipseIn: coreRect), with: .color(Color.orange.opacity(0.9)), lineWidth: 1.8)
            } else if a.mass < 0 {
                // Repulsive White Hole
                let haloRect = CGRect(x: center.x - r * 2.2, y: center.y - r * 2.2, width: r * 4.4, height: r * 4.4)
                context.fill(
                    Path(ellipseIn: haloRect),
                    with: .radialGradient(
                        Gradient(colors: [Color.white, Color.pink.opacity(0.55), Color.clear]),
                        center: center,
                        startRadius: 2,
                        endRadius: r * 2.2
                    )
                )
            } else {
                // Radiant Star
                let haloRect = CGRect(x: center.x - r * 2.4, y: center.y - r * 2.4, width: r * 4.8, height: r * 4.8)
                context.fill(
                    Path(ellipseIn: haloRect),
                    with: .radialGradient(
                        Gradient(colors: [Color.white, Color.orange.opacity(0.75), Color.orange.opacity(0.15), Color.clear]),
                        center: center,
                        startRadius: r * 0.3,
                        endRadius: r * 2.4
                    )
                )
            }
        }

        // Draw slingshot aim vector while dragging
        if let start = dragStart, let current = dragCurrent {
            var line = Path()
            line.move(to: start)
            let aimEnd = CGPoint(x: start.x + (start.x - current.x), y: start.y + (start.y - current.y))
            line.addLine(to: aimEnd)
            context.stroke(
                line,
                with: .color(engine.selectedTool.tint),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5])
            )
            let dotRect = CGRect(x: start.x - 6, y: start.y - 6, width: 12, height: 12)
            context.fill(Path(ellipseIn: dotRect), with: .color(engine.selectedTool.tint))
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Spacer()

            Menu {
                ForEach(GravityPreset.allCases) { preset in
                    Button(preset.rawValue) {
                        engine.loadPreset(preset)
                    }
                }
            } label: {
                Label("星系预设", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.purple.opacity(0.28))
                    .foregroundStyle(.purple)
                    .clipShape(Capsule())
            }

            Button {
                engine.showTrails.toggle()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Image(systemName: "scribble.variable")
                    .font(.caption.weight(.bold))
                    .frame(width: 30, height: 30)
                    .background(engine.showTrails ? Color.cyan.opacity(0.28) : Color.black.opacity(0.65))
                    .foregroundStyle(engine.showTrails ? .cyan : .white)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                engine.isPaused.toggle()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Image(systemName: engine.isPaused ? "play.fill" : "pause.fill")
                    .font(.caption.weight(.bold))
                    .frame(width: 30, height: 30)
                    .background(engine.isPaused ? Color.yellow.opacity(0.28) : Color.black.opacity(0.65))
                    .foregroundStyle(engine.isPaused ? .yellow : .white)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                engine.clear()
            } label: {
                Image(systemName: "trash")
                    .font(.caption.weight(.bold))
                    .frame(width: 30, height: 30)
                    .background(Color.black.opacity(0.65))
                    .foregroundStyle(.white)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var bottomTools: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(GravityTool.allCases) { tool in
                    let selected = engine.selectedTool == tool
                    Button {
                        engine.selectedTool = tool
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tool.symbol)
                                .font(.caption)
                                .foregroundStyle(tool.tint)
                            Text(tool.rawValue)
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .background(selected ? tool.tint.opacity(0.26) : Color.white.opacity(0.08))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(selected ? tool.tint : Color.white.opacity(0.14), lineWidth: selected ? 1.5 : 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.78))
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.1)), alignment: .top)
    }
}
