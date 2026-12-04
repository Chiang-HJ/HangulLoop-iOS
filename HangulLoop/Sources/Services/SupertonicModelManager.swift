import Foundation

typealias SupertonicModelFileSpec = DownloadFileSpec

@MainActor
final class SupertonicModelManager: NSObject, ObservableObject {
    static let shared = SupertonicModelManager()

    static let baseURLString = "https://huggingface.co/Supertone/supertonic-2/resolve/main/"

    static let coreFiles: [DownloadFileSpec] = [
        DownloadFileSpec(relativePath: "onnx/tts.json", displayName: "模型設定檔", expectedBytes: 8_699),
        DownloadFileSpec(relativePath: "onnx/unicode_indexer.json", displayName: "韓文字母索引", expectedBytes: 262_196),
        DownloadFileSpec(relativePath: "onnx/duration_predictor.onnx", displayName: "語速時長預測器", expectedBytes: 1_521_526),
        DownloadFileSpec(relativePath: "onnx/text_encoder.onnx", displayName: "文字語意編碼器", expectedBytes: 27_431_318),
        DownloadFileSpec(relativePath: "onnx/vector_estimator.onnx", displayName: "聲學擴散主模型", expectedBytes: 132_471_364),
        DownloadFileSpec(relativePath: "onnx/vocoder.onnx", displayName: "高音質聲碼器", expectedBytes: 101_405_066)
    ]

    static let voiceFiles: [DownloadFileSpec] = [
        DownloadFileSpec(relativePath: "voice_styles/M1.json", displayName: "男聲 M1 音色", expectedBytes: 420_510),
        DownloadFileSpec(relativePath: "voice_styles/F1.json", displayName: "女聲 F1 音色", expectedBytes: 420_050)
    ]

    static let allRequiredFiles: [DownloadFileSpec] = coreFiles + voiceFiles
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
    private var activeBridge: ModelDownloadTaskBridge?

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
        return FileManager.default.fileExists(atPath: voiceStyleURL(for: styleName).path)
    }

    func refreshStatus() {
        isModelReady = Self.allRequiredFiles.allSatisfy {
            ModelStorageHelper.isFileValid(at: localURL(for: $0), expectedBytes: $0.expectedBytes)
        }
        diskUsageMB = Double(ModelStorageHelper.directorySizeBytes(at: modelRootURL)) / (1024.0 * 1024.0)
        cacheUsageMB = Double(ModelStorageHelper.directorySizeBytes(at: wavCacheURL)) / (1024.0 * 1024.0)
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

    private func localURL(for spec: DownloadFileSpec) -> URL {
        modelRootURL.appendingPathComponent(spec.relativePath)
    }

    private func runDownloadPipeline() async {
        do {
            try FileManager.default.createDirectory(at: onnxDirURL, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(
                at: modelRootURL.appendingPathComponent("voice_styles", isDirectory: true),
                withIntermediateDirectories: true
            )
            ModelStorageHelper.excludeFromBackup(modelRootURL)

            var completedSoFar: Int64 = 0
            for spec in Self.allRequiredFiles {
                if ModelStorageHelper.isFileValid(at: localURL(for: spec), expectedBytes: spec.expectedBytes) {
                    completedSoFar += spec.expectedBytes
                }
            }
            updateByteProgress(completedBytes: completedSoFar)

            for (index, spec) in Self.allRequiredFiles.enumerated() {
                try Task.checkCancellation()
                let dest = localURL(for: spec)
                if ModelStorageHelper.isFileValid(at: dest, expectedBytes: spec.expectedBytes) {
                    continue
                }

                currentFileLabel = "(\(index + 1)/\(Self.allRequiredFiles.count)) \(spec.displayName)"
                guard let remoteURL = URL(string: Self.baseURLString + spec.relativePath) else {
                    throw NSError(domain: "SupertonicDownload", code: -1, userInfo: [NSLocalizedDescriptionKey: "無效的下載網址"])
                }
                let baseCompleted = completedSoFar

                try await downloadWithRetry(from: remoteURL, to: dest, expectedBytes: spec.expectedBytes) { [weak self] written in
                    Task { @MainActor [weak self] in
                        guard let self = self, self.isDownloading else { return }
                        self.updateByteProgress(completedBytes: baseCompleted + min(written, spec.expectedBytes))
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
            errorMessage = "下載中斷：\(error.localizedDescription)"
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
        onBytesWritten: @escaping @Sendable (Int64) -> Void
    ) async throws {
        var lastError: Error?
        for attempt in 1...2 {
            try Task.checkCancellation()
            let bridge = ModelDownloadTaskBridge(destinationURL: destinationURL, onBytesWritten: onBytesWritten)
            activeBridge = bridge
            defer {
                if activeBridge === bridge { activeBridge = nil }
            }
            do {
                let path = try await bridge.download(url: remoteURL)
                guard ModelStorageHelper.isFileValid(at: path, expectedBytes: (expectedBytes * 90) / 100) else {
                    try? FileManager.default.removeItem(at: path)
                    throw NSError(domain: "SupertonicDownload", code: -3, userInfo: [NSLocalizedDescriptionKey: "檔案校驗大小不完整"])
                }
                return
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                lastError = error
                if attempt < 2 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                }
            }
        }
        throw lastError ?? NSError(domain: "SupertonicDownload", code: -2, userInfo: [NSLocalizedDescriptionKey: "下載失敗"])
    }
}
