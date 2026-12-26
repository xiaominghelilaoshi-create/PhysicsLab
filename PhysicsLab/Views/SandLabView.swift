import SwiftUI
import UIKit

struct SandLabView: View {
    @ObservedObject var controller: SandLabController
    @State private var showGuide = false

    private let brushSizes: [(String, Int)] = [("细", 2), ("中", 4), ("粗", 7), ("大", 11)]

    var body: some View {
        ZStack {
            SandCanvasRepresentable(controller: controller)
                .ignoresSafeArea(edges: .horizontal)

            VStack(spacing: 0) {
                topControls
                Spacer()
                if let toast = controller.toastMessage {
                    Text(toast)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(.bottom, 10)
                        .transition(.opacity)
                }
                bottomPalette
            }
        }
        .sheet(isPresented: $showGuide) {
            ReactionGuideSheet()
        }
    }

    private var topControls: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(controller.isPaused ? Color.orange : Color.green)
                    .frame(width: 7, height: 7)
                Text("\(controller.fps) FPS")
                    .font(.caption2.monospacedDigit().weight(.bold))
                Text("·")
                    .foregroundStyle(.secondary)
                Text("\(controller.particleCount)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.65))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))

            Spacer()

            Menu {
                ForEach(SandPreset.allCases) { preset in
                    Button(preset.rawValue) {
                        controller.applyPreset(preset)
                    }
                }
            } label: {
                Label("实验", systemImage: "flask.fill")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.cyan.opacity(0.2))
                    .foregroundStyle(.cyan)
                    .clipShape(Capsule())
            }

            iconButton(
                symbol: controller.useTiltGravity ? "gyroscope" : "arrow.down.circle",
                active: controller.useTiltGravity,
                activeColor: .orange
            ) {
                controller.useTiltGravity.toggle()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                controller.showToast(controller.useTiltGravity ? "真机重力感应已开启，倾斜手机试试！" : "已恢复默认向下重力")
            }

            iconButton(
                symbol: controller.isPaused ? "play.fill" : "pause.fill",
                active: controller.isPaused,
                activeColor: .yellow
            ) {
                controller.isPaused.toggle()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }

            iconButton(symbol: "camera.fill", active: false, activeColor: .white) {
                controller.saveSnapshot()
            }

            iconButton(symbol: "trash", active: false, activeColor: .red) {
                controller.clearCanvas()
            }

            iconButton(symbol: "questionmark", active: false, activeColor: .cyan) {
                showGuide = true
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func iconButton(symbol: String, active: Bool, activeColor: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.caption.weight(.bold))
                .frame(width: 30, height: 30)
                .background(active ? activeColor.opacity(0.28) : Color.black.opacity(0.65))
                .foregroundStyle(active ? activeColor : .white)
                .clipShape(Circle())
                .overlay(Circle().stroke(active ? activeColor.opacity(0.7) : Color.white.opacity(0.15), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var bottomPalette: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Text("笔刷")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(brushSizes, id: \.1) { label, radius in
                    let selected = controller.brushRadius == radius
                    Button {
                        controller.brushRadius = radius
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        Text(label)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(selected ? Color.white : Color.white.opacity(0.1))
                            .foregroundStyle(selected ? .black : .white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Text(controller.selectedElement.name)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(elementColor(controller.selectedElement))
            }
            .padding(.horizontal, 14)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SandElement.palette) { elem in
                        let selected = controller.selectedElement == elem
                        let col = elementColor(elem)
                        Button {
                            controller.selectedElement = elem
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(elem == .empty ? Color.gray.opacity(0.4) : col)
                                    .frame(width: 10, height: 10)
                                    .overlay(Circle().stroke(Color.white.opacity(0.4), lineWidth: 0.5))
                                Text(elem.name)
                                    .font(.caption.weight(.semibold))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(selected ? col.opacity(0.28) : Color.white.opacity(0.08))
                            .foregroundStyle(selected ? .white : .white.opacity(0.82))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(selected ? col : Color.white.opacity(0.12), lineWidth: selected ? 1.5 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }
        }
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.78))
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.1)), alignment: .top)
    }

    private func elementColor(_ elem: SandElement) -> Color {
        let rgb = elem.rgb
        return Color(
            red: Double(rgb.0) / 255.0,
            green: Double(rgb.1) / 255.0,
            blue: Double(rgb.2) / 255.0
        )
    }
}

private struct ReactionGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let reactions: [(String, String)] = [
        ("岩浆 + 流沙 → 玻璃", "高温岩浆会把沙子烧融成晶莹玻璃，玻璃可以完美装住强酸！"),
        ("岩浆 + 清水 → 岩石 + 蒸汽", "遇水迅速冷却生成黑曜石并冒出滚滚水蒸气。"),
        ("火药 + 火焰/雷电 → 连锁大爆炸", "铺一条火药引线点燃，带真实 Taptic 马达重击震动！"),
        ("原油 + 清水 → 油浮水面", "原油密度比水小，会浮在水面形成火海。"),
        ("强酸 → 腐蚀万物（玻璃除外）", "荧光绿强酸能溶解岩石、木材与沙子，但无法腐蚀玻璃。"),
        ("清水 + 植物 → 生命生长", "植物吸收水分会不断生长蔓延，遇火则瞬间烧成林火。"),
        ("真机倾斜重力", "点击右上角陀螺仪图标，倾斜或倒拿 iPhone 可实时翻转重力方向！")
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(reactions, id: \.0) { title, desc in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.cyan)
                        Text(desc)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("隐藏化学反应配方")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("开始实验") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
