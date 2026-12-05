import Foundation

struct DownloadFileSpec: Equatable {
    let relativePath: String
    let displayName: String
    let expectedBytes: Int64
}

final class ModelDownloadTaskBridge: NSObject, URLSessionDownloadDelegate {
    private let destinationURL: URL
    private let onBytesWritten: @Sendable (Int64) -> Void
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var continuation: CheckedContinuation<URL, Error>?
    private let lock = NSLock()
    private var isFinished = false

    init(destinationURL: URL, onBytesWritten: @escaping @Sendable (Int64) -> Void) {
        self.destinationURL = destinationURL
        self.onBytesWritten = onBytesWritten
        super.init()
    }

    func download(url: URL) async throws -> URL {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { cont in
                lock.lock()
                if self.isFinished {
                    lock.unlock()
                    cont.resume(throwing: CancellationError())
                    return
                }
                self.continuation = cont
                let cfg = URLSessionConfiguration.default
                cfg.timeoutIntervalForRequest = 60
                cfg.timeoutIntervalForResource = 1800
                cfg.waitsForConnectivity = true
                let session = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
                self.session = session
                var request = URLRequest(url: url)
                request.setValue("HangulLoop-iOS/1.0", forHTTPHeaderField: "User-Agent")
                let task = session.downloadTask(with: request)
                self.task = task
                lock.unlock()
                task.resume()
            }
        } onCancel: {
            self.cancel()
        }
    }

    func cancel() {
        lock.lock()
        let currentTask = task
        let currentSession = session
        let cont = continuation
        let alreadyFinished = isFinished
        if !alreadyFinished {
            isFinished = true
            continuation = nil
        }
        lock.unlock()

        currentTask?.cancel()
        currentSession?.invalidateAndCancel()
        if !alreadyFinished {
            cont?.resume(throwing: CancellationError())
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        onBytesWritten(totalBytesWritten)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            finish(with: .failure(NSError(
                domain: "ModelDownload",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "伺服器回應 HTTP \(http.statusCode)"]
            )))
            return
        }

        do {
            let parent = destinationURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.moveItem(at: location, to: destinationURL)
            finish(with: .success(destinationURL))
        } catch {
            finish(with: .failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error else { return }
        if (error as NSError).code == NSURLErrorCancelled {
            finish(with: .failure(CancellationError()))
        } else {
            finish(with: .failure(error))
        }
    }

    private func finish(with result: Result<URL, Error>) {
        lock.lock()
        guard !isFinished else {
            lock.unlock()
            return
        }
        isFinished = true
        let cont = continuation
        continuation = nil
        let activeSession = session
        session = nil
        task = nil
        lock.unlock()

        activeSession?.finishTasksAndInvalidate()
        switch result {
        case .success(let url):
            cont?.resume(returning: url)
        case .failure(let err):
            cont?.resume(throwing: err)
        }
    }
}

enum ModelStorageHelper {
    static func isFileValid(at url: URL, expectedBytes: Int64) -> Bool {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? Int64 else {
            return false
        }
        let minExpected = max(100, (expectedBytes * 95) / 100)
        return size >= minExpected
    }

    static func directorySizeBytes(at url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize else {
                continue
            }
            total += Int64(size)
        }
        return total
    }

    static func excludeFromBackup(_ url: URL) {
        var vals = URLResourceValues()
        vals.isExcludedFromBackup = true
        var mutable = url
        try? mutable.setResourceValues(vals)
    }
}
