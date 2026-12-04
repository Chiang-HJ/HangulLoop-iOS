import SwiftUI
import UIKit

struct ReinforceView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var whisperManager: WhisperModelManager

    @State private var hintShown = false
    @State private var revealedViaForgot = false
    @State private var chineseInput = ""
    @State private var chineseQuizVerdict: Bool?
    @FocusState private var isChineseFieldFocused: Bool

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
                                promptCard(for: word, theme: th)

                                if store.settings.reinforcePromptMode == .chineseToSpeech {
                                    chineseToSpeechSection(for: word, theme: th)
                                } else {
                                    koreanToChineseInputSection(for: word, theme: th)
                                }
                            }
                            .padding(.vertical, 6)
                            .padding(.bottom, 16)
                        }
                    } else {
                        Spacer()
                        VStack(spacing: 10) {
                            Text(store.isVocabularyLoaded ? "目前篩選詞庫為空" : "正在載入分級詞庫")
                                .font(.headline)
                                .foregroundColor(th.textPrimary)
                            if store.isVocabularyLoaded {
                                Button("載入全部詞庫") {
                                    store.settings.selectedLevel = "全部"
                                    store.settings.selectedCategory = "全部"
                                    store.rebuildReinforceQueue()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(th.primary)
                            }
                        }
                        Spacer()
                    }
                }
            }
            .navigationTitle("強化記憶")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                speech.refreshCapabilities()
            }
            .onChange(of: store.currentReinforceWord?.id) { _ in
                resetQuestionState()
            }
            .onChange(of: store.settings.reinforcePromptMode) { _ in
                resetQuestionState()
            }
        }
        .navigationViewStyle(.stack)
    }

    private func resetQuestionState() {
        hintShown = false
        revealedViaForgot = false
        chineseInput = ""
        chineseQuizVerdict = nil
        isChineseFieldFocused = false
        speech.lastResult = nil
        speech.statusMessage = nil
        speech.errorMessage = nil
        speech.hasOwnRecording = false
    }

    private func dismissKeyboard() {
        isChineseFieldFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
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
                                if store.settings.reinforcePoolMode == poolMode {
                                    Label(poolMode.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(poolMode.rawValue)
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
                    .background(th.card)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(th.border, lineWidth: 1))
                    .cornerRadius(16)
                }

                Spacer()

                if store.consecutiveCorrectCount > 0 {
                    HStack(spacing: 3) {
                        GoogleIcon(name: "gicon_bolt", size: 13, color: th.success)
                        Text("連對 \(store.consecutiveCorrectCount)")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(th.success)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(th.success.opacity(0.14))
                    .cornerRadius(14)
                }
            }
            .padding(.horizontal)

            Picker("測驗模式", selection: $store.settings.reinforcePromptMode) {
                ForEach(ReinforcePromptMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            HStack {
                Text("本輪已完成 \(store.sessionReviewedCount) 題")
                Spacer()
                Text("今日目標 \(store.todayCompletedCount)/\(store.settings.dailyGoalTarget)")
                Spacer()
                Text("待複習 \(store.dueCount)")
            }
            .font(.caption2)
            .foregroundColor(th.textSecondary)
            .padding(.horizontal)
        }
        .padding(.top, 6)
    }

    // MARK: - Prompt Card

    private func promptCard(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let prog = store.progress(for: word)
        let lvlColor = th.levelColor(for: word.level)
        let isChinesePrompt = store.settings.reinforcePromptMode == .chineseToSpeech
        let hasMatchedSpeech = isChinesePrompt && speech.lastResult?.targetText == word.korean
        let isAnsweredInput = !isChinesePrompt && chineseQuizVerdict != nil
        let revealFull = revealedViaForgot || hasMatchedSpeech || isAnsweredInput

        return VStack(spacing: 12) {
            HStack(spacing: 6) {
                Text(store.settings.reinforcePromptMode.rawValue)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(th.accent.opacity(0.14))
                    .foregroundColor(th.accent)
                    .cornerRadius(7)

                Text("\(word.level) · \(word.category)")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(lvlColor.opacity(0.12))
                    .foregroundColor(lvlColor)
                    .cornerRadius(6)

                Spacer()

                if let best = prog.bestSpeakingAccuracy {
                    Text("最高 \(best)%")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(th.success)
                }

                Button {
                    AppHaptics.selection()
                    store.toggleFavorite(word)
                } label: {
                    GoogleIcon(
                        name: store.isFavorite(word) ? "gicon_star_filled" : "gicon_star",
                        size: 18,
                        color: store.isFavorite(word) ? th.accent : th.textSecondary
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 4)

            if isChinesePrompt {
                Text(word.meaning)
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(th.textPrimary)
                    .multilineTextAlignment(.center)

                if hintShown && !revealFull {
                    let firstChar = word.korean.first.map(String.init) ?? ""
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

                if revealFull {
                    VStack(spacing: 5) {
                        Text(word.korean)
                            .font(.system(size: 38, weight: .bold))
                            .foregroundColor(th.primary)
                            .multilineTextAlignment(.center)

                        if !word.romanization.isEmpty {
                            Text("[\(word.romanization)]")
                                .font(.subheadline.monospaced().weight(.semibold))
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
                Text(word.korean)
                    .font(.system(size: 42, weight: .bold))
                    .foregroundColor(th.textPrimary)
                    .multilineTextAlignment(.center)

                if hintShown && !revealFull && !word.romanization.isEmpty {
                    Text("[\(word.romanization)]")
                        .font(.subheadline.monospaced().weight(.semibold))
                        .foregroundColor(th.primary)
                }

                if revealFull {
                    VStack(spacing: 5) {
                        if !word.romanization.isEmpty {
                            Text("[\(word.romanization)]")
                                .font(.subheadline.monospaced().weight(.semibold))
                                .foregroundColor(th.primary)
                        }
                        if !word.pronunciationNote.isEmpty {
                            Text(word.pronunciationNote)
                                .font(.caption)
                                .foregroundColor(th.warning)
                                .multilineTextAlignment(.center)
                        }
                        Text(word.meaning)
                            .font(.title3.weight(.bold))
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

            HStack(spacing: 10) {
                if !revealFull {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            hintShown = true
                        }
                    } label: {
                        GoogleIconLabel(
                            title: isChinesePrompt ? "首字提示" : "羅馬發音提示",
                            icon: "gicon_visibility",
                            size: 14
                        )
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(th.cardAlt)
                        .foregroundColor(th.textPrimary)
                        .cornerRadius(9)
                    }
                    .buttonStyle(.plain)

                    Button {
                        AppHaptics.lightTap()
                        dismissKeyboard()
                        withAnimation(.easeInOut(duration: 0.22)) {
                            revealedViaForgot = true
                            if !isChinesePrompt {
                                chineseQuizVerdict = false
                            }
                        }
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        GoogleIconLabel(title: "忘記了 (看完整解析)", icon: "gicon_lightbulb", size: 14)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(th.warning.opacity(0.14))
                            .foregroundColor(th.warning)
                            .cornerRadius(9)
                    }
                    .buttonStyle(.plain)
                }

                if !isChinesePrompt || revealFull {
                    Button {
                        AppHaptics.lightTap()
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        GoogleIconLabel(title: "聽韓文發音", icon: "gicon_volume_up", size: 14)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(th.primary.opacity(0.12))
                            .foregroundColor(th.primary)
                            .cornerRadius(9)
                    }
                    .buttonStyle(.plain)
                }
            }

            if revealFull {
                WordMemoryAndHighlighterCard(word: word) { text in
                    speech.speak(text, rate: store.settings.ttsRate)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 205)
        .background(th.card)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(th.border, lineWidth: 1))
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(th.preferredColorScheme == .dark ? 0.22 : 0.05), radius: 8, x: 0, y: 3)
        .padding(.horizontal)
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
                let suggested = store.suggestedRating(accuracy: result.accuracyPercent, usedHint: hintShown || revealedViaForgot)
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
                            if (hintShown || revealedViaForgot) && result.accuracyPercent >= 85 {
                                Text("本次有查看提示或正解，建議再複習一次鞏固記憶。")
                                    .font(.caption2)
                                    .foregroundColor(th.textSecondary)
                            }
                        }
                        Spacer()
                    }

                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: suggested)
                    } label: {
                        Text(suggested == .again ? "排入重練，下一題" : "確認紀錄，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(suggested == .again ? th.warning : th.success)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)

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
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)

                        if suggested == .again || suggested == .hard {
                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .good)
                            } label: {
                                GoogleIconLabel(title: "手動標記記得", icon: "gicon_thumb_up", size: 15)
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(th.cardAlt)
                                    .foregroundColor(th.textPrimary)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .background(th.card)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(th.border, lineWidth: 1))
                .cornerRadius(16)
                .padding(.horizontal)
            } else if revealedViaForgot {
                HStack(spacing: 10) {
                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: .again)
                    } label: {
                        Text("排入本輪重練，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(th.warning)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)

                    Button {
                        AppHaptics.lightTap()
                        store.submitReinforceReview(for: word, rating: .good)
                    } label: {
                        Text("想起來了，下一題")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(th.card)
                            .foregroundColor(th.textPrimary)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(th.border, lineWidth: 1))
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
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
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(th.border, lineWidth: 1))
                        .cornerRadius(12)
                        .focused($isChineseFieldFocused)
                        .submitLabel(.done)
                        .disabled(chineseQuizVerdict != nil)
                        .onSubmit {
                            if chineseQuizVerdict == nil {
                                submitChineseAnswer(for: word)
                            }
                        }

                    if chineseQuizVerdict == nil {
                        Button {
                            submitChineseAnswer(for: word)
                        } label: {
                            Text("送出檢查")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .background(chineseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? th.chipBackground : th.primary)
                                .foregroundColor(chineseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? th.textSecondary : .white)
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                        .disabled(chineseInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .padding(14)
            .background(th.card)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(th.border, lineWidth: 1))
            .cornerRadius(16)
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
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(isCorrect ? th.success : th.warning)
                            Text("參考中文：\(word.meaning)")
                                .font(.caption)
                                .foregroundColor(th.textPrimary)
                        }
                        Spacer()
                    }

                    if isCorrect && !revealedViaForgot {
                        HStack(spacing: 10) {
                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: hintShown ? .good : .easy)
                            } label: {
                                Text("太好了，下一題")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(th.success)
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)

                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .hard)
                            } label: {
                                Text("有點勉強 (明天複習)")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 12)
                                    .background(th.cardAlt)
                                    .foregroundColor(th.textPrimary)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        HStack(spacing: 10) {
                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .again)
                            } label: {
                                Text("排入本輪重練，下一題")
                                    .font(.subheadline.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(th.warning)
                                    .foregroundColor(.white)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)

                            Button {
                                AppHaptics.lightTap()
                                store.submitReinforceReview(for: word, rating: .good)
                            } label: {
                                Text("意思同義，算對")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 12)
                                    .background(th.cardAlt)
                                    .foregroundColor(th.textPrimary)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(14)
                .background(th.card)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(isCorrect ? th.success.opacity(0.45) : th.warning.opacity(0.45), lineWidth: 1))
                .cornerRadius(16)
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

    // MARK: - Batch Complete

    private func batchDrillDoneView(theme th: AppThemePalette) -> some View {
        VStack(spacing: 16) {
            Spacer()
            GoogleIcon(name: "gicon_check_circle", size: 52, color: th.success)
            Text("本組記憶複習完成")
                .font(.title2.weight(.bold))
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
                        .background(th.primary)
                        .foregroundColor(.white)
                        .cornerRadius(14)
                }
                .buttonStyle(.plain)

                Button {
                    store.rebuildReinforceQueue()
                } label: {
                    GoogleIconLabel(title: "繼續本級別記憶曲線練習", icon: "gicon_refresh", size: 16)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(th.card)
                        .foregroundColor(th.textPrimary)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(th.border, lineWidth: 1))
                        .cornerRadius(14)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            Spacer()
        }
    }
}
