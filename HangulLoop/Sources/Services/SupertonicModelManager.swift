import Foundation

struct SupertonicModelFileSpec: Equatable {
    let relativePath: String
    let displayName: String
    let expectedBytes: Int64
}

@MainActor
final class SupertonicModelManager: NSObject, ObservableObject {
    static let shared = SupertonicModelManager()

    static let baseURLString = "https://huggingface.co/Supertone/supertonic-2/resolve/main/"

    static let coreFiles: [SupertonicModelFileSpec] = [
        SupertonicModelFileSpec(relativePath: "onnx/tts.json", displayName: "模型設定檔", expectedBytes: 8_699),
        SupertonicModelFileSpec(relativePath: "onnx/unicode_indexer.json", displayName: "韓文字母索引", expectedBytes: 262_196),
        SupertonicModelFileSpec(relativePath: "onnx/duration_predictor.onnx", displayName: "語速時長預測器", expectedBytes: 1_521_526),
        SupertonicModelFileSpec(relativePath: "onnx/text_encoder.onnx", displayName: "文字語意編碼器", expectedBytes: 27_431_318),
        SupertonicModelFileSpec(relativePath: "onnx/vector_estimator.onnx", displayName: "聲學擴散主模型", expectedBytes: 132_471_364),
        SupertonicModelFileSpec(relativePath: "onnx/vocoder.onnx", displayName: "高音質聲碼器", expectedBytes: 101_405_066)
    ]

    static let voiceFiles: [SupertonicModelFileSpec] = [
        SupertonicModelFileSpec(relativePath: "voice_styles/M1.json", displayName: "男聲 M1 音色", expectedBytes: 420_510),
        SupertonicModelFileSpec(relativePath: "voice_styles/F1.json", displayName: "女聲 F1 音色", expectedBytes: 420_050)
    ]

    static let allRequiredFiles: [SupertonicModelFileSpec] = coreFiles + voiceFiles
    static let totalExpectedBytes: Int64 = allRequiredFiles.reduce(0) { $0 + $1.expectedBytes }

    @Published private(set) var isModelReady: Bool = false
    @Published private(set) var isDownloading: Bool = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var downloadedBytes: Int64 = 0
    @Published private(set) var totalBytes: Int64 = SupertonicModelManager.totalExpectedBytes
    @Published private(set) var currentFileLabel: String = ""
    @Published private(set) var diskUsageMB: Double = 0
    @Published private(set) var cacheUsageMB: Double = 0
    @Published var errorMessage: String?

    private var downloadLoopTask: Task<Void, Never>?
    private var activeBridge: DownloadTaskBridge?

    let modelRootURL: URL
    let wavCacheURL: URL

    override init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.modelRootURL = appSupport.appendingPathComponent("Supertonic2", isDirectory: true)

        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.wavCacheURL = caches.appendingPathComponent("SupertonicWAVCache", isDirectory: true)

