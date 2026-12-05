import Foundation

struct ExampleTokenPair: Codable, Hashable, Identifiable {
    var ko: String
    var zh: String
    var role: String
    var colorIndex: Int

    var id: String { "\(colorIndex)|\(ko)|\(zh)" }
}

struct VocabWord: Identifiable, Codable, Hashable {
    var id: UUID
    var korean: String
    var romanization: String
    var pronunciationNote: String
    var meaning: String
    var definition: String
    var exampleKorean: String
    var exampleMeaning: String
    var memoryTip: String
    var grammarPattern: String
    var tokenAlignments: [ExampleTokenPair]
    var level: String
    var category: String
    var isCustom: Bool

    init(
        id: UUID = UUID(),
        korean: String,
        romanization: String,
        pronunciationNote: String = "",
        meaning: String,
        definition: String = "",
        exampleKorean: String = "",
        exampleMeaning: String = "",
        memoryTip: String = "",
        grammarPattern: String = "",
        tokenAlignments: [ExampleTokenPair] = [],
        level: String = "入門精選",
        category: String = "自訂單字",
        isCustom: Bool = false
    ) {
        self.id = id
        self.korean = korean
        self.romanization = romanization
        self.pronunciationNote = pronunciationNote
        self.meaning = meaning
        self.definition = definition
        self.exampleKorean = exampleKorean
        self.exampleMeaning = exampleMeaning
        self.memoryTip = memoryTip
        self.grammarPattern = grammarPattern
        self.tokenAlignments = tokenAlignments
        self.level = level
        self.category = category
        self.isCustom = isCustom
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        korean = try c.decode(String.self, forKey: .korean)
        romanization = try c.decodeIfPresent(String.self, forKey: .romanization) ?? ""
        pronunciationNote = try c.decodeIfPresent(String.self, forKey: .pronunciationNote) ?? ""
        meaning = try c.decode(String.self, forKey: .meaning)
        definition = try c.decodeIfPresent(String.self, forKey: .definition) ?? ""
        exampleKorean = try c.decodeIfPresent(String.self, forKey: .exampleKorean) ?? ""
        exampleMeaning = try c.decodeIfPresent(String.self, forKey: .exampleMeaning) ?? ""
        memoryTip = try c.decodeIfPresent(String.self, forKey: .memoryTip) ?? ""
        grammarPattern = try c.decodeIfPresent(String.self, forKey: .grammarPattern) ?? ""
        tokenAlignments = try c.decodeIfPresent([ExampleTokenPair].self, forKey: .tokenAlignments) ?? []
        level = try c.decodeIfPresent(String.self, forKey: .level) ?? "自訂單字"
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "自訂單字"
        isCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
    }
}

struct WordProgress: Codable, Hashable {
    var wordID: UUID
    var repetitions: Int
    var intervalDays: Int
    var easeFactor: Double
    var nextReviewDate: Date
    var correctCount: Int
    var wrongCount: Int
    var hintUsedCount: Int
    var bestSpeakingAccuracy: Int?
    var hasLearnedInStudy: Bool
    var lastPracticedAt: Date?

