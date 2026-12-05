import SwiftUI
import UIKit

struct WordBankView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var audioBook: WordAudioBookPlayer

    @State private var selectedLevel = "全部"
    @State private var selectedCategory = "全部"
    @State private var statusFilter: WordBankStatusFilter = .all
    @State private var searchText = ""
    @State private var displayLimit = 200
    @State private var cachedMatchingWords: [VocabWord] = []
    @State private var inspectedWord: VocabWord?
    @State private var editingCustomWord: VocabWord?

    @State private var showAudioBookSheet = false
    @State private var showAddWordSheet = false
    @State private var showBatchImportSheet = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private var availableCategories: [String] {
        let levelPool = store.wordsMatchingLevel(selectedLevel)
        var seen = Set<String>()
        var ordered = ["全部"]
        for w in levelPool {
            if seen.insert(w.category).inserted {
                ordered.append(w.category)
            }
        }
        return ordered
    }

    private var displayedWords: [VocabWord] {
        Array(cachedMatchingWords.prefix(displayLimit))
    }

    private func refreshMatchingWords() {
        let levelPool = store.wordsMatchingLevel(selectedLevel)
        let catPool = selectedCategory == "全部"
            ? levelPool
            : levelPool.filter { $0.category == selectedCategory }

        let statusPool: [VocabWord]
        switch statusFilter {
        case .all:
            statusPool = catPool
        case .todayLearned:
            statusPool = catPool.filter {
                store.todayStudiedWordIDs.contains($0.id.uuidString) && store.progress(for: $0).hasLearnedInStudy
            }
        case .learned:
            statusPool = catPool.filter { store.progress(for: $0).hasLearnedInStudy }
        case .unlearned:
            statusPool = catPool.filter { !store.progress(for: $0).hasLearnedInStudy }
        case .weak:
            statusPool = catPool.filter {
                let p = store.progress(for: $0)
                return p.wrongCount > 0 || p.hintUsedCount > 0
            }
        case .favorites:
            statusPool = catPool.filter { store.isFavorite($0) }
        case .due:
            statusPool = catPool.filter {
                let p = store.progress(for: $0)
                return p.hasLearnedInStudy && p.isDue
            }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else {
            cachedMatchingWords = statusPool
            return
        }
        cachedMatchingWords = statusPool.filter {
            $0.korean.lowercased().contains(q) ||
            $0.meaning.lowercased().contains(q) ||
            $0.romanization.lowercased().contains(q) ||
            $0.definition.lowercased().contains(q)
        }
    }

    var body: some View {
        let th = store.theme

        NavigationView {
            ZStack {
                th.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.levels, id: \.self) { lvl in
                                let isSelected = selectedLevel == lvl
                                let lvlColor = lvl == "全部" ? th.primary : th.levelColor(for: lvl)
                                Button {
                                    selectedLevel = lvl
                                    selectedCategory = "全部"
                                    displayLimit = 200
                                } label: {
                                    Text("\(lvl) \(store.countForLevel(lvl))")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(
                                            Capsule()
                                                .fill(isSelected ? lvlColor : th.card)
                                        )
                                        .foregroundColor(isSelected ? .white : th.textPrimary)
                                        .overlay(
                                            Capsule()
                                                .stroke(isSelected ? (th.isEditorial ? th.inkBorder : lvlColor) : th.inkBorder, lineWidth: isSelected ? 1.5 : th.tileLineWidth)
                                        )
                                }
                                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .padding(.bottom, 4)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(WordBankStatusFilter.allCases) { f in
                                let isSelected = statusFilter == f
                                Button {
                                    AppHaptics.selection()
                                    statusFilter = f
                                    displayLimit = 200
                                } label: {
                                    Text(f.rawValue)
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(isSelected ? th.accent : th.cardAlt))
                                        .foregroundColor(isSelected ? .white : th.textSecondary)
                                        .overlay(
                                            Capsule()
                                                .stroke(isSelected ? th.inkBorder : th.subtleRule, lineWidth: isSelected ? 1.2 : 0.8)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 3)
                    }

                    HStack(spacing: 8) {
                        Menu {
                            ForEach(availableCategories, id: \.self) { cat in
                                Button {
                                    selectedCategory = cat
                                    displayLimit = 200
                                } label: {
                                    if selectedCategory == cat {
                                        Label(cat, systemImage: "checkmark")
                                    } else {
                                        Text(cat)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                GoogleIcon(name: "gicon_folder", size: 13, color: th.primary)
                                Text("主題：\(selectedCategory)")
                                    .font(.caption.weight(.medium))
                                    .foregroundColor(th.textPrimary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .editorialCard(theme: th, cornerRadius: 8, elevated: false)
                        }

                        Spacer()

                        if !store.isVocabularyLoaded {
                            ProgressView()
                                .scaleEffect(0.75)
                        }

                        Text("MATCH · \(cachedMatchingWords.count)")
                            .font(th.indexTagFont(size: 11, weight: .bold))
                            .foregroundColor(th.textSecondary)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)

                    WordBankAudioBookBar(
                        filteredWords: cachedMatchingWords,
                        filterSummary: searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? "\(selectedLevel)·\(selectedCategory)"
                            : "搜尋「\(searchText)」"
                    ) {
                        showAudioBookSheet = true
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 6)

                    List {
                        ForEach(displayedWords) { word in
                            wordRow(for: word, theme: th)
                                .listRowBackground(th.card)
                                .listRowSeparatorTint(th.subtleRule)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    inspectedWord = word
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    if word.isCustom {
                                        Button(role: .destructive) {
                                            store.deleteCustomWord(word)
                                        } label: {
                                            Label("刪除", systemImage: "trash")
                                        }
                                        Button {
                                            editingCustomWord = word
                                        } label: {
                                            Label("編輯", systemImage: "pencil")
                                        }
                                        .tint(th.accent)
                                    }
                                }
                        }

                        if cachedMatchingWords.count > displayedWords.count {
                            Button {
                                displayLimit += 200
                            } label: {
                                HStack {
                                    Spacer()
                                    Text("載入更多（還有 \(cachedMatchingWords.count - displayedWords.count) 筆）")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(th.primary)
                                    Spacer()
                                }
                                .padding(.vertical, 8)
                            }
                            .listRowBackground(th.card)
                        }
                    }
                    .listStyle(.plain)
                    .searchable(text: $searchText, prompt: "搜尋韓文、中文、釋義或羅馬拼音")
                }
            }
            .navigationTitle("單字庫 (\(store.allWords.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showAddWordSheet = true
                        } label: {
                            Label("新增單筆單字", systemImage: "plus")
                        }

                        Button {
                            showBatchImportSheet = true
                        } label: {
                            Label("批次複製貼上匯入", systemImage: "doc.on.clipboard")
                        }

                        Button {
                            let exported = store.exportCustomWordsText()
                            if exported.isEmpty {
                                alertTitle = "尚無自訂單字"
                                alertMessage = "您目前還沒有新增或匯入自訂單字。"
                            } else {
                                UIPasteboard.general.string = exported
                                alertTitle = "已複製自訂單字"
                                alertMessage = "已將 \(store.customWords.count) 筆自訂單字複製到剪貼簿。"
                            }
                            showAlert = true
                        } label: {
                            Label("複製匯出自訂單字", systemImage: "square.and.arrow.up")
                        }
                    } label: {
                        GoogleIcon(name: "gicon_add_circle", size: 22, color: th.primary)
                    }
                }
            }
            .sheet(item: $inspectedWord, onDismiss: {
                refreshMatchingWords()
            }) { word in
                WordDetailSheet(word: word)
                    .environmentObject(store)
                    .environmentObject(speech)
                    .environmentObject(audioBook)
            }
            .sheet(item: $editingCustomWord, onDismiss: {
                refreshMatchingWords()
            }) { word in
                EditWordSheet(word: word)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showAudioBookSheet) {
                WordAudioBookSheet(
                    wordBankFilteredWords: cachedMatchingWords,
                    wordBankFilterSummary: searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "\(selectedLevel)·\(selectedCategory)"
                        : "搜尋「\(searchText)」"
                )
                .environmentObject(store)
                .environmentObject(speech)
                .environmentObject(audioBook)
            }
            .onAppear {
                refreshMatchingWords()
            }
            .onChange(of: selectedLevel) { _ in
                refreshMatchingWords()
            }
            .onChange(of: selectedCategory) { _ in
                refreshMatchingWords()
            }
            .onChange(of: statusFilter) { _ in
                refreshMatchingWords()
            }
            .onChange(of: searchText) { _ in
                refreshMatchingWords()
            }
            .onChange(of: store.allWords.count) { _ in
                refreshMatchingWords()
            }
            .onChange(of: store.favoriteWordIDs.count) { _ in
                if statusFilter == .favorites {
                    refreshMatchingWords()
                }
            }
            .onChange(of: store.todayStudiedWordIDs.count) { _ in
                if statusFilter == .todayLearned || statusFilter == .learned || statusFilter == .unlearned {
                    refreshMatchingWords()
                }
            }
            .onChange(of: store.isVocabularyLoaded) { _ in
                refreshMatchingWords()
            }
            .sheet(isPresented: $showAddWordSheet) {
                AddWordSheet()
                    .environmentObject(store)
            }
            .sheet(isPresented: $showBatchImportSheet) {
                BatchImportSheet()
                    .environmentObject(store)
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
        .navigationViewStyle(.stack)
    }

    private func wordRow(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let prog = store.progress(for: word)
        let lvlColor = th.levelColor(for: word.level)

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(word.korean)
                        .font(.headline)
                        .foregroundColor(th.textPrimary)
                    if !word.romanization.isEmpty {
                        Text("[\(word.romanization)]")
                            .font(th.indexTagFont(size: 11, weight: .medium))
                            .foregroundColor(th.textSecondary)
                            .lineLimit(1)
                    }
                    if word.isCustom {
                        Text("自訂")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(lvlColor.opacity(0.16))
                            .foregroundColor(lvlColor)
                            .cornerRadius(4)
                    }
                }

                Text(word.meaning)
                    .font(.subheadline)
                    .foregroundColor(th.textPrimary)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Text(word.level)
                        .fontWeight(.semibold)
                        .foregroundColor(lvlColor)
                    Text("·")
                    Text(word.category)
                    Text("·")
                    Text(prog.masteryLabel)
                    if let acc = prog.bestSpeakingAccuracy {
                        Text("· 發音 \(acc)%")
                            .foregroundColor(th.success)
                    }
                }
                .font(.caption2)
                .foregroundColor(th.textSecondary)
            }

            Spacer()

            Button {
                AppHaptics.selection()
                store.toggleFavorite(word)
            } label: {
                GoogleIcon(
                    name: store.isFavorite(word) ? "gicon_star_filled" : "gicon_star",
                    size: 19,
                    color: store.isFavorite(word) ? th.primary : th.textSecondary
                )
                .padding(6)
            }
            .buttonStyle(.plain)

            Button {
                speech.speak(word.korean, rate: store.settings.ttsRate)
            } label: {
                GoogleIcon(name: "gicon_volume_up", size: 17, color: th.primary)
                    .padding(8)
                    .background(Circle().fill(th.accentSoft))
                    .overlay(
                        Circle()
                            .stroke(th.isEditorial ? th.primary.opacity(0.35) : Color.clear, lineWidth: 1)
                    )
            }
            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
        }
        .padding(.vertical, 4)
    }
}

