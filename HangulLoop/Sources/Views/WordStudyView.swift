import SwiftUI

struct WordStudyView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    @State private var showRomanization = false
    @State private var isFlipped = false

    var body: some View {
        NavigationView {
            VStack(spacing: 12) {
                topHeader

                SupertonicDownloadBanner()
                    .padding(.horizontal)

                if store.isStudyBatchCompleted {
                    batchCompletedView
                } else if let word = store.currentStudyWord {
                    ScrollView {
                        studyCard(for: word)
                    }
                    bottomControls
                } else {
                    Spacer()
                    VStack(spacing: 10) {
                        Text(store.isVocabularyLoaded ? "目前篩選條件沒有可學習單字" : "正在載入完整分級單字庫…")
                            .foregroundColor(.secondary)
                        if store.isVocabularyLoaded {
                            Button("切回全部主題") {
                                store.settings.selectedCategory = "全部"
                                store.loadNextStudyBatch(prioritizeUnlearned: true)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    Spacer()
                }
            }
            .navigationTitle("單字學習")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: store.currentStudyWord?.id) { _ in
                showRomanization = false
                isFlipped = false
            }
        }
        .navigationViewStyle(.stack)
    }

    private var topHeader: some View {
        VStack(spacing: 8) {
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
                    ForEach(store.categoriesForSelectedLevel, id: \.self) { cat in
                        Button {
                            store.settings.selectedCategory = cat
                            store.loadNextStudyBatch(prioritizeUnlearned: true)
                        } label: {
                            if store.settings.selectedCategory == cat {
                                Label(cat, systemImage: "checkmark")
                            } else {
                                Text(cat)
                            }
                        }
                    }
                } label: {
                    Label(store.settings.selectedCategory, systemImage: "folder")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(8)
                }

                Spacer()

                Button {
                    store.loadNextStudyBatch(prioritizeUnlearned: true)
                } label: {
                    Label("換一組", systemImage: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }

            if !store.studyBatch.isEmpty {
                HStack {
                    ProgressView(
                        value: Double(store.isStudyBatchCompleted ? store.studyBatch.count : store.studyBatchIndex + 1),
                        total: Double(store.studyBatch.count)
                    )
                    .tint(.accentColor)

                    if !store.isStudyBatchCompleted {
                        Text("\(store.studyBatchIndex + 1)/\(store.studyBatch.count)")
                            .font(.caption.monospaced().weight(.semibold))
                            .foregroundColor(.accentColor)
                    }
                }
            }
        }
        .padding(.horizontal)
        .padding(.top, 6)
    }

    private func studyCard(for word: VocabWord) -> some View {
        VStack(spacing: 0) {
            // 上半部：韓文文字區（點擊播放語音並顯示羅馬拼音）
            Button {
                speech.speak(word.korean, rate: store.settings.ttsRate)
                withAnimation(.easeInOut(duration: 0.15)) {
                    showRomanization = true
                }
            } label: {
                VStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Text(word.level)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.15))
                            .foregroundColor(.accentColor)
                            .cornerRadius(5)
                        Text(word.category)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color(.tertiarySystemBackground))
                            .foregroundColor(.secondary)
                            .cornerRadius(5)
                        Spacer()
                        Label("點字聽音＋拼音", systemImage: "speaker.wave.2.fill")
                            .font(.caption2.weight(.medium))
                            .foregroundColor(.accentColor)
                    }

                    Spacer(minLength: 10)

                    Text(word.korean)
                        .font(.system(size: 44, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)

                    if showRomanization {
                        VStack(spacing: 4) {
                            if !word.romanization.isEmpty {
                                Text("[\(word.romanization)]")
                                    .font(.title3.monospaced().weight(.medium))
                                    .foregroundColor(.accentColor)
                            }
                            if !word.pronunciationNote.isEmpty {
                                Text(word.pronunciationNote)
                                    .font(.caption)
                                    .foregroundColor(.orange)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .transition(.opacity)
                    } else {
                        Text("（點擊上方韓文可聽發音並顯示羅馬拼音）")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer(minLength: 8)
                }
                .padding(18)
                .frame(maxWidth: .infinity, minHeight: 190)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()
                .padding(.horizontal, 14)

            // 下半部：文字以外的卡片區域（點擊翻面顯示中文意思、釋義與例句）
            VStack(spacing: 12) {
                if isFlipped {
                    Text(word.meaning)
                        .font(.title2.weight(.bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)

                    if !word.definition.isEmpty {
                        Text("釋義：\(word.definition)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if store.settings.showExample && !word.exampleKorean.isEmpty {
                        VStack(spacing: 6) {
                            Text(word.exampleKorean)
                                .font(.body.weight(.medium))
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.center)
                            if !word.exampleMeaning.isEmpty {
                                Text(word.exampleMeaning)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            Button {
                                speech.speak(word.exampleKorean, rate: store.settings.ttsRate)
                            } label: {
                                Label("朗讀例句", systemImage: "speaker.wave.2")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(Color(.tertiarySystemBackground))
                        .cornerRadius(10)
                    }
                } else {
                    Spacer(minLength: 18)
                    Image(systemName: "hand.tap")
                        .font(.title3)
                        .foregroundColor(.secondary)
                    Text("點擊此區翻面看中文意思")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.secondary)
                    Spacer(minLength: 18)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 180)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isFlipped.toggle()
                }
            }
        }
        .background(Color(.secondarySystemBackground))
        .cornerRadius(18)
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    private var bottomControls: some View {
        HStack(spacing: 10) {
            Button {
                store.moveToPreviousStudyCard()
            } label: {
                Label("上一張", systemImage: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)
            .disabled(store.studyBatchIndex == 0)

            Button {
                store.markCurrentWordStudiedAndAdvance()
            } label: {
                HStack(spacing: 6) {
                    Text(store.studyBatchIndex + 1 == store.studyBatch.count ? "完成這組學習" : "記住了，下一個")
                    Image(systemName: "chevron.right")
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal)
        .padding(.bottom, 10)
    }

    private var batchCompletedView: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.green)
                    .padding(.top, 12)

                Text("這組 \(store.studyBatch.count) 個單字學習完成！")
                    .font(.title3.weight(.bold))

                VStack(spacing: 8) {
                    ForEach(store.studyBatch) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.korean)
                                    .font(.headline)
                                Text("[\(item.romanization)]")
                                    .font(.caption2.monospaced())
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text(item.meaning)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.trailing)
                            Button {
                                speech.speak(item.korean, rate: store.settings.ttsRate)
                            } label: {
                                Image(systemName: "speaker.wave.2.fill")
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(10)
                    }
                }
                .padding(.horizontal)

                VStack(spacing: 10) {
                    Button {
                        store.startBatchReinforce(words: store.studyBatch)
                    } label: {
                        Label("馬上用這 \(store.studyBatch.count) 個字強化記憶（開口測驗）", systemImage: "mic.fill")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        store.loadNextStudyBatch(prioritizeUnlearned: true)
                    } label: {
                        Label("繼續學下一組 \(store.settings.studyBatchSize) 個新單字", systemImage: "arrow.right.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        store.replayCurrentStudyBatch()
                    } label: {
                        Label("再瀏覽一次這組", systemImage: "arrow.counterclockwise")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.horizontal)
            }
            .padding(.bottom, 20)
        }
    }
}