    init(
        wordID: UUID,
        repetitions: Int = 0,
        intervalDays: Int = 0,
        easeFactor: Double = 2.5,
        nextReviewDate: Date = Date(),
        correctCount: Int = 0,
        wrongCount: Int = 0,
        hintUsedCount: Int = 0,
        bestSpeakingAccuracy: Int? = nil,
        hasLearnedInStudy: Bool = false,
        lastPracticedAt: Date? = nil
    ) {
        self.wordID = wordID
        self.repetitions = repetitions
        self.intervalDays = intervalDays
        self.easeFactor = easeFactor
        self.nextReviewDate = nextReviewDate
        self.correctCount = correctCount
        self.wrongCount = wrongCount
        self.hintUsedCount = hintUsedCount
        self.bestSpeakingAccuracy = bestSpeakingAccuracy
        self.hasLearnedInStudy = hasLearnedInStudy
        self.lastPracticedAt = lastPracticedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        wordID = try c.decode(UUID.self, forKey: .wordID)
        repetitions = try c.decodeIfPresent(Int.self, forKey: .repetitions) ?? 0
        intervalDays = try c.decodeIfPresent(Int.self, forKey: .intervalDays) ?? 0
        easeFactor = try c.decodeIfPresent(Double.self, forKey: .easeFactor) ?? 2.5
        nextReviewDate = try c.decodeIfPresent(Date.self, forKey: .nextReviewDate) ?? Date()
        correctCount = try c.decodeIfPresent(Int.self, forKey: .correctCount) ?? 0
        wrongCount = try c.decodeIfPresent(Int.self, forKey: .wrongCount) ?? 0
        hintUsedCount = try c.decodeIfPresent(Int.self, forKey: .hintUsedCount) ?? 0
        bestSpeakingAccuracy = try c.decodeIfPresent(Int.self, forKey: .bestSpeakingAccuracy)
        hasLearnedInStudy = try c.decodeIfPresent(Bool.self, forKey: .hasLearnedInStudy) ?? false
        lastPracticedAt = try c.decodeIfPresent(Date.self, forKey: .lastPracticedAt)
    }

    var isDue: Bool {
        nextReviewDate <= Date()
    }

    var masteryLabel: String {
        if !hasLearnedInStudy && repetitions == 0 && wrongCount == 0 {
            return "未學習"
        } else if intervalDays >= 14 {
            return "已熟記"
        } else if repetitions >= 2 {
            return "熟悉中"
        } else {
            return "學習中"
        }
    }
}

enum ReviewRating: String, CaseIterable {
    case again = "忘記了"
    case hard = "有點模糊"
    case good = "記得"
    case easy = "秒記"

    var hint: String {
        switch self {
        case .again: return "本輪重練"
        case .hard: return "1天後"
        case .good: return "依記憶曲線"
        case .easy: return "拉長間隔"
        }
    }
}

enum ReinforcePromptMode: String, CaseIterable, Identifiable, Codable {
    case chineseToSpeech = "口說韓文"
    case koreanToChineseInput = "寫中文"
    case chineseToKoreanInput = "寫韓文"
    case multipleChoice = "四選一"
    case clozeSentence = "例句填空"

    var id: String { rawValue }

    var badgeLabel: String {
        switch self {
        case .chineseToSpeech: return "看中文唸韓文"
        case .koreanToChineseInput: return "看韓文寫中文"
        case .chineseToKoreanInput: return "看中文寫韓文"
        case .multipleChoice: return "單手四選一"
        case .clozeSentence: return "例句克漏字"
        }
    }

    init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? ""
        switch raw {
        case Self.koreanToChineseInput.rawValue, "看韓文考中文":
            self = .koreanToChineseInput
        case Self.chineseToKoreanInput.rawValue, "看中文寫韓文", "輸入韓文":
            self = .chineseToKoreanInput
        case Self.multipleChoice.rawValue, "單手四選一":
            self = .multipleChoice
        case Self.clozeSentence.rawValue, "例句克漏字":
            self = .clozeSentence
        default:
            self = .chineseToSpeech
        }
    }
}

enum WordBankStatusFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case todayLearned = "今日已學"
    case learned = "已學習"
    case unlearned = "未學習"
    case weak = "常錯詞"
    case favorites = "已收藏"
    case due = "已到期"

    var id: String { rawValue }
}

enum ReinforcePoolMode: String, CaseIterable, Identifiable, Codable {
    case todayLearned = "本日學習單字"
    case allLearnedLoop = "已學習單字（無限輪迴）"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .todayLearned: return "本日學習單字"
        case .allLearnedLoop: return "已學習單字"
        }
    }

    init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? ""
        switch raw {
        case Self.allLearnedLoop.rawValue, "無限輪抽狂背", "錯題／未熟優先":
            self = .allLearnedLoop
        default:
            self = .todayLearned
        }
    }
}

