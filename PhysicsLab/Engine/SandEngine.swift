import CoreGraphics
import Foundation
import UIKit

enum SandElement: UInt8, CaseIterable, Identifiable {
    case empty = 0
    case sand = 1
    case water = 2
    case stone = 3
    case wood = 4
    case fire = 5
    case lava = 6
    case gunpowder = 7
    case oil = 8
    case acid = 9
    case plant = 10
    case ice = 11
    case lightning = 12
    case firework = 13
    // Emergent reaction elements
    case steam = 14
    case glass = 15
    case smoke = 16
    case spark = 17

    var id: UInt8 { rawValue }

    static var palette: [SandElement] {
        [
            .sand, .water, .lava, .fire, .gunpowder,
            .oil, .acid, .plant, .wood, .stone,
            .ice, .lightning, .firework, .empty
        ]
    }

    var name: String {
        switch self {
        case .empty: return "橡皮"
        case .sand: return "流沙"
        case .water: return "清水"
        case .stone: return "岩石"
        case .wood: return "木材"
        case .fire: return "火焰"
        case .lava: return "岩浆"
        case .gunpowder: return "火药"
        case .oil: return "原油"
        case .acid: return "强酸"
        case .plant: return "植物"
        case .ice: return "冰块"
        case .lightning: return "雷电"
        case .firework: return "烟花"
        case .steam: return "蒸汽"
        case .glass: return "玻璃"
        case .smoke: return "烟雾"
        case .spark: return "火花"
        }
    }

    var rgb: (UInt8, UInt8, UInt8) {
        switch self {
        case .empty: return (10, 12, 18)
        case .sand: return (235, 198, 118)
        case .water: return (45, 165, 250)
        case .stone: return (128, 134, 148)
        case .wood: return (142, 92, 54)
        case .fire: return (255, 130, 30)
        case .lava: return (255, 72, 18)
        case .gunpowder: return (68, 70, 78)
        case .oil: return (112, 74, 152)
        case .acid: return (92, 255, 98)
        case .plant: return (54, 206, 102)
        case .ice: return (155, 232, 255)
        case .lightning: return (180, 238, 255)
        case .firework: return (255, 90, 210)
        case .steam: return (205, 224, 240)
        case .glass: return (165, 218, 235)
        case .smoke: return (92, 96, 108)
        case .spark: return (255, 220, 85)
        }
    }

    var isLiquid: Bool {
        self == .water || self == .lava || self == .oil || self == .acid
    }

    var isPowder: Bool {
        self == .sand || self == .gunpowder
    }

    var isGas: Bool {
        self == .fire || self == .steam || self == .smoke || self == .spark
    }

    var isFlammable: Bool {
        self == .wood || self == .oil || self == .plant || self == .gunpowder
    }

    var density: Int {
        switch self {
        case .stone, .wood, .ice, .glass, .plant: return 100
        case .sand, .gunpowder: return 60
        case .lava: return 50
        case .acid: return 42
        case .water: return 40
        case .oil: return 30
        case .empty: return 0
        default: return -10
        }
    }
}

enum SandPreset: String, CaseIterable, Identifiable {
    case volcano = "火山爆发"
    case acidLab = "强酸溶洞"
    case chainBlast = "连锁爆破"
    case ecoTank = "冰火生态"

    var id: String { rawValue }
}

final class SandEngine {
    let width: Int
    let height: Int
    let count: Int

    private var grid: [UInt8]
    private var life: [UInt8]
    private var variant: [UInt8]
    private var stamp: [UInt32]
    private var pixels: [UInt8]
    private var currentStamp: UInt32 = 0
    private var frameCount: UInt64 = 0
    private var rngState: UInt64 = 0x9E37_79B9_7F4A_7C15

    var isPaused: Bool = false
    var useTiltGravity: Bool = false
    var gravityX: Double = 0.0
    var gravityY: Double = 1.0
    var volcanoEmitterActive: Bool = false
    var acidEmitterActive: Bool = false

    private(set) var activeParticleCount: Int = 0
    var onExplosion: (() -> Void)?

    private let colorSpace = CGColorSpaceCreateDeviceRGB()

