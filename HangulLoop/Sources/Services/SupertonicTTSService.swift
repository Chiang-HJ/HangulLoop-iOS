import Foundation
import AVFoundation
import CryptoKit
import OnnxRuntimeBindings
import UIKit

// MARK: - Model Config & Style JSON Schemas

private struct SupertonicConfig: Codable {
    struct AEConfig: Codable {
        let sample_rate: Int
        let base_chunk_size: Int
    }
    struct TTLConfig: Codable {
        let chunk_compress_factor: Int
        let latent_dim: Int
    }
    let ae: AEConfig
    let ttl: TTLConfig
}

private struct SupertonicVoiceStyleJSON: Codable {
    struct StyleComponent: Codable {
        let dims: [Int]
        let data: [[[Float]]]
    }
    let style_ttl: StyleComponent
    let style_dp: StyleComponent
}

private struct SupertonicStyleTensors {
    let ttl: ORTValue
    let dp: ORTValue
}

// MARK: - Korean / Multilingual Unicode Text Preprocessor

private final class SupertonicUnicodeProcessor {
    private let indexer: [Int64]

    init(indexerURL: URL) throws {
        let data = try Data(contentsOf: indexerURL)
        self.indexer = try JSONDecoder().decode([Int64].self, from: data)
    }

    func preprocess(_ rawText: String, lang: String = "ko") -> String {
        // NFKD decomposition splits Hangul syllables into Jamo codepoints indexed in unicode_indexer.json
        var text = rawText.decomposedStringWithCompatibilityMapping

        // Strip emojis, pictographs, and decorative symbols
        let strippedScalars = text.unicodeScalars.filter { scalar in
            let v = scalar.value
            if (0x1F300...0x1FAFF).contains(v) || (0x2600...0x27BF).contains(v) || (0x1F1E6...0x1F1FF).contains(v) {
                return false
            }
            if v == 0x2665 || v == 0x2606 || v == 0x2661 || v == 0x00A9 || v == 0x005C { // decorative hearts/stars/copyright/backslash
                return false
            }
            return true
        }
        text = String(String.UnicodeScalarView(strippedScalars))

        let replacements: [(String, String)] = [
            ("–", "-"),
            ("‑", "-"),
            ("—", "-"),
            ("·", ", "),
            ("・", ", "),
            ("~", ", "),
            ("〜", ", "),
            ("（", ", "),
            ("）", " "),
            ("(", ", "),
            (")", " "),
            ("_", " "),
            ("\u{201C}", "\""),
            ("\u{201D}", "\""),
            ("\u{2018}", "'"),
            ("\u{2019}", "'"),
            ("´", "'"),
            ("`", "'"),
            ("[", " "),
            ("]", " "),
            ("|", " "),
            ("/", " "),
            ("#", " "),
            ("→", " "),
            ("←", " "),
            ("@", " at "),
            ("e.g.,", "for example, "),
            ("i.e.,", "that is, ")
        ]
        for (src, dst) in replacements {
            text = text.replacingOccurrences(of: src, with: dst)
        }

        let punctFixes: [(String, String)] = [
            (" ,", ","),
            (" .", "."),
            (" !", "!"),
            (" ?", "?"),
            (" ;", ";"),
            (" :", ":"),
            (" '", "'")
        ]
        for (src, dst) in punctFixes {
            text = text.replacingOccurrences(of: src, with: dst)
        }

        while text.contains("\"\"") { text = text.replacingOccurrences(of: "\"\"", with: "\"") }
        while text.contains("''") { text = text.replacingOccurrences(of: "''", with: "'") }
        while text.contains("``") { text = text.replacingOccurrences(of: "``", with: "`") }

        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Strip any remaining unmapped code units before wrapping with language tags
        let mappedScalars = text.unicodeScalars.filter { scalar in
            for unit in String(scalar).utf16 {
                let code = Int(unit)
                if code < 0 || code >= indexer.count || indexer[code] < 0 {
                    return false
                }
            }
            return true
        }
        text = String(String.UnicodeScalarView(mappedScalars))
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if text.isEmpty {
            return ""
        }

        let terminalPunctuation: Set<Character> = [
            ".", "!", "?", ";", ":", ",", "'", "\"", ")", "]", "}", "…", "。", "」", "』", "】", "〉", "》", "›", "»"
        ]
        if let lastChar = text.last, !terminalPunctuation.contains(lastChar) {
            text.append(".")
        }

        return "<\(lang)>\(text)</\(lang)>"
    }

