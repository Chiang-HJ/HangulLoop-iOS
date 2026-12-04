import SwiftUI

enum AlphabetTabSection: String, CaseIterable, Identifiable {
    case chart = "40音表"
    case builder = "拼字積木"
    case rules = "收音變音"
    case quiz = "聽音測驗"

    var id: String { rawValue }
}

struct AlphabetView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    @State private var section: AlphabetTabSection = .chart
    @State private var selectedLetter: HangulLetter = HangulAlphabetData.basicConsonants[0]

    // 拼字積木狀態
    @State private var builderInitialIndex: Int = 0
    @State private var builderMedialIndex: Int = 0
    @State private var builderBatchimOptionIndex: Int = 0

    // 聽音辨字測驗狀態
    @State private var quizTarget: HangulLetter = HangulAlphabetData.allLetters[0]
    @State private var quizOptions: [HangulLetter] = []
    @State private var quizSelection: HangulLetter?
    @State private var quizStreak: Int = 0
    @State private var quizTotal: Int = 0
    @State private var quizCorrect: Int = 0

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Picker("學習模式", selection: $section) {
                    ForEach(AlphabetTabSection.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                ScrollView {
                    switch section {
                    case .chart:
                        chartContent
                    case .builder:
                        builderContent
                    case .rules:
                        rulesContent
                    case .quiz:
                        quizContent
                    }
                }
            }
            .navigationTitle("韓文 40 音")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if quizOptions.isEmpty {
                    nextQuizQuestion(autoPlay: false)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - 1. 40 音與寫字

    private var chartContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            SupertonicDownloadBanner()
                .padding(.horizontal)

            selectedLetterCard

            ForEach(HangulLetterCategory.allCases) { category in
                let items = HangulAlphabetData.allLetters.filter { $0.category == category }
                VStack(alignment: .leading, spacing: 8) {
                    Text(category.rawValue)
                        .font(.headline)
                        .padding(.horizontal)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 62), spacing: 8)], spacing: 8) {
                        ForEach(items) { letter in
                            Button {
                                selectedLetter = letter
                                speech.speak(letter.sampleSyllable, rate: store.settings.ttsRate)
                            } label: {
                                VStack(spacing: 2) {
                                    Text(letter.symbol)
                                        .font(.system(size: 24, weight: .bold))
                                    Text(letter.romanization)
                                        .font(.caption2)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.7)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(selectedLetter.id == letter.id ? Color.accentColor : Color(.secondarySystemBackground))
                                .foregroundColor(selectedLetter.id == letter.id ? .white : .primary)
                                .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .padding(.vertical, 12)
    }

    private var selectedLetterCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Button {
                    speech.speak(selectedLetter.sampleSyllable, rate: store.settings.ttsRate)
                } label: {
                    VStack(spacing: 2) {
                        Text(selectedLetter.symbol)
                            .font(.system(size: 46, weight: .bold))
                            .foregroundColor(.primary)
                        HStack(spacing: 3) {
                            Image(systemName: "speaker.wave.2.fill")
                            Text(selectedLetter.sampleSyllable)
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.accentColor)
                    }
                    .frame(width: 86, height: 86)
                    .background(Color(.tertiarySystemBackground))
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(selectedLetter.letterName)
                            .font(.headline)
                        Text("[\(selectedLetter.romanization)]")
                            .font(.subheadline.monospaced())
                            .foregroundColor(.accentColor)
                    }
                    Text(selectedLetter.structureTip)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(selectedLetter.mandarinTip)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            HangulCanvasPad(
                character: selectedLetter.symbol,
                strokeGuide: selectedLetter.strokeGuide
            ) {
                speech.speak(selectedLetter.sampleSyllable, rate: store.settings.ttsRate)
            }

            HStack {
                Button {
                    moveSelectedLetter(offset: -1)
                } label: {
                    Label("上一個", systemImage: "chevron.left")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)

                Spacer()

                Button {
                    moveSelectedLetter(offset: 1)
                } label: {
                    HStack(spacing: 4) {
                        Text("下一個")
                        Image(systemName: "chevron.right")
                    }
                    .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
        .padding(.horizontal)
    }

    private func moveSelectedLetter(offset: Int) {
        let list = HangulAlphabetData.allLetters
        guard let idx = list.firstIndex(where: { $0.id == selectedLetter.id }) else { return }
        let nextIdx = (idx + offset + list.count) % list.count
        selectedLetter = list[nextIdx]
        speech.speak(selectedLetter.sampleSyllable, rate: store.settings.ttsRate)
    }

    // MARK: - 2. 拼字積木

    private var composedSyllable: String {
        let jong = HangulAlphabetData.batchimOptions[builderBatchimOptionIndex].jongIndex
        return HangulAnalyzer.composeSyllable(
            initialIndex: builderInitialIndex,
            medialIndex: builderMedialIndex,
            finalIndex: jong
        )
    }

    private var composedRomanization: String {
        let jong = HangulAlphabetData.batchimOptions[builderBatchimOptionIndex].jongIndex
        return HangulAnalyzer.approximateRomanization(
            initialIndex: builderInitialIndex,
            medialIndex: builderMedialIndex,
            finalIndex: jong
        )
    }

    private var builderContent: some View {
        let allConsonants = HangulAlphabetData.basicConsonants + HangulAlphabetData.doubleConsonants
        let allVowels = HangulAlphabetData.basicVowels + HangulAlphabetData.compoundVowels

        return VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 12) {
                HStack(spacing: 16) {
                    Button {
                        speech.speak(composedSyllable, rate: store.settings.ttsRate)
                    } label: {
                        Text(composedSyllable)
                            .font(.system(size: 64, weight: .bold))
                            .frame(width: 112, height: 112)
                            .background(Color.accentColor.opacity(0.14))
                            .foregroundColor(.accentColor)
                            .cornerRadius(18)
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("組合讀音：[\(composedRomanization)]")
                            .font(.headline.monospaced())
                        let initSym = HangulAnalyzer.choseong[builderInitialIndex]
                        let medSym = HangulAnalyzer.jungseong[builderMedialIndex]
                        let endLabel = HangulAlphabetData.batchimOptions[builderBatchimOptionIndex].label
                        Text("初聲 \(initSym) ＋ 中聲 \(medSym) ＋ \(endLabel)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text("點擊左側方塊字即可聽發音")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }

                SpeechCheckPanel(targetText: composedSyllable)
            }
            .padding(14)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(14)
            .padding(.horizontal)

            VStack(alignment: .leading, spacing: 8) {
                Text("1. 選初聲子音")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
                    ForEach(allConsonants.sorted(by: { $0.jamoIndex < $1.jamoIndex })) { item in
                        Button {
                            builderInitialIndex = item.jamoIndex
                            speech.speak(composedSyllable, rate: store.settings.ttsRate)
                        } label: {
                            Text(item.symbol)
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(builderInitialIndex == item.jamoIndex ? Color.accentColor : Color(.secondarySystemBackground))
                                .foregroundColor(builderInitialIndex == item.jamoIndex ? .white : .primary)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("2. 選中聲母音")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
                    ForEach(allVowels.sorted(by: { $0.jamoIndex < $1.jamoIndex })) { item in
                        Button {
                            builderMedialIndex = item.jamoIndex
                            speech.speak(composedSyllable, rate: store.settings.ttsRate)
                        } label: {
                            Text(item.symbol)
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(builderMedialIndex == item.jamoIndex ? Color.accentColor : Color(.secondarySystemBackground))
                                .foregroundColor(builderMedialIndex == item.jamoIndex ? .white : .primary)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("3. 選尾音收音 (받침)")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 6)], spacing: 6) {
                    ForEach(Array(HangulAlphabetData.batchimOptions.enumerated()), id: \.offset) { idx, option in
                        Button {
                            builderBatchimOptionIndex = idx
                            speech.speak(composedSyllable, rate: store.settings.ttsRate)
                        } label: {
                            Text(option.label)
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(builderBatchimOptionIndex == idx ? Color.accentColor : Color(.secondarySystemBackground))
                                .foregroundColor(builderBatchimOptionIndex == idx ? .white : .primary)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - 3. 收音與變音規則

    private var rulesContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("必懂 3 大變音規則（背單字前的關鍵橋樑）")
                .font(.headline)
                .padding(.horizontal)

            ForEach(HangulAlphabetData.soundChangeRules) { rule in
                VStack(alignment: .leading, spacing: 8) {
                    Text(rule.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.accentColor)
                    Text(rule.ruleSummary)
                        .font(.subheadline)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("拼寫：\(rule.exampleWritten) → 實際唸：\(rule.exampleSpoken)")
                                .font(.caption.weight(.semibold))
                            Text(rule.exampleMeaning)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button {
                            speech.speak(rule.exampleWritten, rate: store.settings.ttsRate)
                        } label: {
                            Label("聽發音", systemImage: "speaker.wave.2.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(14)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
                .padding(.horizontal)
            }

            Divider()
                .padding(.horizontal)

            Text("7 大收音（받침）字尾代表音")
                .font(.headline)
                .padding(.horizontal)

            ForEach(HangulAlphabetData.batchimRules) { rule in
                let wordOnly = rule.example.components(separatedBy: " ").first ?? rule.example
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(rule.consonants)
                            .font(.headline)
                        Spacer()
                        Text("代表音 \(rule.representative)")
                            .font(.subheadline.monospaced().weight(.bold))
                            .foregroundColor(.accentColor)
                    }
                    Text(rule.soundTip)
                        .font(.subheadline)
                    HStack {
                        Text("範例：\(rule.example) ＝ \(rule.exampleMeaning)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Button {
                            speech.speak(wordOnly, rate: store.settings.ttsRate)
                        } label: {
                            Label("聽示範", systemImage: "speaker.wave.2.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(14)
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - 4. 聽音辨字測驗

    private var quizContent: some View {
        VStack(spacing: 16) {
            HStack {
                Text("連對：\(quizStreak)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("答對率：\(quizTotal == 0 ? 0 : Int((Double(quizCorrect) / Double(quizTotal) * 100).rounded()))% (\(quizCorrect)/\(quizTotal))")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal)

            VStack(spacing: 12) {
                Text("聽聲音，選出正確的韓文字母")
                    .font(.headline)

                Button {
                    speech.speak(quizTarget.sampleSyllable, rate: store.settings.ttsRate)
                } label: {
                    Label("播放題目發音", systemImage: "speaker.wave.3.fill")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)

                Text("分類提示：\(quizTarget.category.shortTitle)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(16)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(14)
            .padding(.horizontal)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(quizOptions) { option in
                    Button {
                        handleQuizSelection(option)
                    } label: {
                        VStack(spacing: 4) {
                            Text(option.symbol)
                                .font(.system(size: 38, weight: .bold))
                            if quizSelection != nil {
                                Text("[\(option.romanization)] \(option.sampleSyllable)")
                                    .font(.caption)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        .background(quizButtonBackground(option))
                        .foregroundColor(quizButtonForeground(option))
                        .cornerRadius(14)
                    }
                    .disabled(quizSelection != nil)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)

            if let selected = quizSelection {
                VStack(spacing: 10) {
                    if selected.id == quizTarget.id {
                        Text("答對了！\(quizTarget.symbol) [\(quizTarget.romanization)] — \(quizTarget.mandarinTip)")
                            .font(.subheadline)
                            .foregroundColor(.green)
                    } else {
                        Text("正確答案是 \(quizTarget.symbol) [\(quizTarget.romanization)] — \(quizTarget.mandarinTip)")
                            .font(.subheadline)
                            .foregroundColor(.red)
                    }

                    Button {
                        nextQuizQuestion(autoPlay: true)
                    } label: {
                        Text("下一題")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
    }

    private func handleQuizSelection(_ option: HangulLetter) {
        quizSelection = option
        quizTotal += 1
        if option.id == quizTarget.id {
            quizCorrect += 1
            quizStreak += 1
        } else {
            quizStreak = 0
        }
    }

    private func nextQuizQuestion(autoPlay: Bool) {
        quizSelection = nil
        let all = HangulAlphabetData.allLetters
        let target = all.randomElement() ?? all[0]
        var pool = all.filter { $0.id != target.id && $0.category.isVowel == target.category.isVowel }.shuffled()
        if pool.count < 3 {
            pool = all.filter { $0.id != target.id }.shuffled()
        }
        let choices = ([target] + Array(pool.prefix(3))).shuffled()
        quizTarget = target
        quizOptions = choices
        if autoPlay {
            speech.speak(target.sampleSyllable, rate: store.settings.ttsRate)
        }
    }

    private func quizButtonBackground(_ option: HangulLetter) -> Color {
        guard let selected = quizSelection else {
            return Color(.secondarySystemBackground)
        }
        if option.id == quizTarget.id {
            return Color.green.opacity(0.22)
        }
        if option.id == selected.id {
            return Color.red.opacity(0.22)
        }
        return Color(.secondarySystemBackground)
    }

    private func quizButtonForeground(_ option: HangulLetter) -> Color {
        guard let selected = quizSelection else {
            return .primary
        }
        if option.id == quizTarget.id { return .green }
        if option.id == selected.id { return .red }
        return .secondary
    }
}