    init(width: Int = 156, height: Int = 234) {
        self.width = width
        self.height = height
        self.count = width * height
        self.grid = [UInt8](repeating: 0, count: count)
        self.life = [UInt8](repeating: 0, count: count)
        self.variant = [UInt8](repeating: 0, count: count)
        self.stamp = [UInt32](repeating: 0, count: count)
        self.pixels = [UInt8](repeating: 0, count: count * 4)
        loadPreset(.volcano)
    }

    @inline(__always)
    private func nextRand() -> UInt64 {
        rngState ^= rngState << 13
        rngState ^= rngState >> 7
        rngState ^= rngState << 17
        return rngState
    }

    @inline(__always)
    private func randInt(_ bound: Int) -> Int {
        Int(nextRand() % UInt64(bound))
    }

    @inline(__always)
    private func chance(_ oneIn: Int) -> Bool {
        nextRand() % UInt64(oneIn) == 0
    }

    @inline(__always)
    private func index(_ x: Int, _ y: Int) -> Int {
        y * width + x
    }

    @inline(__always)
    private func inBounds(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && x < width && y >= 0 && y < height
    }

    func clear() {
        for i in 0..<count {
            grid[i] = 0
            life[i] = 0
            variant[i] = 0
            stamp[i] = 0
        }
        volcanoEmitterActive = false
        acidEmitterActive = false
        activeParticleCount = 0
    }

    func setCell(_ x: Int, _ y: Int, _ element: SandElement) {
        guard inBounds(x, y) else { return }
        let idx = index(x, y)
        grid[idx] = element.rawValue
        variant[idx] = UInt8(nextRand() & 0xFF)
        switch element {
        case .fire:
            life[idx] = UInt8(22 + randInt(32))
        case .steam:
            life[idx] = UInt8(70 + randInt(90))
        case .smoke:
            life[idx] = UInt8(45 + randInt(65))
        case .spark:
            life[idx] = UInt8(18 + randInt(28))
        case .firework:
            life[idx] = UInt8(30 + randInt(35))
        case .acid:
            life[idx] = UInt8(3 + randInt(4))
        default:
            life[idx] = 0
        }
    }

    func paint(normX: CGFloat, normY: CGFloat, element: SandElement, radius: Int) {
        let cx = Int(normX * CGFloat(width))
        let cy = Int(normY * CGFloat(height))

        if element == .lightning {
            strikeLightning(startX: cx, startY: cy)
            return
        }
        if element == .firework {
            setCell(cx, cy, .firework)
            return
        }

        let r2 = radius * radius
        for dy in -radius...radius {
            for dx in -radius...radius {
                if dx * dx + dy * dy <= r2 {
                    let px = cx + dx
                    let py = cy + dy
                    guard inBounds(px, py) else { continue }
                    if element == .empty {
                        setCell(px, py, .empty)
                    } else if element.isPowder || element.isLiquid || element == .fire {
                        if grid[index(px, py)] == SandElement.empty.rawValue && (radius <= 1 || randInt(100) < 62) {
                            setCell(px, py, element)
                        }
                    } else {
                        setCell(px, py, element)
                    }
                }
            }
        }
    }

    private func strikeLightning(startX: Int, startY: Int) {
        var x = max(2, min(width - 3, startX))
        var y = max(0, min(height - 2, startY))
        var hitExplosive = false

        for _ in 0..<min(height, 140) {
            for dx in -1...1 {
                let bx = x + dx
                if inBounds(bx, y) {
                    let idx = index(bx, y)
                    let cur = SandElement(rawValue: grid[idx]) ?? .empty
                    if cur == .gunpowder {
                        explode(cx: bx, cy: y, radius: 13)
                        hitExplosive = true
                    } else if cur == .oil || cur == .wood || cur == .plant {
                        setCell(bx, y, .fire)
                    } else if cur == .sand {
                        setCell(bx, y, .glass)
                    } else if cur == .water {
                        setCell(bx, y, .steam)
                    } else if cur == .empty {
                        setCell(bx, y, .spark)
                        variant[idx] = 240 // cyan-white bolt color
                        life[idx] = 10
                    } else if cur == .stone || cur == .glass {
                        return
                    }
                }
            }
            x = max(1, min(width - 2, x + randInt(5) - 2))
            y += 1
            if y >= height - 1 { break }
        }
        if hitExplosive {
            onExplosion?()
        }
    }

