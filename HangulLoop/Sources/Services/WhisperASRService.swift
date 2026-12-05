import Accelerate
import AVFoundation
import Foundation
import OnnxRuntimeBindings
import UIKit

// MARK: - Whisper Tiny Model Manager (~41.6 MB Offline Korean ASR)

@MainActor
final class WhisperModelManager: NSObject, ObservableObject {
    static let shared = WhisperModelManager()

    static let baseURLString = "https://huggingface.co/onnx-community/whisper-tiny/resolve/main/"

    static let requiredFiles: [DownloadFileSpec] = [
        DownloadFileSpec(relativePath: "onnx/encoder_model_uint8.onnx", displayName: "Whisper 聲學編碼器", expectedBytes: 10_124_990),
        DownloadFileSpec(relativePath: "onnx/decoder_model_int8.onnx", displayName: "Whisper 韓語解碼器", expectedBytes: 30_461_071),
        DownloadFileSpec(relativePath: "vocab.json", displayName: "語音詞彙索引", expectedBytes: 1_036_584)
    ]

    static let totalExpectedBytes: Int64 = requiredFiles.reduce(0) { $0 + $1.expectedBytes }

    @Published private(set) var isModelReady: Bool = false
    @Published private(set) var isDownloading: Bool = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var downloadedBytes: Int64 = 0
    @Published private(set) var totalBytes: Int64 = WhisperModelManager.totalExpectedBytes
    @Published private(set) var currentFileLabel: String = ""
    @Published private(set) var diskUsageMB: Double = 0
    @Published var errorMessage: String?

    private var downloadTask: Task<Void, Never>?
    private var activeBridge: ModelDownloadTaskBridge?
    let modelRootURL: URL

    override init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.modelRootURL = appSupport.appendingPathComponent("WhisperTiny", isDirectory: true)
        super.init()
        refreshStatus()
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task {
                await WhisperASREngine.shared.unload()
            }
        }
    }

    func refreshStatus() {
        isModelReady = Self.requiredFiles.allSatisfy {
            ModelStorageHelper.isFileValid(at: localURL(for: $0), expectedBytes: $0.expectedBytes)
        }
        diskUsageMB = Double(ModelStorageHelper.directorySizeBytes(at: modelRootURL)) / (1024.0 * 1024.0)
    }

    func startDownload() {
        guard !isDownloading else { return }
        errorMessage = nil
        isDownloading = true
        progress = 0
        downloadedBytes = 0
        totalBytes = Self.totalExpectedBytes

        downloadTask = Task { [weak self] in
            await self?.runDownloadPipeline()
        }
    }

    func cancelDownload() {
        downloadTask?.cancel()
        downloadTask = nil
        activeBridge?.cancel()
        activeBridge = nil
        isDownloading = false
        currentFileLabel = "已取消下載"
        refreshStatus()
    }

    func deleteDownloadedModels() async {
        cancelDownload()
        await WhisperASREngine.shared.unload()
        try? FileManager.default.removeItem(at: modelRootURL)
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
            try FileManager.default.createDirectory(
                at: modelRootURL.appendingPathComponent("onnx", isDirectory: true),
                withIntermediateDirectories: true
            )
            ModelStorageHelper.excludeFromBackup(modelRootURL)

            var completedSoFar: Int64 = 0
            for spec in Self.requiredFiles {
                if ModelStorageHelper.isFileValid(at: localURL(for: spec), expectedBytes: spec.expectedBytes) {
                    completedSoFar += spec.expectedBytes
                }
            }
            updateByteProgress(completedBytes: completedSoFar)

            for (idx, spec) in Self.requiredFiles.enumerated() {
                try Task.checkCancellation()
                let dest = localURL(for: spec)
                if ModelStorageHelper.isFileValid(at: dest, expectedBytes: spec.expectedBytes) {
                    continue
                }

                currentFileLabel = "(\(idx + 1)/\(Self.requiredFiles.count)) \(spec.displayName)"
                guard let url = URL(string: Self.baseURLString + spec.relativePath) else {
                    throw NSError(domain: "WhisperDownload", code: -1, userInfo: [NSLocalizedDescriptionKey: "無效的下載網址"])
                }
                let baseCompleted = completedSoFar

                let bridge = ModelDownloadTaskBridge(destinationURL: dest) { [weak self] written in
                    Task { @MainActor [weak self] in
                        guard let self = self, self.isDownloading else { return }
                        self.updateByteProgress(completedBytes: baseCompleted + min(written, spec.expectedBytes))
                    }
                }
                activeBridge = bridge
                defer {
                    if activeBridge === bridge { activeBridge = nil }
                }

                let downloadedPath = try await bridge.download(url: url)
                guard ModelStorageHelper.isFileValid(at: downloadedPath, expectedBytes: (spec.expectedBytes * 90) / 100) else {
                    try? FileManager.default.removeItem(at: downloadedPath)
                    throw NSError(domain: "WhisperDownload", code: -2, userInfo: [NSLocalizedDescriptionKey: "檔案校驗失敗"])
                }

                completedSoFar += spec.expectedBytes
                updateByteProgress(completedBytes: completedSoFar)
            }

            isDownloading = false
            currentFileLabel = "下載完成，已可離線 AI 聽寫"
            progress = 1.0
            refreshStatus()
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
}