private struct WordDetailSheet: View {
    let word: VocabWord
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var audioBook: WordAudioBookPlayer
    @Environment(\.dismiss) private var dismiss

    @State private var showEditSheet = false
    @State private var showUnlearnConfirm = false

    private var liveWord: VocabWord {
        store.allWords.first(where: { $0.id == word.id }) ?? word
    }

    var body: some View {
        let current = liveWord
        let th = store.theme
        let lvlColor = th.levelColor(for: current.level)
        let prog = store.progress(for: current)

        NavigationView {
            ZStack {
                th.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                EditorialIssueBadge(
                                    text: current.level,
                                    theme: th,
                                    tint: lvlColor,
                                    softFill: lvlColor.opacity(th.isEditorial ? 0.12 : 0.15)
                                )
                                Text(current.category)
                                    .font(th.indexTagFont(size: 11, weight: .semibold))
                                    .foregroundColor(th.textSecondary)
                                Spacer()
                                Button {
                                    AppHaptics.selection()
                                    store.toggleFavorite(current)
                                } label: {
                                    GoogleIcon(
                                        name: store.isFavorite(current) ? "gicon_star_filled" : "gicon_star",
                                        size: 21,
                                        color: store.isFavorite(current) ? th.primary : th.textSecondary
                                    )
                                }
                                .buttonStyle(.plain)
                                Button {
                                    speech.speak(current.korean, rate: store.settings.ttsRate)
                                } label: {
                                    GoogleIconLabel(title: "朗讀", icon: "gicon_volume_up", size: 14)
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .editorialStampSurface(
                                            theme: th,
                                            background: th.primary,
                                            foreground: .white,
                                            cornerRadius: 8,
                                            showShadow: th.isEditorial
                                        )
                                }
                                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(current.korean)
                                    .font(.system(size: 40, weight: .black))
                                    .foregroundColor(th.textPrimary)
                                if !current.romanization.isEmpty {
                                    Text("[\(current.romanization)]")
                                        .font(th.indexTagFont(size: 17, weight: .semibold))
                                        .foregroundColor(th.primary)
                                }
                                if !current.pronunciationNote.isEmpty {
                                    Text(current.pronunciationNote)
                                        .font(.subheadline)
                                        .foregroundColor(th.warning)
                                }
                            }

                            EditorialRuleDivider(theme: th)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("CHINESE MEANING")
                                    .font(th.indexTagFont(size: 10, weight: .bold))
                                    .foregroundColor(th.textSecondary)
                                Button {
                                    AppHaptics.lightTap()
                                    speech.speakChinese(current.meaning, rate: store.settings.chineseTTSRate)
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(current.meaning)
                                            .font(th.editorialHeadingFont(size: 22, weight: .bold))
                                            .foregroundColor(th.textPrimary)
                                            .multilineTextAlignment(.leading)
                                        GoogleIcon(name: "gicon_volume_up", size: 16, color: th.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                                if !current.definition.isEmpty {
                                    Text(current.definition)
                                        .font(.subheadline)
                                        .foregroundColor(th.textSecondary)
                                }
                            }

                            if prog.hasLearnedInStudy {
                                EditorialRuleDivider(theme: th)
                                HStack {
                                    Text("狀態：\(prog.masteryLabel)（對 \(prog.correctCount) · 錯 \(prog.wrongCount)）")
                                        .font(.caption)
                                        .foregroundColor(th.textSecondary)
                                    Spacer()
                                    Button {
                                        showUnlearnConfirm = true
                                    } label: {
                                        GoogleIconLabel(title: "退回未學習", icon: "gicon_undo", size: 13)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(th.warning)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 5)
                                            .background(RoundedRectangle(cornerRadius: 8).fill(th.warningSoft))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)

                        ConjugationPracticeCard(word: current) { text in
                            speech.speak(text, rate: store.settings.ttsRate)
                        }

                        WordMemoryAndHighlighterCard(word: current) { text in
                            speech.speak(text, rate: store.settings.ttsRate)
                        }

                        SpeechCheckPanel(
                            targetText: current.korean,
                            phoneticTarget: HangulAnalyzer.extractActualPronunciation(from: current.pronunciationNote),
                            showStandardButton: false
                        ) { result in
                            store.recordSpeakingAccuracy(for: current, accuracy: result.accuracyPercent)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("單字詳情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if current.isCustom {
                        Button("編輯") {
                            showEditSheet = true
                        }
                    }
                }
            }
            .sheet(isPresented: $showEditSheet) {
                EditWordSheet(word: current)
                    .environmentObject(store)
            }
            .alert("退回未學習？", isPresented: $showUnlearnConfirm) {
                Button("取消", role: .cancel) {}
                Button("確定退回", role: .destructive) {
                    store.resetWordProgress(current)
                }
            } message: {
                Text("會清除「\(current.korean)」的已學習狀態與複習紀錄，之後在單字學習會重新出現。")
            }
        }
        .preferredColorScheme(th.preferredColorScheme)
        .accentColor(th.primary)
        .onAppear {
            if store.settings.autoPlayOnStudyCardAdvance && !audioBook.isPlaying {
                speech.speak(current.korean, rate: store.settings.ttsRate)
            }
        }
    }
}

private struct EditWordSheet: View {
    let word: VocabWord
    @EnvironmentObject private var store: LearningStore
    @Environment(\.dismiss) private var dismiss