    private func explode(cx: Int, cy: Int, radius: Int) {
        let r2 = radius * radius
        for dy in -radius...radius {
            for dx in -radius...radius {
                let d2 = dx * dx + dy * dy
                guard d2 <= r2 else { continue }
                let px = cx + dx
                let py = cy + dy
                guard inBounds(px, py) else { continue }
                let idx = index(px, py)
                let cur = SandElement(rawValue: grid[idx]) ?? .empty
                if cur == .stone && d2 > (r2 / 2) { continue }
                if cur == .gunpowder && (px != cx || py != cy) && chance(3) {
                    setCell(px, py, .fire)
                } else if d2 < (r2 / 3) {
                    setCell(px, py, chance(2) ? .fire : .spark)
                } else if chance(2) {
                    setCell(px, py, chance(3) ? .smoke : .fire)
                } else {
                    setCell(px, py, .empty)
                }
            }
        }
    }

    private func burstFirework(cx: Int, cy: Int) {
        let colorSeed = UInt8(nextRand() & 0xFF)
        let r = 11
        for dy in -r...r {
            for dx in -r...r {
                let d2 = dx * dx + dy * dy
                if d2 <= r * r && d2 >= (r - 5) * (r - 5) && chance(3) {
                    let px = cx + dx
                    let py = cy + dy
                    if inBounds(px, py) && grid[index(px, py)] == 0 {
                        setCell(px, py, .spark)
                        variant[index(px, py)] = colorSeed &+ UInt8(randInt(40))
                        life[index(px, py)] = UInt8(22 + randInt(24))
                    }
                }
            }
        }
        onExplosion?()
    }