// MARK: - Background Whisper ONNX Inference Actor

actor WhisperASREngine {
    static let shared = WhisperASREngine()

    private var env: ORTEnv?
    private var encoderSession: ORTSession?
    private var decoderSession: ORTSession?
    private var loadedRoot: URL?

    // Precomputed DSP & BPE decode tables
    private var melFiltersFlat: [Float] = [] // 80 x 201
    private var cosBasisFlat: [Float] = []   // 201 x 400
    private var sinBasisFlat: [Float] = []   // 201 x 400
    private var hannWindow: [Float] = []     // 400
    private var idToToken: [Int: String] = [:]
    private var unicodeToByte: [Character: UInt8] = [:]

    private let vocabSize = 51865
    private let eosTokenId: Int64 = 50257
    // <|startoftranscript|>, <|ko|>, <|transcribe|>, <|notimestamps|>
    private let koreanPromptIds: [Int64] = [50258, 50264, 50359, 50363]

    func unload() {
        encoderSession = nil
        decoderSession = nil
        env = nil
        loadedRoot = nil
        idToToken.removeAll()
    }

    func transcribe(audioFileURL: URL, modelRootURL: URL) throws -> (text: String, confidence: Float) {
        try ensureLoaded(modelRootURL: modelRootURL)

        guard let encoder = encoderSession, let decoder = decoderSession else {
            throw NSError(domain: "WhisperASR", code: -1, userInfo: [NSLocalizedDescriptionKey: "Whisper 模型尚未載入"])
        }

        let rawPCM = try loadAndResampleTo16kMono(fileURL: audioFileURL)
        guard !rawPCM.isEmpty else {
            return ("", 0.0)
        }

        // Trim dead silence and peak-normalize so quiet mic recordings match Whisper's training log-mel range
        let pcm16 = preprocessShortSpeechAudio(rawPCM)
        guard !pcm16.isEmpty else {
            return ("", 0.0)
        }

        let melFeatures = computeLogMelFeatures(pcm16)
        let featData = NSMutableData(bytes: melFeatures, length: melFeatures.count * MemoryLayout<Float>.stride)
        let featTensor = try ORTValue(tensorData: featData, elementType: .float, shape: [1, 80, 3000])

        let encOutputs = try encoder.run(
            withInputs: ["input_features": featTensor],
            outputNames: ["last_hidden_state"],
            runOptions: nil
        )
        guard let hiddenState = encOutputs["last_hidden_state"] else {
            throw NSError(domain: "WhisperASR", code: -2, userInfo: [NSLocalizedDescriptionKey: "Encoder 未回傳特徵"])
        }

        var tokenIDs = koreanPromptIds
        var stepProbs: [Float] = []

        for _ in 0..<28 {
            try Task.checkCancellation()
            let idsData = NSMutableData(bytes: tokenIDs, length: tokenIDs.count * MemoryLayout<Int64>.stride)
            let idsTensor = try ORTValue(
                tensorData: idsData,
                elementType: .int64,
                shape: [1, NSNumber(value: tokenIDs.count)]
            )

            let decOutputs = try decoder.run(
                withInputs: [
                    "input_ids": idsTensor,
                    "encoder_hidden_states": hiddenState
                ],
                outputNames: ["logits"],
                runOptions: nil
            )
            guard let logitsVal = decOutputs["logits"] else { break }
            let logitsData = try logitsVal.tensorData()

            let stepOffset = (tokenIDs.count - 1) * vocabSize
            let requiredBytes = (stepOffset + vocabSize) * MemoryLayout<Float>.stride
            guard logitsData.length >= requiredBytes else { break }

            let ptr = logitsData.bytes.assumingMemoryBound(to: Float.self).advanced(by: stepOffset)
            var maxLogit: Float = -Float.greatestFiniteMagnitude
            var bestIdx = 0
            for idx in 0..<vocabSize {
                let v = ptr[idx]
                if v > maxLogit {
                    maxLogit = v
                    bestIdx = idx
                }
            }

            // Compute honest softmax probability at argmax token
            var sumExp: Float = 0
            for idx in 0..<vocabSize {
                let d = ptr[idx] - maxLogit
                if d > -25.0 {
                    sumExp += exp(d)
                }
            }
            let prob = sumExp > 0 ? (1.0 / sumExp) : 0.0

            let nextId = Int64(bestIdx)
            if nextId == eosTokenId {
                break
            }
            tokenIDs.append(nextId)
            if nextId < eosTokenId {
                stepProbs.append(prob)
            }
        }

        let generated = Array(tokenIDs.dropFirst(koreanPromptIds.count))
        let decoded = decodeBPE(tokenIds: generated)
        let avgConfidence = stepProbs.isEmpty ? 0.0 : (stepProbs.reduce(0, +) / Float(stepProbs.count))
        return (decoded, avgConfidence)
    }

    // MARK: - Model & Table Initialization

    private func ensureLoaded(modelRootURL: URL) throws {
        if loadedRoot == modelRootURL, encoderSession != nil, decoderSession != nil {
            return
        }
        unload()

        if melFiltersFlat.isEmpty {
            guard let melURL = Bundle.main.url(forResource: "whisper_mel_filters", withExtension: "json") else {
                throw NSError(domain: "WhisperASR", code: -10, userInfo: [NSLocalizedDescriptionKey: "找不到 whisper_mel_filters.json"])
            }
            let melData = try Data(contentsOf: melURL)
            let mel2D = try JSONDecoder().decode([[Float]].self, from: melData)
            melFiltersFlat = mel2D.flatMap { $0 }
            buildSTFTMatrices()
            buildUnicodeToByteMap()
        }

        let vocabData = try Data(contentsOf: modelRootURL.appendingPathComponent("vocab.json"))
        let vocabMap = try JSONDecoder().decode([String: Int].self, from: vocabData)
        var rev: [Int: String] = [:]
        rev.reserveCapacity(vocabMap.count)
        for (k, v) in vocabMap {
            rev[v] = k
        }
        idToToken = rev

        let ortEnv = try ORTEnv(loggingLevel: .warning)
        let opts = try ORTSessionOptions()
        try opts.setIntraOpNumThreads(2)
        try opts.setGraphOptimizationLevel(.all)

        let encPath = modelRootURL.appendingPathComponent("onnx/encoder_model_uint8.onnx").path
        let decPath = modelRootURL.appendingPathComponent("onnx/decoder_model_int8.onnx").path

        self.env = ortEnv
        self.encoderSession = try ORTSession(env: ortEnv, modelPath: encPath, sessionOptions: opts)
        self.decoderSession = try ORTSession(env: ortEnv, modelPath: decPath, sessionOptions: opts)
        self.loadedRoot = modelRootURL
    }

    private func buildSTFTMatrices() {
        let nFFT = 400
        let freqBins = 201
        var win = [Float](repeating: 0, count: nFFT)
        for n in 0..<nFFT {
            win[n] = 0.5 * (1.0 - cos(2.0 * Float.pi * Float(n) / Float(nFFT)))
        }
        hannWindow = win

        var cosM = [Float](repeating: 0, count: freqBins * nFFT)
        var sinM = [Float](repeating: 0, count: freqBins * nFFT)
        for k in 0..<freqBins {
            let kBase = k * nFFT
            for n in 0..<nFFT {
                let angle = -2.0 * Double.pi * Double(k) * Double(n) / Double(nFFT)
                cosM[kBase + n] = Float(cos(angle))
                sinM[kBase + n] = Float(sin(angle))
            }
        }
        cosBasisFlat = cosM
        sinBasisFlat = sinM
    }

    private func buildUnicodeToByteMap() {
        var bs: [Int] = Array(33...126) + Array(161...172) + Array(174...255)
        var cs = bs
        var extra = 0
        for b in 0..<256 where !bs.contains(b) {
            bs.append(b)
            cs.append(256 + extra)
            extra += 1
        }
        var map: [Character: UInt8] = [:]
        for (b, c) in zip(bs, cs) {
            if let scalar = UnicodeScalar(c) {
                map[Character(scalar)] = UInt8(b)
            }
        }
        unicodeToByte = map
    }

    private func decodeBPE(tokenIds: [Int64]) -> String {
        var raw = Data()
        for tid in tokenIds {
            guard tid < eosTokenId, let tok = idToToken[Int(tid)] else { continue }
            for ch in tok {
                if let byte = unicodeToByte[ch] {
                    raw.append(byte)
                }
            }
        }
        let text = String(data: raw, encoding: .utf8) ?? ""
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Audio Resampling & Log-Mel Spectrogram (Exact 1e-5 Match to HuggingFace)

    private func loadAndResampleTo16kMono(fileURL: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: fileURL)
        let srcFormat = file.processingFormat
        let srcFrames = AVAudioFrameCount(file.length)
        guard srcFrames > 0,
              let srcBuffer = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: srcFrames) else {
            return []
        }
        try file.read(into: srcBuffer)

        guard let dstFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000.0, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: srcFormat, to: dstFormat) else {
            return []
        }

        let ratio = 16000.0 / srcFormat.sampleRate
        let maxOutFrames = AVAudioFrameCount(Double(srcBuffer.frameLength) * ratio) + 64
        guard let dstBuffer = AVAudioPCMBuffer(pcmFormat: dstFormat, frameCapacity: maxOutFrames) else {
            return []
        }

        var didProvideInput = false
        var convError: NSError?
        converter.convert(to: dstBuffer, error: &convError) { _, outStatus in
            if didProvideInput {
                outStatus.pointee = .endOfStream
                return nil
            }
            didProvideInput = true
            outStatus.pointee = .haveData
            return srcBuffer
        }
        if let err = convError {
            throw err
        }

        let count = min(480_000, Int(dstBuffer.frameLength))
        guard count > 0, let ptr = dstBuffer.floatChannelData?[0] else { return [] }
        return Array(UnsafeBufferPointer(start: ptr, count: count))
    }

    private func preprocessShortSpeechAudio(_ pcm: [Float]) -> [Float] {
        var maxAmp: Float = 0
        vDSP_maxmgv(pcm, 1, &maxAmp, vDSP_Length(pcm.count))
        guard maxAmp > 0.006 else { return [] }

        // Frame-based energy VAD trim (10ms frames @ 16kHz), keeping 0.15s margin on both sides
        let frameSize = 160
        let frameCount = pcm.count / frameSize
        let threshold = max(Float(0.008), maxAmp * 0.08)

        var firstActive = 0
        var lastActive = max(0, frameCount - 1)
        var foundActive = false

        if frameCount > 0 {
            for f in 0..<frameCount {
                let start = f * frameSize
                var frameMax: Float = 0
                pcm.withUnsafeBufferPointer { buf in
                    if let base = buf.baseAddress {
                        vDSP_maxmgv(base.advanced(by: start), 1, &frameMax, vDSP_Length(frameSize))
                    }
                }
                if frameMax >= threshold {
                    if !foundActive {
                        firstActive = f
                        foundActive = true
                    }
                    lastActive = f
                }
            }
        }

        let marginSamples = 2400 // 0.15s padding so plosives and final batchim releases are preserved
        let sliceStart = foundActive ? max(0, firstActive * frameSize - marginSamples) : 0
        let sliceEnd = foundActive ? min(pcm.count, (lastActive + 1) * frameSize + marginSamples) : pcm.count
        guard sliceEnd > sliceStart else { return [] }

        var trimmed = Array(pcm[sliceStart..<sliceEnd])
        var trimmedPeak: Float = 0
        vDSP_maxmgv(trimmed, 1, &trimmedPeak, vDSP_Length(trimmed.count))
        guard trimmedPeak > 0.006 else { return [] }

        // Normalize peak to 0.85 (capped at 15x gain to avoid amplifying room hiss)
        let targetPeak: Float = 0.85
        var gain = min(Float(15.0), targetPeak / trimmedPeak)
        if gain > 1.05 || gain < 0.95 {
            var scaled = [Float](repeating: 0, count: trimmed.count)
            vDSP_vsmul(trimmed, 1, &gain, &scaled, 1, vDSP_Length(trimmed.count))
            trimmed = scaled
        }
        return trimmed
    }

    private func computeLogMelFeatures(_ pcm: [Float]) -> [Float] {
        let totalSamples = 480_000
        let totalFrames = 3000
        let nFFT = 400
        let hop = 160
        let padSide = 200
        let freqBins = 201
        let melBins = 80

        // Active frame window avoids computing DFT over 25+ seconds of trailing zero-padding
        let activeSamples = min(totalSamples, pcm.count)
        let activeFrames = min(totalFrames, max(1, (activeSamples + hop - 1) / hop + 3))

        var paddedSignal = [Float](repeating: 0, count: activeSamples + padSide * 2)
        for i in 0..<padSide {
            let refIdx = min(activeSamples - 1, padSide - i)
            paddedSignal[i] = refIdx >= 0 ? pcm[refIdx] : 0
        }
        for i in 0..<activeSamples {
            paddedSignal[padSide + i] = pcm[i]
        }

        // Build windowed frame matrix of shape (nFFT, activeFrames) row-major
        var frameMatrix = [Float](repeating: 0, count: nFFT * activeFrames)
        for f in 0..<activeFrames {
            let start = f * hop
            for n in 0..<nFFT {
                let sIdx = start + n
                let sample = sIdx < paddedSignal.count ? paddedSignal[sIdx] : 0
                frameMatrix[n * activeFrames + f] = sample * hannWindow[n]
            }
        }

        var realOut = [Float](repeating: 0, count: freqBins * activeFrames)
        var imagOut = [Float](repeating: 0, count: freqBins * activeFrames)
        vDSP_mmul(cosBasisFlat, 1, frameMatrix, 1, &realOut, 1, vDSP_Length(freqBins), vDSP_Length(activeFrames), vDSP_Length(nFFT))
        vDSP_mmul(sinBasisFlat, 1, frameMatrix, 1, &imagOut, 1, vDSP_Length(freqBins), vDSP_Length(activeFrames), vDSP_Length(nFFT))

        var powerMat = [Float](repeating: 0, count: freqBins * activeFrames)
        for i in 0..<powerMat.count {
            let r = realOut[i]
            let im = imagOut[i]
            powerMat[i] = r * r + im * im
        }

        var activeMel = [Float](repeating: 0, count: melBins * activeFrames)
        vDSP_mmul(melFiltersFlat, 1, powerMat, 1, &activeMel, 1, vDSP_Length(melBins), vDSP_Length(activeFrames), vDSP_Length(freqBins))

        // Convert to log10 and find global max
        var maxLog: Float = -10.0
        for i in 0..<activeMel.count {
            let lg = log10(max(activeMel[i], 1e-10))
            activeMel[i] = lg
            if lg > maxLog { maxLog = lg }
        }

        let clampFloor = maxLog - 8.0
        let silentNormalized = (max(-10.0, clampFloor) + 4.0) / 4.0

        var fullMel = [Float](repeating: silentNormalized, count: melBins * totalFrames)
        for m in 0..<melBins {
            let dstRow = m * totalFrames
            let srcRow = m * activeFrames
            for f in 0..<activeFrames {
                let clamped = max(activeMel[srcRow + f], clampFloor)
                fullMel[dstRow + f] = (clamped + 4.0) / 4.0
            }
        }
        return fullMel
    }
}
