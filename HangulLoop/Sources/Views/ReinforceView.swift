import SwiftUI

struct ReinforceView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    @State private var hintLevel: Int = 0
    @State private var quietRevealedAnswer: Bool = false

    var body: some View {
        NavigationView {
            VStack(spacing: 10) {
                headerControls

                if store.isBatchDrillFinished {
                    batchDrillDoneView
                } else if let word = store.currentReinforceWord {
                    ScrollView {
                        VStack(spacing: 14) {
                            promptCard(for: word)

                            if store.settings.quietSelfCheckMode {
                                quietCheckSection(for: word)
                            } else {
                                spokenCheckSection(for: word)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                } else {
                    Spacer()
                    VStack(spacing: 10) {
                        Text(store.isVocabularyLoaded ? "目前篩選詞庫為空" : "正在載入分級詞庫…")
                            .font(.headline)
                        if store.isVocabularyLoaded {
                            Button("載入全部詞庫") {
                                store.settings.selectedLevel = "全部"
                                store.settings.selectedCategory = "全部"
                                store.rebuildReinforceQueue()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    Spacer()
                }
            }
            .navigationTitle("強化記憶練習")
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

    // MARK: - Header Controls

    private var headerControls: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Menu {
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
                    } label: {
                        Label(store.settings.selectedLevel, systemImage: "graduationcap")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.accentColor.opacity(0.14))
                            .foregroundColor(.accentColor)
                            .cornerRadius(8)
                    }

                    Menu {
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
                    } label: {
                        Label(store.reinforceScopeLabel, systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(8)
                    }

                    Menu {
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
                    } label: {
                        Label(store.settings.reinforcePromptMode.rawValue, systemImage: "text.bubble")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(8)
                    }

                    Button {
                        store.settings.quietSelfCheckMode.toggle()
                    } label: {
                        Label(
                            store.settings.quietSelfCheckMode ? "靜音自評中" : "開口測驗中",
                            systemImage: store.settings.quietSelfCheckMode ? "speaker.slash.fill" : "mic.fill"
                        )
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(store.settings.quietSelfCheckMode ? Color.orange.opacity(0.2) : Color.accentColor.opacity(0.15))
                        .foregroundColor(store.settings.quietSelfCheckMode ? .orange : .accentColor)
                        .cornerRadius(8)
                    }
                }
                .padding(.horizontal)
            }

            HStack {
                Text("本輪已完成：\(store.sessionReviewedCount)")
                Spacer()
                Text("待複習：\(store.dueCount)")
                Spacer()
                Text("已熟記：\(store.masteredCount)/\(store.allWords.count)")
            }
            .font(.caption)
            .foregroundColor(.secondary)
            .padding(.horizontal)
        }
        .padding(.top, 4)
    }

    // MARK: - Prompt Card

    private func promptCard(for word: VocabWord) -> some View {
        let prog = store.progress(for: word)
        let showKorean = store.shouldShowKoreanPrompt(for: word)
        let hasMatchedResult = speech.lastResult?.targetText == word.korean
        let revealFullAnswer = quietRevealedAnswer || hasMatchedResult || hintLevel >= 2

        return VStack(spacing: 12) {
            HStack(spacing: 6) {
                Text(showKorean ? "看韓文唸出" : "看中文唸韓文")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.14))
                    .foregroundColor(.accentColor)
                    .cornerRadius(6)

                Text("\(word.level) · \(word.category)")
                    .font(.caption2.weight(.medium))
                    .foregroundColor(.secondary)

                Spacer()

                if let best = prog.bestSpeakingAccuracy {
                    Text("最高 \(best)%")
                        .font(.caption2.weight(.medium))
                        .foregroundColor(.green)
                }

                Text(prog.masteryLabel)
                    .font(.caption.weight(.medium))
                    .foregroundColor(.secondary)
            }

            Spacer(minLength: 8)

            if showKorean {
                Text(word.korean)
                    .font(.system(size: 44, weight: .bold))
                    .multilineTextAlignment(.center)

                if revealFullAnswer {
                    Text(word.meaning)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.secondary)
                    if !word.definition.isEmpty {
                        Text(word.definition)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
            } else {
                Text(word.meaning)
                    .font(.system(size: 32, weight: .bold))
                    .multilineTextAlignment(.center)

                if hintLevel == 1 && !revealFullAnswer {
                    let firstChar = word.korean.first.map(String.init) ?? ""
                    Text("提示：\(firstChar)…（共 \(word.korean.count) 字）\(word.romanization.isEmpty ? "" : " · [\(word.romanization)]")")
                        .font(.subheadline)
                        .foregroundColor(.orange)
                }

                if revealFullAnswer {
                    Text(word.korean)
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.accentColor)
                }
            }

            if (hintLevel >= 1 && showKorean) || revealFullAnswer {
                if !word.romanization.isEmpty {
                    Text("[\(word.romanization)]")
                        .font(.subheadline.monospaced())
                        .foregroundColor(.secondary)
                }
                if !word.pronunciationNote.isEmpty {
                    Text(word.pronunciationNote)
                        .font(.caption)
                        .foregroundColor(.orange)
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
                        Label(hintLevel == 0 ? "偷看提示" : "看完整答案", systemImage: "eye")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }

                if showKorean || revealFullAnswer {
                    Button {
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        Label("聽標準音", systemImage: "speaker.wave.2.fill")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }
            }

            Spacer(minLength: 6)
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 220)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
        .padding(.horizontal)
    }

    // MARK: - Spoken Assessment Section

    private func spokenCheckSection(for word: VocabWord) -> some View {
        let showKorean = store.shouldShowKoreanPrompt(for: word)
        let allowAudioHint = showKorean || hintLevel >= 2 || speech.lastResult != nil

        return VStack(spacing: 12) {
            if !speech.supportsOnDeviceKoreanSTT && !store.settings.allowOnlineSpeechFallback {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .foregroundColor(.orange)
                    Text("裝置端離線韓語包尚未就緒，可錄音回放對比，或於設定查看下載引導。")
                        .font(.caption2)
                        .foregroundColor(.secondary)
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
                    HStack {
                        Image(systemName: suggested == .again ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                            .foregroundColor(suggested == .again ? .orange : .green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("系統判定：\(suggested.rawValue)（\(intervalDesc)）")
                                .font(.subheadline.weight(.bold))
                            if hintLevel > 0 && result.accuracyPercent >= 85 {
                                Text("本次有使用提示，先排明天複習一次鞏固記憶。")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                    }

                    Button {
                        store.submitReinforceReview(for: word, rating: suggested)
                    } label: {
                        Text(suggested == .again ? "確認排入重練，下一題 →" : "確認紀錄，下一題 →")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(suggested == .again ? .orange : .accentColor)

                    HStack(spacing: 10) {
                        Button {
                            speech.lastResult = nil
                            speech.statusMessage = nil
                            speech.errorMessage = nil
                        } label: {
                            Label("再重唸一次", systemImage: "arrow.counterclockwise")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)

                        if suggested == .again || suggested == .hard {
                            Button {
                                store.submitReinforceReview(for: word, rating: .good)
                            } label: {
                                Label("其實我唸對了（手動過關）", systemImage: "hand.thumbsup")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(14)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(14)
                .padding(.horizontal)
            }
        }
    }

    // MARK: - Quiet Self-Check Section

    private func quietCheckSection(for word: VocabWord) -> some View {
        VStack(spacing: 10) {
            if !quietRevealedAnswer {
                Button {
                    withAnimation {
                        quietRevealedAnswer = true
                    }
                } label: {
                    Text("靜音模式：默想後點我看答案")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)
            } else {
                HStack(spacing: 8) {
                    ForEach(ReviewRating.allCases, id: \.rawValue) { rating in
                        Button {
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
                            .background(colorForRating(rating).opacity(0.16))
                            .foregroundColor(colorForRating(rating))
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private var batchDrillDoneView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "flame.fill")
                .font(.system(size: 52))
                .foregroundColor(.orange)
            Text("本組強化特訓完成！")
                .font(.title2.weight(.bold))
            Text("這些單字已依照你的表現排入記憶曲線複習時間。")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            VStack(spacing: 10) {
                Button {
                    store.loadNextStudyBatch(prioritizeUnlearned: true)
                    store.selectedTab = 1
                } label: {
                    Label("回「單字學習」學下一組新單字", systemImage: "book.fill")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    store.rebuildReinforceQueue()
                } label: {
                    Label("繼續刷本級別記憶曲線", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 24)
            Spacer()
        }
    }

    private func colorForRating(_ rating: ReviewRating) -> Color {
        switch rating {
        case .again: return .red
        case .hard: return .orange
        case .good: return .blue
        case .easy: return .green
        }
    }
}