    func loadPreset(_ preset: SandPreset) {
        clear()
        switch preset {
        case .volcano:
            volcanoEmitterActive = true
            let mid = width / 2
            let baseY = height - 14
            // Ground floor
            for x in 0..<width {
                for y in baseY..<height {
                    setCell(x, y, .stone)
                }
            }
            // Volcano mountain
            for dy in 0..<85 {
                let y = baseY - dy
                let halfW = max(10, 56 - dy * 52 / 85)
                for dx in -halfW...halfW {
                    let x = mid + dx
                    if abs(dx) < 6 && dy > 22 {
                        setCell(x, y, .lava)
                    } else if inBounds(x, y) {
                        setCell(x, y, .stone)
                    }
                }
            }
            // Left lake
            for x in 4..<(mid - 50) {
                for y in (baseY - 22)..<baseY {
                    if grid[index(x, y)] == 0 { setCell(x, y, .water) }
                }
            }
            // Right forest & sand dune
            for x in (mid + 48)..<(width - 4) {
                for y in (baseY - 12)..<baseY {
                    if grid[index(x, y)] == 0 { setCell(x, y, .sand) }
                }
                if x % 5 == 0 {
                    for h in 0..<24 {
                        setCell(x, baseY - 12 - h, h < 12 ? .wood : .plant)
                        if h >= 12 {
                            setCell(x - 1, baseY - 12 - h, .plant)
                            setCell(x + 1, baseY - 12 - h, .plant)
                        }
                    }
                }
            }

        case .acidLab:
            acidEmitterActive = true
            // Three layered floors: wood, stone, glass cup at bottom
            for x in 18..<(width - 18) {
                for t in 0..<6 {
                    setCell(x, 65 + t, .wood)
                    setCell(x, 120 + t, .stone)
                    setCell(x, 196 + t, .glass)
                }
            }
            // Glass basin walls to catch acid
            for y in 162..<202 {
                for t in 0..<4 {
                    setCell(18 + t, y, .glass)
                    setCell(width - 22 + t, y, .glass)
                }
            }
            // Some sand pile on stone shelf
            for x in 44..<(width - 44) {
                for y in 104..<120 {
                    setCell(x, y, .sand)
                }
            }

        case .chainBlast:
            let floorY = height - 18
            for x in 0..<width {
                for y in floorY..<height { setCell(x, y, .stone) }
            }
            // Oil pool in middle
            for y in (floorY - 22)..<floorY {
                setCell(54, y, .stone); setCell(55, y, .stone)
                setCell(width - 55, y, .stone); setCell(width - 56, y, .stone)
            }
            for x in 56..<(width - 56) {
                for y in (floorY - 16)..<floorY {
                    setCell(x, y, y > floorY - 8 ? .water : .oil)
                }
            }
            // Wooden house + gunpowder caches on both sides
            for side in [22, width - 42] {
                for y in (floorY - 34)..<floorY {
                    setCell(side, y, .wood); setCell(side + 1, y, .wood)
                    setCell(side + 20, y, .wood); setCell(side + 21, y, .wood)
                }
                for x in side...(side + 21) {
                    setCell(x, floorY - 35, .wood); setCell(x, floorY - 36, .wood)
                }
                for x in (side + 3)...(side + 18) {
                    for y in (floorY - 24)..<floorY {
                        setCell(x, y, .gunpowder)
                    }
                }
            }
            // Gunpowder fuse bridge across the top
            for x in 24..<(width - 24) {
                setCell(x, floorY - 37, .gunpowder)
                setCell(x, floorY - 38, .gunpowder)
            }
            // Spark the left edge!
            setCell(24, floorY - 39, .fire)

        case .ecoTank:
            // Glass terrarium box
            for x in 12..<(width - 12) {
                for t in 0..<4 {
                    setCell(x, height - 16 + t, .glass)
                }
            }
            for y in 42..<(height - 12) {
                for t in 0..<4 {
                    setCell(12 + t, y, .glass)
                    setCell(width - 16 + t, y, .glass)
                }
            }
            // Sand bed + water + plants
            for x in 16..<(width - 16) {
                for y in (height - 34)..<(height - 16) {
                    setCell(x, y, .sand)
                }
                for y in (height - 54)..<(height - 34) {
                    if x < width / 2 + 12 {
                        setCell(x, y, .water)
                    }
                }
            }
            for sx in stride(from: 28, to: width - 28, by: 16) {
                setCell(sx, height - 35, .plant)
                setCell(sx, height - 36, .plant)
            }
            // Ice shelf hanging at top
            for x in 36..<(width - 36) {
                for y in 52..<64 {
                    setCell(x, y, .ice)
                }
            }
        }
    }

    func step() {
        if isPaused { return }
        frameCount &+= 1
        currentStamp &+= 1
        if currentStamp == 0 {
            for i in 0..<count { stamp[i] = 0 }
            currentStamp = 1
        }

        // Active emitters for presets
        if volcanoEmitterActive && frameCount % 3 == 0 {
            let mid = width / 2
            let vx = mid + randInt(7) - 3
            let vy = height - 102
            if inBounds(vx, vy) && grid[index(vx, vy)] == 0 {
                setCell(vx, vy, chance(4) ? .fire : .lava)
            }
        }
        if acidEmitterActive && frameCount % 2 == 0 {
            let ax = width / 2 + randInt(15) - 7
            if inBounds(ax, 14) && grid[index(ax, 14)] == 0 {
                setCell(ax, 14, .acid)
            }
        }

        // Determine gravity step
        let gx: Int
        let gy: Int
        if useTiltGravity {
            let ax = abs(gravityX)
            let ay = abs(gravityY)
            if ax > ay * 1.4 {
                gx = gravityX >= 0 ? 1 : -1
                gy = 0
            } else if ay > ax * 1.4 {
                gx = 0
                gy = gravityY >= 0 ? 1 : -1
            } else {
                gx = gravityX >= 0 ? 1 : -1
                gy = gravityY >= 0 ? 1 : -1
            }
        } else {
            gx = 0
            gy = 1
        }

        let yRange: StrideTo<Int> = gy >= 0
            ? stride(from: height - 1, to: -1, by: -1)
            : stride(from: 0, to: height, by: 1)

        let flipX = (frameCount & 1) == 0
        var active = 0
        var explodedThisStep = false

        for y in yRange {
            let leftToRight = (gx < 0) || (gx == 0 && flipX)
            let xRange: StrideTo<Int> = leftToRight
                ? stride(from: 0, to: width, by: 1)
                : stride(from: width - 1, to: -1, by: -1)

            for x in xRange {
                let idx = index(x, y)
                let raw = grid[idx]
                if raw == 0 { continue }
                active += 1
                if stamp[idx] == currentStamp { continue }

                let elem = SandElement(rawValue: raw) ?? .empty
                switch elem {
                case .sand, .gunpowder:
                    stepPowder(x: x, y: y, idx: idx, elem: elem, gx: gx, gy: gy)
                case .water, .oil, .lava, .acid:
                    stepLiquid(x: x, y: y, idx: idx, elem: elem, gx: gx, gy: gy, exploded: &explodedThisStep)
                case .fire:
                    stepFire(x: x, y: y, idx: idx, exploded: &explodedThisStep)
                case .steam, .smoke:
                    stepGas(x: x, y: y, idx: idx, elem: elem)
                case .spark:
                    stepSpark(x: x, y: y, idx: idx)
                case .plant:
                    stepPlant(x: x, y: y, idx: idx)
                case .ice:
                    stepIce(x: x, y: y)
                case .firework:
                    stepFirework(x: x, y: y, idx: idx)
                default:
                    break
                }
            }
        }

        activeParticleCount = active
        if explodedThisStep {
            onExplosion?()
        }
    }

