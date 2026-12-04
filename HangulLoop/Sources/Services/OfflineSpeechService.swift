import AVFoundation
import Foundation
import Speech

struct KoreanVoiceOption: Identifiable, Hashable {
    let id: String
    let name: String
    let qualityLabel: String
    let qualityRank: Int
}

@MainActor
final class OfflineSpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    @Published var isSpeaking = false
    @Published var isRecording = false
    @Published var isPlayingOwnVoice = false
    @Published var liveTranscript = ""
    @Published var micLevel: Float = 0.0
    @Published var hasOwnRecording = false
    @Published var statusMessage: String?
    @Published var errorMessage: String?
    @Published var lastResult: SpeechComparisonResult?
    @Published var preferredVoiceIdentifier: String = ""
    @Published var preferredChineseVoiceIdentifier: String = ""

    @Published private(set) var speechAuthorized = false
    @Published private(set) var micAuthorized = false
    @Published private(set) var supportsOnDeviceKoreanSTT = false
    @Published private(set) var hasKoreanTTSVoice = false
    @Published private(set) var availableKoreanVoices: [KoreanVoiceOption] = []
    @Published private(set) var availableChineseVoices: [KoreanVoiceOption] = []
    @Published private(set) var hasHighQualityKoreanVoice = false

    private let synthesizer = AVSpeechSynthesizer()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "ko-KR"))
    private var audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioPlayer: AVAudioPlayer?

    private let audioWriteQueue = DispatchQueue(label: "com.hangulloop.audioWrite")
    private let audioFileWriter = AudioFileWriter()
    private var recordingFileURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("hangulloop_user_voice.caf")
    }

    private var activeTargetText = ""
    private var latestConfidence: Float?
    private var latestUsedOnDevice = false
    private var finalizationWorkItem: DispatchWorkItem?
    private var didFinalizeCurrentAttempt = false

    override init() {
        super.init()
        synthesizer.delegate = self
        refreshCapabilities()
    }

    func refreshCapabilities() {
        speechAuthorized = SFSpeechRecognizer.authorizationStatus() == .authorized
        micAuthorized = AVAudioSession.sharedInstance().recordPermission == .granted
        supportsOnDeviceKoreanSTT = speechRecognizer?.supportsOnDeviceRecognition ?? false

        let options = Self.discoverVoices(prefixes: ["ko"])
        availableKoreanVoices = options
        availableChineseVoices = Self.discoverVoices(prefixes: ["zh-TW", "zh-HK", "zh"])
        hasKoreanTTSVoice = !options.isEmpty
        hasHighQualityKoreanVoice = options.contains { $0.qualityRank >= 2 }
    }

    nonisolated static func discoverVoices(prefixes: [String]) -> [KoreanVoiceOption] {
        let filtered = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            prefixes.contains { voice.language.hasPrefix($0) }
        }
        return filtered.map { voice -> KoreanVoiceOption in
            let rank: Int
            let label: String
            if #available(iOS 16.0, *), voice.quality == .premium {
                rank = 3
                label = "進階自然 (Premium)"
            } else if voice.quality == .enhanced {
                rank = 2
                label = "優化音質 (Enhanced)"
            } else {
                rank = 1
                label = "基礎壓縮 (預設)"
            }
            return KoreanVoiceOption(id: voice.identifier, name: voice.name, qualityLabel: label, qualityRank: rank)
        }.sorted { lhs, rhs in
            let lhsTW = lhs.id.lowercased().contains("tw") || lhs.name.contains("台灣") || lhs.name.contains("Mei-Jia")
            let rhsTW = rhs.id.lowercased().contains("tw") || rhs.name.contains("台灣") || rhs.name.contains("Mei-Jia")
            if lhsTW != rhsTW {
                return lhsTW && !rhsTW
            }
            if lhs.qualityRank != rhs.qualityRank {
                return lhs.qualityRank > rhs.qualityRank
            }
            return lhs.name < rhs.name
        }
    }

    nonisolated static func resolveBestVoice(
        preferredID: String,
        prefixes: [String],
        fallbackLanguage: String
    ) -> AVSpeechSynthesisVoice? {
        if !preferredID.isEmpty,
           let chosen = AVSpeechSynthesisVoice(identifier: preferredID) {
            return chosen
        }
        let matching = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            prefixes.contains { voice.language.hasPrefix($0) }
        }
        let ordered = matching.sorted { lhs, rhs in
            let lhsTW = lhs.language == "zh-TW"
            let rhsTW = rhs.language == "zh-TW"
            if lhsTW != rhsTW { return lhsTW && !rhsTW }
            return false
        }
        if #available(iOS 16.0, *),
           let premium = ordered.first(where: { $0.quality == .premium }) {
            return premium
        }
        if let enhanced = ordered.first(where: { $0.quality == .enhanced }) {
            return enhanced
        }
        return ordered.first ?? AVSpeechSynthesisVoice(language: fallbackLanguage)
    }

    private func resolveBestKoreanVoice() -> AVSpeechSynthesisVoice? {
        Self.resolveBestVoice(
            preferredID: preferredVoiceIdentifier,
            prefixes: ["ko"],
            fallbackLanguage: "ko-KR"
        )
    }

    var activeVoiceDisplayName: String {
        if let opt = availableKoreanVoices.first(where: { $0.id == preferredVoiceIdentifier }) {
            return "\(opt.name) · \(opt.qualityLabel)"
        }
        if let best = availableKoreanVoices.first {
            return "\(best.name) · \(best.qualityLabel)"
        }
        return "系統預設 ko-KR"
    }

    func requestPermissionsIfNeeded() async -> Bool {
        let micGranted: Bool
        switch AVAudioSession.sharedInstance().recordPermission {
        case .granted:
            micGranted = true
        case .denied:
            micGranted = false
        case .undetermined:
            micGranted = await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        @unknown default:
            micGranted = false
        }

        let sttStatus: SFSpeechRecognizerAuthorizationStatus
        let currentStt = SFSpeechRecognizer.authorizationStatus()
        if currentStt == .notDetermined {
            sttStatus = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { status in
                    continuation.resume(returning: status)
                }
            }
        } else {
            sttStatus = currentStt
        }

        micAuthorized = micGranted
        speechAuthorized = (sttStatus == .authorized)
        supportsOnDeviceKoreanSTT = speechRecognizer?.supportsOnDeviceRecognition ?? false
        return micGranted && (sttStatus == .authorized)
    }

    // MARK: - Offline Korean TTS

    func speak(_ text: String, rate: Float) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        if isRecording {
            stopRecordingAndEvaluate()
        }
        stopOwnVoicePlayback()
        WordAudioBookPlayer.shared.pausePlaybackIfActive()
        SupertonicPlaybackController.shared.stop()

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            // Continue attempting synthesis even if session customization returns a warning.
        }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let playWithAppleTTS = { [weak self] in
            guard let self = self else { return }
            let utterance = AVSpeechUtterance(string: cleaned)
            utterance.voice = self.resolveBestKoreanVoice()
            utterance.rate = min(max(rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
            utterance.pitchMultiplier = 1.0
            utterance.preUtteranceDelay = 0.03
            utterance.volume = 1.0

            self.isSpeaking = true
            self.synthesizer.speak(utterance)
        }

        let modelManager = SupertonicModelManager.shared
        let supertonicPlayer = SupertonicPlaybackController.shared
        if supertonicPlayer.preferSupertonic && modelManager.isModelReady {
            supertonicPlayer.speak(
                text: cleaned,
                modelManager: modelManager,
                onStarted: { [weak self] in
                    self?.isSpeaking = true
                },
                onFinished: { [weak self] in
                    self?.isSpeaking = false
                },
                fallbackToSystem: {
                    playWithAppleTTS()
                }
            )
        } else {
            playWithAppleTTS()
        }
    }

    func stopSpeaking() {
        SupertonicPlaybackController.shared.stop()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.isSpeaking = false
        }
    }

    // MARK: - Recording & Offline Speech Accuracy

    func startPracticeRecording(target: String, allowOnlineFallback: Bool) async {
        WordAudioBookPlayer.shared.pausePlaybackIfActive()
        stopSpeaking()
        stopOwnVoicePlayback()

        if isRecording {
            stopRecordingAndEvaluate()
            return
        }

        errorMessage = nil
        statusMessage = nil
        lastResult = nil
        liveTranscript = ""
        latestConfidence = nil
        didFinalizeCurrentAttempt = false
        activeTargetText = target
        finalizationWorkItem?.cancel()
        finalizationWorkItem = nil

        let granted = await requestPermissionsIfNeeded()
        guard granted else {
            errorMessage = "請到 iPhone「設定 → 韓語記憶卡」開啟麥克風與語音辨識權限。"
            return
        }

        guard let recognizer = speechRecognizer else {
            errorMessage = "裝置不支援韓語 (ko-KR) 語音辨識。"
            return
        }

        let useOnDevice = recognizer.supportsOnDeviceRecognition
        if !useOnDevice && !allowOnlineFallback {
            statusMessage = "系統尚未快取離線韓語模型，本次仍可錄音回放；如需辨識請在設定允許線上備援或先連網用一次系統韓文聽寫。"
        }
        latestUsedOnDevice = useOnDevice

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            errorMessage = "無法啟用麥克風音訊會話：\(error.localizedDescription)"
            return
        }

        cleanupRecognitionPipeline()
        audioEngine = AVAudioEngine()
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        guard recordingFormat.sampleRate > 0, recordingFormat.channelCount > 0 else {
            errorMessage = "無法取得有效麥克風格式，請確認沒被其他 App 佔用。"
            return
        }

        // Prepare audio file for user self-playback
        try? FileManager.default.removeItem(at: recordingFileURL)
        let writer = audioFileWriter
        let targetURL = recordingFileURL
        let fileSettings = recordingFormat.settings
        audioWriteQueue.sync {
            writer.open(url: targetURL, settings: fileSettings)
        }

        let shouldRunSTT = useOnDevice || allowOnlineFallback
        var activeRequest: SFSpeechAudioBufferRecognitionRequest?
        if shouldRunSTT && recognizer.isAvailable {
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            if useOnDevice {
                req.requiresOnDeviceRecognition = true
            }
            if #available(iOS 16.0, *) {
                req.addsPunctuation = false
            }
            req.contextualStrings = [target]
            recognitionRequest = req
            activeRequest = req

            recognitionTask = recognizer.recognitionTask(with: req) { [weak self] result, error in
                Task { @MainActor [weak self] in
                    guard let self = self else { return }
                    if let result = result {
                        let text = result.bestTranscription.formattedString
                        self.liveTranscript = text
                        let segs = result.bestTranscription.segments
                        if !segs.isEmpty {
                            let avg = segs.map { $0.confidence }.reduce(0, +) / Float(segs.count)
                            self.latestConfidence = avg
                        }
                        if result.isFinal {
                            self.finalizeEvaluation(recognized: text)
                        }
                    }
                    if let error = error, !self.didFinalizeCurrentAttempt {
                        if !self.liveTranscript.isEmpty {
                            self.finalizeEvaluation(recognized: self.liveTranscript)
                        } else if !self.isRecording {
                            self.errorMessage = "辨識未成功：\(error.localizedDescription)"
                        }
                    }
                }
            }
        } else if shouldRunSTT && !recognizer.isAvailable {
            statusMessage = "語音辨識服務暫時無法使用，本次僅錄音供您回放對比。"
        }

        let writeQueue = audioWriteQueue
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            activeRequest?.append(buffer)

            let level = OfflineSpeechService.computeRMS(buffer: buffer)
            if let copied = OfflineSpeechService.copyPCMBuffer(buffer) {
                writeQueue.async {
                    writer.write(copied)
                }
            }

            Task { @MainActor [weak self] in
                self?.micLevel = level
            }
        }

        audioEngine.prepare()
        do {
            try audioEngine.start()
            isRecording = true
            hasOwnRecording = false
            if shouldRunSTT {
                statusMessage = useOnDevice ? "裝置端離線辨識中…請清晰朗讀" : "連線語音辨識中…請清晰朗讀"
            }
        } catch {
            cleanupRecognitionPipeline()
            errorMessage = "無法啟動錄音：\(error.localizedDescription)"
        }
    }

    func stopRecordingAndEvaluate() {
        guard isRecording else { return }
        isRecording = false
        micLevel = 0.0

        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()

        let writer = audioFileWriter
        audioWriteQueue.sync {
            writer.close()
        }
        hasOwnRecording = FileManager.default.fileExists(atPath: recordingFileURL.path)

        if recognitionTask == nil {
            statusMessage = "已完成錄音，可點擊「聽自己錄音」對比標準音。"
            return
        }

        statusMessage = "分析發音結果中…"
        let fallbackWork = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                guard let self = self, !self.didFinalizeCurrentAttempt else { return }
                self.finalizeEvaluation(recognized: self.liveTranscript)
            }
        }
        finalizationWorkItem = fallbackWork
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: fallbackWork)
    }

    private func finalizeEvaluation(recognized: String) {
        guard !didFinalizeCurrentAttempt else { return }
        didFinalizeCurrentAttempt = true
        finalizationWorkItem?.cancel()
        finalizationWorkItem = nil

        let comparison = HangulAnalyzer.evaluatePronunciation(
            target: activeTargetText,
            recognized: recognized,
            confidence: latestConfidence,
            usedOnDeviceEngine: latestUsedOnDevice
        )
        lastResult = comparison
        statusMessage = nil

        cleanupRecognitionPipeline()
    }

    private func cleanupRecognitionPipeline() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        let writer = audioFileWriter
        audioWriteQueue.sync {
            writer.close()
        }
    }

    // MARK: - Playback Own Recording

    func playOwnRecording() {
        guard FileManager.default.fileExists(atPath: recordingFileURL.path) else { return }
        stopSpeaking()
        if isRecording { stopRecordingAndEvaluate() }

        if isPlayingOwnVoice {
            stopOwnVoicePlayback()
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: recordingFileURL)
            player.delegate = self
            player.prepareToPlay()
            player.play()
            audioPlayer = player
            isPlayingOwnVoice = true
        } catch {
            errorMessage = "無法播放錄音：\(error.localizedDescription)"
            isPlayingOwnVoice = false
        }
    }

    func stopOwnVoicePlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlayingOwnVoice = false
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.isPlayingOwnVoice = false
        }
    }

    // MARK: - Audio DSP Helpers (Realtime Thread Safe)

    nonisolated private static func computeRMS(buffer: AVAudioPCMBuffer) -> Float {
        guard let channelData = buffer.floatChannelData else { return 0 }
        let frameLength = Int(buffer.frameLength)
        guard frameLength > 0 else { return 0 }
        let ptr = channelData[0]
        var sum: Float = 0
        for i in 0..<frameLength {
            let sample = ptr[i]
            sum += sample * sample
        }
        let rms = sqrt(sum / Float(frameLength))
        return min(max(rms * 4.5, 0), 1)
    }

    nonisolated private static func copyPCMBuffer(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else {
            return nil
        }
        copy.frameLength = buffer.frameLength
        let channels = Int(buffer.format.channelCount)
        if let src = buffer.floatChannelData, let dst = copy.floatChannelData {
            let byteCount = Int(buffer.frameLength) * MemoryLayout<Float>.size
            for ch in 0..<channels {
                memcpy(dst[ch], src[ch], byteCount)
            }
            return copy
        }
        return nil
    }
}

private final class AudioFileWriter {
    private var file: AVAudioFile?

    func open(url: URL, settings: [String: Any]) {
        file = try? AVAudioFile(forWriting: url, settings: settings)
    }

    func write(_ buffer: AVAudioPCMBuffer) {
        try? file?.write(from: buffer)
    }

    func close() {
        file = nil
    }
}
