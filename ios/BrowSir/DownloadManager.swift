import Foundation
import SwiftUI

struct DownloadItem: Identifiable, Codable {
    let id: UUID
    var url: String
    var filename: String
    var bytes: Int64
    var progress: Double
    var state: State
    var date: Date

    enum State: String, Codable {
        case pending, downloading, completed, failed
    }
}

final class DownloadManager: NSObject, ObservableObject {
    @Published var items: [DownloadItem] = []
    private var tasks: [UUID: URLSessionDownloadTask] = [:]
    private var session: URLSession!
    private var downloadsDir: URL!

    override init() {
        super.init()
        let config = URLSessionConfiguration.default
        config.isDiscretionary = false
        self.session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.downloadsDir = docs.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: downloadsDir, withIntermediateDirectories: true)
        self.items = Self.load()
    }

    static func load() -> [DownloadItem] {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent("downloads.json")
        guard let data = try? Data(contentsOf: url),
              let arr = try? JSONDecoder().decode([DownloadItem].self, from: data) else { return [] }
        return arr
    }

    func save() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let url = docs.appendingPathComponent("downloads.json")
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: url)
        }
    }

    func add(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        let filename = url.lastPathComponent.isEmpty ? "download" : url.lastPathComponent
        let item = DownloadItem(id: UUID(), url: urlString, filename: filename, bytes: 0, progress: 0, state: .pending, date: Date())
        items.insert(item, at: 0)
        save()
        start(item)
    }

    func start(_ item: DownloadItem) {
        guard let url = URL(string: item.url) else { return }
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].state = .downloading
            save()
        }
        let task = session.downloadTask(with: url) { [weak self] tempURL, response, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard let tempURL = tempURL, error == nil else {
                    if let idx = self.items.firstIndex(where: { $0.id == item.id }) {
                        self.items[idx].state = .failed
                        self.save()
                    }
                    return
                }
                let dest = self.downloadsDir.appendingPathComponent(item.filename)
                try? FileManager.default.removeItem(at: dest)
                try? FileManager.default.moveItem(at: tempURL, to: dest)
                let size = (try? FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? Int64) ?? 0
                if let idx = self.items.firstIndex(where: { $0.id == item.id }) {
                    self.items[idx].bytes = size
                    self.items[idx].progress = 1.0
                    self.items[idx].state = .completed
                    self.save()
                }
            }
        }
        tasks[item.id] = task
        task.resume()
    }

    func cancel(_ id: UUID) {
        tasks[id]?.cancel()
        tasks[id] = nil
        if let idx = items.firstIndex(where: { $0.id == id }) {
            items[idx].state = .failed
            save()
        }
    }

    func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
        save()
    }

    func open(_ item: DownloadItem) {
        let dest = downloadsDir.appendingPathComponent(item.filename)
        if FileManager.default.fileExists(atPath: dest.path) {
            // open via UIApplication handled in view
        }
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // handled in completion handler
    }
}