    func encode(text: String, lang: String = "ko") -> [Int64] {
        let processed = preprocess(text, lang: lang)
        guard !processed.isEmpty else { return [] }

        var ids: [Int64] = []
        ids.reserveCapacity(processed.utf16.count)
        for unit in processed.utf16 {
            let code = Int(unit)
            if code >= 0 && code < indexer.count {
                let mapped = indexer[code]
                if mapped >= 0 {
                    ids.append(mapped)
                }
            }
        }
        return ids
    }
}

// MARK: - Short-Word & Acoustic Text Guard

enum SupertonicTextGuard {
    static func hangulCount(in text: String) -> Int {
        var count = 0
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if (0xAC00...0xD7A3).contains(v) || (0x1100...0x11FF).contains(v) || (0x3130...0x318F).contains(v) {
                count += 1
            }
        }
        return count
    }

    /// Returns true only for isolated 1-2 Hangul syllable tokens (e.g. "가", "물", "오이", "나무")
    /// that lack sentence context and are prone to diffusion tail hallucinations.
    static func isShortIsolatedWord(_ text: String) -> Bool {
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?,;:'\"。，！？～()（）[]"))
        let core = text.trimmingCharacters(in: trimSet)
        guard !core.isEmpty else { return false }
        let hasBreak = core.contains(" ") || core.contains(",") || core.contains("·") || core.contains("\n")
        guard !hasBreak else { return false }
        let hCount = hangulCount(in: core)
        return hCount > 0 && hCount <= 2
    }

    /// If user forces AI TTS on <=3 syllable isolated words, wrap in gentle commas (`, word,`)
    /// so duration & onset prosody stabilize without phantom ending syllables.
    static func prepareInput(_ chunk: String) -> (input: String, isShort: Bool) {
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!?,;:'\"。，！？～"))
        let core = chunk.trimmingCharacters(in: trimSet)
        let hasBreak = core.contains(" ") || core.contains(",") || core.contains("·") || core.contains("\n")
        let hCount = hangulCount(in: core)
        if !hasBreak && hCount > 0 && hCount <= 3 {
            return (", \(core),", true)
        }
        return (chunk, false)
    }
}

private struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed &+ 0x9E3779B97F4A7C15
    }

    mutating func nextDouble() -> Double {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / 9007199254740992.0
    }
}

// MARK: - Background ONNX Runtime Inference Actor

