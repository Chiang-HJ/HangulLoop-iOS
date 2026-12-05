import AVFoundation
import Foundation
import Speech

extension Notification.Name {
    static let hangulLoopStopForegroundSpeech = Notification.Name("com.hangulloop.stopForegroundSpeech")
}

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
    @Published var isTranscribing = false
    @Published var isPlayingOwnVoice = false
    @Published var preferWhisperASR = true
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

    private var synthesizer = AVSpeechSynthesizer()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "ko-KR"))
    private var audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioPlayer: AVAudioPlayer?
    private var bundledAudioPlayer: AVAudioPlayer?

    private let audioWriteQueue = DispatchQueue(label: "com.hangulloop.audioWrite")
    private let audioFileWriter = AudioFileWriter()
    private var recordingFileURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("hangulloop_user_voice.caf")
    }

    private var activeTargetText = ""
    private var activePhoneticTarget: String?
    private var activeUsesWhisper = false
    private var latestConfidence: Float?
    private var latestUsedOnDevice = false
    private var finalizationWorkItem: DispatchWorkItem?
    private var didFinalizeCurrentAttempt = false
    private var whisperTask: Task<Void, Never>?
    private var stopForegroundObserver: NSObjectProtocol?

    override init() {
        super.init()
        synthesizer.delegate = self
        refreshCapabilities()
        stopForegroundObserver = NotificationCenter.default.addObserver(
            forName: .hangulLoopStopForegroundSpeech,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stopSpeaking()
                self?.stopOwnVoicePlayback()
            }
        }
    }

    deinit {
        if let token = stopForegroundObserver {
            NotificationCenter.default.removeObserver(token)
        }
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

    private nonisolated static func isStandardVoice(_ voice: AVSpeechSynthesisVoice) -> Bool {
        let excludedNoveltyVoiceNames: [String] = [
            "Albert", "Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos",
            "Eddy", "Flo", "Good News", "Grandma", "Grandpa", "Jester", "Kathy",
            "Organ", "Ralph", "Reed", "Rocko", "Sandy", "Shelley", "Superstar",
            "Trinoids", "Whisper", "Wobble", "Zarvox"
        ]
        return !excludedNoveltyVoiceNames.contains { voice.name.contains($0) }
    }

    nonisolated static func discoverVoices(prefixes: [String]) -> [KoreanVoiceOption] {
        let filtered = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            prefixes.contains { voice.language.hasPrefix($0) } && isStandardVoice(voice)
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
            prefixes.contains { voice.language.hasPrefix($0) } && isStandardVoice(voice)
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

    nonisolated static func activatePlaybackAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // Best-effort speaker routing
        }
    }

    private func resolveBestKoreanVoice() -> AVSpeechSynthesisVoice? {
        Self.resolveBestVoice(
            preferredID: preferredVoiceIdentifier,
            prefixes: ["ko"],
            fallbackLanguage: "ko-KR"
        )
    }

    private func resolveBestChineseVoice() -> AVSpeechSynthesisVoice? {
        Self.resolveBestVoice(
            preferredID: preferredChineseVoiceIdentifier,
            prefixes: ["zh-TW", "zh-HK", "zh"],
            fallbackLanguage: "zh-TW"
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

    private func resetSynthesizerForFreshUtterance() {
        synthesizer.delegate = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let fresh = AVSpeechSynthesizer()
        fresh.delegate = self
        synthesizer = fresh
    }

    // MARK: - Bundled 40-Letter Studio Audio Pack

    nonisolated static let standardHangulAudioMap: [String: String] = [
        // 14 Basic Consonants
        "가": "ha_c_ga",
        "나": "ha_c_na",
        "다": "ha_c_da",
        "라": "ha_c_ra",
        "마": "ha_c_ma",
        "바": "ha_c_ba",
        "사": "ha_c_sa",
        "아": "ha_c_a",
        "자": "ha_c_ja",
        "차": "ha_c_cha",
        "카": "ha_c_ka",
        "타": "ha_c_ta",
        "파": "ha_c_pa",
        "하": "ha_c_ha",
        // 5 Double Consonants
        "까": "ha_dc_kka",
        "따": "ha_dc_tta",
        "빠": "ha_dc_ppa",
        "싸": "ha_dc_ssa",
        "짜": "ha_dc_jja",
        // 9 Remaining Basic Vowels ("아" shares ha_c_a)
        "야": "ha_v_ya",
        "어": "ha_v_eo",
        "여": "ha_v_yeo",
        "오": "ha_v_o",
        "요": "ha_v_yo",
        "우": "ha_v_u",
        "유": "ha_v_yu",
        "으": "ha_v_eu",
        "이": "ha_v_i",
        // 11 Compound Vowels
        "애": "ha_cv_ae",
        "얘": "ha_cv_yae",
        "에": "ha_cv_e",
        "예": "ha_cv_ye",
        "와": "ha_cv_wa",
        "왜": "ha_cv_wae",
        "외": "ha_cv_oe",
        "워": "ha_cv_wo",
        "웨": "ha_cv_we",
        "위": "ha_cv_wi",
        "의": "ha_cv_ui",
        // 7 Batchim Representative Examples
        "책": "ha_bat_chaek",
        "눈": "ha_bat_nun",
        "옷": "ha_bat_ot",
        "물": "ha_bat_mul",
        "몸": "ha_bat_mom",
        "밥": "ha_bat_bap",
        "방": "ha_bat_bang",
        // 3 Sound Change Rules
        "얼음": "ha_rule_eoreum",
        "감사합니다": "ha_rule_gam",
        "좋아요": "ha_rule_joayo"
    ]

    nonisolated static func bundledHangulAudioURL(for text: String) -> URL? {
        guard let resourceName = standardHangulAudioMap[text] else { return nil }
        return Bundle.main.url(forResource: resourceName, withExtension: "m4a", subdirectory: "HangulAudio")
            ?? Bundle.main.url(forResource: resourceName, withExtension: "m4a")
    }

    private func playBundledHangulAudioIfAvailable(for text: String, rate: Float) -> Bool {
        guard let url = Self.bundledHangulAudioURL(for: text) else { return false }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            if rate < 0.42 {
                player.enableRate = true
                player.rate = 0.88
            } else if rate > 0.53 {
                player.enableRate = true
                player.rate = 1.08
            }
            player.prepareToPlay()
            if player.play() {
                bundledAudioPlayer = player
                isSpeaking = true
                return true
            }
        } catch {
            bundledAudioPlayer = nil
        }
        return false
    }

    private func stopBundledAudio() {
        bundledAudioPlayer?.stop()
        bundledAudioPlayer = nil
    }

    func speak(_ text: String, rate: Float, preferBundled40Pack: Bool = false) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        if isRecording {
            stopRecordingAndEvaluate()
        }
        stopOwnVoicePlayback()
        WordAudioBookPlayer.shared.pausePlaybackIfActive()
        SupertonicPlaybackController.shared.stop()
        stopBundledAudio()

        Self.activatePlaybackAudioSession()
        resetSynthesizerForFreshUtterance()

        if preferBundled40Pack, playBundledHangulAudioIfAvailable(for: cleaned, rate: rate) {
            return
        }

        let playWithAppleTTS = { [weak self] in
            guard let self = self else { return }
            Self.activatePlaybackAudioSession()
            self.resetSynthesizerForFreshUtterance()

            let utterance = AVSpeechUtterance(string: cleaned)
            utterance.voice = self.resolveBestKoreanVoice() ?? AVSpeechSynthesisVoice(language: "ko-KR")
            utterance.rate = min(max(rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
            utterance.pitchMultiplier = 1.0
            utterance.preUtteranceDelay = 0.0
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

    func speakChinese(_ text: String, rate: Float) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        if isRecording {
            stopRecordingAndEvaluate()
        }
        stopOwnVoicePlayback()
        WordAudioBookPlayer.shared.pausePlaybackIfActive()
        SupertonicPlaybackController.shared.stop()
        stopBundledAudio()

        Self.activatePlaybackAudioSession()
        resetSynthesizerForFreshUtterance()

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = resolveBestChineseVoice() ?? AVSpeechSynthesisVoice(language: "zh-TW")
        utterance.rate = min(max(rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0.0
        utterance.volume = 1.0

        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        stopBundledAudio()
        SupertonicPlaybackController.shared.stop()
        resetSynthesizerForFreshUtterance()
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self = self, self.synthesizer === synthesizer else { return }
            self.isSpeaking = false
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self = self, self.synthesizer === synthesizer else { return }
            self.isSpeaking = false
        }
    }

    // MARK: - Recording & Offline Speech Accuracy

    func startPracticeRecording(target: String, phoneticTarget: String? = nil, allowOnlineFallback: Bool) async {
        WordAudioBookPlayer.shared.pausePlaybackIfActive()
        stopSpeaking()
        stopOwnVoicePlayback()

        if isRecording {
            stopRecordingAndEvaluate()
            return
        }

        whisperTask?.cancel()
        whisperTask = nil
        isTranscribing = false
        errorMessage = nil
        statusMessage = nil
        lastResult = nil
        liveTranscript = ""
        latestConfidence = nil
        didFinalizeCurrentAttempt = false
        activeTargetText = target
        activePhoneticTarget = phoneticTarget
        finalizationWorkItem?.cancel()
        finalizationWorkItem = nil

        let useWhisper = preferWhisperASR && WhisperModelManager.shared.isModelReady
        activeUsesWhisper = useWhisper

        if useWhisper {
            let micGranted = await requestMicrophoneOnly()
            guard micGranted else {
                errorMessage = "請到 iPhone「設定 → 韓語記憶卡」開啟麥克風權限。"
                return
            }
        } else {
            let granted = await requestPermissionsIfNeeded()
            guard granted else {
                errorMessage = "請到 iPhone「設定 → 韓語記憶卡」開啟麥克風與語音辨識權限。"
                return
            }
        }

        let useOnDevice = speechRecognizer?.supportsOnDeviceRecognition ?? false
        if !useWhisper && !useOnDevice && !allowOnlineFallback {
            statusMessage = "未下載 Whisper AI 聽寫且系統未快取離線模型，本次僅提供錄音回放。"
        }
        latestUsedOnDevice = useWhisper || useOnDevice

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetooth])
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

        let shouldRunSystemSTT = !useWhisper && (useOnDevice || allowOnlineFallback)
        var activeRequest: SFSpeechAudioBufferRecognitionRequest?
        if shouldRunSystemSTT, let recognizer = speechRecognizer, recognizer.isAvailable {
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            if useOnDevice {
                req.requiresOnDeviceRecognition = true
            }
            if #available(iOS 16.0, *) {
                req.addsPunctuation = false
            }
            // Do NOT pass req.contextualStrings = [target] so the recognizer reports unbiased speech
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
        } else if !useWhisper && shouldRunSystemSTT {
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
            if useWhisper {
                statusMessage = "Whisper AI 離線收音中，請清晰朗讀"
            } else if shouldRunSystemSTT {
                statusMessage = useOnDevice ? "系統離線辨識中，請清晰朗讀" : "連線語音辨識中，請清晰朗讀"
            }
        } catch {
            cleanupRecognitionPipeline()
            errorMessage = "無法啟動錄音：\(error.localizedDescription)"
        }
    }

    private func requestMicrophoneOnly() async -> Bool {
        switch AVAudioSession.sharedInstance().recordPermission {
        case .granted:
            micAuthorized = true
            return true
        case .denied:
            micAuthorized = false
            return false
        case .undetermined:
            let granted = await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { ok in
                    continuation.resume(returning: ok)
                }
            }
            micAuthorized = granted
            return granted
        @unknown default:
            return false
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

        if activeUsesWhisper && WhisperModelManager.shared.isModelReady {
            isTranscribing = true
            statusMessage = "Whisper AI 離線聽寫辨識中…"
            let audioURL = recordingFileURL
            let modelRoot = WhisperModelManager.shared.modelRootURL
            whisperTask = Task { [weak self] in
                guard let self = self else { return }
                do {
                    let res = try await WhisperASREngine.shared.transcribe(audioFileURL: audioURL, modelRootURL: modelRoot)
                    guard !Task.isCancelled else { return }
                    let cleanedText = Self.filterWhisperHallucination(res.text, target: self.activeTargetText)
                    self.latestConfidence = cleanedText.isEmpty ? 0 : res.confidence
                    self.isTranscribing = false
                    self.finalizeEvaluation(recognized: cleanedText, engineLabel: "Whisper 離線 AI")
                } catch is CancellationError {
                    self.isTranscribing = false
                } catch {
                    self.isTranscribing = false
                    self.errorMessage = "Whisper 辨識失敗：\(error.localizedDescription)"
                    self.finalizeEvaluation(recognized: "", engineLabel: "Whisper 離線 AI")
                }
            }
            return
        }

        if recognitionTask == nil {
            statusMessage = "已完成錄音，可播放對比標準音。"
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

    private nonisolated static func filterWhisperHallucination(_ text: String, target: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let phantoms = [
            "구독과 좋아요", "시청해주셔서 감사합니다", "시청해 주셔서 감사합니다",
            "MBC 뉴스", "KBS 뉴스", "SBS 뉴스", "자막 제공", "뉴스데스크",
            "영상 편집", "좋아요와 구독"
        ]
        for phantom in phantoms {
            if trimmed.contains(phantom) && !target.contains(phantom) {
                return ""
            }
        }
        return trimmed
    }

    private func finalizeEvaluation(recognized: String, engineLabel: String = "") {
        guard !didFinalizeCurrentAttempt else { return }
        didFinalizeCurrentAttempt = true
        finalizationWorkItem?.cancel()
        finalizationWorkItem = nil

        let comparison = HangulAnalyzer.evaluatePronunciation(
            target: activeTargetText,
            phoneticTarget: activePhoneticTarget,
            recognized: recognized,
            confidence: latestConfidence,
            usedOnDeviceEngine: latestUsedOnDevice,
            engineLabel: engineLabel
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
            guard let self = self else { return }
            if self.audioPlayer === player {
                self.isPlayingOwnVoice = false
            } else if self.bundledAudioPlayer === player {
                self.bundledAudioPlayer = nil
                self.isSpeaking = false
            }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            if self.audioPlayer === player {
                self.isPlayingOwnVoice = false
            } else if self.bundledAudioPlayer === player {
                self.bundledAudioPlayer = nil
                self.isSpeaking = false
            }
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