        super.init()
        refreshStatus()
    }

    var onnxDirURL: URL {
        modelRootURL.appendingPathComponent("onnx", isDirectory: true)
    }

    func voiceStyleURL(for styleName: String) -> URL {
        modelRootURL
            .appendingPathComponent("voice_styles", isDirectory: true)
            .appendingPathComponent("\(styleName).json")
    }

    func isVoiceAvailable(_ styleName: String) -> Bool {
        guard isModelReady else { return false }
        let path = voiceStyleURL(for: styleName).path
        return FileManager.default.fileExists(atPath: path)
    }

    func refreshStatus() {
        let ready = Self.allRequiredFiles.allSatisfy { isFileValid($0) }
        isModelReady = ready
        diskUsageMB = Double(directorySizeBytes(at: modelRootURL)) / (1024.0 * 1024.0)
        cacheUsageMB = Double(directorySizeBytes(at: wavCacheURL)) / (1024.0 * 1024.0)
    }

    func startDownload() {
        guard !isDownloading else { return }
        errorMessage = nil
        isDownloading = true
        progress = 0
        downloadedBytes = 0
        totalBytes = Self.totalExpectedBytes

        downloadLoopTask = Task { [weak self] in
            guard let self = self else { return }
            await self.runDownloadPipeline()
        }
    }

    func cancelDownload() {
        downloadLoopTask?.cancel()
        downloadLoopTask = nil
        activeBridge?.cancel()
        activeBridge = nil
        isDownloading = false
        currentFileLabel = "已取消下載"
        refreshStatus()
    }

    func clearAudioCache() {
        try? FileManager.default.removeItem(at: wavCacheURL)
        try? FileManager.default.createDirectory(at: wavCacheURL, withIntermediateDirectories: true)
        refreshStatus()
    }

    func deleteDownloadedModels() async {
        cancelDownload()
        await SupertonicPlaybackController.shared.unloadModels()
        try? FileManager.default.removeItem(at: modelRootURL)
        try? FileManager.default.removeItem(at: wavCacheURL)
        isModelReady = false
        progress = 0
        downloadedBytes = 0
        currentFileLabel = ""
        errorMessage = nil
        refreshStatus()
    }

    // MARK: - Internal Helpers

    private func localURL(for spec: SupertonicModelFileSpec) -> URL {
        modelRootURL.appendingPathComponent(spec.relativePath)
    }

    private func isFileValid(_ spec: SupertonicModelFileSpec) -> Bool {
        let url = localURL(for: spec)
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? Int64 else {
            return false
        }
        // Require at least 95% of expected size to guard against truncated partial downloads
        let minExpected = max(100, (spec.expectedBytes * 95) / 100)
        return size >= minExpected
    }

    private func runDownloadPipeline() async {
        do {
            try FileManager.default.createDirectory(at: onnxDirURL, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(
                at: modelRootURL.appendingPathComponent("voice_styles", isDirectory: true),
                withIntermediateDirectories: true
            )
            var excludedValues = URLResourceValues()
            excludedValues.isExcludedFromBackup = true
            var mutableRoot = modelRootURL
            try? mutableRoot.setResourceValues(excludedValues)

            var completedSoFar: Int64 = 0
            for spec in Self.allRequiredFiles {
                if isFileValid(spec) {
                    completedSoFar += spec.expectedBytes
                }
            }
            updateByteProgress(completedBytes: completedSoFar)

            for (index, spec) in Self.allRequiredFiles.enumerated() {
                try Task.checkCancellation()
                if isFileValid(spec) {
                    continue
                }

                currentFileLabel = "(\(index + 1)/\(Self.allRequiredFiles.count)) \(spec.displayName)"
                guard let remoteURL = URL(string: Self.baseURLString + spec.relativePath) else {
                    throw NSError(domain: "SupertonicDownload", code: -1, userInfo: [NSLocalizedDescriptionKey: "無效的下載網址"])
                }
                let destination = localURL(for: spec)
                let baseCompleted = completedSoFar

                try await downloadWithRetry(
                    from: remoteURL,
                    to: destination,
                    expectedBytes: spec.expectedBytes,
                    maxAttempts: 2
                ) { [weak self] bytesWrittenForCurrentFile in
                    Task { @MainActor [weak self] in
                        guard let self = self, self.isDownloading else { return }
                        let capped = min(bytesWrittenForCurrentFile, spec.expectedBytes)
                        self.updateByteProgress(completedBytes: baseCompleted + capped)
                    }
                }

                completedSoFar += spec.expectedBytes
                updateByteProgress(completedBytes: completedSoFar)
            }

            isDownloading = false
            currentFileLabel = "下載完成，已可離線使用 M1 / F1"
            progress = 1.0
            refreshStatus()
            SupertonicPlaybackController.shared.preloadIfReady(modelManager: self)
        } catch is CancellationError {
            isDownloading = false
            currentFileLabel = "已取消下載"
            refreshStatus()
        } catch {
            isDownloading = false
            errorMessage = "下載中斷：\(error.localizedDescription)（再次點擊可接續下載未完成檔案）"
            refreshStatus()
        }
    }

    private func updateByteProgress(completedBytes: Int64) {
        let clamped = min(max(0, completedBytes), totalBytes)
        downloadedBytes = clamped
        progress = totalBytes > 0 ? Double(clamped) / Double(totalBytes) : 0
    }

    private func downloadWithRetry(
        from remoteURL: URL,
        to destinationURL: URL,
        expectedBytes: Int64,
        maxAttempts: Int,
        onBytesWritten: @escaping @Sendable (Int64) -> Void
    ) async throws {
        var lastError: Error?
        for attempt in 1...maxAttempts {
            try Task.checkCancellation()
            do {
                try await downloadSingleFile(
                    from: remoteURL,
                    to: destinationURL,
                    expectedBytes: expectedBytes,
                    onBytesWritten: onBytesWritten
                )
                return
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
                if attempt < maxAttempts {
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                }
            }
        }
        throw lastError ?? NSError(domain: "SupertonicDownload", code: -2, userInfo: [NSLocalizedDescriptionKey: "下載失敗"])
    }

    private func downloadSingleFile(
        from remoteURL: URL,
        to destinationURL: URL,
        expectedBytes: Int64,
        onBytesWritten: @escaping @Sendable (Int64) -> Void
    ) async throws {
        let bridge = DownloadTaskBridge(destinationURL: destinationURL, onBytesWritten: onBytesWritten)
        activeBridge = bridge
        defer {
            if activeBridge === bridge {
                activeBridge = nil
            }
        }

        let downloadedPath = try await bridge.download(url: remoteURL)
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: downloadedPath.path),
              let fileSize = attrs[.size] as? Int64,
              fileSize >= max(100, (expectedBytes * 90) / 100) else {
            try? FileManager.default.removeItem(at: downloadedPath)
            throw NSError(
                domain: "SupertonicDownload",
                code: -3,
                userInfo: [NSLocalizedDescriptionKey: "檔案校驗大小不完整，請確認網路連線正常"]
            )
        }
    }

    private func directorySizeBytes(at url: URL) -> Int64 {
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
}

private final class DownloadTaskBridge: NSObject, URLSessionDownloadDelegate {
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
        // Check HTTP status if available before touching the payload
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            finish(with: .failure(NSError(
                domain: "SupertonicDownload",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "伺服器回應 HTTP \(http.statusCode)"]
            )))
            return
        }

        // Move downloaded temporary file immediately before URLSession deletes `location` upon return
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