enum AudioBookNarrationMode: String, CaseIterable, Identifiable, Codable {
    case standardMemory = "標準記憶（韓→中→韓）"
    case thinkAndRecall = "思考回想（韓→留白→中）"
    case fullWithExample = "完整例句（字＋例句雙語）"

    var id: String { rawValue }
}

enum AudioBookStudyFilter: String, CaseIterable, Identifiable, Codable {
    case all = "全部單字"
    case favorites = "我的收藏"
    case wrongOrWeak = "錯題／易忘字"
    case dueToday = "今日到期複習"
    case unlearned = "未學過新字"
    case learning = "學習中（未熟記）"

    var id: String { rawValue }
}

enum AudioBookSortOrder: String, CaseIterable, Identifiable, Codable {
    case original = "詞庫順序"
    case shuffled = "隨機洗牌"
    case wrongCountDesc = "錯題次數優先"

    var id: String { rawValue }
}

struct StudySettings: Codable, Equatable {
    var appTheme: AppThemeKind = .hanjiCream
    var dailyGoalTarget: Int = 15
    var autoPlayOnStudyCardAdvance: Bool = true
    var didMigrateAutoPlayDefaultV2: Bool = true
    var studyBatchSize: Int = 5
    var ttsRate: Float = 0.48
    var preferredVoiceIdentifier: String = ""
    var chineseTTSRate: Float = 0.50
    var preferredChineseVoiceIdentifier: String = ""
    var preferSupertonicTTS: Bool = true
    var useSystemTTSForShortWords: Bool = true
    var preferWhisperASR: Bool = true
    var supertonicVoiceStyle: String = "M1"
    var supertonicSpeed: Float = 1.00
    var showExample: Bool = true
    var allowOnlineSpeechFallback: Bool = false
    var reinforcePromptMode: ReinforcePromptMode = .chineseToSpeech
    var reinforcePoolMode: ReinforcePoolMode = .todayLearned
    var blindListeningMode: Bool = false
    var selectedLevel: String = "入門精選"
    var selectedCategory: String = "全部"
    var quietSelfCheckMode: Bool = false

    // 單字隨身聽持久化設定
    var audioBookNarrationMode: AudioBookNarrationMode = .standardMemory
    var audioBookKoreanRepeat: Int = 1
    var audioBookThinkPauseSeconds: Double = 2.0
    var audioBookWordGapSeconds: Double = 1.0
    var audioBookSelectedLevels: [String] = ["初級"]
    var audioBookSelectedCategory: String = "全部"
    var audioBookStudyFilter: AudioBookStudyFilter = .all
    var audioBookOnlyWithExample: Bool = false
    var audioBookSortOrder: AudioBookSortOrder = .original
    var audioBookEpisodeSize: Int = 30
    var audioBookEpisodeIndex: Int = 0
    var audioBookLoopEpisode: Bool = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        appTheme = try c.decodeIfPresent(AppThemeKind.self, forKey: .appTheme) ?? .hanjiCream
        dailyGoalTarget = try c.decodeIfPresent(Int.self, forKey: .dailyGoalTarget) ?? 15
        let decodedAutoPlay = try c.decodeIfPresent(Bool.self, forKey: .autoPlayOnStudyCardAdvance) ?? true
        let migratedAutoPlay = try c.decodeIfPresent(Bool.self, forKey: .didMigrateAutoPlayDefaultV2) ?? false
        autoPlayOnStudyCardAdvance = migratedAutoPlay ? decodedAutoPlay : true
        didMigrateAutoPlayDefaultV2 = true
        studyBatchSize = try c.decodeIfPresent(Int.self, forKey: .studyBatchSize) ?? 5
        ttsRate = try c.decodeIfPresent(Float.self, forKey: .ttsRate) ?? 0.48
        preferredVoiceIdentifier = try c.decodeIfPresent(String.self, forKey: .preferredVoiceIdentifier) ?? ""
        chineseTTSRate = try c.decodeIfPresent(Float.self, forKey: .chineseTTSRate) ?? 0.50
        preferredChineseVoiceIdentifier = try c.decodeIfPresent(String.self, forKey: .preferredChineseVoiceIdentifier) ?? ""
        preferSupertonicTTS = try c.decodeIfPresent(Bool.self, forKey: .preferSupertonicTTS) ?? true
        useSystemTTSForShortWords = try c.decodeIfPresent(Bool.self, forKey: .useSystemTTSForShortWords) ?? true
        preferWhisperASR = try c.decodeIfPresent(Bool.self, forKey: .preferWhisperASR) ?? true
        supertonicVoiceStyle = try c.decodeIfPresent(String.self, forKey: .supertonicVoiceStyle) ?? "M1"
        supertonicSpeed = try c.decodeIfPresent(Float.self, forKey: .supertonicSpeed) ?? 1.00
        showExample = try c.decodeIfPresent(Bool.self, forKey: .showExample) ?? true
        allowOnlineSpeechFallback = try c.decodeIfPresent(Bool.self, forKey: .allowOnlineSpeechFallback) ?? false
        reinforcePromptMode = try c.decodeIfPresent(ReinforcePromptMode.self, forKey: .reinforcePromptMode) ?? .chineseToSpeech
        reinforcePoolMode = try c.decodeIfPresent(ReinforcePoolMode.self, forKey: .reinforcePoolMode) ?? .todayLearned
        blindListeningMode = try c.decodeIfPresent(Bool.self, forKey: .blindListeningMode) ?? false
        selectedLevel = try c.decodeIfPresent(String.self, forKey: .selectedLevel) ?? "入門精選"
        selectedCategory = try c.decodeIfPresent(String.self, forKey: .selectedCategory) ?? "全部"
        quietSelfCheckMode = try c.decodeIfPresent(Bool.self, forKey: .quietSelfCheckMode) ?? false

