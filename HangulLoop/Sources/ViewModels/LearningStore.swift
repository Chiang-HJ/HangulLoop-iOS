import Foundation

@MainActor
final class LearningStore: ObservableObject {
    static let levelOrder = ["全部", "入門精選", "初級", "中級", "高級", "自訂單字"]

    enum Tab: Int {
        case study = 0
        case reinforce = 1
        case wordBank = 2
        case alphabet = 3
        case settings = 4
    }

    @Published var selectedTab: Int = Tab.study.rawValue

    @Published var settings: StudySettings {
        didSet {
            storage.saveSettings(settings)
        }
    }

    @Published private(set) var topikWords: [VocabWord] = [] {
        didSet { rebuildAllWordsCache() }
    }
    @Published private(set) var isVocabularyLoaded: Bool = false
    @Published private(set) var customWords: [VocabWord] = [] {
        didSet { rebuildAllWordsCache() }
    }
    private(set) var allWords: [VocabWord] = StarterVocabulary.builtInWords
    private var cachedLevelCounts: [String: Int] = [:]
    @Published private(set) var progressMap: [String: WordProgress] = [:]
    @Published private(set) var favoriteWordIDs: Set<String> = []
    @Published private(set) var todayStudiedWordIDs: Set<String> = []
    @Published private(set) var dailyActivityDateKey: String = ""
    @Published private(set) var todayCompletedCount: Int = 0
    @Published private(set) var streakDays: Int = 0
    @Published private(set) var lastActiveDateKey: String = ""
    @Published private(set) var consecutiveCorrectCount: Int = 0
    @Published private(set) var lastWidgetSyncAt: Date?

    var theme: AppThemePalette {
        AppThemePalette.palette(for: settings.appTheme)
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        ISO8601DateFormatter()
    }()

    // 單字學習（一次一組 N 個，預設 5 個）
    @Published var studyBatch: [VocabWord] = []
    @Published var studyBatchIndex: Int = 0
    @Published var isStudyBatchCompleted: Bool = false
    @Published private(set) var studyCardReplayToken: Int = 0

    // 強化記憶練習佇列
    @Published var reinforceQueue: [VocabWord] = []
    @Published var reinforceIndex: Int = 0
    @Published private(set) var reinforceTurnToken: Int = 0
    @Published var reinforceScopeLabel: String = "全庫記憶曲線"
    @Published var sessionReviewedCount: Int = 0
    @Published var isBatchDrillFinished: Bool = false

    private var isPracticingFocusedBatch = false
    private let storage = StorageService()

    init() {
        self.settings = storage.loadSettings()
        let data = storage.loadLearningData()
        self.customWords = data.customWords
        self.progressMap = data.progressByWordID
        self.favoriteWordIDs = Set(data.favoriteWordIDs)
        self.todayStudiedWordIDs = Set(data.todayStudiedWordIDs)
        self.dailyActivityDateKey = data.dailyActivityDateKey
        self.todayCompletedCount = data.todayCompletedCount
        self.streakDays = data.streakDays
        self.lastActiveDateKey = data.lastActiveDateKey
        rebuildAllWordsCache()
        let rolledOver = refreshDailyRollover()
        if rolledOver {
            persist()
        }
        loadNextStudyBatch(prioritizeUnlearned: true)
        rebuildReinforceQueue()
        if !storage.todayWidgetFileExists {
            syncTodayWordsWidgetFile()
        }
        loadTOPIKDatabaseInBackground()
    }

