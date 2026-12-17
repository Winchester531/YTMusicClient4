import SwiftUI
import ARKit
import SceneKit

struct ContentView: View {
    @StateObject private var gameViewModel = GameViewModel()

    var body: some View {
        ZStack {
            ARViewRepresentable(gameViewModel: gameViewModel)
                .ignoresSafeArea()

            VStack {
                // Р’РµСЂС…РЅСЏСЏ РїР°РЅРµР»СЊ
                VStack(spacing: 8) {
                    Text("Real World Minecraft")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.top, 8)

                    Text(gameViewModel.statusMessage)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.5))
                        .cornerRadius(8)

                    HStack {
                        Text("Р‘Р»РѕРєРѕРІ: \(gameViewModel.blockCount)")
                            .font(.caption)
                            .foregroundColor(.white)
                        Spacer()
                        Text(gameViewModel.isPlaneDetected ? "РџРѕРІРµСЂС…РЅРѕСЃС‚СЊ вњ“" : "РЎРєР°РЅРёСЂРѕРІР°РЅРёРµвЂ¦")
                            .font(.caption)
                            .foregroundColor(gameViewModel.isPlaneDetected ? .green : .yellow)
                    }
                    .padding(.horizontal, 12)
                }

                Spacer()

                // РќРёР¶РЅСЏСЏ РїР°РЅРµР»СЊ
                VStack(spacing: 10) {
                    // Р’С‹Р±РѕСЂ С‚РёРїР° Р±Р»РѕРєР°
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(BlockType.allCases, id: \.self) { type in
                                Button(action: { gameViewModel.selectedBlockType = type }) {
                                    VStack(spacing: 2) {
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Color(uiColor: type.color))
                                            .frame(width: 32, height: 32)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 4)
                                                    .stroke(gameViewModel.selectedBlockType == type ? Color.white : Color.clear, lineWidth: 2)
                                            )
                                        Text(type.displayName)
                                            .font(.system(size: 8))
                                            .foregroundColor(.white)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 12)
                    }

                    // РљРЅРѕРїРєРё
                    HStack(spacing: 10) {
                        Button(action: { gameViewModel.jump() }) {
                            Label("РџСЂС‹Р¶РѕРє", systemImage: "arrow.up.circle.fill")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.blue)
                                .cornerRadius(10)
                        }
                        Button(action: { gameViewModel.saveWorld() }) {
                            Label("РЎРѕС…СЂР°РЅРёС‚СЊ", systemImage: "square.and.arrow.down")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.green)
                                .cornerRadius(10)
                        }
                        Button(action: { gameViewModel.loadWorld() }) {
                            Label("Р—Р°РіСЂСѓР·РёС‚СЊ", systemImage: "arrow.clockwise")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.orange)
                                .cornerRadius(10)
                        }
                        Button(action: { gameViewModel.clearBlocks() }) {
                            Label("РћС‡РёСЃС‚РёС‚СЊ", systemImage: "trash")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.red)
                                .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal, 12)

                    Text("РўР°Рї РїРѕ РїР»РѕСЃРєРѕСЃС‚Рё вЂ” РїРѕСЃС‚Р°РІРёС‚СЊ Р±Р»РѕРє вЂў РўР°Рї РїРѕ Р±Р»РѕРєСѓ вЂ” СЂР°Р·СЂСѓС€РёС‚СЊ")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.7))
                        .padding(.bottom, 8)
                }
                .padding(.bottom, 4)
            }
        }
    }
}

struct ARViewRepresentable: UIViewRepresentable {
    let gameViewModel: GameViewModel

    func makeUIView(context: Context) -> ARSCNView {
        return context.coordinator.arView
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    func makeCoordinator() -> ARViewController {
        ARViewController(gameViewModel: gameViewModel)
    }
}
