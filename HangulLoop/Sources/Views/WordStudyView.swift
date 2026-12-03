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

                if store.isStudyBatchCompleted {
                    batchCompletedView
                } else if let word = store.currentStudyWord {
                    ScrollView {
                        studyCard(for: word)
                    }
                    bottomControls
                } else {
                    Spacer()
                    Text("目前分類沒有單字可學習")
                        .foregroundColor(.secondary)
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
            HStack {
                Menu {
                    ForEach(store.categories, id: \.self) { cat in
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

                if !store.studyBatch.isEmpty && !store.isStudyBatchCompleted {
                    Text("本組進度 \(store.studyBatchIndex + 1) / \(store.studyBatch.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.accentColor)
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
                ProgressView(
                    value: Double(store.isStudyBatchCompleted ? store.studyBatch.count : store.studyBatchIndex + 1),
                    total: Double(store.studyBatch.count)
                )
                .tint(.accentColor)
            }
        }
        .padding(.horizontal)
        .padding(.top, 6)
    }

    private func studyCard(for word: VocabWord) -> some View {
        VStack(spacing: 0) {
            // 上半部：韓文文字區（點擊播放語音並顯示羅馬拼音，與翻面區明確分離防止誤觸）
            Button {
                speech.speak(word.korean, rate: store.settings.ttsRate)
                withAnimation(.easeInOut(duration: 0.15)) {
                    showRomanization = true
                }
            } label: {
                VStack(spacing: 10) {
                    HStack {
                        Text(word.category)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.14))
                            .foregroundColor(.accentColor)
                            .cornerRadius(6)
                        Spacer()
                        Label("點字聽音＋拼音", systemImage: "speaker.wave.2.fill")
                            .font(.caption2.weight(.medium))
                            .foregroundColor(.accentColor)
                    }

                    Spacer(minLength: 12)

                    Text(word.korean)
                        .font(.system(size: 48, weight: .bold))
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
                .frame(maxWidth: .infinity, minHeight: 195)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()
                .padding(.horizontal, 14)

            // 下半部：文字以外的卡片區域（點擊翻面顯示中文意思）
            VStack(spacing: 12) {
                if isFlipped {
                    Text(word.meaning)
                        .font(.title.weight(.bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)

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
            .frame(maxWidth: .infinity, minHeight: 170)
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
                            Text(item.korean)
                                .font(.headline)
                            Spacer()
                            Text(item.meaning)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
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