    @State private var korean: String
    @State private var meaning: String
    @State private var romanization: String
    @State private var pronunciationNote: String
    @State private var exampleKorean: String
    @State private var exampleMeaning: String
    @State private var level: String
    @State private var category: String

    private let levelChoices = ["入門精選", "初級", "中級", "高級", "自訂單字"]

    init(word: VocabWord) {
        self.word = word
        _korean = State(initialValue: word.korean)
        _meaning = State(initialValue: word.meaning)
        _romanization = State(initialValue: word.romanization)
        _pronunciationNote = State(initialValue: word.pronunciationNote)
        _exampleKorean = State(initialValue: word.exampleKorean)
        _exampleMeaning = State(initialValue: word.exampleMeaning)
        _level = State(initialValue: word.level)
        _category = State(initialValue: word.category)
    }

    var body: some View {
        let th = store.theme

        NavigationView {
            Form {
                Section("必填") {
                    TextField("韓文單字", text: $korean)
                    TextField("中文意思", text: $meaning)
                }

                Section("級別與輔助") {
                    Picker("級別", selection: $level) {
                        ForEach(levelChoices, id: \.self) { lv in
                            Text(lv).tag(lv)
                        }
                    }
                    TextField("羅馬拼音", text: $romanization)
                    TextField("實際發音提醒", text: $pronunciationNote)
                    TextField("主題分類", text: $category)
                    TextField("韓文例句", text: $exampleKorean)
                    TextField("例句中文翻譯", text: $exampleMeaning)
                }
            }
            .navigationTitle("編輯自訂單字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        store.updateCustomWord(
                            id: word.id,
                            korean: korean,
                            meaning: meaning,
                            romanization: romanization,
                            pronunciationNote: pronunciationNote,
                            exampleKorean: exampleKorean,
                            exampleMeaning: exampleMeaning,
                            level: level,
                            category: category
                        )
                        dismiss()
                    }
                    .disabled(korean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .preferredColorScheme(th.preferredColorScheme)
        .accentColor(th.primary)
    }
}

private struct AddWordSheet: View {
    @EnvironmentObject private var store: LearningStore
    @Environment(\.dismiss) private var dismiss