    @inline(__always)
    private func swapCells(_ i1: Int, _ i2: Int) {
        let g = grid[i1]; grid[i1] = grid[i2]; grid[i2] = g
        let l = life[i1]; life[i1] = life[i2]; life[i2] = l
        let v = variant[i1]; variant[i1] = variant[i2]; variant[i2] = v
        stamp[i1] = currentStamp
        stamp[i2] = currentStamp
    }

    private func canDisplace(_ mover: SandElement, targetRaw: UInt8) -> Bool {
        if targetRaw == 0 { return true }
        let target = SandElement(rawValue: targetRaw) ?? .empty
        return (target.isLiquid || target.isGas) && mover.density > target.density
    }

    private func stepPowder(x: Int, y: Int, idx: Int, elem: SandElement, gx: Int, gy: Int) {
        // Side directions perpendicular to gravity
        let s1x = gy != 0 ? -1 : 0
        let s1y = gx != 0 ? -1 : 0
        let dir = chance(2) ? 1 : -1

        let targets: [(Int, Int)] = [
            (x + gx, y + gy),
            (x + gx + s1x * dir, y + gy + s1y * dir),
            (x + gx - s1x * dir, y + gy - s1y * dir)
        ]

        for (nx, ny) in targets {
            guard inBounds(nx, ny) else { continue }
            let nIdx = index(nx, ny)
            if canDisplace(elem, targetRaw: grid[nIdx]) {
                swapCells(idx, nIdx)
                return
            }
        }
    }

