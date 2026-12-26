import Foundation
import SwiftUI
import UIKit

enum GravityTool: String, CaseIterable, Identifiable {
    case planet = "发射行星"
    case swarm = "星尘爆发"
    case star = "恒星"
    case blackHole = "黑洞"
    case whiteHole = "斥力白洞"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .planet: return "globe.asia.australia.fill"
        case .swarm: return "sparkles"
        case .star: return "sun.max.fill"
        case .blackHole: return "circle.inset.filled"
        case .whiteHole: return "rays"
        }
    }

    var tint: Color {
        switch self {
        case .planet: return .cyan
        case .swarm: return .mint
        case .star: return .orange
        case .blackHole: return .purple
        case .whiteHole: return .pink
        }
    }
}

enum GravityPreset: String, CaseIterable, Identifiable {
    case solar = "太阳系"
    case binary = "双星共舞"
    case collision = "星系碰撞"

    var id: String { rawValue }
}

struct GravityAttractor: Identifiable {
    let id = UUID()
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var mass: Double // negative for white hole repulsion
    var radius: Double
    var isBlackHole: Bool
    var isStatic: Bool
}

struct OrbitParticle {
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var hue: Double
    var size: Double
    var trail: [CGPoint]
}

@MainActor
final class GravityEngine: ObservableObject {
    @Published var selectedTool: GravityTool = .planet
    @Published var isPaused: Bool = false
    @Published var showTrails: Bool = true

    var attractors: [GravityAttractor] = []
    var particles: [OrbitParticle] = []
    var totalBodyCount: Int { attractors.count + particles.count }

    private var canvasSize: CGSize = CGSize(width: 390, height: 680)
    private var didInitialLoad = false
    private var lastFrameDate: Date?
    private let G: Double = 2400.0
    private let maxParticles = 420

    func step(at date: Date) {
        defer { lastFrameDate = date }
        guard let prev = lastFrameDate else { return }
        step(dt: date.timeIntervalSince(prev))
    }

    func updateCanvasSize(_ size: CGSize) {
        guard size.width > 50, size.height > 50 else { return }
        canvasSize = size
        if !didInitialLoad {
            didInitialLoad = true
            loadPreset(.solar)
        }
    }

