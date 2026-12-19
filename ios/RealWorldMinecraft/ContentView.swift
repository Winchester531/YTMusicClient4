import SwiftUI
import ARKit
import SceneKit

struct ContentView: View {
    @StateObject private var gameViewModel = GameViewModel()
    @State private var arViewController: ARViewController?
    @State private var showWorldsList = false
    @State private var newWorldName = ""
    @State private var showSaveDialog = false
    @State private var joystickOffset: CGSize = .zero
    @State private var joystickActive = false

    var body: some View {
        ZStack {
            ARViewRepresentable(gameViewModel: gameViewModel, arViewController: $arViewController)
                .ignoresSafeArea()

            // Верхняя панель
            VStack {
                HStack {
                    Text("Real World Minecraft")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.leading, 12)
                    Spacer()
                    Button(action: { gameViewModel.isPaused = true }) {
                        Image(systemName: "pause.circle.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    }
                    .padding(.trailing, 12)
                }
                Spacer()

                // Выбор блоков (нижняя панель)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(BlockType.allCases, id: \.self) { type in
                            Button(action: { gameViewModel.selectedBlockType = type }) {
                                VStack(spacing: 2) {
                                    Circle()
                                        .fill(Color(uiColor: type.color))
                                        .frame(width: 28, height: 28)
                                    Text(type.displayName)
                                        .font(.system(size: 8))
                                        .foregroundColor(.white)
                                }
                                .padding(6)
                                .background(gameViewModel.selectedBlockType == type ? Color.white.opacity(0.4) : Color.black.opacity(0.4))
                                .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
                }

                // Джойстик и прыжок
                HStack {
                    JoystickView(offset: $joystickOffset, active: $joystickActive) { dx, dz in
                        gameViewModel.joystickDirection = (dx, dz)
                    }
                    .frame(width: 120, height: 120)
                    .padding(.leading, 20)
                    .padding(.bottom, 16)

                    Spacer()

                    Button(action: { gameViewModel.jump() }) {
                        Image(systemName: "figure.jump")
                            .font(.system(size: 32))
                            .foregroundColor(.white)
                            .frame(width: 70, height: 70)
                            .background(Color.blue.opacity(0.7))
                            .clipShape(Circle())
                    }
                    .padding(.trailing, 20)
                    .padding(.bottom, 16)
                }
            }

            // Статус
            VStack {
                Spacer()
                Text(gameViewModel.statusMessage)
                    .font(.caption)
                    .foregroundColor(.white)
                    .padding(8)
                    .background(Color.black.opacity(0.5))
                    .cornerRadius(8)
                    .padding(.bottom, 160)
            }
        }
        .sheet(isPresented: $showWorldsList) {
            WorldsListView(gameViewModel: gameViewModel, isPresented: $showWorldsList)
        }
        .alert("Save World", isPresented: $showSaveDialog) {
            TextField("World name", text: $newWorldName)
            Button("Save") {
                if !newWorldName.isEmpty {
                    gameViewModel.saveCurrentWorld(name: newWorldName)
                    newWorldName = ""
                }
            }
            Button("Cancel", role: .cancel) {
                newWorldName = ""
            }
        }
        .overlay(
            PauseMenuView(gameViewModel: gameViewModel, showWorldsList: $showWorldsList, showSaveDialog: $showSaveDialog)
                .opacity(gameViewModel.isPaused ? 1 : 0)
                .allowsHitTesting(gameViewModel.isPaused)
        )
    }
}

// MARK: - Джойстик

struct JoystickView: View {
    @Binding var offset: CGSize
    @Binding var active: Bool
    let onChange: (Float, Float) -> Void

    @State private var knobOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.5), lineWidth: 3)
                .background(Circle().fill(Color.black.opacity(0.4)))

            // Стрелки
            VStack {
                Image(systemName: "arrow.up")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.6))
                Spacer()
                HStack {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.6))
                    Spacer()
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.6))
                }
                Spacer()
                Image(systemName: "arrow.down")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(8)

            Circle()
                .fill(Color.white.opacity(0.9))
                .frame(width: 40, height: 40)
                .offset(x: knobOffset.width, y: knobOffset.height)
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    active = true
                    let maxDist: CGFloat = 40
                    var dx = value.translation.width
                    var dy = value.translation.height
                    let dist = sqrt(dx * dx + dy * dy)
                    if dist > maxDist {
                        dx = dx / dist * maxDist
                        dy = dy / dist * maxDist
                    }
                    knobOffset = CGSize(width: dx, height: dy)
                    offset = CGSize(width: dx, height: dy)
                    let nx = Float(dx / maxDist)
                    let nz = Float(-dy / maxDist)
                    onChange(nx, nz)
                }
                .onEnded { _ in
                    active = false
                    knobOffset = .zero
                    offset = .zero
                    onChange(0, 0)
                }
        )
    }
}

// MARK: - Меню паузы

struct PauseMenuView: View {
    @ObservedObject var gameViewModel: GameViewModel
    @Binding var showWorldsList: Bool
    @Binding var showSaveDialog: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.85)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                Text("Пауза")
                    .font(.largeTitle)
                    .bold()
                    .foregroundColor(.white)
                    .padding(.bottom, 8)

                Button(action: { gameViewModel.isPaused = false }) {
                    Label("Продолжить", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)

                Button(action: { gameViewModel.toggleAnchorSelection() }) {
                    Label("Якорь", systemImage: "location")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.green)

                Button(action: { showSaveDialog = true }) {
                    Label("Сохранить мир", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.orange)

                Button(action: { showWorldsList = true }) {
                    Label("Миров", systemImage: "globe")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.purple)

                Button(action: { gameViewModel.clearBlocks() }) {
                    Label("Очистить", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.red)

                Text("Блоков: \(gameViewModel.blockCount)")
                    .font(.caption)
                    .foregroundColor(.white)
            }
            .padding(20)
            .frame(maxWidth: 400)
        }
    }
}

// MARK: - AR представление

struct ARViewRepresentable: UIViewRepresentable {
    let gameViewModel: GameViewModel
    @Binding var arViewController: ARViewController?

    func makeUIView(context: Context) -> ARSCNView {
        let controller = ARViewController(gameViewModel: gameViewModel)
        arViewController = controller
        controller.setup()
        return controller.arView
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

// MARK: - Список миров

struct WorldsListView: View {
    @ObservedObject var gameViewModel: GameViewModel
    @Binding var isPresented: Bool

    var body: some View {
        NavigationView {
            List {
                ForEach(gameViewModel.worlds) { world in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(world.name)
                                .font(.headline)
                            Text("Blocks: \(world.blocks.count)")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        Spacer()
                        Button("Load") {
                            gameViewModel.loadWorld(world)
                            isPresented = false
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Delete", role: .destructive) {
                            gameViewModel.deleteWorld(world)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .navigationTitle("Worlds")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Refresh") {
                    gameViewModel.refreshWorldsList()
                }
                Button("Done") {
                    isPresented = false
                }
            }
            .onAppear {
                gameViewModel.refreshWorldsList()
            }
        }
    }
}