    private func stepLiquid(x: Int, y: Int, idx: Int, elem: SandElement, gx: Int, gy: Int, exploded: inout Bool) {
        // Reactions with neighbors
        let neighbors = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        if elem == .lava {
            for (nx, ny) in neighbors where inBounds(nx, ny) {
                let nIdx = index(nx, ny)
                let nElem = SandElement(rawValue: grid[nIdx]) ?? .empty
                if nElem == .water {
                    setCell(x, y, .stone)
                    setCell(nx, ny, .steam)
                    return
                } else if nElem == .sand && chance(5) {
                    setCell(nx, ny, .glass)
                } else if nElem == .ice {
                    setCell(nx, ny, .water)
                    if chance(3) { setCell(x, y, .stone); return }
                } else if nElem == .gunpowder {
                    explode(cx: nx, cy: ny, radius: 12)
                    exploded = true
                    return
                } else if nElem.isFlammable && chance(4) {
                    setCell(nx, ny, .fire)
                }
            }
            if chance(28) && inBounds(x, y - 1) && grid[index(x, y - 1)] == 0 {
                setCell(x, y - 1, .fire)
            }
            // Lava flows slower
            if !chance(2) { return }
        } else if elem == .acid {
            for (nx, ny) in neighbors where inBounds(nx, ny) {
                let nIdx = index(nx, ny)
                let nElem = SandElement(rawValue: grid[nIdx]) ?? .empty
                if nElem != .empty && nElem != .acid && nElem != .glass && nElem != .smoke && nElem != .steam && chance(7) {
                    setCell(nx, ny, chance(3) ? .smoke : .empty)
                    if life[idx] <= 1 {
                        setCell(x, y, .smoke)
                        return
                    } else {
                        life[idx] &-= 1
                    }
                }
            }
        }

        // Flow movement
        let sx = gy != 0 ? 1 : 0
        let sy = gx != 0 ? 1 : 0
        let dir = chance(2) ? 1 : -1

        let primary = (x + gx, y + gy)
        if inBounds(primary.0, primary.1) && canDisplace(elem, targetRaw: grid[index(primary.0, primary.1)]) {
            swapCells(idx, index(primary.0, primary.1))
            return
        }

        let diag1 = (x + gx + sx * dir, y + gy + sy * dir)
        if inBounds(diag1.0, diag1.1) && canDisplace(elem, targetRaw: grid[index(diag1.0, diag1.1)]) {
            swapCells(idx, index(diag1.0, diag1.1))
            return
        }

        let diag2 = (x + gx - sx * dir, y + gy - sy * dir)
        if inBounds(diag2.0, diag2.1) && canDisplace(elem, targetRaw: grid[index(diag2.0, diag2.1)]) {
            swapCells(idx, index(diag2.0, diag2.1))
            return
        }

        // Lateral dispersion (up to 3 steps for water/oil/acid)
        let spread = elem == .lava ? 1 : 3
        for stepLen in 1...spread {
            let side = (x + sx * dir * stepLen, y + sy * dir * stepLen)
            if inBounds(side.0, side.1) {
                let sIdx = index(side.0, side.1)
                if canDisplace(elem, targetRaw: grid[sIdx]) {
                    swapCells(idx, sIdx)
                    return
                } else {
                    break
                }
            }
        }
    }

    private func stepFire(x: Int, y: Int, idx: Int, exploded: inout Bool) {
        if life[idx] <= 1 {
            setCell(x, y, chance(3) ? .smoke : .empty)
            return
        }
        life[idx] &-= 1

        let neighbors = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        for (nx, ny) in neighbors where inBounds(nx, ny) {
            let nIdx = index(nx, ny)
            let nElem = SandElement(rawValue: grid[nIdx]) ?? .empty
            if nElem == .water {
                setCell(x, y, .steam)
                if chance(2) { setCell(nx, ny, .steam) }
                return
            } else if nElem == .gunpowder {
                explode(cx: nx, cy: ny, radius: 13)
                exploded = true
                return
            } else if nElem == .oil && chance(2) {
                setCell(nx, ny, .fire)
            } else if (nElem == .wood || nElem == .plant) && chance(8) {
                setCell(nx, ny, .fire)
            } else if nElem == .ice && chance(3) {
                setCell(nx, ny, .water)
                setCell(x, y, .steam)
                return
            }
        }

        let nx = x + randInt(3) - 1
        let ny = y - 1
        if inBounds(nx, ny) && grid[index(nx, ny)] == 0 {
            swapCells(idx, index(nx, ny))
        }
    }

    private func stepGas(x: Int, y: Int, idx: Int, elem: SandElement) {
        if life[idx] <= 1 {
            setCell(x, y, (elem == .steam && chance(12)) ? .water : .empty)
            return
        }
        life[idx] &-= 1

        let nx = x + randInt(3) - 1
        let ny = y - (chance(3) ? 0 : 1)
        if inBounds(nx, ny) && grid[index(nx, ny)] == 0 {
            swapCells(idx, index(nx, ny))
        }
    }

    private func stepSpark(x: Int, y: Int, idx: Int) {
        if life[idx] <= 1 {
            setCell(x, y, .empty)
            return
        }
        life[idx] &-= 1
        let nx = x + randInt(3) - 1
        let ny = y + (chance(3) ? 1 : -1)
        if inBounds(nx, ny) && grid[index(nx, ny)] == 0 {
            swapCells(idx, index(nx, ny))
        }
    }

