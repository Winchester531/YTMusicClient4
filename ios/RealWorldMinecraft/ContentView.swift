import SwiftUI
import ARKit
import SceneKit

struct ContentView: View {
    @StateObject private var gameViewModel = GameViewModel()
    @State private var arViewController: ARViewController?
    @State private var showWorldsList = false
    @State private var newWorldName = ""
    @State private var showSaveDialog = false

    var body: some View {
        ZStack {
            ARViewRepresentable(gameViewModel: gameViewModel, arViewController: $arViewController)
                .ignoresSafeArea()

            VStack {
                HStack {
                    Text("Real World Minecraft")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.leading, 12)
                    Spacer()
                    Button("Worlds") {
                        showWorldsList = true
                    }
                    .foregroundColor(.white)
                    .padding(.trailing, 12)
                }
                Spacer()
                VStack(spacing: 8) {
                    Text(gameViewModel.statusMessage)
                        .font(.caption)
                        .foregroundColor(.white)
                        .padding(8)
                        .background(Color.black.opacity(0.5))
                        .cornerRadius(8)

                    HStack {
                        Button("Jump") {
                            gameViewModel.jump()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)

                        Button("Anchor") {
                            gameViewModel.toggleAnchorSelection()
                        }
                        .buttonStyle(.bordered)
                        .tint(.green)

                        Button("Save") {
                            showSaveDialog = true
                        }
                        .buttonStyle(.bordered)
                        .tint(.orange)

                        Button("Clear") {
                            gameViewModel.clearBlocks()
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(BlockType.allCases, id: \.self) { type in
                                Button(action: {
                                    gameViewModel.selectedBlockType = type
                                }) {
                                    VStack(spacing: 2) {
                                        Circle()
                                            .fill(Color(uiColor: type.color))
                                            .frame(width: 24, height: 24)
                                        Text(type.displayName)
                                            .font(.system(size: 8))
                                            .foregroundColor(.white)
                                    }
                                    .padding(6)
                                    .background(gameViewModel.selectedBlockType == type ? Color.white.opacity(0.3) : Color.clear)
                                    .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 8)
                    }

                    Text("Blocks: \(gameViewModel.blockCount)")
                        .font(.caption)
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
        .onAppear {
            arViewController?.setup()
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
    }
}


struct ARViewRepresentable: UIViewRepresentable {
    let gameViewModel: GameViewModel
    @Binding var arViewController: ARViewController?

    func makeUIView(context: Context) -> ARSCNView {
        let controller = ARViewController(gameViewModel: gameViewModel)
        arViewController = controller
        return controller.arView
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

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
                Button("Done") {
                    isPresented = false
                }
            }
        }
    }
}