actor SupertonicInferenceEngine {
    static let shared = SupertonicInferenceEngine()

    private var env: ORTEnv?
    private var config: SupertonicConfig?
    private var processor: SupertonicUnicodeProcessor?
    private var dpSession: ORTSession?
    private var textEncSession: ORTSession?
    private var vectorEstSession: ORTSession?
    private var vocoderSession: ORTSession?
    private var styleCache: [String: SupertonicStyleTensors] = [:]
    private var loadedModelRoot: URL?

    // 8 steps matches Supertone's reference Swift configuration and avoids over-sharpening tail noise
    private let defaultTotalSteps = 8

    func unload() {
        styleCache.removeAll()
        dpSession = nil
        textEncSession = nil
        vectorEstSession = nil
        vocoderSession = nil
        processor = nil
        config = nil
        env = nil
        loadedModelRoot = nil
    }

    func preload(modelRootURL: URL) throws {
        try ensureLoaded(modelRootURL: modelRootURL)
    }

    func synthesizeToWAV(
        text: String,
        voiceStyle: String,
        speed: Float,
        modelRootURL: URL,
        cacheDirectoryURL: URL
    ) throws -> URL {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NSError(domain: "SupertonicTTS", code: -1, userInfo: [NSLocalizedDescriptionKey: "空白文字無需合成"])
        }

        let clampedSpeed = min(max(speed, 0.70), 1.35)
        let styleKey = voiceStyle.isEmpty ? "M1" : voiceStyle

        try FileManager.default.createDirectory(at: cacheDirectoryURL, withIntermediateDirectories: true)
        let cacheURL = cacheDirectoryURL.appendingPathComponent("\(cacheHash(text: trimmed, voice: styleKey, speed: clampedSpeed)).wav")
        if FileManager.default.fileExists(atPath: cacheURL.path),
           let attrs = try? FileManager.default.attributesOfItem(atPath: cacheURL.path),
           let fileSize = attrs[.size] as? Int64,
           fileSize > 2048 {
            return cacheURL
        }

        try ensureLoaded(modelRootURL: modelRootURL)

        guard let config = config,
              let processor = processor,
              let dpSession = dpSession,
              let textEncSession = textEncSession,
              let vectorEstSession = vectorEstSession,
              let vocoderSession = vocoderSession else {
            throw NSError(domain: "SupertonicTTS", code: -2, userInfo: [NSLocalizedDescriptionKey: "Supertonic 模型尚未就緒"])
        }

        let style = try loadStyle(named: styleKey, modelRootURL: modelRootURL)
        let chunks = splitTextForSynthesis(trimmed, maxLen: 110)

        var combinedPCM: [Float] = []
        let sampleRate = config.ae.sample_rate
        let silenceGapSamples = Int(0.24 * Float(sampleRate))

        for (index, chunk) in chunks.enumerated() {
            try Task.checkCancellation()
            let pcm = try synthesizeChunk(
                chunk,
                speed: clampedSpeed,
                style: style,
                config: config,
                processor: processor,
                dpSession: dpSession,
                textEncSession: textEncSession,
                vectorEstSession: vectorEstSession,
                vocoderSession: vocoderSession
            )
            if index > 0 && !combinedPCM.isEmpty && !pcm.isEmpty {
                combinedPCM.append(contentsOf: [Float](repeating: 0, count: silenceGapSamples))
            }
            combinedPCM.append(contentsOf: pcm)
        }

        guard !combinedPCM.isEmpty else {
            throw NSError(domain: "SupertonicTTS", code: -3, userInfo: [NSLocalizedDescriptionKey: "無法對此文字產生語音波形"])
        }

        let processedPCM = polishAudioSamples(combinedPCM, sampleRate: sampleRate)
        guard !processedPCM.isEmpty else {
            throw NSError(domain: "SupertonicTTS", code: -4, userInfo: [NSLocalizedDescriptionKey: "合成音訊音量過低，改用系統發音"])
        }
        let wavData = encodeWav16BitMono(samples: processedPCM, sampleRate: sampleRate)

        let tempURL = cacheURL.appendingPathExtension("tmp")
        try wavData.write(to: tempURL, options: .atomic)
        if FileManager.default.fileExists(atPath: cacheURL.path) {
            try? FileManager.default.removeItem(at: cacheURL)
        }
        try FileManager.default.moveItem(at: tempURL, to: cacheURL)
        return cacheURL
    }

    // MARK: - Model & Style Loading

    private func ensureLoaded(modelRootURL: URL) throws {
        if loadedModelRoot == modelRootURL,
           dpSession != nil,
           textEncSession != nil,
           vectorEstSession != nil,
           vocoderSession != nil {
            return
        }

        unload()

        let onnxDir = modelRootURL.appendingPathComponent("onnx", isDirectory: true)
        let cfgData = try Data(contentsOf: onnxDir.appendingPathComponent("tts.json"))
        let decodedCfg = try JSONDecoder().decode(SupertonicConfig.self, from: cfgData)
        let unicodeProc = try SupertonicUnicodeProcessor(indexerURL: onnxDir.appendingPathComponent("unicode_indexer.json"))

        let ortEnv = try ORTEnv(loggingLevel: .warning)
        let opts = try ORTSessionOptions()
        try opts.setIntraOpNumThreads(2)
        try opts.setGraphOptimizationLevel(.all)

        let dp = try ORTSession(
            env: ortEnv,
            modelPath: onnxDir.appendingPathComponent("duration_predictor.onnx").path,
            sessionOptions: opts
        )
        let textEnc = try ORTSession(
            env: ortEnv,
            modelPath: onnxDir.appendingPathComponent("text_encoder.onnx").path,
            sessionOptions: opts
        )
        let vectorEst = try ORTSession(
            env: ortEnv,
            modelPath: onnxDir.appendingPathComponent("vector_estimator.onnx").path,
            sessionOptions: opts
        )
        let vocoder = try ORTSession(
            env: ortEnv,
            modelPath: onnxDir.appendingPathComponent("vocoder.onnx").path,
            sessionOptions: opts
        )

        self.env = ortEnv
        self.config = decodedCfg
        self.processor = unicodeProc
        self.dpSession = dp
        self.textEncSession = textEnc
        self.vectorEstSession = vectorEst
        self.vocoderSession = vocoder
        self.loadedModelRoot = modelRootURL
    }

    private func loadStyle(named styleName: String, modelRootURL: URL) throws -> SupertonicStyleTensors {
        if let cached = styleCache[styleName] {
            return cached
        }

        let styleDir = modelRootURL.appendingPathComponent("voice_styles", isDirectory: true)
        var styleURL = styleDir.appendingPathComponent("\(styleName).json")
        if !FileManager.default.fileExists(atPath: styleURL.path) {
            styleURL = styleDir.appendingPathComponent("M1.json")
        }

        let data = try Data(contentsOf: styleURL)
        let decoded = try JSONDecoder().decode(SupertonicVoiceStyleJSON.self, from: data)

        let ttlFlat = decoded.style_ttl.data.flatMap { $0 }.flatMap { $0 }
        let dpFlat = decoded.style_dp.data.flatMap { $0 }.flatMap { $0 }

        let ttlTensor = try makeFloatTensor(ttlFlat, shape: decoded.style_ttl.dims)
        let dpTensor = try makeFloatTensor(dpFlat, shape: decoded.style_dp.dims)

        let tensors = SupertonicStyleTensors(ttl: ttlTensor, dp: dpTensor)
        styleCache[styleName] = tensors
        return tensors
    }

    // MARK: - Chunk Synthesis Pipeline

    private func synthesizeChunk(
        _ chunk: String,
        speed: Float,
        style: SupertonicStyleTensors,
        config: SupertonicConfig,
        processor: SupertonicUnicodeProcessor,
        dpSession: ORTSession,
        textEncSession: ORTSession,
        vectorEstSession: ORTSession,
        vocoderSession: ORTSession
    ) throws -> [Float] {
        let prepared = SupertonicTextGuard.prepareInput(chunk)
        let textIds = processor.encode(text: prepared.input, lang: "ko")
        guard !textIds.isEmpty else { return [] }

        let tokenLen = textIds.count
        let textMask = [Float](repeating: 1.0, count: tokenLen)

        let textIdsValue = try makeInt64Tensor(textIds, shape: [1, tokenLen])
        let textMaskValue = try makeFloatTensor(textMask, shape: [1, 1, tokenLen])

        // 1. Duration prediction
        let dpOutputs = try dpSession.run(
            withInputs: [
                "text_ids": textIdsValue,
                "style_dp": style.dp,
                "text_mask": textMaskValue
            ],
            outputNames: ["duration"],
            runOptions: nil
        )
        guard let durValue = dpOutputs["duration"] else {
            throw NSError(domain: "SupertonicTTS", code: -10, userInfo: [NSLocalizedDescriptionKey: "Missing duration output"])
        }
        let durArray = try extractFloatArray(from: durValue)
        let rawDur = durArray.first ?? 1.0
        let scaledDur = max(0.35, rawDur / speed)

        // 2. Text encoder
        let encOutputs = try textEncSession.run(
            withInputs: [
                "text_ids": textIdsValue,
                "style_ttl": style.ttl,
                "text_mask": textMaskValue
            ],
            outputNames: ["text_emb"],
            runOptions: nil
        )
        guard let textEmbValue = encOutputs["text_emb"] else {
            throw NSError(domain: "SupertonicTTS", code: -11, userInfo: [NSLocalizedDescriptionKey: "Missing text_emb output"])
        }

        // 3. Latent canvas & deterministic retry loop with acoustic silence-hole guard
        let sampleRate = config.ae.sample_rate
        let baseChunkSize = config.ae.base_chunk_size
        let chunkCompress = config.ttl.chunk_compress_factor
        let chunkSize = baseChunkSize * chunkCompress
        let latentChannels = config.ttl.latent_dim * chunkCompress

        let wavLength = Int64(scaledDur * Float(sampleRate))
        let latentLen = max(1, Int((wavLength + Int64(chunkSize) - 1) / Int64(chunkSize)))
        let latentTotal = latentChannels * latentLen

        let latentMask = [Float](repeating: 1.0, count: latentLen)
        let latentMaskValue = try makeFloatTensor(latentMask, shape: [1, 1, latentLen])
        let totalSteps = prepared.isShort ? 7 : defaultTotalSteps
        let noiseStd: Float = prepared.isShort ? 0.45 : 0.60
        let totalStepValue = try makeFloatTensor([Float(totalSteps)], shape: [1])

        let seedCandidates: [UInt64] = [42, 7, 101]
        var bestSamples: [Float] = []
        var bestLeadMs = Int.max
        var bestGapMs = Int.max
        var bestScore: Float = -Float.greatestFiniteMagnitude

        for seed in seedCandidates {
            try Task.checkCancellation()
            let initialNoise = Self.deterministicGaussianSamples(count: latentTotal, seed: seed, std: noiseStd)
            var xtValue = try makeFloatTensor(initialNoise, shape: [1, latentChannels, latentLen])

            for step in 0..<totalSteps {
                try Task.checkCancellation()
                let currentStepValue = try makeFloatTensor([Float(step)], shape: [1])
                let estOutputs = try vectorEstSession.run(
                    withInputs: [
                        "noisy_latent": xtValue,
                        "text_emb": textEmbValue,
                        "style_ttl": style.ttl,
                        "latent_mask": latentMaskValue,
                        "text_mask": textMaskValue,
                        "current_step": currentStepValue,
                        "total_step": totalStepValue
                    ],
                    outputNames: ["denoised_latent"],
                    runOptions: nil
                )
                guard let nextXt = estOutputs["denoised_latent"] else {
                    throw NSError(domain: "SupertonicTTS", code: -12, userInfo: [NSLocalizedDescriptionKey: "Missing denoised_latent"])
                }
                xtValue = nextXt
            }

            let vocOutputs = try vocoderSession.run(
                withInputs: ["latent": xtValue],
                outputNames: ["wav_tts"],
                runOptions: nil
            )
            guard let wavValue = vocOutputs["wav_tts"] else {
                throw NSError(domain: "SupertonicTTS", code: -13, userInfo: [NSLocalizedDescriptionKey: "Missing wav_tts output"])
            }

            let rawSamples = try extractFloatArray(from: wavValue)
            let targetCount = min(rawSamples.count, Int(scaledDur * Float(sampleRate)))
            let candidate = Array(rawSamples.prefix(max(1, targetCount)))

            let health = Self.analyzeAcousticHealth(candidate, sampleRate: sampleRate)
            let score = health.voicedRatio
                - (health.leadSilenceMs > 480 ? 0.5 : 0.0)
                - (health.maxInternalGapMs > 400 ? 0.5 : 0.0)

            if score > bestScore {
                bestScore = score
                bestSamples = candidate
                bestLeadMs = health.leadSilenceMs
                bestGapMs = health.maxInternalGapMs
            }

            if health.leadSilenceMs <= 450 && health.maxInternalGapMs <= 350 && health.voicedRatio >= 0.30 {
                return candidate
            }
        }

        if bestLeadMs > 600 || bestGapMs > 550 {
            throw NSError(
                domain: "SupertonicTTS",
                code: -5,
                userInfo: [NSLocalizedDescriptionKey: "偵測到異常靜音斷層，改由系統發音補位"]
            )
        }
        return bestSamples
    }

    // MARK: - Tensor Helpers & Audio Post-Processing

    private func makeInt64Tensor(_ values: [Int64], shape: [Int]) throws -> ORTValue {
        let data = NSMutableData(bytes: values, length: values.count * MemoryLayout<Int64>.stride)
        return try ORTValue(
            tensorData: data,
            elementType: .int64,
            shape: shape.map { NSNumber(value: $0) }
        )
    }

    private func makeFloatTensor(_ values: [Float], shape: [Int]) throws -> ORTValue {
        let data = NSMutableData(bytes: values, length: values.count * MemoryLayout<Float>.stride)
        return try ORTValue(
            tensorData: data,
            elementType: .float,
            shape: shape.map { NSNumber(value: $0) }
        )
    }

    private func extractFloatArray(from value: ORTValue) throws -> [Float] {
        let data = try value.tensorData()
        let count = data.length / MemoryLayout<Float>.stride
        guard count > 0 else { return [] }
        var output = [Float](repeating: 0, count: count)
        output.withUnsafeMutableBytes { dst in
            if let base = dst.baseAddress {
                memcpy(base, data.bytes, count * MemoryLayout<Float>.stride)
            }
        }
        return output
    }

    private static func deterministicGaussianSamples(count: Int, seed: UInt64, std: Float) -> [Float] {
        var rng = SplitMix64(seed: seed)
        var result = [Float](repeating: 0, count: count)
        var i = 0
        while i < count {
            let u1 = max(1e-6, Float(rng.nextDouble()))
            let u2 = Float(rng.nextDouble())
            let mag = sqrt(-2.0 * log(u1)) * std
            let angle = 2.0 * Float.pi * u2
            result[i] = mag * cos(angle)
            if i + 1 < count {
                result[i + 1] = mag * sin(angle)
            }
            i += 2
        }
        return result
    }

    private static func analyzeAcousticHealth(_ samples: [Float], sampleRate: Int) -> (leadSilenceMs: Int, maxInternalGapMs: Int, voicedRatio: Float) {
        let blockSize = max(1, Int(0.05 * Float(sampleRate)))
        guard !samples.isEmpty else { return (9999, 9999, 0.0) }

        var activeIndices: [Int] = []
        var totalBlocks = 0
        let rmsThreshold: Float = 0.006

        var offset = 0
        while offset < samples.count {
            let end = min(samples.count, offset + blockSize)
            var sumSq: Float = 0
            for idx in offset..<end {
                let s = samples[idx]
                sumSq += s * s
            }
            let rms = sqrt(sumSq / Float(end - offset))
            if rms >= rmsThreshold {
                activeIndices.append(totalBlocks)
            }
            totalBlocks += 1
            offset = end
        }

        guard let first = activeIndices.first, let last = activeIndices.last else {
            return (9999, 9999, 0.0)
        }

        let leadSilenceMs = first * 50
        let activeSet = Set(activeIndices)
        var maxGapBlocks = 0
        var currentGapBlocks = 0
        if first <= last {
            for b in first...last {
                if activeSet.contains(b) {
                    currentGapBlocks = 0
                } else {
                    currentGapBlocks += 1
                    if currentGapBlocks > maxGapBlocks {
                        maxGapBlocks = currentGapBlocks
                    }
                }
            }
        }
        let maxInternalGapMs = maxGapBlocks * 50
        let voicedRatio = Float(activeIndices.count) / Float(max(1, totalBlocks))
        return (leadSilenceMs, maxInternalGapMs, voicedRatio)
    }

    private func splitTextForSynthesis(_ text: String, maxLen: Int) -> [String] {
        if text.count <= maxLen {
            return [text]
        }
        var chunks: [String] = []
        var current = ""
        let separators: Set<Character> = [".", "!", "?", "。", ",", "，", "\n", " "]
        for ch in text {
            current.append(ch)
            if current.count >= maxLen && separators.contains(ch) {
                let piece = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty { chunks.append(piece) }
                current = ""
            } else if current.count >= maxLen + 35 {
                let piece = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !piece.isEmpty { chunks.append(piece) }
                current = ""
            }
        }
        let remainder = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !remainder.isEmpty {
            chunks.append(remainder)
        }
        return chunks.isEmpty ? [text] : chunks
    }

    private func polishAudioSamples(_ raw: [Float], sampleRate: Int) -> [Float] {
        guard !raw.isEmpty else { return raw }

        var peak: Float = 0
        for s in raw {
            let a = abs(s)
            if a > peak { peak = a }
        }
        // Reject near-silent waveforms so caller falls back cleanly instead of playing silence
        guard peak > 0.002 else { return [] }

        // Trim dead silence head/tail while keeping natural onset/release margins
        var startIdx = 0
        var endIdx = raw.count - 1
        if peak > 0.015 {
            let startThresh: Float = max(0.004, peak * 0.03)
            let endThresh: Float = max(0.003, peak * 0.025)
            if let first = raw.firstIndex(where: { abs($0) > startThresh }) {
                startIdx = max(0, first - Int(0.04 * Float(sampleRate)))
            }
            if let last = raw.lastIndex(where: { abs($0) > endThresh }) {
                endIdx = min(raw.count - 1, last + Int(0.14 * Float(sampleRate)))
            }
        }

        var trimmed = startIdx <= endIdx ? Array(raw[startIdx...endIdx]) : raw
        guard !trimmed.isEmpty else { return raw }

        // Normalize quiet single-syllable waveforms cleanly without clipping
        let gain = min(Float(6.0), Float(0.75) / peak)
        if gain > 1.05 {
            for i in 0..<trimmed.count {
                trimmed[i] = max(-0.98, min(0.98, trimmed[i] * gain))
            }
        }

        // Soft 5ms fade-in & 15ms fade-out to eliminate click/pop
        let fadeIn = min(trimmed.count / 4, Int(0.005 * Float(sampleRate)))
        if fadeIn > 1 {
            for i in 0..<fadeIn {
                trimmed[i] *= Float(i) / Float(fadeIn)
            }
        }
        let fadeOut = min(trimmed.count / 4, Int(0.015 * Float(sampleRate)))
        if fadeOut > 1 {
            for i in 0..<fadeOut {
                let idx = trimmed.count - 1 - i
                trimmed[idx] *= Float(i) / Float(fadeOut)
            }
        }

        return trimmed
    }

    private func encodeWav16BitMono(samples: [Float], sampleRate: Int) -> Data {
        let numSamples = samples.count
        let dataByteCount = numSamples * 2
        let chunkSize = 36 + dataByteCount
        var data = Data(capacity: 44 + dataByteCount)

        func appendUInt32LE(_ val: UInt32) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt16LE(_ val: UInt16) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendUInt32LE(UInt32(chunkSize))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendUInt32LE(16) // PCM subchunk size
        appendUInt16LE(1)  // PCM format
        appendUInt16LE(1)  // Mono
        appendUInt32LE(UInt32(sampleRate))
        appendUInt32LE(UInt32(sampleRate * 2))
        appendUInt16LE(2)  // Block align
        appendUInt16LE(16) // Bits per sample
        data.append(contentsOf: "data".utf8)
        appendUInt32LE(UInt32(dataByteCount))

        for s in samples {
            let clamped = max(-1.0, min(1.0, s))
            var pcm16 = Int16(clamped * 32767.0).littleEndian
            withUnsafeBytes(of: &pcm16) { data.append(contentsOf: $0) }
        }
        return data
    }

    private func cacheHash(text: String, voice: String, speed: Float) -> String {
        let key = "v3|\(voice)|\(String(format: "%.2f", speed))|\(text)"
        let digest = SHA256.hash(data: Data(key.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - MainActor Playback Coordinator

@MainActor
final class SupertonicPlaybackController: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = SupertonicPlaybackController()

    @Published var preferSupertonic: Bool = true
    @Published var useSystemTTSForShortWords: Bool = true
    @Published var voiceStyle: String = "M1"
    @Published var speed: Float = 1.00
    @Published private(set) var isSynthesizing: Bool = false
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var lastPlaybackError: String?

    private var activeTask: Task<Void, Never>?
    private var activeGenerationID = UUID()
    private var player: AVAudioPlayer?
    private var onPlaybackFinished: (() -> Void)?

    private override init() {
        super.init()
        loadInitialDefaults()
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, !self.isSynthesizing, !self.isPlaying else { return }
                await SupertonicInferenceEngine.shared.unload()
            }
        }
    }

    private func loadInitialDefaults() {
        guard let data = UserDefaults.standard.data(forKey: "hangulloop.study_settings.v1"),
              let saved = try? JSONDecoder().decode(StudySettings.self, from: data) else {
            return
        }
        preferSupertonic = saved.preferSupertonicTTS
        useSystemTTSForShortWords = saved.useSystemTTSForShortWords
        voiceStyle = saved.supertonicVoiceStyle
        speed = saved.supertonicSpeed
    }

    func preloadIfReady(modelManager: SupertonicModelManager) {
        guard modelManager.isModelReady, preferSupertonic else { return }
        let rootURL = modelManager.modelRootURL
        Task.detached(priority: .utility) {
            try? await SupertonicInferenceEngine.shared.preload(modelRootURL: rootURL)
        }
    }

    func unloadModels() async {
        stop()
        await SupertonicInferenceEngine.shared.unload()
    }

    func speak(
        text: String,
        modelManager: SupertonicModelManager,
        onStarted: @escaping () -> Void,
        onFinished: @escaping () -> Void,
        fallbackToSystem: @escaping () -> Void
    ) {
        stop()

        guard preferSupertonic, modelManager.isModelReady else {
            fallbackToSystem()
            return
        }
        if useSystemTTSForShortWords && SupertonicTextGuard.isShortIsolatedWord(text) {
            fallbackToSystem()
            return
        }

        let genID = UUID()
        activeGenerationID = genID
        onPlaybackFinished = onFinished
        lastPlaybackError = nil
        isSynthesizing = true
        onStarted()

        let styleToUse = modelManager.isVoiceAvailable(voiceStyle) ? voiceStyle : "M1"
        let speedToUse = speed
        let rootURL = modelManager.modelRootURL
        let cacheURL = modelManager.wavCacheURL

        activeTask = Task { [weak self] in
            guard let self = self else { return }
            do {
                let wavURL = try await SupertonicInferenceEngine.shared.synthesizeToWAV(
                    text: text,
                    voiceStyle: styleToUse,
                    speed: speedToUse,
                    modelRootURL: rootURL,
                    cacheDirectoryURL: cacheURL
                )
                guard !Task.isCancelled, self.activeGenerationID == genID else { return }

                self.isSynthesizing = false
                OfflineSpeechService.activatePlaybackAudioSession()
                let avPlayer = try AVAudioPlayer(contentsOf: wavURL)
                avPlayer.delegate = self
                avPlayer.volume = 1.0
                avPlayer.prepareToPlay()
                if avPlayer.play() {
                    self.player = avPlayer
                    self.isPlaying = true
                } else {
                    self.cleanupStateAndInvokeFinish()
                    fallbackToSystem()
                }
            } catch is CancellationError {
                if self.activeGenerationID == genID {
                    self.isSynthesizing = false
                }
            } catch {
                guard self.activeGenerationID == genID else { return }
                self.lastPlaybackError = error.localizedDescription
                self.isSynthesizing = false
                self.isPlaying = false
                self.onPlaybackFinished = nil
                fallbackToSystem()
            }
        }
    }

    func stop() {
        activeGenerationID = UUID()
        activeTask?.cancel()
        activeTask = nil
        player?.stop()
        player = nil
        isSynthesizing = false
        isPlaying = false
        onPlaybackFinished = nil
    }

    private func cleanupStateAndInvokeFinish() {
        player = nil
        isSynthesizing = false
        isPlaying = false
        let callback = onPlaybackFinished
        onPlaybackFinished = nil
        callback?()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self = self, self.player === player else { return }
            self.cleanupStateAndInvokeFinish()
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self = self, self.player === player else { return }
            self.lastPlaybackError = error?.localizedDescription
            self.cleanupStateAndInvokeFinish()
        }
    }
}
