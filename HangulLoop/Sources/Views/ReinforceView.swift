import SwiftUI

struct ReinforceView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    @State private var hintLevel: Int = 0
    @State private var quietRevealedAnswer: Bool = false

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

                                if store.settings.quietSelfCheckMode {
                                    quietCheckSection(for: word, theme: th)
                                } else {
                                    spokenCheckSection(for: word, theme: th)
                                }
                            }
                            .padding(.vertical, 6)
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
                hintLevel = 0
                quietRevealedAnswer = false
                speech.lastResult = nil
                speech.statusMessage = nil
                speech.errorMessage = nil
                speech.hasOwnRecording = false
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Simplified Zen Header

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

                    Menu("出題方式：\(store.settings.reinforcePromptMode.rawValue)") {
                        ForEach(ReinforcePromptMode.allCases) { pMode in
                            Button {
                                store.settings.reinforcePromptMode = pMode
                            } label: {
                                if store.settings.reinforcePromptMode == pMode {
                                    Label(pMode.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(pMode.rawValue)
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

                Button {
                    AppHaptics.selection()
                    store.settings.quietSelfCheckMode.toggle()
                } label: {
                    HStack(spacing: 4) {
                        GoogleIcon(
                            name: store.settings.quietSelfCheckMode ? "gicon_volume_off" : "gicon_mic",
                            size: 14,
                            color: store.settings.quietSelfCheckMode ? th.warning : th.primary
                        )
                        Text(store.settings.quietSelfCheckMode ? "靜音" : "開口")
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(store.settings.quietSelfCheckMode ? th.warning.opacity(0.16) : th.primary.opacity(0.14))
                    .foregroundColor(store.settings.quietSelfCheckMode ? th.warning : th.primary)
                    .cornerRadius(14)
                }
                .buttonStyle(.plain)
            }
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

    // MARK: - Focused Prompt Card

    private func promptCard(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let prog = store.progress(for: word)
        let lvlColor = th.levelColor(for: word.level)
        let showKorean = store.shouldShowKoreanPrompt(for: word)
        let hasMatchedResult = speech.lastResult?.targetText == word.korean
        let revealFullAnswer = quietRevealedAnswer || hasMatchedResult || hintLevel >= 2

        return VStack(spacing: 12) {
            HStack(spacing: 6) {
                Text(showKorean ? "看韓文唸出" : "看中文說韓文")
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

            Spacer(minLength: 8)

            if showKorean {
                Text(word.korean)
                    .font(.system(size: 44, weight: .bold))
                    .foregroundColor(th.textPrimary)
                    .multilineTextAlignment(.center)

                if revealFullAnswer {
                    Text(word.meaning)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(th.textSecondary)
                    if !word.definition.isEmpty {
                        Text(word.definition)
                            .font(.caption)
                            .foregroundColor(th.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                }
            } else {
                Text(word.meaning)
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(th.textPrimary)
                    .multilineTextAlignment(.center)

                if hintLevel == 1 && !revealFullAnswer {
                    let firstChar = word.korean.first.map(String.init) ?? ""
                    HStack(spacing: 5) {
                        GoogleIcon(name: "gicon_lightbulb", size: 14, color: th.warning)
                        Text("首字提示：\(firstChar)（共 \(word.korean.count) 字）\(word.romanization.isEmpty ? "" : " · [\(word.romanization)]")")
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(th.cardAlt)
                    .foregroundColor(th.textSecondary)
                    .cornerRadius(10)
                }

                if revealFullAnswer {
                    Text(word.korean)
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(th.primary)
                }
            }

            if (hintLevel >= 1 && showKorean) || revealFullAnswer {
                if !word.romanization.isEmpty {
                    Text("[\(word.romanization)]")
                        .font(.subheadline.monospaced())
                        .foregroundColor(th.primary)
                }
                if !word.pronunciationNote.isEmpty {
                    Text(word.pronunciationNote)
                        .font(.caption)
                        .foregroundColor(th.warning)
                        .multilineTextAlignment(.center)
                }
            }

            HStack(spacing: 10) {
                if !revealFullAnswer && !hasMatchedResult {
                    Button {
                        withAnimation {
                            hintLevel = min(hintLevel + 1, 2)
                        }
                    } label: {
                        GoogleIconLabel(
                            title: hintLevel == 0 ? "看提示" : "顯示答案",
                            icon: "gicon_visibility",
                            size: 15
                        )
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(th.cardAlt)
                        .foregroundColor(th.textPrimary)
                        .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                }

                if showKorean || revealFullAnswer {
                    Button {
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        GoogleIconLabel(title: "聽標準音", icon: "gicon_volume_up", size: 15)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(th.primary.opacity(0.12))
                            .foregroundColor(th.primary)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 6)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 220)
        .background(th.card)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(th.border, lineWidth: 1))
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(th.preferredColorScheme == .dark ? 0.22 : 0.05), radius: 8, x: 0, y: 3)
        .padding(.horizontal)
    }

    // MARK: - Spoken Assessment Section

    private func spokenCheckSection(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let showKorean = store.shouldShowKoreanPrompt(for: word)
        let allowAudioHint = showKorean || hintLevel >= 2 || speech.lastResult != nil

        return VStack(spacing: 12) {
            if !speech.supportsOnDeviceKoreanSTT && !store.settings.allowOnlineSpeechFallback {
                HStack(spacing: 8) {
                    GoogleIcon(name: "gicon_info", size: 15, color: th.warning)
                    Text("裝置端離線韓語模型尚未就緒，可錄音回放對比，或於設定查看說明。")
                        .font(.caption2)
                        .foregroundColor(th.textSecondary)
                }
                .padding(.horizontal)
            }

            SpeechCheckPanel(
                targetText: word.korean,
                showStandardButton: allowAudioHint
            ) { result in
                store.recordSpeakingAccuracy(for: word, accuracy: result.accuracyPercent)
            }
            .padding(.horizontal)

            if let result = speech.lastResult, result.targetText == word.korean {
                let suggested = store.suggestedRating(accuracy: result.accuracyPercent, usedHint: hintLevel > 0)
                let intervalDesc = store.previewIntervalText(for: word, rating: suggested)

                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        GoogleIcon(
                            name: suggested == .again ? "gicon_warning" : "gicon_check_circle",
                            size: 18,
                            color: suggested == .again ? th.warning : th.success
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("系統建議：\(suggested.rawValue)（\(intervalDesc)）")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(th.textPrimary)
                            if hintLevel > 0 && result.accuracyPercent >= 85 {
                                Text("本次有使用提示，建議先於明天再複習一次。")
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
                                GoogleIconLabel(title: "手動標記通過", icon: "gicon_thumb_up", size: 15)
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
            }
        }
    }

    // MARK: - Quiet Self-Check Section

    private func quietCheckSection(for word: VocabWord, theme th: AppThemePalette) -> some View {
        VStack(spacing: 10) {
            if !quietRevealedAnswer {
                Button {
                    AppHaptics.selection()
                    withAnimation {
                        quietRevealedAnswer = true
                    }
                } label: {
                    Text("靜音模式：默想後查看答案")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(th.primary)
                        .foregroundColor(.white)
                        .cornerRadius(14)
                }
                .buttonStyle(.plain)
                .padding(.horizontal)
            } else {
                HStack(spacing: 8) {
                    ForEach(ReviewRating.allCases, id: \.rawValue) { rating in
                        Button {
                            AppHaptics.lightTap()
                            store.submitReinforceReview(for: word, rating: rating)
                        } label: {
                            VStack(spacing: 2) {
                                Text(rating.rawValue)
                                    .font(.caption.weight(.bold))
                                Text(rating.hint)
                                    .font(.caption2)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(colorForRating(rating, theme: th).opacity(0.16))
                            .foregroundColor(colorForRating(rating, theme: th))
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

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

    private func colorForRating(_ rating: ReviewRating, theme th: AppThemePalette) -> Color {
        switch rating {
        case .again: return th.danger
        case .hard: return th.warning
        case .good: return th.primary
        case .easy: return th.success
        }
    }
}