    private func loadTOPIKDatabaseInBackground() {
        Task.detached(priority: .userInitiated) {
            let loaded = StarterVocabulary.loadBundledTOPIKWords()
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.topikWords = loaded
                self.isVocabularyLoaded = true
                if self.studyBatch.isEmpty || (self.settings.selectedLevel != "入門精選" && self.settings.selectedLevel != "自訂單字") {
                    self.loadNextStudyBatch(prioritizeUnlearned: true)
                }
                if !self.isPracticingFocusedBatch && (self.reinforceQueue.isEmpty || (self.settings.selectedLevel != "入門精選" && self.settings.selectedLevel != "自訂單字")) {
                    self.rebuildReinforceQueue()
                }
                self.syncTodayWordsWidgetFile()
            }
        }
    }

    private func rebuildAllWordsCache() {
        let combined = StarterVocabulary.builtInWords + topikWords + customWords
        allWords = combined
        var counts: [String: Int] = ["全部": combined.count]
        for word in combined {
            counts[word.level, default: 0] += 1
        }
        cachedLevelCounts = counts
    }

    var levels: [String] {
        LearningStore.levelOrder
    }

    func countForLevel(_ level: String) -> Int {
        cachedLevelCounts[level] ?? 0
    }

    var categoriesForSelectedLevel: [String] {
        let base = wordsMatchingLevel(settings.selectedLevel)
        var seen = Set<String>()
        var ordered: [String] = ["全部"]
        for word in base {
            if seen.insert(word.category).inserted {
                ordered.append(word.category)
            }
        }
        return ordered
    }

    var categories: [String] {
        var seen = Set<String>()
        var ordered: [String] = ["全部"]
        for word in allWords {
            if seen.insert(word.category).inserted {
                ordered.append(word.category)
            }
        }
        return ordered
    }

    func wordsMatchingLevel(_ level: String) -> [VocabWord] {
        if level == "全部" {
            return allWords
        }
        return allWords.filter { $0.level == level }
    }

    var filteredWords: [VocabWord] {
        let levelBase = wordsMatchingLevel(settings.selectedLevel)
        if settings.selectedCategory == "全部" {
            return levelBase
        }
        return levelBase.filter { $0.category == settings.selectedCategory }
    }

    var dueCount: Int {
        filteredWords.filter {
            let p = progress(for: $0)
            return p.hasLearnedInStudy && p.isDue
        }.count
    }

    var todayLearnedCountInFilter: Int {
        filteredWords.filter {
            progress(for: $0).hasLearnedInStudy && todayStudiedWordIDs.contains($0.id.uuidString)
        }.count
    }

    var allLearnedCountInFilter: Int {
        filteredWords.filter { progress(for: $0).hasLearnedInStudy }.count
    }

    var uniqueStudyBatchWords: [VocabWord] {
        var seen = Set<UUID>()
        var ordered: [VocabWord] = []
        for word in studyBatch {
            if seen.insert(word.id).inserted {
                ordered.append(word)
            }
        }
        return ordered
    }

    var learnedCount: Int {
        allWords.filter { progress(for: $0).hasLearnedInStudy || progress(for: $0).repetitions > 0 }.count
    }

    var masteredCount: Int {
        allWords.filter { progress(for: $0).intervalDays >= 14 }.count
    }

    func progress(for word: VocabWord) -> WordProgress {
        progressMap[word.id.uuidString] ?? WordProgress(wordID: word.id)
    }

    // MARK: - 1. 單字學習分組管理（預設 5 張）

    var currentStudyWord: VocabWord? {
        guard !studyBatch.isEmpty, !isStudyBatchCompleted else { return nil }
        let safe = min(max(studyBatchIndex, 0), studyBatch.count - 1)
        return studyBatch[safe]
    }

    func loadNextStudyBatch(prioritizeUnlearned: Bool = true, excludingIDs: Set<UUID> = []) {
        let pool = filteredWords
        guard !pool.isEmpty else {
            studyBatch = []
            studyBatchIndex = 0
            isStudyBatchCompleted = false
            return
        }

        let size = max(1, settings.studyBatchSize)
        if prioritizeUnlearned {
            let unlearnedAll = pool.filter { !progress(for: $0).hasLearnedInStudy }
            if !unlearnedAll.isEmpty {
                let unlearnedFresh = excludingIDs.isEmpty
                    ? unlearnedAll
                    : unlearnedAll.filter { !excludingIDs.contains($0.id) }
                if !unlearnedFresh.isEmpty {
                    studyBatch = Array(unlearnedFresh.prefix(size))
                } else {
                    studyBatch = Array(unlearnedAll.shuffled().prefix(size))
                }
            } else {
                let freshPool = excludingIDs.isEmpty
                    ? pool
                    : pool.filter { !excludingIDs.contains($0.id) }
                let source = freshPool.isEmpty ? pool : freshPool
                studyBatch = Array(source.shuffled().prefix(size))
            }
        } else {
            let freshPool = excludingIDs.isEmpty
                ? pool
                : pool.filter { !excludingIDs.contains($0.id) }
            let source = freshPool.isEmpty ? pool : freshPool
            studyBatch = Array(source.shuffled().prefix(size))
        }

        studyBatchIndex = 0
        isStudyBatchCompleted = false
        studyCardReplayToken &+= 1
    }

    func replayCurrentStudyBatch() {
        guard !studyBatch.isEmpty else { return }
        studyBatchIndex = 0
        isStudyBatchCompleted = false
        studyCardReplayToken &+= 1
    }

    func markCurrentWordStudiedAndAdvance() {
        guard let word = currentStudyWord else { return }
        let key = word.id.uuidString
        var prog = progress(for: word)
        let wasAlreadyLearned = prog.hasLearnedInStudy
        prog.hasLearnedInStudy = true
        prog.lastPracticedAt = Date()
        progressMap[key] = prog

        refreshDailyRollover()
        todayStudiedWordIDs.insert(key)
        if !wasAlreadyLearned {
            recordDailyNewWordActivity()
        }
        persist()
        if !isPracticingFocusedBatch {
            let currentReinforceID = currentReinforceWord?.id
            rebuildReinforceQueue(preservingCurrentIfStillValid: currentReinforceID)
        }

        if studyBatchIndex + 1 < studyBatch.count {
            studyBatchIndex += 1
        } else {
            isStudyBatchCompleted = true
        }
    }

    func requeueCurrentStudyWordAndAdvance() {
        guard let word = currentStudyWord else { return }
        let key = word.id.uuidString
        var prog = progress(for: word)
        // Intentionally preserve prog.hasLearnedInStudy (never mark an unremembered word as learned!)
        // and do NOT increment todayCompletedCount until the learner truly marks it remembered.
        prog.wrongCount += 1
        prog.lastPracticedAt = Date()
        progressMap[key] = prog

        let hasMoreCardsAhead = (studyBatchIndex + 1 < studyBatch.count)
        if hasMoreCardsAhead {
            if studyBatch.last?.id != word.id {
                studyBatch.append(word)
            }
            persist()
            studyBatchIndex += 1
        } else {
            // Last unremembered card in the batch: stay on it and flip back to front for retry
            // instead of falsely completing the batch with an unlearned word.
            persist()
            studyCardReplayToken &+= 1
        }
    }

    func moveToPreviousStudyCard() {
        if isStudyBatchCompleted {
            isStudyBatchCompleted = false
            studyBatchIndex = max(0, studyBatch.count - 1)
        } else if studyBatchIndex > 0 {
            studyBatchIndex -= 1
        }
    }

    // MARK: - 2. 強化記憶練習佇列與階梯排程

    var currentReinforceWord: VocabWord? {
        guard !reinforceQueue.isEmpty, !isBatchDrillFinished else { return nil }
        let safe = min(max(reinforceIndex, 0), reinforceQueue.count - 1)
        return reinforceQueue[safe]
    }

    func startBatchReinforce(words: [VocabWord]) {
        guard !words.isEmpty else { return }
        isPracticingFocusedBatch = true
        reinforceQueue = buildWeightedShuffledQueue(from: words)
        reinforceIndex = 0
        isBatchDrillFinished = false
        reinforceScopeLabel = "本組 \(words.count) 詞練習"
        reinforceTurnToken &+= 1
        selectedTab = Tab.reinforce.rawValue
    }

    func rebuildReinforceQueue(preservingCurrentIfStillValid preserveWordID: UUID? = nil, avoidingFirstID: UUID? = nil) {
        isPracticingFocusedBatch = false
        isBatchDrillFinished = false
        refreshDailyRollover()

        let learnedPool = filteredWords.filter { progress(for: $0).hasLearnedInStudy }
        let sourcePool: [VocabWord]

        switch settings.reinforcePoolMode {
        case .todayLearned:
            sourcePool = learnedPool.filter { todayStudiedWordIDs.contains($0.id.uuidString) }
            reinforceScopeLabel = ReinforcePoolMode.todayLearned.rawValue
        case .allLearnedLoop:
            sourcePool = learnedPool
            reinforceScopeLabel = ReinforcePoolMode.allLearnedLoop.rawValue
        }

        guard !sourcePool.isEmpty else {
            reinforceQueue = []
            reinforceIndex = 0
            reinforceTurnToken &+= 1
            return
        }

        var nextQueue = buildWeightedShuffledQueue(from: sourcePool, avoidingFirstID: avoidingFirstID)
        var preservedSamePrompt = false
        if let keepID = preserveWordID,
           let idx = nextQueue.firstIndex(where: { $0.id == keepID }) {
            let kept = nextQueue.remove(at: idx)
            nextQueue.insert(kept, at: 0)
            preservedSamePrompt = true
        }
        reinforceQueue = nextQueue
        reinforceIndex = 0
        if !preservedSamePrompt {
            reinforceTurnToken &+= 1
        }
    }

    var dueLearnedCountInFilter: Int {
        filteredWords.filter { word in
            let p = progress(for: word)
            return p.hasLearnedInStudy && p.isDue
        }.count
    }

    var allLearnedWords: [VocabWord] {
        allWords.filter { progress(for: $0).hasLearnedInStudy }
    }

    func quizOptions(for target: VocabWord) -> [VocabWord] {
        QuizDistractorBuilder.buildOptions(
            for: target,
            learnedPool: allLearnedWords,
            fallbackPool: allWords,
            count: 4
        )
    }

    private func weaknessWeight(for word: VocabWord) -> Int {
        let p = progress(for: word)
        var dueBoost = 0
        if p.hasLearnedInStudy && p.isDue {
            let overdueDays = Calendar.current.dateComponents([.day], from: p.nextReviewDate, to: Date()).day ?? 0
            dueBoost = overdueDays >= 3 ? 3 : 2
        }
        let weaknessScore = (p.wrongCount * 2) + p.hintUsedCount + dueBoost - max(0, p.repetitions - 1)
        var extra = 0
        if weaknessScore >= 6 {
            extra = 4
        } else if weaknessScore >= 4 {
            extra = 3
        } else if weaknessScore >= 2 {
            extra = 2
        } else if weaknessScore >= 1 || (p.intervalDays <= 1 && (p.wrongCount + p.hintUsedCount) > 0) {
            extra = 1
        }
        return 1 + extra
    }

    private func buildWeightedShuffledQueue(from words: [VocabWord], avoidingFirstID: UUID? = nil) -> [VocabWord] {
        guard words.count > 1 else { return words }
        var expanded: [VocabWord] = []
        for word in words {
            let copies = weaknessWeight(for: word)
            for _ in 0..<copies {
                expanded.append(word)
            }
        }
        var pool = expanded.shuffled()

        // Avoid back-to-back identical words when at least 2 distinct words exist
        var ordered: [VocabWord] = []
        ordered.reserveCapacity(pool.count)
        while !pool.isEmpty {
            let forbiddenID = ordered.isEmpty ? avoidingFirstID : ordered.last?.id
            if let forbidden = forbiddenID,
               let altIndex = pool.firstIndex(where: { $0.id != forbidden }) {
                ordered.append(pool.remove(at: altIndex))
            } else {
                ordered.append(pool.removeFirst())
            }
        }
        return ordered
    }

    func shouldShowKoreanPrompt(for word: VocabWord) -> Bool {
        settings.reinforcePromptMode == .koreanToChineseInput
    }

    func suggestedRating(accuracy: Int, usedHint: Bool) -> ReviewRating {
        if accuracy >= 85 && !usedHint {
            return accuracy >= 95 ? .easy : .good
        } else if accuracy >= 60 {
            return .hard
        } else {
            return .again
        }
    }

    func previewIntervalText(for word: VocabWord, rating: ReviewRating) -> String {
        let prog = progress(for: word)
        switch rating {
        case .again:
            return "本輪稍後馬上重練"
        case .hard:
            return "安排 1 天後再複習"
        case .good:
            let days: Int
            if prog.repetitions == 0 { days = 1 }
            else if prog.repetitions == 1 { days = 4 }
            else { days = max(1, Int((Double(prog.intervalDays) * prog.easeFactor).rounded())) }
            return "安排 \(days) 天後再複習"
        case .easy:
            let days = prog.repetitions == 0 ? 3 : max(4, Int((Double(max(2, prog.intervalDays)) * prog.easeFactor * 1.35).rounded()))
            return "安排 \(days) 天後再複習"
        }
    }

    func recordSpeakingAccuracy(for word: VocabWord, accuracy: Int) {
        var prog = progress(for: word)
        prog.lastPracticedAt = Date()
        if let best = prog.bestSpeakingAccuracy {
            prog.bestSpeakingAccuracy = max(best, accuracy)
        } else {
            prog.bestSpeakingAccuracy = accuracy
        }
        progressMap[word.id.uuidString] = prog
        persist()
    }

    func submitReinforceReview(for word: VocabWord, rating: ReviewRating, usedHint: Bool = false) {
        var prog = progress(for: word)
        let now = Date()
        prog.lastPracticedAt = now
        prog.hasLearnedInStudy = true
        if usedHint {
            prog.hintUsedCount += 1
        }

        let effectiveRating: ReviewRating = (usedHint && (rating == .easy || rating == .good)) ? .hard : rating

        switch effectiveRating {
        case .again:
            prog.repetitions = 0
            prog.intervalDays = 0
            prog.easeFactor = max(1.3, prog.easeFactor - 0.2)
            prog.wrongCount += 1
            prog.nextReviewDate = now
        case .hard:
            prog.repetitions = max(1, prog.repetitions)
            prog.intervalDays = 1
            prog.easeFactor = max(1.3, prog.easeFactor - 0.1)
            prog.correctCount += 1
            prog.nextReviewDate = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        case .good:
            if prog.repetitions == 0 {
                prog.intervalDays = 1
            } else if prog.repetitions == 1 {
                prog.intervalDays = 4
            } else {
                prog.intervalDays = max(1, Int((Double(prog.intervalDays) * prog.easeFactor).rounded()))
            }
            prog.repetitions += 1
            prog.correctCount += 1
            prog.nextReviewDate = Calendar.current.date(byAdding: .day, value: prog.intervalDays, to: now) ?? now
        case .easy:
            if prog.repetitions == 0 {
                prog.intervalDays = 3
            } else {
                prog.intervalDays = max(4, Int((Double(max(2, prog.intervalDays)) * prog.easeFactor * 1.35).rounded()))
            }
            prog.repetitions += 1
            prog.easeFactor = min(3.0, prog.easeFactor + 0.15)
            prog.correctCount += 1
            prog.nextReviewDate = Calendar.current.date(byAdding: .day, value: prog.intervalDays, to: now) ?? now
        }

        progressMap[word.id.uuidString] = prog
        sessionReviewedCount += 1
        if effectiveRating == .good || effectiveRating == .easy {
            consecutiveCorrectCount += 1
        } else if effectiveRating == .again {
            consecutiveCorrectCount = 0
        }
        // Daily goal (todayCompletedCount) strictly counts newly learned words in Study, not reinforce reviews.
        refreshDailyRollover()
        persist()

        if effectiveRating == .again && reinforceQueue.count > 1 {
            let insertAt = min(reinforceIndex + 3, reinforceQueue.count)
            reinforceQueue.insert(word, at: insertAt)
        }

        if reinforceIndex + 1 < reinforceQueue.count {
            reinforceIndex += 1
            reinforceTurnToken &+= 1
        } else if isPracticingFocusedBatch {
            isBatchDrillFinished = true
            reinforceTurnToken &+= 1
        } else {
            rebuildReinforceQueue(avoidingFirstID: word.id)
        }
    }

    // MARK: - 3. 詞庫管理與備份

    func addCustomWord(
        korean: String,
        meaning: String,
        romanization: String,
        pronunciationNote: String,
        exampleKorean: String,
        exampleMeaning: String,
        level: String,
        category: String
    ) {
        let trimmedKo = korean.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMeaning = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKo.isEmpty, !trimmedMeaning.isEmpty else { return }

        let cat = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let lvl = level.trimmingCharacters(in: .whitespacesAndNewlines)
        let word = VocabWord(
            korean: trimmedKo,
            romanization: romanization.trimmingCharacters(in: .whitespacesAndNewlines),
            pronunciationNote: pronunciationNote.trimmingCharacters(in: .whitespacesAndNewlines),
            meaning: trimmedMeaning,
            definition: "",
            exampleKorean: exampleKorean.trimmingCharacters(in: .whitespacesAndNewlines),
            exampleMeaning: exampleMeaning.trimmingCharacters(in: .whitespacesAndNewlines),
            level: lvl.isEmpty ? "自訂單字" : lvl,
            category: cat.isEmpty ? "自訂單字" : cat,
            isCustom: true
        )
        customWords.insert(word, at: 0)
        persist()
        loadNextStudyBatch(prioritizeUnlearned: true)
        if !isPracticingFocusedBatch {
            rebuildReinforceQueue()
        }
    }

    func updateCustomWord(
        id: UUID,
        korean: String,
        meaning: String,
        romanization: String,
        pronunciationNote: String,
        exampleKorean: String,
        exampleMeaning: String,
        level: String,
        category: String
    ) {
        guard let idx = customWords.firstIndex(where: { $0.id == id }) else { return }
        let trimmedKo = korean.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMeaning = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKo.isEmpty, !trimmedMeaning.isEmpty else { return }

        let old = customWords[idx]
        let cat = category.trimmingCharacters(in: .whitespacesAndNewlines)
        let lvl = level.trimmingCharacters(in: .whitespacesAndNewlines)
        let updated = VocabWord(
            id: old.id,
            korean: trimmedKo,
            romanization: romanization.trimmingCharacters(in: .whitespacesAndNewlines),
            pronunciationNote: pronunciationNote.trimmingCharacters(in: .whitespacesAndNewlines),
            meaning: trimmedMeaning,
            definition: old.definition,
            exampleKorean: exampleKorean.trimmingCharacters(in: .whitespacesAndNewlines),
            exampleMeaning: exampleMeaning.trimmingCharacters(in: .whitespacesAndNewlines),
            memoryTip: old.memoryTip,
            grammarPattern: old.grammarPattern,
            tokenAlignments: old.tokenAlignments,
            level: lvl.isEmpty ? "自訂單字" : lvl,
            category: cat.isEmpty ? "自訂單字" : cat,
            isCustom: true
        )
        customWords[idx] = updated
        persist()
        if !isPracticingFocusedBatch {
            rebuildReinforceQueue(preservingCurrentIfStillValid: currentReinforceWord?.id)
        }
    }

    func resetWordProgress(_ word: VocabWord) {
        let key = word.id.uuidString
        progressMap.removeValue(forKey: key)
        todayStudiedWordIDs.remove(key)
        persist()
        if !isPracticingFocusedBatch {
            rebuildReinforceQueue(preservingCurrentIfStillValid: currentReinforceWord?.id)
        }
    }

    func deleteCustomWord(_ word: VocabWord) {
        customWords.removeAll { $0.id == word.id }
        progressMap.removeValue(forKey: word.id.uuidString)
        favoriteWordIDs.remove(word.id.uuidString)
        todayStudiedWordIDs.remove(word.id.uuidString)
        persist()
        loadNextStudyBatch(prioritizeUnlearned: true)
        if !isPracticingFocusedBatch {
            rebuildReinforceQueue()
        }
    }

    /// Import lines in format: 韓文,中文[,羅馬拼音[,分類]] (comma or tab separated)
    @discardableResult
    func importWords(fromText rawText: String) -> Int {
        let lines = rawText.components(separatedBy: .newlines)
        var addedCount = 0

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }

            let parts: [String]
            if trimmed.contains("\t") {
                parts = trimmed.components(separatedBy: "\t").map { $0.trimmingCharacters(in: .whitespaces) }
            } else {
                parts = trimmed.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            }

            guard parts.count >= 2, !parts[0].isEmpty, !parts[1].isEmpty else { continue }
            let word = VocabWord(
                korean: parts[0],
                romanization: parts.count >= 3 ? parts[2] : "",
                meaning: parts[1],
                level: "自訂單字",
                category: (parts.count >= 4 && !parts[3].isEmpty) ? parts[3] : "匯入單字",
                isCustom: true
            )
            customWords.append(word)
            addedCount += 1
        }

        if addedCount > 0 {
            persist()
            loadNextStudyBatch(prioritizeUnlearned: true)
            if !isPracticingFocusedBatch {
                rebuildReinforceQueue()
            }
        }
        return addedCount
    }

    func exportCustomWordsText() -> String {
        customWords.map { "\($0.korean),\($0.meaning),\($0.romanization),\($0.category)" }.joined(separator: "\n")
    }

    // MARK: - 4. 收藏最愛與隨身聽播放清單建立

    var favoriteCount: Int {
        favoriteWordIDs.count
    }

    func isFavorite(_ word: VocabWord) -> Bool {
        favoriteWordIDs.contains(word.id.uuidString)
    }

    func toggleFavorite(_ word: VocabWord) {
        let key = word.id.uuidString
        if favoriteWordIDs.contains(key) {
            favoriteWordIDs.remove(key)
        } else {
            favoriteWordIDs.insert(key)
        }
        persist()
    }

    func audioBookCategories(forLevels selectedLevels: [String]) -> [String] {
        let levelPool = wordsForSelectedLevels(selectedLevels)
        var seen = Set<String>()
        var ordered = ["全部"]
        for word in levelPool {
            if seen.insert(word.category).inserted {
                ordered.append(word.category)
            }
        }
        return ordered
    }

    func wordsForSelectedLevels(_ selectedLevels: [String]) -> [VocabWord] {
        if selectedLevels.isEmpty || selectedLevels.contains("全部") {
            return allWords
        }
        let allowed = Set(selectedLevels)
        return allWords.filter { allowed.contains($0.level) }
    }

    func buildAudioBookPool(
        selectedLevels: [String],
        selectedCategory: String,
        studyFilter: AudioBookStudyFilter,
        onlyWithExample: Bool,
        sortOrder: AudioBookSortOrder
    ) -> [VocabWord] {
        var pool = wordsForSelectedLevels(selectedLevels)

        if selectedCategory != "全部" {
            pool = pool.filter { $0.category == selectedCategory }
        }

        if onlyWithExample {
            pool = pool.filter { !$0.exampleKorean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }

        switch studyFilter {
        case .all:
            break
        case .favorites:
            pool = pool.filter { isFavorite($0) }
        case .wrongOrWeak:
            let flagged = pool.filter {
                let p = progress(for: $0)
                return p.wrongCount > 0 || (p.hasLearnedInStudy && p.repetitions == 0)
            }
            pool = flagged
        case .dueToday:
            pool = pool.filter {
                let p = progress(for: $0)
                return p.hasLearnedInStudy && p.isDue
            }
        case .unlearned:
            pool = pool.filter { !progress(for: $0).hasLearnedInStudy }
        case .learning:
            pool = pool.filter {
                let p = progress(for: $0)
                return p.hasLearnedInStudy && p.intervalDays < 14
            }
        }

        switch sortOrder {
        case .original:
            break
        case .shuffled:
            pool.shuffle()
        case .wrongCountDesc:
            pool.sort { lhs, rhs in
                let pl = progress(for: lhs)
                let pr = progress(for: rhs)
                if pl.wrongCount != pr.wrongCount {
                    return pl.wrongCount > pr.wrongCount
                }
                return pl.repetitions < pr.repetitions
            }
        }

        return pool
    }

    func sliceIntoEpisodes(_ words: [VocabWord], episodeSize: Int) -> [[VocabWord]] {
        guard !words.isEmpty else { return [] }
        guard episodeSize > 0, words.count > episodeSize else { return [words] }
        var episodes: [[VocabWord]] = []
        episodes.reserveCapacity((words.count + episodeSize - 1) / episodeSize)
        var start = 0
        while start < words.count {
            let end = min(start + episodeSize, words.count)
            episodes.append(Array(words[start..<end]))
            start = end
        }
        return episodes
    }

    @discardableResult
    func refreshDailyRollover() -> Bool {
        let today = Self.dayFormatter.string(from: Date())
        let yesterdayDate = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        let yesterday = Self.dayFormatter.string(from: yesterdayDate)

        if dailyActivityDateKey != today {
            dailyActivityDateKey = today
            todayCompletedCount = 0
            todayStudiedWordIDs.removeAll()
            if !lastActiveDateKey.isEmpty && lastActiveDateKey != today && lastActiveDateKey != yesterday {
                streakDays = 0
            }
            return true
        }
        return false
    }

    private func recordDailyNewWordActivity() {
        refreshDailyRollover()
        let today = Self.dayFormatter.string(from: Date())
        let yesterdayDate = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        let yesterday = Self.dayFormatter.string(from: yesterdayDate)

        todayCompletedCount += 1
        if lastActiveDateKey != today {
            streakDays = (lastActiveDateKey == yesterday) ? (streakDays + 1) : 1
            lastActiveDateKey = today
        }
        if todayCompletedCount == settings.dailyGoalTarget {
            AppHaptics.success()
        }
    }

    func exportFullBackupJSON() -> String? {
        let payload = PersistedLearningData(
            customWords: customWords,
            progressByWordID: progressMap,
            favoriteWordIDs: Array(favoriteWordIDs),
            todayStudiedWordIDs: Array(todayStudiedWordIDs),
            dailyActivityDateKey: dailyActivityDateKey,
            todayCompletedCount: todayCompletedCount,
            streakDays: streakDays,
            lastActiveDateKey: lastActiveDateKey
        )
        return storage.exportFullBackupJSON(settings: settings, learningData: payload)
    }

    func restoreFullBackupJSON(_ jsonText: String) -> Bool {
        guard let backup = storage.importFullBackupJSON(jsonText) else {
            return false
        }
        settings = backup.settings
        customWords = backup.learningData.customWords
        progressMap = backup.learningData.progressByWordID
        favoriteWordIDs = Set(backup.learningData.favoriteWordIDs)
        todayStudiedWordIDs = Set(backup.learningData.todayStudiedWordIDs)
        dailyActivityDateKey = backup.learningData.dailyActivityDateKey
        todayCompletedCount = backup.learningData.todayCompletedCount
        streakDays = backup.learningData.streakDays
        lastActiveDateKey = backup.learningData.lastActiveDateKey
        refreshDailyRollover()
        persist()
        loadNextStudyBatch(prioritizeUnlearned: true)
        rebuildReinforceQueue()
        return true
    }

    func resetAllProgress() {
        progressMap.removeAll()
        todayStudiedWordIDs.removeAll()
        sessionReviewedCount = 0
        consecutiveCorrectCount = 0
        todayCompletedCount = 0
        streakDays = 0
        lastActiveDateKey = ""
        persist()
        loadNextStudyBatch(prioritizeUnlearned: true)
        rebuildReinforceQueue()
    }

    var todayLearnedAllWords: [VocabWord] {
        allWords
            .filter { word in
                let key = word.id.uuidString
                return todayStudiedWordIDs.contains(key) && progress(for: word).hasLearnedInStudy
            }
            .sorted { lhs, rhs in
                let dl = progress(for: lhs).lastPracticedAt ?? .distantPast
                let dr = progress(for: rhs).lastPracticedAt ?? .distantPast
                if dl != dr {
                    return dl < dr
                }
                return lhs.korean < rhs.korean
            }
    }

    @discardableResult
    func syncTodayWordsWidgetFile() -> Bool {
        let today = Self.dayFormatter.string(from: Date())
        let items = todayLearnedAllWords.map { word in
            TodayWidgetWordItem(
                id: word.id.uuidString,
                korean: word.korean,
                romanization: word.romanization,
                meaning: word.meaning,
                level: word.level,
                category: word.category
            )
        }
        let payload = TodayWordsWidgetPayload(
            version: 1,
            dateKey: today,
            updatedAt: Self.isoFormatter.string(from: Date()),
            count: items.count,
            words: items
        )
        let ok = storage.saveTodayWordsWidgetPayload(payload)
        if ok {
            lastWidgetSyncAt = Date()
        }
        return ok
    }

    func handleAppBecameActive() {
        let previousDateKey = dailyActivityDateKey
        refreshDailyRollover()
        if dailyActivityDateKey != previousDateKey {
            persist()
            loadNextStudyBatch(prioritizeUnlearned: true)
            rebuildReinforceQueue()
        } else if isVocabularyLoaded || !storage.todayWidgetFileExists {
            syncTodayWordsWidgetFile()
        }
    }

    private func persist() {
        let payload = PersistedLearningData(
            customWords: customWords,
            progressByWordID: progressMap,
            favoriteWordIDs: Array(favoriteWordIDs),
            todayStudiedWordIDs: Array(todayStudiedWordIDs),
            dailyActivityDateKey: dailyActivityDateKey,
            todayCompletedCount: todayCompletedCount,
            streakDays: streakDays,
            lastActiveDateKey: lastActiveDateKey
        )
        storage.saveLearningData(payload)
        if isVocabularyLoaded || !storage.todayWidgetFileExists {
            syncTodayWordsWidgetFile()
        }
    }
}