    @State private var korean = ""
    @State private var meaning = ""
    @State private var romanization = ""
    @State private var pronunciationNote = ""
    @State private var exampleKorean = ""
    @State private var exampleMeaning = ""
    @State private var level = "自訂單字"
    @State private var category = "自訂單字"

    private let levelChoices = ["入門精選", "初級", "中級", "高級", "自訂單字"]

    var body: some View {
        let th = store.theme

        NavigationView {
            Form {
                Section("必填") {
                    TextField("韓文單字（例如：떡볶이）", text: $korean)
                    TextField("中文意思（例如：辣炒年糕）", text: $meaning)
                }

                Section("級別與輔助") {
                    Picker("級別", selection: $level) {
                        ForEach(levelChoices, id: \.self) { lv in
                            Text(lv).tag(lv)
                        }
                    }
                    TextField("羅馬拼音（例如：tteok-bokk-i）", text: $romanization)
                    TextField("實際發音提醒（例如：實際讀音：떡뽀끼）", text: $pronunciationNote)
                    TextField("主題分類（例如：飲食餐飲）", text: $category)
                    TextField("韓文例句", text: $exampleKorean)
                    TextField("例句中文翻譯", text: $exampleMeaning)
                }
            }
            .navigationTitle("新增單字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        store.addCustomWord(
                            korean: korean,
                            meaning: meaning,
                            romanization: romanization,
                            pronunciationNote: pronunciationNote,
                            exampleKorean: exampleKorean,
                            exampleMeaning: exampleMeaning,
                            level: level,
                            category: category
                        )
                        dismiss()
                    }
                    .disabled(korean.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              meaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .preferredColorScheme(th.preferredColorScheme)
        .accentColor(th.primary)
    }
}

private struct BatchImportSheet: View {
    @EnvironmentObject private var store: LearningStore
    @Environment(\.dismiss) private var dismiss

