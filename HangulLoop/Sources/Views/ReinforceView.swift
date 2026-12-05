import SwiftUI
import UIKit

struct ReinforceView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var whisperManager: WhisperModelManager
    @EnvironmentObject private var audioBook: WordAudioBookPlayer

    @State private var hintShown = false
    @State private var usedAudioHint = false
    @State private var revealedViaForgot = false
    @State private var chineseInput = ""
    @State private var chineseQuizVerdict: Bool?
    @State private var hangulInput = ""
    @State private var koreanTypingEval: KoreanTypingEvaluation?
    @State private var quizOptions: [VocabWord] = []
    @State private var selectedChoiceID: UUID? = nil
    @State private var cachedCloze: ClozePrompt? = nil
    @State private var lastAutoSpokenID: UUID?
    @State private var lastAutoSpokenAt: Date = .distantPast
    @FocusState private var isQuizInputFocused: Bool

    var body: some View {
        let th = store.theme

        NavigationView {
            ZStack {
                th.background.ignoresSafeArea()

                VStack(spacing: 10) {
                    headerControls(theme: th)

                    if store.isBatchDrillFinished {
                        batchDrillDoneView(theme: th)
                    } else if let word = store.currentReinforceWord {
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 14) {
                                if store.settings.reinforcePromptMode == .clozeSentence {
                                    ClozeSentenceQuizSection(
                                        word: word,
                                        cloze: cachedCloze ?? ClozeSentenceBuilder.build(for: word),
                                        options: quizOptions.isEmpty ? [word] : quizOptions,
                                        blindMode: store.settings.blindListeningMode,
                                        selectedOptionID: $selectedChoiceID,
                                        usedAudioHint: $usedAudioHint
                                    ) { rating, usedHint in
                                        store.submitReinforceReview(for: word, rating: rating, usedHint: usedHint)
                                    }
                                } else {
                                    promptCard(for: word, theme: th)

                                    switch store.settings.reinforcePromptMode {
                                    case .chineseToSpeech:
                                        chineseToSpeechSection(for: word, theme: th)
                                    case .koreanToChineseInput:
                                        koreanToChineseInputSection(for: word, theme: th)
                                    case .chineseToKoreanInput:
                                        chineseToKoreanInputSection(for: word, theme: th)
                                    case .multipleChoice:
                                        MultipleChoiceQuizSection(
                                            word: word,
                                            options: quizOptions.isEmpty ? [word] : quizOptions,
                                            usedHint: hintShown || usedAudioHint || revealedViaForgot,
                                            selectedOptionID: $selectedChoiceID
                                        ) { rating, usedHint in
                                            store.submitReinforceReview(for: word, rating: rating, usedHint: usedHint)
                                        }
                                    case .clozeSentence:
                                        EmptyView()
                                    }
                                }
                            }
                            .padding(.vertical, 6)
                            .padding(.bottom, 16)
                        }
                    } else {
                        emptyReinforceView(theme: th)
                    }
                }
            }
            .navigationTitle("強化記憶")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                speech.refreshCapabilities()
                prepareQuestionArtifacts()
                autoSpeakReinforcePromptIfNeeded()
            }
            .onChange(of: store.selectedTab) { newTab in
                if newTab == LearningStore.Tab.reinforce.rawValue {
                    prepareQuestionArtifacts()
                    autoSpeakReinforcePromptIfNeeded()
                }
            }
            .onChange(of: store.currentReinforceWord?.id) { _ in
                resetQuestionState()
                autoSpeakReinforcePromptIfNeeded()
            }
            .onChange(of: store.reinforceTurnToken) { _ in
                resetQuestionState()
                lastAutoSpokenID = nil
                autoSpeakReinforcePromptIfNeeded()
            }
            .onChange(of: store.settings.reinforcePromptMode) { _ in
                resetQuestionState()
                lastAutoSpokenID = nil
                autoSpeakReinforcePromptIfNeeded()
            }
            .onChange(of: store.settings.blindListeningMode) { _ in
                lastAutoSpokenID = nil
                autoSpeakReinforcePromptIfNeeded()
            }
        }
        .navigationViewStyle(.stack)
    }

    private func resetQuestionState() {
        hintShown = false
        usedAudioHint = false
        revealedViaForgot = false
        chineseInput = ""
        chineseQuizVerdict = nil
        hangulInput = ""
        koreanTypingEval = nil
        selectedChoiceID = nil
        isQuizInputFocused = false
        speech.lastResult = nil
        speech.statusMessage = nil
        speech.errorMessage = nil
        speech.hasOwnRecording = false
        prepareQuestionArtifacts()
    }

    private func prepareQuestionArtifacts() {
        guard let word = store.currentReinforceWord else {
            quizOptions = []
            cachedCloze = nil
            return
        }
        let mode = store.settings.reinforcePromptMode
        if mode == .multipleChoice || mode == .clozeSentence {
            quizOptions = store.quizOptions(for: word)
        } else {
            quizOptions = []
        }
        cachedCloze = (mode == .clozeSentence) ? ClozeSentenceBuilder.build(for: word) : nil
    }

    private func dismissKeyboard() {
        isQuizInputFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func autoSpeakReinforcePromptIfNeeded() {
        guard store.settings.autoPlayOnStudyCardAdvance,
              !audioBook.isPlaying,
              store.selectedTab == LearningStore.Tab.reinforce.rawValue,
              !store.isBatchDrillFinished,
              let word = store.currentReinforceWord else {
            return
        }
        let mode = store.settings.reinforcePromptMode
        let blind = store.settings.blindListeningMode
        let textToSpeak: String?
        switch mode {
        case .koreanToChineseInput, .multipleChoice:
            textToSpeak = word.korean
        case .chineseToKoreanInput:
            textToSpeak = blind ? word.korean : nil
        case .clozeSentence:
            textToSpeak = blind ? (cachedCloze ?? ClozeSentenceBuilder.build(for: word)).originalSentence : nil
        case .chineseToSpeech:
            textToSpeak = nil
        }
        guard let spoken = textToSpeak, !spoken.isEmpty else { return }

        let now = Date()
        if lastAutoSpokenID == word.id && now.timeIntervalSince(lastAutoSpokenAt) < 0.6 {
            return
        }
        lastAutoSpokenID = word.id
        lastAutoSpokenAt = now
        speech.speak(spoken, rate: store.settings.ttsRate)
    }

    @ViewBuilder
    private func emptyReinforceView(theme th: AppThemePalette) -> some View {
        let isTodayMode = store.settings.reinforcePoolMode == .todayLearned
        let hasHistoricalLearned = store.allLearnedCountInFilter > 0

        Spacer()
        VStack(spacing: 14) {
            GoogleIcon(name: "gicon_school", size: 42, color: th.primary)

            Text(isTodayMode ? "今天還沒有記住新的單字" : "尚未有已學習單字")
                .font(th.editorialHeadingFont(size: 19, weight: .bold))
                .foregroundColor(th.textPrimary)

            Text(
                isTodayMode
                    ? "強化記憶只會抽考您今天在「單字練習」按過記住的單字；先學第一組字卡，或改用已學習單字無限輪迴。"
                    : "強化記憶只抽考曾經在「單字練習」學會的單字（不混入未學新字）。請先到單字練習記住第一組單字。"
            )
            .font(.subheadline)
            .foregroundColor(th.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)

            VStack(spacing: 10) {
                Button {
                    store.selectedTab = LearningStore.Tab.study.rawValue
                } label: {
                    GoogleIconLabel(title: "前往單字練習學一組", icon: "gicon_style", size: 16)
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .editorialStampSurface(
                            theme: th,
                            background: th.primary,
                            foreground: .white,
                            cornerRadius: 12,
                            showShadow: th.isEditorial
                        )
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                if isTodayMode && hasHistoricalLearned {
                    Button {
                        store.settings.reinforcePoolMode = .allLearnedLoop
                        store.rebuildReinforceQueue()
                    } label: {
                        GoogleIconLabel(
                            title: "改抽已學習單字無限輪迴（\(store.allLearnedCountInFilter) 詞）",
                            icon: "gicon_refresh",
                            size: 15
                        )
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .editorialCard(theme: th, cornerRadius: 12, elevated: false)
                        .foregroundColor(th.textPrimary)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                } else if !isTodayMode && store.settings.selectedLevel != "全部" {
                    Button {
                        store.settings.selectedLevel = "全部"
                        store.settings.selectedCategory = "全部"
                        store.rebuildReinforceQueue()
                    } label: {
                        Text("切換至全部分級搜尋已學習單字")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialCard(theme: th, cornerRadius: 12, elevated: false)
                            .foregroundColor(th.textPrimary)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                }
            }
            .padding(.horizontal, 12)
        }
        .padding(18)
        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
        .padding(.horizontal)
        Spacer()
    }

    // MARK: - Header Controls

    private func headerControls(theme th: AppThemePalette) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Menu {
                    Menu("程度分級：\(store.settings.selectedLevel)") {
                        ForEach(store.levels, id: \.self) { lvl in
                            Button {
                                store.settings.selectedLevel = lvl
                                store.settings.selectedCategory = "全部"
                                store.loadNextStudyBatch(prioritizeUnlearned: true)
                                store.rebuildReinforceQueue()
                            } label: {
                                let labelText = "\(lvl) (\(store.countForLevel(lvl)))"
                                if store.settings.selectedLevel == lvl {
                                    Label(labelText, systemImage: "checkmark")
                                } else {
                                    Text(labelText)
                                }
                            }
                        }
                    }

                    Menu("題庫來源：\(store.settings.reinforcePoolMode.rawValue)") {
                        ForEach(ReinforcePoolMode.allCases) { poolMode in
                            Button {
                                store.settings.reinforcePoolMode = poolMode
                                store.rebuildReinforceQueue()
                            } label: {
                                let count = poolMode == .todayLearned ? store.todayLearnedCountInFilter : store.allLearnedCountInFilter
                                let labelText = "\(poolMode.rawValue) (\(count))"
                                if store.settings.reinforcePoolMode == poolMode {
                                    Label(labelText, systemImage: "checkmark")
                                } else {
                                    Text(labelText)
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        GoogleIcon(name: "gicon_tune", size: 14, color: th.primary)
                        Text("\(store.settings.selectedLevel) · \(store.reinforceScopeLabel)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(th.textPrimary)
                            .lineLimit(1)
                        GoogleIcon(name: "gicon_chevron_down", size: 14, color: th.textSecondary)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .editorialCard(theme: th, cornerRadius: 16, elevated: false)
                }

                Spacer()

                if store.consecutiveCorrectCount > 0 {
                    HStack(spacing: 3) {
                        GoogleIcon(name: "gicon_bolt", size: 13, color: th.success)
                        Text("連對 \(store.consecutiveCorrectCount)")
                            .font(th.indexTagFont(size: 11, weight: .bold))
                            .foregroundColor(th.success)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(th.successSoft))
                    .overlay(
                        Capsule()
                            .stroke(th.isEditorial ? th.success.opacity(0.45) : Color.clear, lineWidth: 1)
                    )
                }
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(ReinforcePromptMode.allCases) { mode in
                        let selected = store.settings.reinforcePromptMode == mode
                        Button {
                            AppHaptics.selection()
                            store.settings.reinforcePromptMode = mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(selected ? th.primary : th.card))
                                .foregroundColor(selected ? .white : th.textPrimary)
                                .overlay(
                                    Capsule()
                                        .stroke(selected ? (th.isEditorial ? th.inkBorder : th.primary) : th.subtleRule, lineWidth: selected ? 1.4 : 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    if store.settings.reinforcePromptMode != .chineseToSpeech {
                        let blindOn = store.settings.blindListeningMode
                        Button {
                            AppHaptics.selection()
                            store.settings.blindListeningMode.toggle()
                        } label: {
                            GoogleIconLabel(
                                title: blindOn ? "遮字盲聽 ON" : "遮字盲聽",
                                icon: blindOn ? "gicon_headphones" : "gicon_volume_up",
                                size: 13
                            )
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(blindOn ? th.accent : th.cardAlt))
                            .foregroundColor(blindOn ? .white : th.textSecondary)
                            .overlay(
                                Capsule()
                                    .stroke(blindOn ? th.inkBorder : th.subtleRule, lineWidth: blindOn ? 1.4 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }

            HStack {
                Text("本輪 \(store.sessionReviewedCount) 題")
                Spacer()
                Text("本日 \(store.todayLearnedCountInFilter) 詞")
                Spacer()
                Text("到期 \(store.dueLearnedCountInFilter) 詞")
                    .foregroundColor(store.dueLearnedCountInFilter > 0 ? th.warning : th.textSecondary)
                Spacer()
                Text("已學 \(store.allLearnedCountInFilter) 詞")
            }
            .font(th.indexTagFont(size: 11, weight: .medium))
            .foregroundColor(th.textSecondary)
            .padding(.horizontal)
        }
        .padding(.top, 6)
    }

    // MARK: - Prompt Card

    private func promptCard(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let prog = store.progress(for: word)
        let lvlColor = th.levelColor(for: word.level)
        let promptMode = store.settings.reinforcePromptMode
        let isChinesePrompt = (promptMode == .chineseToSpeech || promptMode == .chineseToKoreanInput)
        let isBlindActive = store.settings.blindListeningMode && (promptMode != .chineseToSpeech)
        let hasMatchedSpeech = (promptMode == .chineseToSpeech) && (speech.lastResult?.targetText == word.korean)
        let isAnsweredInput = (promptMode == .koreanToChineseInput && chineseQuizVerdict != nil)
            || (promptMode == .chineseToKoreanInput && koreanTypingEval != nil)
            || (promptMode == .multipleChoice && selectedChoiceID != nil)
        let revealFull = revealedViaForgot || hasMatchedSpeech || isAnsweredInput

        return VStack(spacing: 12) {
            HStack(spacing: 6) {
                EditorialIssueBadge(
                    text: isBlindActive ? "盲聽 · \(promptMode.rawValue)" : promptMode.badgeLabel,
                    theme: th,
                    tint: isBlindActive ? th.primary : th.accent,
                    softFill: isBlindActive ? th.accentSoft : th.slateSoft
                )

                EditorialIssueBadge(
                    text: "\(word.level) · \(word.category)",
                    theme: th,
                    tint: lvlColor,
                    softFill: lvlColor.opacity(th.isEditorial ? 0.12 : 0.14)
                )

                Spacer()

                if let best = prog.bestSpeakingAccuracy {
                    Text("BEST \(best)%")
                        .font(th.indexTagFont(size: 11, weight: .bold))
                        .foregroundColor(th.success)
                }

                Button {
                    AppHaptics.selection()
                    store.toggleFavorite(word)
                } label: {
                    GoogleIcon(
                        name: store.isFavorite(word) ? "gicon_star_filled" : "gicon_star",
                        size: 18,
                        color: store.isFavorite(word) ? th.primary : th.textSecondary
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 4)

            if isChinesePrompt {
                if isBlindActive && !revealFull {
                    Button {
                        AppHaptics.lightTap()
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        VStack(spacing: 6) {
                            GoogleIcon(name: "gicon_headphones", size: 28, color: th.primary)
                            Text("純聽寫韓文 · 點擊重播")
                                .font(th.editorialHeadingFont(size: 18, weight: .bold))
                                .foregroundColor(th.primary)
                            Text("聽完直接拼寫韓文（共 \(word.korean.count) 字）")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 16)
                        .background(RoundedRectangle(cornerRadius: 14).fill(th.accentSoft))
                    }
                    .buttonStyle(.plain)

                    if hintShown {
                        Text("中文提示：\(word.meaning)")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(th.warning)
                    }
                } else {
                    Text(word.meaning)
                        .font(th.editorialHeadingFont(size: 30, weight: .bold))
                        .foregroundColor(th.textPrimary)
                        .multilineTextAlignment(.center)
                }

                if (hintShown || usedAudioHint) && !revealFull && !isBlindActive {
                    let firstChar = word.korean.first.map(String.init) ?? ""
                    VStack(spacing: 4) {
                        if hintShown {
                            HStack(spacing: 5) {
                                GoogleIcon(name: "gicon_lightbulb", size: 14, color: th.warning)
                                Text("提示：首字「\(firstChar)」· 共 \(word.korean.count) 字")
                            }
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(th.cardAlt)
                            .foregroundColor(th.textSecondary)
                            .cornerRadius(10)
                        }
                        if usedAudioHint {
                            Text("已聽發音提示 · 本題將提高後續複習比重")
                                .font(th.indexTagFont(size: 10, weight: .semibold))
                                .foregroundColor(th.warning)
                        }
                    }
                }

                if revealFull {
                    VStack(spacing: 5) {
                        Text(word.korean)
                            .font(.system(size: 38, weight: .black))
                            .foregroundColor(th.primary)
                            .multilineTextAlignment(.center)

                        if isBlindActive {
                            Text(word.meaning)
                                .font(th.editorialHeadingFont(size: 20, weight: .bold))
                                .foregroundColor(th.success)
                        }

                        if !word.romanization.isEmpty {
                            Text("[\(word.romanization)]")
                                .font(th.indexTagFont(size: 15, weight: .semibold))
                                .foregroundColor(th.primary)
                        }

                        if !word.pronunciationNote.isEmpty {
                            Text(word.pronunciationNote)
                                .font(.caption)
                                .foregroundColor(th.warning)
                                .multilineTextAlignment(.center)
                        }

                        if !word.definition.isEmpty {
                            Text("釋義：\(word.definition)")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
            } else {
                if isBlindActive && !revealFull {
                    Button {
                        AppHaptics.lightTap()
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        VStack(spacing: 6) {
                            GoogleIcon(name: "gicon_headphones", size: 30, color: th.primary)
                            Text("盲聽辨識 · 點擊重播韓文")
                                .font(th.editorialHeadingFont(size: 18, weight: .bold))
                                .foregroundColor(th.primary)
                            Text("不看韓文字，直接依發音作答")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 18)
                        .background(RoundedRectangle(cornerRadius: 14).fill(th.accentSoft))
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(word.korean)
                        .font(.system(size: 44, weight: .black))
                        .foregroundColor(th.textPrimary)
                        .multilineTextAlignment(.center)
                }

                if hintShown && !revealFull && !word.romanization.isEmpty {
                    Text("[\(word.romanization)]")
                        .font(th.indexTagFont(size: 15, weight: .semibold))
                        .foregroundColor(th.primary)
                }

                if revealFull {
                    VStack(spacing: 5) {
                        if !word.romanization.isEmpty {
                            Text("[\(word.romanization)]")
                                .font(th.indexTagFont(size: 15, weight: .semibold))
                                .foregroundColor(th.primary)
                        }
                        if !word.pronunciationNote.isEmpty {
                            Text(word.pronunciationNote)
                                .font(.caption)
                                .foregroundColor(th.warning)
                                .multilineTextAlignment(.center)
                        }
                        Text(word.meaning)
                            .font(th.editorialHeadingFont(size: 22, weight: .bold))
                            .foregroundColor(th.success)
                            .multilineTextAlignment(.center)
                        if !word.definition.isEmpty {
                            Text("釋義：\(word.definition)")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
            }

            EditorialRuleDivider(theme: th)

            promptHintButtonsRow(for: word, promptMode: promptMode, isChinesePrompt: isChinesePrompt, revealFull: revealFull, theme: th)

            if revealFull {
                ConjugationPracticeCard(word: word) { text in
                    speech.speak(text, rate: store.settings.ttsRate)
                }
                WordMemoryAndHighlighterCard(word: word) { text in
                    speech.speak(text, rate: store.settings.ttsRate)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 205)
        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
        .padding(.horizontal)
    }

    private func promptHintButtonsRow(
        for word: VocabWord,
        promptMode: ReinforcePromptMode,
        isChinesePrompt: Bool,
        revealFull: Bool,
        theme th: AppThemePalette
    ) -> some View {
        HStack(spacing: 8) {
            if !revealFull {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        hintShown = true
                    }
                } label: {
                    GoogleIconLabel(
                        title: (promptMode == .chineseToKoreanInput && store.settings.blindListeningMode)
                            ? "中文提示"
                            : (isChinesePrompt ? "首字提示" : "羅馬拼音"),
                        icon: "gicon_visibility",
                        size: 14
                    )
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(th.cardAlt)
                    .foregroundColor(th.textPrimary)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9)
                            .stroke(th.isEditorial ? th.subtleRule : Color.clear, lineWidth: 1)
                    )
                    .cornerRadius(9)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))

                if isChinesePrompt && !(promptMode == .chineseToKoreanInput && store.settings.blindListeningMode) {
                    Button {
                        AppHaptics.lightTap()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            usedAudioHint = true
                        }
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        GoogleIconLabel(
                            title: usedAudioHint ? "重聽提示音" : "聽發音(加比重)",
                            icon: "gicon_volume_up",
                            size: 14
                        )
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(th.accentSoft))
                        .foregroundColor(th.primary)
                        .overlay(
                            Capsule()
                                .stroke(th.isEditorial ? th.primary.opacity(0.42) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                }

                Button {
                    AppHaptics.lightTap()
                    dismissKeyboard()
                    withAnimation(.easeInOut(duration: 0.22)) {
                        revealedViaForgot = true
                        if promptMode == .koreanToChineseInput {
                            chineseQuizVerdict = false
                        } else if promptMode == .chineseToKoreanInput {
                            koreanTypingEval = HangulAnalyzer.evaluateKoreanTypingAnswer(userInput: "", expectedKorean: word.korean)
                        } else if promptMode == .multipleChoice {
                            selectedChoiceID = UUID()
                        }
                    }
                    if promptMode == .koreanToChineseInput || promptMode == .multipleChoice {
                        speech.speakChinese(word.meaning, rate: store.settings.chineseTTSRate)
                    } else {
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    }
                } label: {
                    GoogleIconLabel(title: "看解析", icon: "gicon_lightbulb", size: 14)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(th.warningSoft)
                        .foregroundColor(th.warning)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9)
                                .stroke(th.isEditorial ? th.warning.opacity(0.45) : Color.clear, lineWidth: 1)
                        )
                        .cornerRadius(9)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
            }

            if !isChinesePrompt || revealFull {
                Button {
                    AppHaptics.lightTap()
                    speech.speak(word.korean, rate: store.settings.ttsRate)
                } label: {
                    GoogleIconLabel(title: "聽發音", icon: "gicon_volume_up", size: 14)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(th.accentSoft))
                        .foregroundColor(th.primary)
                        .overlay(
                            Capsule()
                                .stroke(th.isEditorial ? th.primary.opacity(0.42) : Color.clear, lineWidth: 1)
                        )
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
            }
        }
    }

    // MARK: - Mode 1: 看中文唸韓文 (Whisper / Unbiased Speech Recognition)

    private func chineseToSpeechSection(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let matchedResult = (speech.lastResult?.targetText == word.korean) ? speech.lastResult : nil

        return VStack(spacing: 12) {
            if !whisperManager.isModelReady {
                HStack(spacing: 8) {
                    GoogleIcon(name: "gicon_info", size: 15, color: th.primary)
                    Text("目前使用無作弊提示的系統聽寫；至設定下載 41.6 MB Whisper AI 可享完全離線精準評分。")
                        .font(.caption2)
                        .foregroundColor(th.textSecondary)
                }
                .padding(.horizontal)
            }

            SpeechCheckPanel(
                targetText: word.korean,
                phoneticTarget: HangulAnalyzer.extractActualPronunciation(from: word.pronunciationNote),
                showStandardButton: revealedViaForgot || matchedResult != nil
            ) { result in
                store.recordSpeakingAccuracy(for: word, accuracy: result.accuracyPercent)
            }
            .padding(.horizontal)

            if let result = matchedResult {
                let usedAnyHint = hintShown || revealedViaForgot || usedAudioHint
                let suggested = store.suggestedRating(accuracy: result.accuracyPercent, usedHint: usedAnyHint)
                let intervalDesc = store.previewIntervalText(for: word, rating: suggested)

                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        GoogleIcon(
                            name: suggested == .again ? "gicon_warning" : "gicon_check_circle",
                            size: 18,
                            color: suggested == .again ? th.warning : th.success
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("建議紀錄：\(suggested.rawValue)（\(intervalDesc)）")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(th.textPrimary)
                            if usedAnyHint && result.accuracyPercent >= 85 {
                                Text("本次有使用發音或字面提示，將保留較短複習間隔並提高出現比重。")
                                    .font(.caption2)
                                    .foregroundColor(th.textSecondary)
                            }
                        }
                        Spacer()
                    }

                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: suggested, usedHint: hintShown || usedAudioHint || revealedViaForgot)
                    } label: {
                        Text(suggested == .again ? "排入重練，下一題" : "確認紀錄，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialStampSurface(
                                theme: th,
                                background: suggested == .again ? th.warning : th.success,
                                foreground: .white,
                                cornerRadius: 12,
                                showShadow: th.isEditorial
                            )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                    HStack(spacing: 10) {
                        Button {
                            speech.lastResult = nil
                            speech.statusMessage = nil
                            speech.errorMessage = nil
                        } label: {
                            GoogleIconLabel(title: "重唸一次", icon: "gicon_refresh", size: 15)
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(th.cardAlt)
                                .foregroundColor(th.textPrimary)
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(th.isEditorial ? th.subtleRule : Color.clear, lineWidth: 1))
                                .cornerRadius(10)
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))

                        if suggested == .again || suggested == .hard {
                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .good, usedHint: hintShown || usedAudioHint || revealedViaForgot)
                            } label: {
                                GoogleIconLabel(title: "手動標記記得", icon: "gicon_thumb_up", size: 15)
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(th.cardAlt)
                                    .foregroundColor(th.textPrimary)
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(th.isEditorial ? th.subtleRule : Color.clear, lineWidth: 1))
                                    .cornerRadius(10)
                            }
                            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                        }
                    }
                }
                .padding(14)
                .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
                .padding(.horizontal)
            } else if revealedViaForgot {
                HStack(spacing: 10) {
                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: .again, usedHint: true)
                    } label: {
                        Text("排入重練，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialStampSurface(
                                theme: th,
                                background: th.warning,
                                foreground: .white,
                                cornerRadius: 12,
                                showShadow: th.isEditorial
                            )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: .good, usedHint: true)
                    } label: {
                        Text("想起來了，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialCard(theme: th, cornerRadius: 12, elevated: false)
                            .foregroundColor(th.textPrimary)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                }
                .padding(.horizontal)
            }
        }
    }

    // MARK: - Mode 2: 看韓文考中文 (文字輸入檢查)

    private func koreanToChineseInputSection(for word: VocabWord, theme th: AppThemePalette) -> some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("請輸入對應中文意思")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(th.textSecondary)

                HStack(spacing: 8) {
                    TextField("輸入中文意思…", text: $chineseInput)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(th.cardAlt)
                        .overlay(
                            RoundedRectangle(cornerRadius: th.controlCornerRadius)
                                .stroke(th.isEditorial ? th.inkBorder : th.border, lineWidth: th.tileLineWidth)
                        )
                        .cornerRadius(th.controlCornerRadius)
                        .focused($isQuizInputFocused)
                        .submitLabel(.done)
                        .disabled(chineseQuizVerdict != nil)
                        .onSubmit {
                            if chineseQuizVerdict == nil {
                                submitChineseAnswer(for: word)
                            }
                        }

                    if chineseQuizVerdict == nil {
                        let empty = chineseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        Button {
                            submitChineseAnswer(for: word)
                        } label: {
                            Text("送出檢查")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .editorialStampSurface(
                                    theme: th,
                                    background: empty ? th.chipBackground : th.primary,
                                    foreground: empty ? th.textSecondary : .white,
                                    cornerRadius: th.controlCornerRadius,
                                    showShadow: th.isEditorial && !empty
                                )
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial && !empty))
                        .disabled(empty)
                    }
                }
            }
            .padding(14)
            .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
            .padding(.horizontal)

            if let isCorrect = chineseQuizVerdict {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        GoogleIcon(
                            name: isCorrect ? "gicon_check_circle" : "gicon_warning",
                            size: 20,
                            color: isCorrect ? th.success : th.warning
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(revealedViaForgot ? "已展開完整字卡" : (isCorrect ? "回答正確" : "與詞義略有一致差"))
                                .font(th.editorialHeadingFont(size: 16, weight: .bold))
                                .foregroundColor(isCorrect ? th.success : th.warning)
                            Text("參考中文：\(word.meaning)")
                                .font(.caption)
                                .foregroundColor(th.textPrimary)
                        }
                        Spacer()
                    }

                    if isCorrect && !revealedViaForgot {
                        if hintShown {
                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .hard, usedHint: true)
                            } label: {
                                Text("記為勉強 (提高比重)，下一題")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .editorialStampSurface(
                                        theme: th,
                                        background: th.warning,
                                        foreground: .white,
                                        cornerRadius: 12,
                                        showShadow: th.isEditorial
                                    )
                            }
                            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                        } else {
                            HStack(spacing: 10) {
                                Button {
                                    AppHaptics.lightTap()
                                    store.submitReinforceReview(for: word, rating: .easy, usedHint: false)
                                } label: {
                                    Text("太好了，下一題")
                                        .font(.subheadline.weight(.bold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .editorialStampSurface(
                                            theme: th,
                                            background: th.success,
                                            foreground: .white,
                                            cornerRadius: 12,
                                            showShadow: th.isEditorial
                                        )
                                }
                                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                                Button {
                                    AppHaptics.lightTap()
                                    store.submitReinforceReview(for: word, rating: .hard, usedHint: false)
                                } label: {
                                    Text("有點勉強 (明早複習)")
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 12)
                                        .editorialCard(theme: th, cornerRadius: 12, backgroundColor: th.cardAlt, elevated: false)
                                        .foregroundColor(th.textPrimary)
                                }
                                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                            }
                        }
                    } else {
                        HStack(spacing: 10) {
                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .again, usedHint: hintShown || revealedViaForgot)
                            } label: {
                                Text("排入重練，下一題")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .editorialStampSurface(
                                        theme: th,
                                        background: th.warning,
                                        foreground: .white,
                                        cornerRadius: 12,
                                        showShadow: th.isEditorial
                                    )
                            }
                            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .good, usedHint: hintShown || revealedViaForgot)
                            } label: {
                                Text("意思同義，算對")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 12)
                                    .editorialCard(theme: th, cornerRadius: 12, backgroundColor: th.cardAlt, elevated: false)
                                    .foregroundColor(th.textPrimary)
                            }
                            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                        }
                    }
                }
                .padding(14)
                .editorialCard(
                    theme: th,
                    cornerRadius: th.cardCornerRadius,
                    borderColor: isCorrect ? th.success : th.warning,
                    elevated: true
                )
                .padding(.horizontal)
            }
        }
    }

    private func submitChineseAnswer(for word: VocabWord) {
        let trimmed = chineseInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        dismissKeyboard()

        let passed = HangulAnalyzer.evaluateChineseAnswer(
            userInput: trimmed,
            expectedMeaning: word.meaning,
            extraDefinition: word.definition
        )
        withAnimation(.easeInOut(duration: 0.2)) {
            chineseQuizVerdict = passed
        }
        if passed {
            AppHaptics.success()
        } else {
            AppHaptics.lightTap()
        }
        speech.speak(word.korean, rate: store.settings.ttsRate)
    }

    // MARK: - Mode 3: 看中文寫韓文 (韓文鍵盤拼寫輸入)

    private func chineseToKoreanInputSection(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let empty = hangulInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("請切換韓文鍵盤輸入對應韓文")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(th.textSecondary)

                HStack(spacing: 8) {
                    TextField("輸入韓文拼寫（例如：한국어）…", text: $hangulInput)
                        .textFieldStyle(.plain)
                        .disableAutocorrection(true)
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(th.cardAlt)
                        .overlay(
                            RoundedRectangle(cornerRadius: th.controlCornerRadius)
                                .stroke(th.isEditorial ? th.inkBorder : th.border, lineWidth: th.tileLineWidth)
                        )
                        .cornerRadius(th.controlCornerRadius)
                        .focused($isQuizInputFocused)
                        .submitLabel(.done)
                        .disabled(koreanTypingEval != nil)
                        .onSubmit {
                            if koreanTypingEval == nil {
                                submitKoreanTypingAnswer(for: word)
                            }
                        }

                    if koreanTypingEval == nil {
                        Button {
                            submitKoreanTypingAnswer(for: word)
                        } label: {
                            Text("檢查拼字")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .editorialStampSurface(
                                    theme: th,
                                    background: empty ? th.chipBackground : th.primary,
                                    foreground: empty ? th.textSecondary : .white,
                                    cornerRadius: th.controlCornerRadius,
                                    showShadow: th.isEditorial && !empty
                                )
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial && !empty))
                        .disabled(empty)
                    }
                }
            }
            .padding(14)
            .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
            .padding(.horizontal)

            if let eval = koreanTypingEval {
                koreanTypingResultCard(eval: eval, for: word, theme: th)
            }
        }
    }

    private func koreanTypingResultCard(eval: KoreanTypingEvaluation, for word: VocabWord, theme th: AppThemePalette) -> some View {
        let usedAnyHint = hintShown || usedAudioHint
        let passedCleanly = eval.isExactMatch && !revealedViaForgot

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                GoogleIcon(
                    name: passedCleanly ? "gicon_check_circle" : "gicon_warning",
                    size: 20,
                    color: passedCleanly ? (usedAnyHint ? th.warning : th.success) : th.warning
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(
                        revealedViaForgot
                            ? "已展開正解字卡"
                            : (eval.isExactMatch
                                ? (usedAnyHint ? "拼寫正確（曾聽／看提示，列為尚未完全熟練）" : "拼寫完全正確")
                                : "拼寫略有差異（相似度 \(eval.accuracyPercent)%）")
                    )
                    .font(th.editorialHeadingFont(size: 15, weight: .bold))
                    .foregroundColor(passedCleanly ? (usedAnyHint ? th.warning : th.success) : th.warning)

                    Text("正確韓文：\(word.korean)" + (word.romanization.isEmpty ? "" : " [\(word.romanization)]"))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(th.textPrimary)
                }
                Spacer()
            }

            if !eval.syllableDiffs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(eval.syllableDiffs) { diff in
                            let fg: Color = {
                                switch diff.status {
                                case .exact: return th.success
                                case .partial: return th.warning
                                case .missing: return th.danger
                                }
                            }()
                            let bg: Color = {
                                switch diff.status {
                                case .exact: return th.successSoft
                                case .partial: return th.warningSoft
                                case .missing: return th.danger.opacity(0.14)
                                }
                            }()
                            VStack(spacing: 2) {
                                Text(diff.targetChar)
                                    .font(.system(size: 18, weight: .bold))
                                Text(diff.note)
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(bg)
                            .foregroundColor(fg)
                            .cornerRadius(8)
                        }
                    }
                }
            }

            if passedCleanly {
                HStack(spacing: 10) {
                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(
                            for: word,
                            rating: usedAnyHint ? .hard : .easy,
                            usedHint: usedAnyHint
                        )
                    } label: {
                        Text(usedAnyHint ? "已加深比重，下一題" : "太好了，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialStampSurface(
                                theme: th,
                                background: usedAnyHint ? th.warning : th.success,
                                foreground: .white,
                                cornerRadius: 12,
                                showShadow: th.isEditorial
                            )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                    if !usedAnyHint {
                        Button {
                            AppHaptics.lightTap()
                            store.submitReinforceReview(for: word, rating: .hard, usedHint: false)
                        } label: {
                            Text("有點勉強 (明早複習)")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 12)
                                .editorialCard(theme: th, cornerRadius: 12, backgroundColor: th.cardAlt, elevated: false)
                                .foregroundColor(th.textPrimary)
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                    } else {
                        Button {
                            AppHaptics.lightTap()
                            store.submitReinforceReview(for: word, rating: .again, usedHint: true)
                        } label: {
                            Text("排入本輪重練")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 12)
                                .editorialCard(theme: th, cornerRadius: 12, backgroundColor: th.cardAlt, elevated: false)
                                .foregroundColor(th.textPrimary)
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: .again, usedHint: usedAnyHint || revealedViaForgot)
                    } label: {
                        Text("排入重練，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialStampSurface(
                                theme: th,
                                background: th.warning,
                                foreground: .white,
                                cornerRadius: 12,
                                showShadow: th.isEditorial
                            )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: .good, usedHint: usedAnyHint || revealedViaForgot)
                    } label: {
                        Text("算我寫對，下一題")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .editorialCard(theme: th, cornerRadius: 12, backgroundColor: th.cardAlt, elevated: false)
                            .foregroundColor(th.textPrimary)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                }
            }
        }
        .padding(14)
        .editorialCard(
            theme: th,
            cornerRadius: th.cardCornerRadius,
            borderColor: passedCleanly ? (usedAnyHint ? th.warning : th.success) : th.warning,
            elevated: true
        )
        .padding(.horizontal)
    }

    private func submitKoreanTypingAnswer(for word: VocabWord) {
        let trimmed = hangulInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        dismissKeyboard()

        let eval = HangulAnalyzer.evaluateKoreanTypingAnswer(userInput: trimmed, expectedKorean: word.korean)
        withAnimation(.easeInOut(duration: 0.2)) {
            koreanTypingEval = eval
        }
        if eval.isExactMatch {
            AppHaptics.success()
        } else {
            AppHaptics.lightTap()
        }
        speech.speak(word.korean, rate: store.settings.ttsRate)
    }

    // MARK: - Batch Complete

    private func batchDrillDoneView(theme th: AppThemePalette) -> some View {
        VStack(spacing: 16) {
            Spacer()
            GoogleIcon(name: "gicon_check_circle", size: 52, color: th.success)
            Text("本組記憶複習完成")
                .font(th.editorialHeadingFont(size: 22, weight: .bold))
                .foregroundColor(th.textPrimary)
            Text("單字已依照記憶曲線排入下次複習時間。")
                .font(.subheadline)
                .foregroundColor(th.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            VStack(spacing: 10) {
                Button {
                    store.loadNextStudyBatch(prioritizeUnlearned: true)
                    store.selectedTab = LearningStore.Tab.study.rawValue
                } label: {
                    GoogleIconLabel(title: "回到單字練習學下一組", icon: "gicon_style", size: 17)
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .editorialStampSurface(
                            theme: th,
                            background: th.primary,
                            foreground: .white,
                            cornerRadius: 12,
                            showShadow: th.isEditorial
                        )
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                Button {
                    store.rebuildReinforceQueue()
                } label: {
                    GoogleIconLabel(title: "繼續本級別記憶曲線練習", icon: "gicon_refresh", size: 16)
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .editorialCard(theme: th, cornerRadius: 12, elevated: false)
                        .foregroundColor(th.textPrimary)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
            }
            .padding(.horizontal, 24)
            Spacer()
        }
    }
}
