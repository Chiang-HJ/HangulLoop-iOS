import AVFoundation
import Foundation
import MediaPlayer

enum AudioSleepTimerOption: String, CaseIterable, Identifiable {
    case off = "不限時"
    case minutes15 = "15 分鐘"
    case minutes30 = "30 分鐘"
    case minutes60 = "60 分鐘"
    case endOfEpisode = "播完本集停"

    var id: String { rawValue }

    var durationSeconds: TimeInterval? {
        switch self {
        case .off, .endOfEpisode: return nil
        case .minutes15: return 15 * 60
        case .minutes30: return 30 * 60
        case .minutes60: return 60 * 60
        }
    }
}

private enum AudioPlaybackStep {
    case korean(text: String, badge: String, icon: String)
    case chinese(text: String, badge: String, icon: String)
    case silence(seconds: Double, badge: String, icon: String)
}

@MainActor
final class WordAudioBookPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    static let shared = WordAudioBookPlayer()

    // MARK: - Published Playback State

    @Published private(set) var episodes: [[VocabWord]] = []
    @Published private(set) var currentEpisodeIndex: Int = 0
    @Published private(set) var queue: [VocabWord] = []
    @Published private(set) var currentIndex: Int = 0

    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var isPaused: Bool = false
    @Published private(set) var currentStepBadge: String = "待命"
    @Published private(set) var currentStepIcon: String = "gicon_headphones"
    @Published private(set) var scopeTitle: String = "尚未選擇清單"
    @Published private(set) var episodeTitle: String = ""

    @Published var sleepTimerOption: AudioSleepTimerOption = .off {
        didSet { configureSleepTimer() }
    }
    @Published private(set) var sleepRemainingText: String?

    // MARK: - Synced Settings

    private var narrationMode: AudioBookNarrationMode = .standardMemory
    private var koreanRepeatCount: Int = 1
    private var thinkPauseSeconds: Double = 2.0
    private var wordGapSeconds: Double = 1.0
    private var koreanFallbackRate: Float = 0.48
    private var chineseRate: Float = 0.50
    private var preferredKoreanVoiceID: String = ""
    private var preferredChineseVoiceID: String = ""
    private var loopSingleEpisode: Bool = true

    // MARK: - Audio Engines & Concurrency Control

    private var synthesizer = AVSpeechSynthesizer()
    private var avPlayer: AVAudioPlayer?
    private var silentWavCache: [Int: Data] = [:]

    private var currentSteps: [AudioPlaybackStep] = []
    private var currentStepIndex: Int = 0
    private var stepGeneration = UUID()
    private var synthTask: Task<Void, Never>?
    private var prebufferTask: Task<Void, Never>?

    private var sleepEndDate: Date?
    private var sleepTickTimer: Timer?
    private var wasPlayingBeforeInterruption = false

    private override init() {
        super.init()
        synthesizer.delegate = self
        loadInitialDefaults()
        setupRemoteCommands()
        setupAudioSessionNotifications()
    }

    private func loadInitialDefaults() {
        guard let data = UserDefaults.standard.data(forKey: "hangulloop.study_settings.v1"),
              let saved = try? JSONDecoder().decode(StudySettings.self, from: data) else {
            return
        }
        applySettings(saved)
    }

    var currentWord: VocabWord? {
        guard !queue.isEmpty, currentIndex >= 0, currentIndex < queue.count else { return nil }
        return queue[currentIndex]
    }

    var totalEpisodesCount: Int {
        episodes.count
    }

    // MARK: - Settings Synchronization

    func applySettings(_ settings: StudySettings) {
        narrationMode = settings.audioBookNarrationMode
        koreanRepeatCount = min(max(settings.audioBookKoreanRepeat, 1), 3)
        thinkPauseSeconds = min(max(settings.audioBookThinkPauseSeconds, 0.8), 5.0)
        wordGapSeconds = min(max(settings.audioBookWordGapSeconds, 0.4), 4.0)
        koreanFallbackRate = settings.ttsRate
        chineseRate = min(max(settings.chineseTTSRate, 0.35), 0.62)
        preferredKoreanVoiceID = settings.preferredVoiceIdentifier
        preferredChineseVoiceID = settings.preferredChineseVoiceIdentifier
        loopSingleEpisode = settings.audioBookLoopEpisode
    }

    // MARK: - Playlist Control

    func startPlaylist(
        episodes newEpisodes: [[VocabWord]],
        startEpisodeIndex: Int,
        startWordIndex: Int = 0,
        scopeTitle: String
    ) {
        guard !newEpisodes.isEmpty else { return }
        let safeEp = min(max(startEpisodeIndex, 0), newEpisodes.count - 1)
        guard !newEpisodes[safeEp].isEmpty else { return }

        stopStepExecutionOnly()
        stopForegroundSpeechIfActive()

        self.episodes = newEpisodes
        self.currentEpisodeIndex = safeEp
        self.queue = newEpisodes[safeEp]
        self.currentIndex = min(max(startWordIndex, 0), newEpisodes[safeEp].count - 1)
        self.scopeTitle = scopeTitle
        self.episodeTitle = formatEpisodeTitle(epIndex: safeEp, total: newEpisodes.count, count: newEpisodes[safeEp].count)
        self.isPaused = false

        activateBackgroundAudioSession()
        isPlaying = true
        playCurrentWordFromStart()
    }

    func selectEpisode(_ episodeIndex: Int, autoPlay: Bool = true) {
        guard episodeIndex >= 0, episodeIndex < episodes.count, !episodes[episodeIndex].isEmpty else { return }
        stopStepExecutionOnly()
        currentEpisodeIndex = episodeIndex
        queue = episodes[episodeIndex]
        currentIndex = 0
        episodeTitle = formatEpisodeTitle(epIndex: episodeIndex, total: episodes.count, count: queue.count)
        if autoPlay {
            stopForegroundSpeechIfActive()
            activateBackgroundAudioSession()
            isPlaying = true
            isPaused = false
            playCurrentWordFromStart()
        } else {
            isPlaying = false
            isPaused = !queue.isEmpty
            currentStepBadge = "已切換章節"
            updateNowPlayingInfo()
        }
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func pause() {
        guard isPlaying else { return }
        isPlaying = false
        isPaused = !queue.isEmpty
        stopStepExecutionOnly()
        currentStepBadge = "已暫停"
        updateNowPlayingInfo()
    }

    func pausePlaybackIfActive() {
        if isPlaying {
            pause()
        }
    }

    func resume() {
        guard !queue.isEmpty else { return }
        if isPlaying { return }
        stopForegroundSpeechIfActive()
        activateBackgroundAudioSession()
        isPlaying = true
        isPaused = false
        playCurrentWordFromStart()
    }

    private func stopForegroundSpeechIfActive() {
        SupertonicPlaybackController.shared.stop()
        NotificationCenter.default.post(name: .hangulLoopStopForegroundSpeech, object: nil)
    }

    func stopAndClear() {
        stopStepExecutionOnly()
        sleepTimerOption = .off
        isPlaying = false
        isPaused = false
        episodes = []
        queue = []
        currentEpisodeIndex = 0
        currentIndex = 0
        currentStepBadge = "待命"
        episodeTitle = ""
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func nextWord() {
        guard !queue.isEmpty else { return }
        stopStepExecutionOnly()
        advanceWordCursor(manualSkip: true)
        if isPlaying {
            playCurrentWordFromStart()
        } else {
            updateNowPlayingInfo()
        }
    }

    func previousWord() {
        guard !queue.isEmpty else { return }
        stopStepExecutionOnly()
        if currentIndex > 0 {
            currentIndex -= 1
        } else if !loopSingleEpisode && episodes.count > 1 {
            let prevEp = (currentEpisodeIndex - 1 + episodes.count) % episodes.count
            currentEpisodeIndex = prevEp
            queue = episodes[prevEp]
            episodeTitle = formatEpisodeTitle(epIndex: prevEp, total: episodes.count, count: queue.count)
            currentIndex = max(0, queue.count - 1)
        } else {
            currentIndex = max(0, queue.count - 1)
        }

        if isPlaying {
            playCurrentWordFromStart()
        } else {
            updateNowPlayingInfo()
        }
    }

    func jumpToWord(at index: Int) {
        guard index >= 0, index < queue.count else { return }
        stopStepExecutionOnly()
        currentIndex = index
        activateBackgroundAudioSession()
        isPlaying = true
        isPaused = false
        playCurrentWordFromStart()
    }

    // MARK: - Bilingual Step Sequencer

    private func playCurrentWordFromStart() {
        guard isPlaying, let word = currentWord else { return }
        currentSteps = buildSteps(for: word)
        currentStepIndex = 0
        updateNowPlayingInfo()
        prebufferNextWord()
        executeCurrentStep()
    }

    private func buildSteps(for word: VocabWord) -> [AudioPlaybackStep] {
        var steps: [AudioPlaybackStep] = []
        let zhMeaning = sanitizeChineseForSpeech(word.meaning)

        func appendKoreanWordRepeats() {
            for r in 0..<koreanRepeatCount {
                let badge = koreanRepeatCount > 1 ? "韓文單字 (\(r + 1)/\(koreanRepeatCount))" : "韓文單字"
                steps.append(.korean(text: word.korean, badge: badge, icon: "gicon_volume_up"))
                if r + 1 < koreanRepeatCount {
                    steps.append(.silence(seconds: 0.45, badge: badge, icon: "gicon_pause"))
                }
            }
        }

        switch narrationMode {
        case .standardMemory:
            appendKoreanWordRepeats()
            if !zhMeaning.isEmpty {
                steps.append(.silence(seconds: 0.45, badge: "切換中文", icon: "gicon_pause"))
                steps.append(.chinese(text: zhMeaning, badge: "中文意思", icon: "gicon_volume_up"))
            }
            steps.append(.silence(seconds: 0.45, badge: "再次聽韓文", icon: "gicon_pause"))
            steps.append(.korean(text: word.korean, badge: "韓文複誦", icon: "gicon_volume_up"))

        case .thinkAndRecall:
            appendKoreanWordRepeats()
            steps.append(.silence(seconds: thinkPauseSeconds, badge: "回想中文意思", icon: "gicon_lightbulb"))
            if !zhMeaning.isEmpty {
                steps.append(.chinese(text: zhMeaning, badge: "中文意思", icon: "gicon_volume_up"))
            }

        case .fullWithExample:
            appendKoreanWordRepeats()
            if !zhMeaning.isEmpty {
                steps.append(.silence(seconds: 0.45, badge: "切換中文", icon: "gicon_pause"))
                steps.append(.chinese(text: zhMeaning, badge: "中文意思", icon: "gicon_volume_up"))
            }
            let exKo = word.exampleKorean.trimmingCharacters(in: .whitespacesAndNewlines)
            let exZh = sanitizeChineseForSpeech(word.exampleMeaning)
            if !exKo.isEmpty {
                steps.append(.silence(seconds: 0.55, badge: "切換例句", icon: "gicon_pause"))
                steps.append(.korean(text: exKo, badge: "韓文例句", icon: "gicon_menu_book"))
                if !exZh.isEmpty {
                    steps.append(.silence(seconds: 0.45, badge: "切換例句中文", icon: "gicon_pause"))
                    steps.append(.chinese(text: exZh, badge: "例句中文", icon: "gicon_volume_up"))
                }
            }
        }

        steps.append(.silence(seconds: wordGapSeconds, badge: "下一個單字", icon: "gicon_skip_next"))
        return steps
    }

    private func executeCurrentStep() {
        guard isPlaying else { return }
        if currentStepIndex >= currentSteps.count {
            let hitCycleEnd = advanceWordCursor(manualSkip: false)
            if hitCycleEnd && sleepTimerOption == .endOfEpisode {
                sleepTimerOption = .off
                pause()
                return
            }
            playCurrentWordFromStart()
            return
        }

        let step = currentSteps[currentStepIndex]
        let token = UUID()
        stepGeneration = token

        switch step {
        case .korean(let text, let badge, let icon):
            currentStepBadge = badge
            currentStepIcon = icon
            playKoreanStep(text: text, token: token)

        case .chinese(let text, let badge, let icon):
            currentStepBadge = badge
            currentStepIcon = icon
            playChineseStep(text: text, token: token)

        case .silence(let seconds, let badge, let icon):
            currentStepBadge = badge
            currentStepIcon = icon
            playSilenceStep(seconds: seconds, token: token)
        }
    }

    private func completeStep(for token: UUID) {
        guard token == stepGeneration, isPlaying else { return }
        currentStepIndex += 1
        executeCurrentStep()
    }

    private func playKoreanStep(text: String, token: UUID) {
        let modelManager = SupertonicModelManager.shared
        let supertonicController = SupertonicPlaybackController.shared

        if supertonicController.preferSupertonic &&
           modelManager.isModelReady &&
           !(supertonicController.useSystemTTSForShortWords && SupertonicTextGuard.isShortIsolatedWord(text)) {
            let style = modelManager.isVoiceAvailable(supertonicController.voiceStyle) ? supertonicController.voiceStyle : "M1"
            let speed = supertonicController.speed
            let rootURL = modelManager.modelRootURL
            let cacheURL = modelManager.wavCacheURL

            synthTask = Task { [weak self] in
                guard let self = self else { return }
                do {
                    let wavURL = try await SupertonicInferenceEngine.shared.synthesizeToWAV(
                        text: text,
                        voiceStyle: style,
                        speed: speed,
                        modelRootURL: rootURL,
                        cacheDirectoryURL: cacheURL
                    )
                    guard !Task.isCancelled, token == self.stepGeneration, self.isPlaying else { return }
                    let player = try AVAudioPlayer(contentsOf: wavURL)
                    player.delegate = self
                    player.prepareToPlay()
                    if player.play() {
                        self.avPlayer = player
                    } else {
                        self.speakWithSystemTTS(text: text, isKorean: true, token: token)
                    }
                } catch is CancellationError {
                    return
                } catch {
                    guard token == self.stepGeneration, self.isPlaying else { return }
                    self.speakWithSystemTTS(text: text, isKorean: true, token: token)
                }
            }
        } else {
            speakWithSystemTTS(text: text, isKorean: true, token: token)
        }
    }

    private func playChineseStep(text: String, token: UUID) {
        speakWithSystemTTS(text: text, isKorean: false, token: token)
    }

    private func speakWithSystemTTS(text: String, isKorean: Bool, token: UUID) {
        guard token == stepGeneration, isPlaying else { return }
        resetSystemSynthesizer()
        activateBackgroundAudioSession()

        let utterance = AVSpeechUtterance(string: text)
        if isKorean {
            utterance.voice = OfflineSpeechService.resolveBestVoice(
                preferredID: preferredKoreanVoiceID,
                prefixes: ["ko"],
                fallbackLanguage: "ko-KR"
            )
            utterance.rate = min(max(koreanFallbackRate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        } else {
            utterance.voice = OfflineSpeechService.resolveBestVoice(
                preferredID: preferredChineseVoiceID,
                prefixes: ["zh-TW", "zh-HK", "zh"],
                fallbackLanguage: "zh-TW"
            )
            utterance.rate = min(max(chineseRate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        }
        utterance.preUtteranceDelay = 0.0
        utterance.volume = 1.0
        synthesizer.speak(utterance)
    }

    private func playSilenceStep(seconds: Double, token: UUID) {
        let wavData = silentWavData(seconds: seconds)
        do {
            let player = try AVAudioPlayer(data: wavData)
            player.delegate = self
            player.prepareToPlay()
            if player.play() {
                avPlayer = player
                return
            }
        } catch {
            // Fall through cleanly to short async fallback if AVAudioPlayer init fails
        }

        let ns = UInt64(max(0.1, seconds) * 1_000_000_000)
        synthTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled else { return }
            self?.completeStep(for: token)
        }
    }

    /// Returns true if an episode cycle just wrapped around.
    @discardableResult
    private func advanceWordCursor(manualSkip: Bool) -> Bool {
        guard !queue.isEmpty else { return false }
        if currentIndex + 1 < queue.count {
            currentIndex += 1
            return false
        }

        if manualSkip || !loopSingleEpisode {
            if episodes.count > 1 && !loopSingleEpisode {
                let nextEp = (currentEpisodeIndex + 1) % episodes.count
                currentEpisodeIndex = nextEp
                queue = episodes[nextEp]
                episodeTitle = formatEpisodeTitle(epIndex: nextEp, total: episodes.count, count: queue.count)
                currentIndex = 0
                return true
            }
        }
        currentIndex = 0
        return true
    }

    private func prebufferNextWord() {
        prebufferTask?.cancel()
        let modelManager = SupertonicModelManager.shared
        let supertonicController = SupertonicPlaybackController.shared
        guard supertonicController.preferSupertonic, modelManager.isModelReady else { return }
        guard !queue.isEmpty else { return }

        let nextIdx = (currentIndex + 1 < queue.count) ? currentIndex + 1 : 0
        let nextWord = queue[nextIdx]
        let style = modelManager.isVoiceAvailable(supertonicController.voiceStyle) ? supertonicController.voiceStyle : "M1"
        let speed = supertonicController.speed
        let rootURL = modelManager.modelRootURL
        let cacheURL = modelManager.wavCacheURL
        let includeExample = (narrationMode == .fullWithExample)

        let shouldSkipForShort = supertonicController.useSystemTTSForShortWords && SupertonicTextGuard.isShortIsolatedWord(nextWord.korean)

        prebufferTask = Task.detached(priority: .utility) {
            if !shouldSkipForShort {
                _ = try? await SupertonicInferenceEngine.shared.synthesizeToWAV(
                    text: nextWord.korean,
                    voiceStyle: style,
                    speed: speed,
                    modelRootURL: rootURL,
                    cacheDirectoryURL: cacheURL
                )
            }
            if includeExample {
                let ex = nextWord.exampleKorean.trimmingCharacters(in: .whitespacesAndNewlines)
                if !ex.isEmpty {
                    _ = try? await SupertonicInferenceEngine.shared.synthesizeToWAV(
                        text: ex,
                        voiceStyle: style,
                        speed: speed,
                        modelRootURL: rootURL,
                        cacheDirectoryURL: cacheURL
                    )
                }
            }
        }
    }

    private func resetSystemSynthesizer() {
        synthesizer.delegate = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let fresh = AVSpeechSynthesizer()
        fresh.delegate = self
        synthesizer = fresh
    }

    private func stopStepExecutionOnly() {
        stepGeneration = UUID()
        synthTask?.cancel()
        synthTask = nil
        prebufferTask?.cancel()
        prebufferTask = nil
        avPlayer?.stop()
        avPlayer = nil
        resetSystemSynthesizer()
    }

    // MARK: - AVAudioPlayerDelegate & AVSpeechSynthesizerDelegate

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self = self, self.avPlayer === player else { return }
            self.avPlayer = nil
            self.completeStep(for: self.stepGeneration)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor [weak self] in
            guard let self = self, self.avPlayer === player else { return }
            self.avPlayer = nil
            self.completeStep(for: self.stepGeneration)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self = self, self.synthesizer === synthesizer else { return }
            self.completeStep(for: self.stepGeneration)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self = self, self.synthesizer === synthesizer, self.isPlaying else { return }
            self.pause()
        }
    }

    // MARK: - Background Session, Lock Screen & Interruptions

    private func activateBackgroundAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            // Exclusive .playback (empty options) gives lock-screen Now Playing & AirPods remote controls ownership
            try session.setCategory(.playback, mode: .spokenAudio, options: [])
            try session.setActive(true)
        } catch {
            // Best effort activation
        }
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.nextTrackCommand.isEnabled = true
        center.previousTrackCommand.isEnabled = true

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.togglePlayPause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.nextWord() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor [weak self] in self?.previousWord() }
            return .success
        }
    }

    private func setupAudioSessionNotifications() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] note in
            guard let userInfo = note.userInfo,
                  let rawType = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: rawType) else {
                return
            }
            let rawOpts = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                switch type {
                case .began:
                    self.wasPlayingBeforeInterruption = self.isPlaying
                    if self.isPlaying {
                        self.pause()
                    }
                case .ended:
                    let opts = AVAudioSession.InterruptionOptions(rawValue: rawOpts)
                    if opts.contains(.shouldResume) && self.wasPlayingBeforeInterruption {
                        self.wasPlayingBeforeInterruption = false
                        self.resume()
                    }
                @unknown default:
                    break
                }
            }
        }

        NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] note in
            guard let userInfo = note.userInfo,
                  let rawReason = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: rawReason) else {
                return
            }
            if reason == .oldDeviceUnavailable {
                Task { @MainActor [weak self] in
                    self?.pausePlaybackIfActive()
                }
            }
        }
    }

    private func updateNowPlayingInfo() {
        guard let word = currentWord else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "\(word.korean) — \(word.meaning)",
            MPMediaItemPropertyArtist: "韓語隨身聽 · \(scopeTitle)",
            MPMediaItemPropertyAlbumTitle: episodeTitle.isEmpty
                ? "第 \(currentIndex + 1) / \(queue.count) 字"
                : "\(episodeTitle) · 第 \(currentIndex + 1)/\(queue.count) 字",
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPMediaItemPropertyPlaybackDuration: 1.0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0.0
        ]
        if #available(iOS 10.0, *) {
            info[MPNowPlayingInfoPropertyMediaType] = MPNowPlayingInfoMediaType.audio.rawValue
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Sleep Timer

    private func configureSleepTimer() {
        sleepTickTimer?.invalidate()
        sleepTickTimer = nil
        sleepEndDate = nil

        switch sleepTimerOption {
        case .off:
            sleepRemainingText = nil
        case .endOfEpisode:
            sleepRemainingText = "播完本集停"
        case .minutes15, .minutes30, .minutes60:
            guard let secs = sleepTimerOption.durationSeconds else { return }
            let endDate = Date().addingTimeInterval(secs)
            sleepEndDate = endDate
            updateSleepCountdownText()
            sleepTickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.tickSleepTimer()
                }
            }
        }
    }

    private func tickSleepTimer() {
        guard let endDate = sleepEndDate else { return }
        let remaining = endDate.timeIntervalSinceNow
        if remaining <= 0 {
            sleepTimerOption = .off
            pause()
            currentStepBadge = "睡眠定時已停止"
        } else {
            updateSleepCountdownText()
        }
    }

    private func updateSleepCountdownText() {
        guard let endDate = sleepEndDate else {
            sleepRemainingText = nil
            return
        }
        let secs = max(0, Int(endDate.timeIntervalSinceNow.rounded(.up)))
        let mins = secs / 60
        let rem = secs % 60
        sleepRemainingText = String(format: "%02d:%02d", mins, rem)
    }

    // MARK: - Utilities

    private func formatEpisodeTitle(epIndex: Int, total: Int, count: Int) -> String {
        if total <= 1 {
            return "整批播放（\(count) 字）"
        }
        return "第 \(epIndex + 1)/\(total) 集（\(count) 字）"
    }

    private func sanitizeChineseForSpeech(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }
        text = text.replacingOccurrences(of: "；", with: "，")
        text = text.replacingOccurrences(of: ";", with: "，")
        text = text.replacingOccurrences(of: "/", with: " 或 ")
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text
    }

    private func silentWavData(seconds: Double) -> Data {
        let clamped = min(max(seconds, 0.2), 6.0)
        let deciKey = Int((clamped * 10.0).rounded())
        if let cached = silentWavCache[deciKey] {
            return cached
        }

        let sampleRate = 8000
        let sampleCount = max(1600, Int((Double(deciKey) / 10.0) * Double(sampleRate)))
        let dataBytes = sampleCount * 2
        let chunkSize = 36 + dataBytes

        var data = Data(capacity: 44 + dataBytes)
        func append32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func append16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        append32(UInt32(chunkSize))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        append32(16)
        append16(1)
        append16(1)
        append32(UInt32(sampleRate))
        append32(UInt32(sampleRate * 2))
        append16(2)
        append16(16)
        data.append(contentsOf: "data".utf8)
        append32(UInt32(dataBytes))
        data.append(Data(count: dataBytes))

        silentWavCache[deciKey] = data
        return data
    }
}
