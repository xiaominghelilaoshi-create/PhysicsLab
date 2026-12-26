import CoreMotion
import QuartzCore
import SwiftUI
import UIKit

@MainActor
final class SandLabController: ObservableObject {
    let engine = SandEngine()

    @Published var selectedElement: SandElement = .sand
    @Published var brushRadius: Int = 4
    @Published var isPaused: Bool = false {
        didSet { engine.isPaused = isPaused }
    }
    @Published var useTiltGravity: Bool = false {
        didSet { engine.useTiltGravity = useTiltGravity }
    }
    @Published var fps: Int = 60
    @Published var particleCount: Int = 0
    @Published var toastMessage: String?

    private var lastExplosionHaptic: CFTimeInterval = 0

    init() {
        engine.onExplosion = { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let now = CACurrentMediaTime()
                if now - self.lastExplosionHaptic > 0.08 {
                    self.lastExplosionHaptic = now
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                }
            }
        }
    }

    func applyPreset(_ preset: SandPreset) {
        engine.loadPreset(preset)
        isPaused = false
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        showToast("已加载实验：\(preset.rawValue)")
    }

    func clearCanvas() {
        engine.clear()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        showToast("画布已清空")
    }

    func saveSnapshot() {
        guard let image = engine.snapshotUIImage() else { return }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showToast("已保存高清实验截图到相册")
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if self.toastMessage == message {
                self.toastMessage = nil
            }
        }
    }
}

final class SandCanvasUIView: UIView {
    let controller: SandLabController
    private var displayLink: CADisplayLink?
    private let motionManager = CMMotionManager()
    private var activeTouchPoint: CGPoint?
    private var lastTouchPoint: CGPoint?

    private var framesInSecond = 0
    private var lastFpsTimestamp: CFTimeInterval = 0

    init(controller: SandLabController) {
        self.controller = controller
        super.init(frame: .zero)
        backgroundColor = UIColor(red: 6 / 255.0, green: 8 / 255.0, blue: 14 / 255.0, alpha: 1.0)
        isMultipleTouchEnabled = false
        layer.magnificationFilter = .nearest
        layer.minificationFilter = .nearest
        layer.contentsGravity = .resize
        startLoop()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        displayLink?.invalidate()
        motionManager.stopDeviceMotionUpdates()
    }

    func stopLoop() {
        displayLink?.invalidate()
        displayLink = nil
        motionManager.stopDeviceMotionUpdates()
    }

    func updateMotionTracking(enabled: Bool) {
        if enabled {
            guard motionManager.isDeviceMotionAvailable else { return }
            if !motionManager.isDeviceMotionActive {
                motionManager.deviceMotionUpdateInterval = 1.0 / 30.0
                motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                    guard let motion else { return }
                    Task { @MainActor [weak self] in
                        self?.controller.engine.gravityX = motion.gravity.x
                        self?.controller.engine.gravityY = -motion.gravity.y
                    }
                }
            }
        } else {
            if motionManager.isDeviceMotionActive {
                motionManager.stopDeviceMotionUpdates()
            }
            controller.engine.gravityX = 0.0
            controller.engine.gravityY = 1.0
        }
    }

    private func startLoop() {
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        if let pt = activeTouchPoint {
            paintLine(from: lastTouchPoint ?? pt, to: pt)
            lastTouchPoint = pt
        }

        controller.engine.step()
        if let img = controller.engine.renderCGImage() {
            layer.contents = img
        }

        framesInSecond += 1
        if lastFpsTimestamp == 0 {
            lastFpsTimestamp = link.timestamp
        } else if link.timestamp - lastFpsTimestamp >= 0.5 {
            let elapsed = link.timestamp - lastFpsTimestamp
            controller.fps = Int(round(Double(framesInSecond) / elapsed))
            controller.particleCount = controller.engine.activeParticleCount
            framesInSecond = 0
            lastFpsTimestamp = link.timestamp
        }
    }

    private func paintLine(from p0: CGPoint, to p1: CGPoint) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let dist = hypot(p1.x - p0.x, p1.y - p0.y)
        let steps = max(1, Int(dist / 3.0))
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let x = p0.x + (p1.x - p0.x) * t
            let y = p0.y + (p1.y - p0.y) * t
            let nx = max(0, min(1, x / bounds.width))
            let ny = max(0, min(1, y / bounds.height))
            controller.engine.paint(
                normX: nx,
                normY: ny,
                element: controller.selectedElement,
                radius: controller.brushRadius
            )
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let pt = touches.first?.location(in: self) else { return }
        activeTouchPoint = pt
        lastTouchPoint = pt
        paintLine(from: pt, to: pt)
        if controller.selectedElement == .lightning || controller.selectedElement == .firework {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let pt = touches.first?.location(in: self) else { return }
        activeTouchPoint = pt
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouchPoint = nil
        lastTouchPoint = nil
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouchPoint = nil
        lastTouchPoint = nil
    }
}

struct SandCanvasRepresentable: UIViewRepresentable {
    @ObservedObject var controller: SandLabController

    func makeUIView(context: Context) -> SandCanvasUIView {
        SandCanvasUIView(controller: controller)
    }

    func updateUIView(_ uiView: SandCanvasUIView, context: Context) {
        uiView.updateMotionTracking(enabled: controller.useTiltGravity)
    }

    static func dismantleUIView(_ uiView: SandCanvasUIView, coordinator: ()) {
        uiView.stopLoop()
    }
}