    private func stepPlant(x: Int, y: Int, idx: Int) {
        if !chance(14) { return }
        let neighbors = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        for (nx, ny) in neighbors where inBounds(nx, ny) {
            let nIdx = index(nx, ny)
            if grid[nIdx] == SandElement.water.rawValue {
                setCell(nx, ny, .plant)
                // Also sprout upward
                let gx = x + randInt(3) - 1
                let gy = y - 1
                if inBounds(gx, gy) && grid[index(gx, gy)] == 0 {
                    setCell(gx, gy, .plant)
                }
                return
            }
        }
    }

    private func stepIce(x: Int, y: Int) {
        if !chance(45) { return }
        let neighbors = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        for (nx, ny) in neighbors where inBounds(nx, ny) {
            if grid[index(nx, ny)] == SandElement.water.rawValue {
                setCell(nx, ny, .ice)
                return
            }
        }
    }

    private func stepFirework(x: Int, y: Int, idx: Int) {
        if life[idx] <= 1 || y <= 14 {
            setCell(x, y, .empty)
            burstFirework(cx: x, cy: y)
            return
        }
        life[idx] &-= 1
        let nx = x + (chance(3) ? (randInt(3) - 1) : 0)
        let ny = y - 2
        if inBounds(nx, ny) && grid[index(nx, ny)] == 0 {
            swapCells(idx, index(nx, ny))
            if inBounds(x, y) && grid[idx] == 0 {
                setCell(x, y, .spark)
                life[idx] = 8
            }
        } else {
            setCell(x, y, .empty)
            burstFirework(cx: x, cy: y)
        }
    }

    func renderCGImage() -> CGImage? {
        let pulse = Int((frameCount >> 2) & 0x1F)
        for i in 0..<count {
            let raw = grid[i]
            let off = i * 4
            if raw == 0 {
                pixels[off] = 6
                pixels[off + 1] = 8
                pixels[off + 2] = 14
                pixels[off + 3] = 255
                continue
            }

            let elem = SandElement(rawValue: raw) ?? .empty
            let v = Int(variant[i])
            var r: Int
            var g: Int
            var b: Int

            switch elem {
            case .fire:
                let lv = Int(life[i])
                r = 255
                g = min(255, 65 + lv * 4)
                b = lv > 34 ? 140 : 12
            case .lava:
                let glow = ((v + pulse * 3) & 31)
                r = 255
                g = 52 + glow * 4
                b = glow > 24 ? 48 : 10
            case .spark:
                let hue = v % 6
                switch hue {
                case 0: (r, g, b) = (255, 95, 190)
                case 1: (r, g, b) = (95, 245, 255)
                case 2: (r, g, b) = (255, 232, 95)
                case 3: (r, g, b) = (130, 255, 130)
                case 4: (r, g, b) = (180, 145, 255)
                default: (r, g, b) = (255, 255, 255)
                }
            default:
                let base = elem.rgb
                let delta = (v % 27) - 13
                r = max(0, min(255, Int(base.0) + delta))
                g = max(0, min(255, Int(base.1) + delta))
                b = max(0, min(255, Int(base.2) + delta))
                if elem == .water && ((v + pulse) & 15) == 0 {
                    r = min(255, r + 35); g = min(255, g + 35); b = 255
                }
            }

            pixels[off] = UInt8(r)
            pixels[off + 1] = UInt8(g)
            pixels[off + 2] = UInt8(b)
            pixels[off + 3] = 255
        }

        let data = Data(pixels)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    func snapshotUIImage() -> UIImage? {
        guard let cg = renderCGImage() else { return nil }
        let outSize = CGSize(width: width * 4, height: height * 4)
        let renderer = UIGraphicsImageRenderer(size: outSize)
        return renderer.image { ctx in
            ctx.cgContext.interpolationQuality = .none
            UIImage(cgImage: cg).draw(in: CGRect(origin: .zero, size: outSize))
        }
    }
}