        audioBookNarrationMode = try c.decodeIfPresent(AudioBookNarrationMode.self, forKey: .audioBookNarrationMode) ?? .standardMemory
        audioBookKoreanRepeat = try c.decodeIfPresent(Int.self, forKey: .audioBookKoreanRepeat) ?? 1
        audioBookThinkPauseSeconds = try c.decodeIfPresent(Double.self, forKey: .audioBookThinkPauseSeconds) ?? 2.0
        audioBookWordGapSeconds = try c.decodeIfPresent(Double.self, forKey: .audioBookWordGapSeconds) ?? 1.0
        audioBookSelectedLevels = try c.decodeIfPresent([String].self, forKey: .audioBookSelectedLevels) ?? ["初級"]
        audioBookSelectedCategory = try c.decodeIfPresent(String.self, forKey: .audioBookSelectedCategory) ?? "全部"
        audioBookStudyFilter = try c.decodeIfPresent(AudioBookStudyFilter.self, forKey: .audioBookStudyFilter) ?? .all
        audioBookOnlyWithExample = try c.decodeIfPresent(Bool.self, forKey: .audioBookOnlyWithExample) ?? false
        audioBookSortOrder = try c.decodeIfPresent(AudioBookSortOrder.self, forKey: .audioBookSortOrder) ?? .original
        audioBookEpisodeSize = try c.decodeIfPresent(Int.self, forKey: .audioBookEpisodeSize) ?? 30
        audioBookEpisodeIndex = try c.decodeIfPresent(Int.self, forKey: .audioBookEpisodeIndex) ?? 0
        audioBookLoopEpisode = try c.decodeIfPresent(Bool.self, forKey: .audioBookLoopEpisode) ?? true
    }
}

enum SyllableMatchStatus {
    case exact
    case partial
    case missing
}

struct SyllableDiff: Identifiable {
    let id = UUID()
    let index: Int
    let targetChar: String
    let heardChar: String?
    let status: SyllableMatchStatus
    let note: String
}

struct SpeechComparisonResult: Identifiable {
    let id = UUID()
    let targetText: String
    let recognizedText: String
    let accuracyPercent: Int
    let confidencePercent: Int?
    let syllableDiffs: [SyllableDiff]
    let usedOnDeviceEngine: Bool
    let engineLabel: String
    let feedback: String
}
