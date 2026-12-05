import Foundation

struct PersistedLearningData: Codable {
    var customWords: [VocabWord]
    var progressByWordID: [String: WordProgress]
    var favoriteWordIDs: [String]
    var todayStudiedWordIDs: [String]
    var dailyActivityDateKey: String
    var todayCompletedCount: Int
    var streakDays: Int
    var lastActiveDateKey: String

    init(
        customWords: [VocabWord] = [],
        progressByWordID: [String: WordProgress] = [:],
        favoriteWordIDs: [String] = [],
        todayStudiedWordIDs: [String] = [],
        dailyActivityDateKey: String = "",
        todayCompletedCount: Int = 0,
        streakDays: Int = 0,
        lastActiveDateKey: String = ""
    ) {
        self.customWords = customWords
        self.progressByWordID = progressByWordID
        self.favoriteWordIDs = favoriteWordIDs
        self.todayStudiedWordIDs = todayStudiedWordIDs
        self.dailyActivityDateKey = dailyActivityDateKey
        self.todayCompletedCount = todayCompletedCount
        self.streakDays = streakDays
        self.lastActiveDateKey = lastActiveDateKey
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        customWords = try c.decodeIfPresent([VocabWord].self, forKey: .customWords) ?? []
        progressByWordID = try c.decodeIfPresent([String: WordProgress].self, forKey: .progressByWordID) ?? [:]
        favoriteWordIDs = try c.decodeIfPresent([String].self, forKey: .favoriteWordIDs) ?? []
        todayStudiedWordIDs = try c.decodeIfPresent([String].self, forKey: .todayStudiedWordIDs) ?? []
        dailyActivityDateKey = try c.decodeIfPresent(String.self, forKey: .dailyActivityDateKey) ?? ""
        todayCompletedCount = try c.decodeIfPresent(Int.self, forKey: .todayCompletedCount) ?? 0
        streakDays = try c.decodeIfPresent(Int.self, forKey: .streakDays) ?? 0
        lastActiveDateKey = try c.decodeIfPresent(String.self, forKey: .lastActiveDateKey) ?? ""
    }
}

struct FullBackupPayload: Codable {
    var version: Int
    var exportedAt: Date
    var settings: StudySettings
    var learningData: PersistedLearningData
}

struct TodayWidgetWordItem: Codable, Equatable {
    let id: String
    let korean: String
    let romanization: String
    let meaning: String
    let level: String
    let category: String
}

struct TodayWordsWidgetPayload: Codable, Equatable {
    let version: Int
    let dateKey: String
    let updatedAt: String
    let count: Int
    let words: [TodayWidgetWordItem]
}

final class StorageService {
    static let todayWidgetFileName = "today_words.json"

    private let defaults: UserDefaults
    private let settingsKey = "hangulloop.study_settings.v1"
    private let dataFileName = "hangulloop_learning_data.json"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadSettings() -> StudySettings {
        guard let data = defaults.data(forKey: settingsKey),
              let decoded = try? JSONDecoder().decode(StudySettings.self, from: data) else {
            return StudySettings()
        }
        return decoded
    }

    func saveSettings(_ settings: StudySettings) {
        if let encoded = try? JSONEncoder().encode(settings) {
            defaults.set(encoded, forKey: settingsKey)
        }
    }

    private var dataFileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent(dataFileName)
    }

    var todayWidgetFileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent(Self.todayWidgetFileName)
    }

    var todayWidgetFileExists: Bool {
        FileManager.default.fileExists(atPath: todayWidgetFileURL.path)
    }

    @discardableResult
    func saveTodayWordsWidgetPayload(_ payload: TodayWordsWidgetPayload) -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        guard let encoded = try? encoder.encode(payload) else { return false }
        do {
            // Overwrite in-place when the file already exists so single-file Scriptable bookmarks keep the same inode.
            let writeOptions: Data.WritingOptions = todayWidgetFileExists ? [] : [.atomic]
            try encoded.write(to: todayWidgetFileURL, options: writeOptions)
            return true
        } catch {
            return false
        }
    }

    func loadLearningData() -> PersistedLearningData {
        guard let data = try? Data(contentsOf: dataFileURL) else {
            return PersistedLearningData(customWords: [], progressByWordID: [:])
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode(PersistedLearningData.self, from: data) {
            return decoded
        }
        // Preserve corrupted file as a safety backup instead of letting the next save silently wipe it.
        if !data.isEmpty {
            let backupURL = dataFileURL.deletingLastPathComponent()
                .appendingPathComponent("hangulloop_learning_data.corrupt.bak")
            try? data.write(to: backupURL, options: .atomic)
        }
        return PersistedLearningData(customWords: [], progressByWordID: [:])
    }

    func saveLearningData(_ payload: PersistedLearningData) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        encoder.dateEncodingStrategy = .iso8601
        if let encoded = try? encoder.encode(payload) {
            try? encoded.write(to: dataFileURL, options: .atomic)
        }
    }

    func exportFullBackupJSON(settings: StudySettings, learningData: PersistedLearningData) -> String? {
        let backup = FullBackupPayload(
            version: 1,
            exportedAt: Date(),
            settings: settings,
            learningData: learningData
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(backup) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func importFullBackupJSON(_ jsonText: String) -> FullBackupPayload? {
        guard let data = jsonText.trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(FullBackupPayload.self, from: data)
    }
}