    @State private var rawText = ""
    @State private var importedCountMessage: String?

    var body: some View {
        let th = store.theme

        NavigationView {
            ZStack {
                th.background.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 12) {
                    Text("每行一個單字，用逗號「,」或 Tab 分隔：")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(th.textPrimary)
                    Text("格式：韓文,中文,羅馬拼音(可省),分類(可省)")
                        .font(.caption.monospaced())
                        .foregroundColor(th.textSecondary)

                    Button("填入範例格式") {
                        rawText = "떡볶이,辣炒年糕,tteok-bokk-i,韓國美食\n삼겹살,五花肉,sam-gyeop-sal,韓國美食\n화이팅,加油,hwa-i-ting,日常用語"
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)

                    TextEditor(text: $rawText)
                        .padding(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(th.border, lineWidth: 1)
                        )

                    if let msg = importedCountMessage {
                        Text(msg)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(th.success)
                    }

                    Button {
                        let count = store.importWords(fromText: rawText)
                        if count > 0 {
                            importedCountMessage = "已匯入 \(count) 個單字"
                            rawText = ""
                        } else {
                            importedCountMessage = "未讀取到有效單字，請檢查「韓文,中文」格式"
                        }
                    } label: {
                        Text("開始匯入")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(th.primary)
                    .disabled(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding()
            }
            .navigationTitle("批次匯入單字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .preferredColorScheme(th.preferredColorScheme)
        .accentColor(th.primary)
    }
}
