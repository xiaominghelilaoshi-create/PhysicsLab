import SwiftUI
import UIKit

enum LabMode: String, CaseIterable, Identifiable {
    case sand = "元素炼金"
    case gravity = "引力黑洞"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .sand: return "flame.fill"
        case .gravity: return "sparkles"
        }
    }
}

struct ContentView: View {
    @StateObject private var sandController = SandLabController()
    @StateObject private var gravityEngine = GravityEngine()
    @State private var mode: LabMode = .sand

    var body: some View {
        VStack(spacing: 0) {
            modeHeader
            ZStack {
                if mode == .sand {
                    SandLabView(controller: sandController)
                } else {
                    GravityLabView(engine: gravityEngine)
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var modeHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "atom")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.cyan)
                Text("粒子实验室")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
            }

            Spacer()

            HStack(spacing: 4) {
                ForEach(LabMode.allCases) { item in
                    let active = mode == item
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            mode = item
                        }
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: item.symbol)
                                .font(.caption2)
                            Text(item.rawValue)
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(active ? Color.cyan : Color.clear)
                        .foregroundStyle(active ? .black : .white.opacity(0.75))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Color.white.opacity(0.1))
            .clipShape(Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.black)
        .overlay(Rectangle().frame(height: 1).foregroundStyle(Color.white.opacity(0.1)), alignment: .bottom)
    }
}
