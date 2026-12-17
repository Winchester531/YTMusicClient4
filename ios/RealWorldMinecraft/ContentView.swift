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
                // Верхняя панель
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
                        Text("Блоков: \(gameViewModel.blockCount)")
                            .font(.caption)
                            .foregroundColor(.white)
                        Spacer()
                        Text(gameViewModel.isPlaneDetected ? "Поверхность ✓" : "Сканирование…")
                            .font(.caption)
                            .foregroundColor(gameViewModel.isPlaneDetected ? .green : .yellow)
                    }
                    .padding(.horizontal, 12)
                }

                Spacer()

                // Нижняя панель
                VStack(spacing: 10) {
                    // Выбор типа блока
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

                    // Кнопки
                    HStack(spacing: 10) {
                        Button(action: { gameViewModel.jump() }) {
                            Label("Прыжок", systemImage: "arrow.up.circle.fill")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.blue)
                                .cornerRadius(10)
                        }
                        Button(action: { gameViewModel.saveWorld() }) {
                            Label("Сохранить", systemImage: "square.and.arrow.down")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.green)
                                .cornerRadius(10)
                        }
                        Button(action: { gameViewModel.loadWorld() }) {
                            Label("Загрузить", systemImage: "arrow.clockwise")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.orange)
                                .cornerRadius(10)
                        }
                        Button(action: { gameViewModel.clearBlocks() }) {
                            Label("Очистить", systemImage: "trash")
                                .font(.caption)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.red)
                                .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal, 12)

                    Text("Тап по плоскости — поставить блок • Тап по блоку — разрушить")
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
        let view = context.coordinator.arView
        context.coordinator.setup()
        return view
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    func makeCoordinator() -> ARViewController {
        ARViewController(gameViewModel: gameViewModel)
    }
}