    func clear() {
        attractors.removeAll()
        particles.removeAll()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func loadPreset(_ preset: GravityPreset) {
        attractors.removeAll()
        particles.removeAll()
        let cx = Double(canvasSize.width / 2)
        let cy = Double(canvasSize.height / 2)
        let minDim = Double(min(canvasSize.width, canvasSize.height))

        switch preset {
        case .solar:
            let sunMass = 140.0
            attractors.append(GravityAttractor(x: cx, y: cy, vx: 0, vy: 0, mass: sunMass, radius: 18, isBlackHole: false, isStatic: true))
            let radii = [0.14, 0.21, 0.29, 0.37, 0.44].map { $0 * minDim }
            let hues = [0.52, 0.58, 0.35, 0.08, 0.78]
            for (i, r) in radii.enumerated() {
                let angle = Double(i) * 1.25
                let speed = sqrt(G * sunMass / r)
                let px = cx + cos(angle) * r
                let py = cy + sin(angle) * r
                let vx = -sin(angle) * speed
                let vy = cos(angle) * speed
                particles.append(OrbitParticle(x: px, y: py, vx: vx, vy: vy, hue: hues[i], size: 4.5, trail: []))
            }
            // Asteroid belt
            for _ in 0..<110 {
                let r = minDim * Double.random(in: 0.24...0.45)
                let angle = Double.random(in: 0...(2 * .pi))
                let speed = sqrt(G * sunMass / r) * Double.random(in: 0.94...1.06)
                particles.append(OrbitParticle(
                    x: cx + cos(angle) * r,
                    y: cy + sin(angle) * r,
                    vx: -sin(angle) * speed,
                    vy: cos(angle) * speed,
                    hue: Double.random(in: 0.48...0.65),
                    size: Double.random(in: 1.6...2.6),
                    trail: []
                ))
            }

        case .binary:
            let sep = minDim * 0.16
            let starMass = 95.0
            let orbitV = sqrt(G * starMass / (4.0 * sep))
            attractors.append(GravityAttractor(x: cx - sep, y: cy, vx: 0, vy: -orbitV, mass: starMass, radius: 14, isBlackHole: false, isStatic: false))
            attractors.append(GravityAttractor(x: cx + sep, y: cy, vx: 0, vy: orbitV, mass: starMass, radius: 14, isBlackHole: false, isStatic: false))
            for _ in 0..<160 {
                let r = minDim * Double.random(in: 0.26...0.47)
                let angle = Double.random(in: 0...(2 * .pi))
                let speed = sqrt(G * (starMass * 2.0) / r) * Double.random(in: 0.92...1.08)
                particles.append(OrbitParticle(
                    x: cx + cos(angle) * r,
                    y: cy + sin(angle) * r,
                    vx: -sin(angle) * speed,
                    vy: cos(angle) * speed,
                    hue: Double.random(in: 0.05...0.62),
                    size: Double.random(in: 1.8...3.0),
                    trail: []
                ))
            }

        case .collision:
            let offset = minDim * 0.22
            let bhMass = 120.0
            let g1x = cx - offset, g1y = cy - offset * 0.5
            let g2x = cx + offset, g2y = cy + offset * 0.5
            attractors.append(GravityAttractor(x: g1x, y: g1y, vx: 22, vy: 8, mass: bhMass, radius: 15, isBlackHole: true, isStatic: false))
            attractors.append(GravityAttractor(x: g2x, y: g2y, vx: -22, vy: -8, mass: bhMass, radius: 15, isBlackHole: true, isStatic: false))
            for (gx, gy, gvx, gvy, baseHue) in [(g1x, g1y, 22.0, 8.0, 0.54), (g2x, g2y, -22.0, -8.0, 0.85)] {
                for _ in 0..<95 {
                    let r = minDim * Double.random(in: 0.08...0.24)
                    let angle = Double.random(in: 0...(2 * .pi))
                    let speed = sqrt(G * bhMass / r) * Double.random(in: 0.92...1.06)
                    particles.append(OrbitParticle(
                        x: gx + cos(angle) * r,
                        y: gy + sin(angle) * r,
                        vx: gvx - sin(angle) * speed,
                        vy: gvy + cos(angle) * speed,
                        hue: baseHue + Double.random(in: -0.08...0.08),
                        size: Double.random(in: 1.6...2.8),
                        trail: []
                    ))
                }
            }
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func launch(from start: CGPoint, to end: CGPoint) {
        let vx = Double(start.x - end.x) * 2.2
        let vy = Double(start.y - end.y) * 2.2

        switch selectedTool {
        case .planet:
            particles.append(OrbitParticle(
                x: Double(start.x),
                y: Double(start.y),
                vx: vx,
                vy: vy,
                hue: Double.random(in: 0.45...0.72),
                size: 4.5,
                trail: []
            ))
        case .swarm:
            for _ in 0..<28 {
                let jitterX = Double.random(in: -14...14)
                let jitterY = Double.random(in: -14...14)
                let jvx = Double.random(in: -22...22)
                let jvy = Double.random(in: -22...22)
                particles.append(OrbitParticle(
                    x: Double(start.x) + jitterX,
                    y: Double(start.y) + jitterY,
                    vx: vx + jvx,
                    vy: vy + jvy,
                    hue: Double.random(in: 0.38...0.92),
                    size: Double.random(in: 1.8...3.2),
                    trail: []
                ))
            }
        case .star:
            attractors.append(GravityAttractor(
                x: Double(start.x), y: Double(start.y),
                vx: vx * 0.2, vy: vy * 0.2,
                mass: 115, radius: 15, isBlackHole: false, isStatic: hypot(vx, vy) < 12
            ))
        case .blackHole:
            attractors.append(GravityAttractor(
                x: Double(start.x), y: Double(start.y),
                vx: vx * 0.15, vy: vy * 0.15,
                mass: 190, radius: 17, isBlackHole: true, isStatic: hypot(vx, vy) < 12
            ))
        case .whiteHole:
            attractors.append(GravityAttractor(
                x: Double(start.x), y: Double(start.y),
                vx: 0, vy: 0,
                mass: -130, radius: 14, isBlackHole: false, isStatic: true
            ))
        }

        if particles.count > maxParticles {
            particles.removeFirst(particles.count - maxParticles)
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    func step(dt rawDt: Double) {
        if isPaused { return }
        let dt = min(max(rawDt, 0.004), 0.025)
        let softening = 260.0

        // Mutual attraction among moving attractors
        if attractors.count > 1 {
            for i in 0..<attractors.count {
                if attractors[i].isStatic { continue }
                var ax = 0.0, ay = 0.0
                for j in 0..<attractors.count where i != j {
                    let dx = attractors[j].x - attractors[i].x
                    let dy = attractors[j].y - attractors[i].y
                    let distSq = dx * dx + dy * dy + softening * 3.0
                    let invDist = 1.0 / sqrt(distSq)
                    let force = G * attractors[j].mass / distSq
                    ax += force * dx * invDist
                    ay += force * dy * invDist
                }
                attractors[i].vx += ax * dt
                attractors[i].vy += ay * dt
            }
            for i in 0..<attractors.count where !attractors[i].isStatic {
                attractors[i].x += attractors[i].vx * dt
                attractors[i].y += attractors[i].vy * dt
            }
        }

        // Update particles
        let maxTrail = showTrails ? 18 : 0
        var surviving: [OrbitParticle] = []
        surviving.reserveCapacity(particles.count)

        for var p in particles {
            var ax = 0.0
            var ay = 0.0
            var absorbed = false

            for a in attractors {
                let dx = a.x - p.x
                let dy = a.y - p.y
                let distSq = dx * dx + dy * dy
                if a.isBlackHole && distSq < (a.radius * a.radius * 0.85) {
                    absorbed = true
                    break
                }
                let softSq = distSq + softening
                let invDist = 1.0 / sqrt(softSq)
                let accel = G * a.mass / softSq
                ax += accel * dx * invDist
                ay += accel * dy * invDist
            }

            if absorbed { continue }

            p.vx += ax * dt
            p.vy += ay * dt
            p.x += p.vx * dt
            p.y += p.vy * dt

            // Drop far-flung escaped particles
            let margin = 450.0
            if p.x < -margin || p.x > Double(canvasSize.width) + margin || p.y < -margin || p.y > Double(canvasSize.height) + margin {
                continue
            }

            if maxTrail > 0 {
                p.trail.append(CGPoint(x: p.x, y: p.y))
                if p.trail.count > maxTrail {
                    p.trail.removeFirst(p.trail.count - maxTrail)
                }
            } else if !p.trail.isEmpty {
                p.trail.removeAll(keepingCapacity: false)
            }
            surviving.append(p)
        }

        particles = surviving
    }
}
