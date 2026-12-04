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
    @EnvironmentObject private var audioBook: WordAudioBookPlayer

    @State private var topic: BasicFoundationTopic = .hangul
    @State private var section: AlphabetTabSection = .chart
    @State private var showStructureGuide: Bool = false
    @State private var selectedLetter: HangulLetter = HangulAlphabetData.basicConsonants[0]
    @State private var lastAutoSpokenKey: String = ""
    @State private var lastAutoSpokenAt: Date = .distantPast

    // 數字時間組合互動狀態
    @State private var interactiveHour: Int = 3
    @State private var interactiveMinute: Int = 25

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
        let th = store.theme

        NavigationView {
            ZStack {
                th.background.ignoresSafeArea()

                VStack(spacing: 0) {
                    topicSelectorBar(theme: th)

                    if topic == .hangul {
                        Picker("學習模式", selection: $section) {
                            ForEach(AlphabetTabSection.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                    }

                    ScrollView(showsIndicators: false) {
                        switch topic {
                        case .hangul:
                            switch section {
                            case .chart:
                                chartContent(theme: th)
                            case .builder:
                                builderContent(theme: th)
                            case .rules:
                                rulesContent(theme: th)
                            case .quiz:
                                quizContent(theme: th)
                            }
                        case .numbers:
                            numbersContent(theme: th)
                        case .counters:
                            foundationPhraseList(
                                items: BasicFoundationData.counters,
                                introTitle: "韓國量詞必記規律",
                                introBody: "物品數量多搭固有詞數字（一個、兩個…），樓層與韓元金額則搭漢字詞數字。點擊任意卡片即可播放例句。",
                                theme: th
                            )
                        case .timeCalendar:
                            foundationPhraseList(
                                items: BasicFoundationData.timeAndCalendar,
                                introTitle: "星期、月份與四季",
                                introBody: "星期直接聯想漢字「月火水木金土日＋요일」，6 月 (유월) 與 10 月 (시월) 會省略尾音。",
                                theme: th
                            )
                        case .particles:
                            foundationPhraseList(
                                items: BasicFoundationData.particles,
                                introTitle: "看懂韓文句子的關鍵助詞",
                                introBody: "助詞會依照前面名詞「有沒有尾音收音」切換兩種型態，是構成所有初級句子的骨架。",
                                theme: th
                            )
                        case .pronounsPoliteness:
                            foundationPhraseList(
                                items: BasicFoundationData.pronounsAndPoliteness,
                                introTitle: "代名詞與三階敬語",
                                introBody: "對陌生人、店員與長輩保持禮貌「-요 體」，且盡量用職稱或「名字＋씨」取代直接喊「你」。",
                                theme: th
                            )
                        case .starterPhrases:
                            foundationPhraseList(
                                items: BasicFoundationData.starterPhrases,
                                introTitle: "高頻實用萬用句型",
                                introBody: "背下句尾固定語塊，只要替換開頭的名詞或動詞詞幹就能立刻套用表達。",
                                theme: th
                            )
                        }
                    }
                }
            }
            .navigationTitle("基礎學習")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if quizOptions.isEmpty {
                    nextQuizQuestion(autoPlay: false)
                }
                autoPlayVisibleCard()
            }
            .onChange(of: store.selectedTab) { newTab in
                if newTab == LearningStore.Tab.alphabet.rawValue {
                    autoPlayVisibleCard()
                }
            }
            .onChange(of: topic) { _ in
                autoPlayVisibleCard()
            }
            .onChange(of: section) { _ in
                autoPlayVisibleCard()
            }
        }
        .navigationViewStyle(.stack)
    }

    private func autoPlayVisibleCard() {
        guard store.settings.autoPlayOnStudyCardAdvance,
              !audioBook.isPlaying,
              store.selectedTab == LearningStore.Tab.alphabet.rawValue,
              topic == .hangul else {
            return
        }
        let spokenTarget: String
        switch section {
        case .chart:
            spokenTarget = selectedLetter.sampleSyllable
        case .builder:
            spokenTarget = composedSyllable
        case .quiz:
            spokenTarget = quizTarget.sampleSyllable
        case .rules:
            return
        }
        let now = Date()
        let key = "\(section.rawValue)|\(spokenTarget)"
        if lastAutoSpokenKey == key && now.timeIntervalSince(lastAutoSpokenAt) < 0.6 {
            return
        }
        lastAutoSpokenKey = key
        lastAutoSpokenAt = now
        speech.speak(spokenTarget, rate: store.settings.ttsRate, preferBundled40Pack: true)
    }

    // MARK: - 1. 40 音與寫字

    private func chartContent(theme th: AppThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            chartEditorialMasthead(theme: th)
            structureConceptCard(theme: th)
            selectedLetterCard(theme: th)

            ForEach(HangulLetterCategory.allCases) { category in
                alphabetCategorySection(for: category, theme: th)
            }
        }
        .padding(.vertical, 12)
    }

    private func chartEditorialMasthead(theme th: AppThemePalette) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("40 音圖鑑與真人發音")
                    .font(th.editorialHeadingFont(size: 18, weight: .bold))
                    .foregroundColor(th.textPrimary)
                Text("已啟用世宗學堂真人老師原聲 · 49 音")
                    .font(th.indexTagFont(size: 11, weight: .semibold))
                    .foregroundColor(th.success)
            }
            Spacer()
            EditorialIssueBadge(
                text: "總覽圖鑑",
                theme: th,
                tint: th.primary,
                softFill: th.accentSoft
            )
        }
        .padding(.horizontal)
    }

    private func alphabetCategorySection(for category: HangulLetterCategory, theme th: AppThemePalette) -> some View {
        let items = HangulAlphabetData.allLetters.filter { $0.category == category }

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(category.rawValue)
                    .font(th.editorialHeadingFont(size: 17, weight: .bold))
                    .foregroundColor(th.textPrimary)
                Spacer()
                Text("\(items.count) 音")
                    .font(th.indexTagFont(size: 11, weight: .semibold))
                    .foregroundColor(category.isVowel ? th.primary : th.accent)
            }
            .padding(.horizontal)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 62), spacing: 8)], spacing: 8) {
                ForEach(items) { letter in
                    alphabetLetterTile(for: letter, theme: th)
                }
            }
            .padding(.horizontal)
        }
    }

    private func alphabetLetterTile(for letter: HangulLetter, theme th: AppThemePalette) -> some View {
        let isSelected = selectedLetter.id == letter.id
        let fillColor: Color = isSelected ? th.primary : th.card
        let strokeColor: Color = isSelected ? (th.isEditorial ? th.inkBorder : th.primary) : th.inkBorder
        let strokeWidth: CGFloat = isSelected ? 1.5 : th.tileLineWidth
        let tileShadow: Color = (th.isEditorial && isSelected) ? th.editorialShadowColor : Color.clear
        let shadowOffset: CGFloat = (th.isEditorial && isSelected) ? 2 : 0
        let tileShape = RoundedRectangle(cornerRadius: th.tileRadius, style: .continuous)

        return Button {
            AppHaptics.selection()
            selectedLetter = letter
            speech.speak(letter.sampleSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
        } label: {
            VStack(spacing: 2) {
                Text(letter.symbol)
                    .font(.system(size: 24, weight: .bold))
                Text("[\(letter.romanization)]")
                    .font(th.indexTagFont(size: 10, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                tileShape
                    .fill(fillColor)
                    .shadow(color: tileShadow, radius: 0, x: shadowOffset, y: shadowOffset)
            )
            .foregroundColor(isSelected ? .white : th.textPrimary)
            .overlay(tileShape.stroke(strokeColor, lineWidth: strokeWidth))
        }
        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
    }

    private func selectedLetterCard(theme th: AppThemePalette) -> some View {
        let isVowel = selectedLetter.category.isVowel
        let tagTint = isVowel ? th.primary : th.accent
        let tagBg = isVowel ? th.accentSoft : th.slateSoft

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Button {
                    AppHaptics.lightTap()
                    speech.speak(selectedLetter.sampleSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
                } label: {
                    VStack(spacing: 3) {
                        Text(selectedLetter.symbol)
                            .font(.system(size: 46, weight: .black))
                            .foregroundColor(th.textPrimary)
                        HStack(spacing: 4) {
                            GoogleIcon(name: "gicon_volume_up", size: 12, color: th.primary)
                            Text(selectedLetter.sampleSyllable)
                        }
                        .font(th.indexTagFont(size: 11, weight: .bold))
                        .foregroundColor(th.primary)
                    }
                    .frame(width: 90, height: 90)
                    .editorialStampSurface(
                        theme: th,
                        background: th.accentSoft,
                        foreground: th.textPrimary,
                        cornerRadius: 14,
                        showShadow: th.isEditorial
                    )
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        EditorialIssueBadge(
                            text: isVowel ? "母音 · 元音" : "子音 · 輔音",
                            theme: th,
                            tint: tagTint,
                            softFill: tagBg
                        )
                        Text("真人原聲")
                            .font(th.indexTagFont(size: 10, weight: .bold))
                            .foregroundColor(th.success)
                    }

                    HStack(spacing: 8) {
                        Text(selectedLetter.letterName)
                            .font(th.editorialHeadingFont(size: 18, weight: .bold))
                            .foregroundColor(th.textPrimary)
                        Text("[\(selectedLetter.romanization)]")
                            .font(th.indexTagFont(size: 14, weight: .bold))
                            .foregroundColor(th.primary)
                    }
                    Text(selectedLetter.structureTip)
                        .font(.caption)
                        .foregroundColor(th.textSecondary)
                    Text(selectedLetter.mandarinTip)
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !selectedLetter.memoryTip.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    GoogleIconLabel(title: "字形與聲音記憶法", icon: "gicon_lightbulb", size: 14)
                        .font(.caption.weight(.bold))
                        .foregroundColor(th.warning)
                    Text(selectedLetter.memoryTip)
                        .font(.caption)
                        .foregroundColor(th.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                        .fill(th.warningSoft)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                        .stroke(th.warning.opacity(0.35), lineWidth: 1)
                )
            }

            EditorialRuleDivider(theme: th)

            HangulCanvasPad(
                character: selectedLetter.symbol,
                strokeGuide: selectedLetter.strokeGuide
            ) {
                speech.speak(selectedLetter.sampleSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
            }

            HStack {
                Button {
                    moveSelectedLetter(offset: -1)
                } label: {
                    GoogleIconLabel(title: "上一個", icon: "gicon_chevron_left", size: 15)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .editorialCard(theme: th, cornerRadius: 9, backgroundColor: th.cardAlt, elevated: false)
                        .foregroundColor(th.textPrimary)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))

                Spacer()

                Button {
                    moveSelectedLetter(offset: 1)
                } label: {
                    HStack(spacing: 4) {
                        Text("下一個")
                        GoogleIcon(name: "gicon_chevron_right", size: 15)
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .editorialCard(theme: th, cornerRadius: 9, backgroundColor: th.cardAlt, elevated: false)
                    .foregroundColor(th.textPrimary)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
            }
        }
        .padding(15)
        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
        .padding(.horizontal)
    }

    private func moveSelectedLetter(offset: Int) {
        let list = HangulAlphabetData.allLetters
        guard let idx = list.firstIndex(where: { $0.id == selectedLetter.id }) else { return }
        let nextIdx = (idx + offset + list.count) % list.count
        selectedLetter = list[nextIdx]
        speech.speak(selectedLetter.sampleSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
    }

    private func structureConceptCard(theme th: AppThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                AppHaptics.selection()
                withAnimation(.easeInOut(duration: 0.2)) {
                    showStructureGuide.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    GoogleIcon(name: "gicon_menu_book", size: 17, color: th.primary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("先看懂 40 音結構：子音(輔音) 19 ＋ 母音(元音) 21")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(th.textPrimary)
                        Text("台灣常說的「母音」就是「元音」，「子音」就是「輔音」")
                            .font(.caption2)
                            .foregroundColor(th.textSecondary)
                    }
                    Spacer()
                    GoogleIcon(
                        name: showStructureGuide ? "gicon_chevron_up" : "gicon_chevron_down",
                        size: 16,
                        color: th.textSecondary
                    )
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showStructureGuide {
                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("1. 兩大分類：子音（輔音）vs 母音（元音）")
                        .font(.caption.weight(.bold))
                        .foregroundColor(th.primary)
                    Text("• 母音／元音（21 個 ＝ 10 基本 ＋ 11 複合）：決定「啊、哦、歐、烏、依」等開口共鳴，由「天(太陽點) ・ 地(ㅡ) ・ 人(ㅣ)」組合。")
                        .font(.caption)
                        .foregroundColor(th.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("• 子音／輔音（19 個 ＝ 14 基本 ＋ 5 雙子音）：決定氣流從牙齒、舌頭或雙唇怎麼阻斷吐氣。韓文字方塊永遠要「子音在前、母音在後」，純母音發音時就放無聲的 ㅇ 當佔位。")
                        .font(.caption)
                        .foregroundColor(th.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("2. 關鍵區分：平音 vs 激音(強噴氣) vs 緊音(憋氣重唸)（可點擊對比）")
                        .font(.caption.weight(.bold))
                        .foregroundColor(th.primary)

                    ForEach(HangulAlphabetData.consonantContrasts) { row in
                        HStack(spacing: 8) {
                            Text(row.groupName)
                                .font(.caption2.weight(.medium))
                                .foregroundColor(th.textSecondary)
                                .frame(width: 72, alignment: .leading)

                            contrastChip(label: "平 \(row.plain)", spoken: row.plain, color: th.textPrimary, theme: th)
                            if let asp = row.aspirated {
                                contrastChip(label: "激 \(asp)", spoken: asp, color: th.warning, theme: th)
                            } else {
                                Spacer(minLength: 0)
                            }
                            contrastChip(label: "緊 \(row.tense)", spoken: row.tense, color: th.primary, theme: th)
                        }
                    }
                }
            }
        }
        .padding(13)
        .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
        .padding(.horizontal)
    }

    private func contrastChip(label: String, spoken: String, color: Color, theme th: AppThemePalette) -> some View {
        Button {
            AppHaptics.lightTap()
            speech.speak(spoken, rate: store.settings.ttsRate, preferBundled40Pack: true)
        } label: {
            HStack(spacing: 3) {
                GoogleIcon(name: "gicon_volume_up", size: 11, color: color)
                Text(label)
                    .font(.caption.weight(.bold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(th.cardAlt)
            .foregroundColor(color)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(th.isEditorial ? th.subtleRule : Color.clear, lineWidth: 1)
            )
            .cornerRadius(8)
        }
        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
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

    private func builderContent(theme th: AppThemePalette) -> some View {
        let allConsonants = HangulAlphabetData.basicConsonants + HangulAlphabetData.doubleConsonants
        let allVowels = HangulAlphabetData.basicVowels + HangulAlphabetData.compoundVowels

        return VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 12) {
                HStack(spacing: 16) {
                    Button {
                        speech.speak(composedSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
                    } label: {
                        Text(composedSyllable)
                            .font(.system(size: 64, weight: .black))
                            .frame(width: 112, height: 112)
                            .editorialStampSurface(
                                theme: th,
                                background: th.accentSoft,
                                foreground: th.primary,
                                cornerRadius: 16,
                                showShadow: th.isEditorial
                            )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                    VStack(alignment: .leading, spacing: 6) {
                        Text("組合讀音：[\(composedRomanization)]")
                            .font(th.indexTagFont(size: 16, weight: .bold))
                            .foregroundColor(th.textPrimary)
                        let initSym = HangulAnalyzer.choseong[builderInitialIndex]
                        let medSym = HangulAnalyzer.jungseong[builderMedialIndex]
                        let endLabel = HangulAlphabetData.batchimOptions[builderBatchimOptionIndex].label
                        Text("初聲 \(initSym) ＋ 中聲 \(medSym) ＋ \(endLabel)")
                            .font(.subheadline)
                            .foregroundColor(th.textSecondary)
                        Text("點擊左側方塊字可聽發音")
                            .font(.caption)
                            .foregroundColor(th.textSecondary)
                    }
                    Spacer()
                }

                SpeechCheckPanel(targetText: composedSyllable, preferBundled40Pack: true)
            }
            .padding(14)
            .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
            .padding(.horizontal)

            VStack(alignment: .leading, spacing: 8) {
                Text("1. 選初聲子音")
                    .font(th.editorialHeadingFont(size: 15, weight: .bold))
                    .foregroundColor(th.textPrimary)
                    .padding(.horizontal)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
                    ForEach(allConsonants.sorted(by: { $0.jamoIndex < $1.jamoIndex })) { item in
                        let isSel = builderInitialIndex == item.jamoIndex
                        Button {
                            builderInitialIndex = item.jamoIndex
                            speech.speak(composedSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
                        } label: {
                            Text(item.symbol)
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isSel ? th.accent : th.card)
                                .foregroundColor(isSel ? .white : th.textPrimary)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(th.inkBorder, lineWidth: isSel ? 1.5 : th.tileLineWidth))
                                .cornerRadius(8)
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }
                }
                .padding(.horizontal)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("2. 選中聲母音")
                    .font(th.editorialHeadingFont(size: 15, weight: .bold))
                    .foregroundColor(th.textPrimary)
                    .padding(.horizontal)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 6)], spacing: 6) {
                    ForEach(allVowels.sorted(by: { $0.jamoIndex < $1.jamoIndex })) { item in
                        let isSel = builderMedialIndex == item.jamoIndex
                        Button {
                            builderMedialIndex = item.jamoIndex
                            speech.speak(composedSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
                        } label: {
                            Text(item.symbol)
                                .font(.title3.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isSel ? th.primary : th.card)
                                .foregroundColor(isSel ? .white : th.textPrimary)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(th.inkBorder, lineWidth: isSel ? 1.5 : th.tileLineWidth))
                                .cornerRadius(8)
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }
                }
                .padding(.horizontal)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("3. 選尾音收音 (받침)")
                    .font(th.editorialHeadingFont(size: 15, weight: .bold))
                    .foregroundColor(th.textPrimary)
                    .padding(.horizontal)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 6)], spacing: 6) {
                    ForEach(Array(HangulAlphabetData.batchimOptions.enumerated()), id: \.offset) { idx, option in
                        let isSel = builderBatchimOptionIndex == idx
                        Button {
                            builderBatchimOptionIndex = idx
                            speech.speak(composedSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
                        } label: {
                            Text(option.label)
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(isSel ? th.primary : th.card)
                                .foregroundColor(isSel ? .white : th.textPrimary)
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(th.inkBorder, lineWidth: isSel ? 1.5 : th.tileLineWidth))
                                .cornerRadius(8)
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - 3. 收音與變音規則

    private func rulesContent(theme th: AppThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("常見變音規則")
                .font(th.editorialHeadingFont(size: 18, weight: .bold))
                .foregroundColor(th.textPrimary)
                .padding(.horizontal)

            ForEach(HangulAlphabetData.soundChangeRules) { rule in
                VStack(alignment: .leading, spacing: 8) {
                    Text(rule.title)
                        .font(th.editorialHeadingFont(size: 15, weight: .bold))
                        .foregroundColor(th.primary)
                    Text(rule.ruleSummary)
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("拼寫：\(rule.exampleWritten) → 讀音：\(rule.exampleSpoken)")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(th.textPrimary)
                            Text(rule.exampleMeaning)
                                .font(.caption2)
                                .foregroundColor(th.textSecondary)
                        }
                        Spacer()
                        Button {
                            speech.speak(rule.exampleWritten, rate: store.settings.ttsRate, preferBundled40Pack: true)
                        } label: {
                            GoogleIconLabel(title: "聽發音", icon: "gicon_volume_up", size: 14)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(th.accentSoft))
                                .foregroundColor(th.primary)
                                .overlay(
                                    Capsule().stroke(th.isEditorial ? th.primary.opacity(0.4) : Color.clear, lineWidth: 1)
                                )
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }
                }
                .padding(14)
                .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
                .padding(.horizontal)
            }

            EditorialRuleDivider(theme: th)
                .padding(.horizontal)

            Text("7 大收音（받침）代表音")
                .font(th.editorialHeadingFont(size: 18, weight: .bold))
                .foregroundColor(th.textPrimary)
                .padding(.horizontal)

            ForEach(HangulAlphabetData.batchimRules) { rule in
                let wordOnly = rule.example.components(separatedBy: " ").first ?? rule.example
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(rule.consonants)
                            .font(.headline)
                            .foregroundColor(th.textPrimary)
                        Spacer()
                        EditorialIssueBadge(
                            text: "代表音 \(rule.representative)",
                            theme: th,
                            tint: th.accent,
                            softFill: th.slateSoft
                        )
                    }
                    Text(rule.soundTip)
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                    HStack {
                        Text("範例：\(rule.example)（\(rule.exampleMeaning)）")
                            .font(.caption)
                            .foregroundColor(th.textSecondary)
                        Spacer()
                        Button {
                            speech.speak(wordOnly, rate: store.settings.ttsRate, preferBundled40Pack: true)
                        } label: {
                            GoogleIconLabel(title: "聽示範", icon: "gicon_volume_up", size: 14)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(th.accentSoft))
                                .foregroundColor(th.primary)
                                .overlay(
                                    Capsule().stroke(th.isEditorial ? th.primary.opacity(0.4) : Color.clear, lineWidth: 1)
                                )
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }
                }
                .padding(14)
                .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 12)
    }

    // MARK: - 4. 聽音辨字測驗

    private func quizContent(theme th: AppThemePalette) -> some View {
        VStack(spacing: 16) {
            HStack {
                Text("STREAK · \(quizStreak)")
                    .font(th.indexTagFont(size: 12, weight: .bold))
                    .foregroundColor(th.primary)
                Spacer()
                Text("答對率：\(quizTotal == 0 ? 0 : Int((Double(quizCorrect) / Double(quizTotal) * 100).rounded()))% (\(quizCorrect)/\(quizTotal))")
                    .font(th.indexTagFont(size: 12, weight: .medium))
                    .foregroundColor(th.textSecondary)
            }
            .padding(.horizontal)

            VStack(spacing: 12) {
                Text("聽聲音選出對應的韓文字母")
                    .font(th.editorialHeadingFont(size: 17, weight: .bold))
                    .foregroundColor(th.textPrimary)

                Button {
                    speech.speak(quizTarget.sampleSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
                } label: {
                    GoogleIconLabel(title: "播放題目發音", icon: "gicon_volume_up", size: 19)
                        .font(.title3.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .editorialStampSurface(
                            theme: th,
                            background: th.primary,
                            foreground: .white,
                            cornerRadius: 12,
                            showShadow: th.isEditorial
                        )
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

                Text("分類提示：\(quizTarget.category.shortTitle)")
                    .font(.caption)
                    .foregroundColor(th.textSecondary)
            }
            .padding(16)
            .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
            .padding(.horizontal)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(quizOptions) { option in
                    Button {
                        handleQuizSelection(option)
                    } label: {
                        VStack(spacing: 4) {
                            Text(option.symbol)
                                .font(.system(size: 38, weight: .black))
                            if quizSelection != nil {
                                Text("[\(option.romanization)] \(option.sampleSyllable)")
                                    .font(th.indexTagFont(size: 11, weight: .medium))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        .editorialCard(
                            theme: th,
                            cornerRadius: th.cardCornerRadius,
                            backgroundColor: quizButtonBackground(option, theme: th),
                            elevated: true
                        )
                        .foregroundColor(quizButtonForeground(option, theme: th))
                    }
                    .disabled(quizSelection != nil)
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                }
            }
            .padding(.horizontal)

            if let selected = quizSelection {
                VStack(spacing: 10) {
                    if selected.id == quizTarget.id {
                        Text("答對：\(quizTarget.symbol) [\(quizTarget.romanization)] — \(quizTarget.mandarinTip)")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(th.success)
                    } else {
                        Text("正確答案為 \(quizTarget.symbol) [\(quizTarget.romanization)] — \(quizTarget.mandarinTip)")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(th.danger)
                    }

                    Button {
                        nextQuizQuestion(autoPlay: true)
                    } label: {
                        Text("下一題")
                            .font(.headline)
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
            AppHaptics.lightTap()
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
            speech.speak(target.sampleSyllable, rate: store.settings.ttsRate, preferBundled40Pack: true)
        }
    }

    private func quizButtonBackground(_ option: HangulLetter, theme th: AppThemePalette) -> Color {
        guard let selected = quizSelection else {
            return th.card
        }
        if option.id == quizTarget.id {
            return th.success.opacity(0.20)
        }
        if option.id == selected.id {
            return th.danger.opacity(0.20)
        }
        return th.card
    }

    private func quizButtonForeground(_ option: HangulLetter, theme th: AppThemePalette) -> Color {
        guard let selected = quizSelection else {
            return th.textPrimary
        }
        if option.id == quizTarget.id { return th.success }
        if option.id == selected.id { return th.danger }
        return th.textSecondary
    }

    // MARK: - 基礎學習單元切換列與核心內容

    private func topicSelectorBar(theme th: AppThemePalette) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(BasicFoundationTopic.allCases) { item in
                    let isSelected = topic == item
                    Button {
                        AppHaptics.selection()
                        withAnimation(.easeInOut(duration: 0.16)) {
                            topic = item
                        }
                    } label: {
                        Text(item.rawValue)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(isSelected ? th.primary : th.card))
                            .foregroundColor(isSelected ? .white : th.textPrimary)
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? (th.isEditorial ? th.inkBorder : th.primary) : th.inkBorder, lineWidth: isSelected ? 1.5 : th.tileLineWidth)
                            )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func numbersContent(theme th: AppThemePalette) -> some View {
        let composed = BasicFoundationData.composeTimeExpression(hour: interactiveHour, minute: interactiveMinute)

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("韓語的兩套數字系統")
                    .font(th.editorialHeadingFont(size: 17, weight: .bold))
                    .foregroundColor(th.textPrimary)
                Text("固有詞用來數年齡、物品個數與「幾點鐘」；漢字詞源自中文讀音，用來報電話、金額、日期、樓層與「幾分鐘」。")
                    .font(.caption)
                    .foregroundColor(th.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
            .padding(.horizontal)

            // 時間報時互動組合器（點數用固有詞 + 分鐘用漢字詞）
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    GoogleIconLabel(title: "時間混用組合示範器", icon: "gicon_tune", size: 15)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(th.primary)
                    Spacer()
                    Text(String(format: "%02d:%02d", interactiveHour, interactiveMinute))
                        .font(.subheadline.monospaced().weight(.bold))
                        .foregroundColor(th.accent)
                }

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("點鐘（固有詞）")
                            .font(.caption2)
                            .foregroundColor(th.textSecondary)
                        Stepper("\(interactiveHour) 點", value: $interactiveHour, in: 1...12)
                            .font(.caption.weight(.semibold))
                    }
                    .padding(8)
                    .background(th.cardAlt)
                    .cornerRadius(10)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("分鐘（漢字詞）")
                            .font(.caption2)
                            .foregroundColor(th.textSecondary)
                        Stepper("\(interactiveMinute) 分", value: $interactiveMinute, in: 0...55, step: 5)
                            .font(.caption.weight(.semibold))
                    }
                    .padding(8)
                    .background(th.cardAlt)
                    .cornerRadius(10)
                }

                Button {
                    AppHaptics.lightTap()
                    speech.speak(composed.korean, rate: store.settings.ttsRate)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(composed.korean)
                                .font(.title2.weight(.bold))
                                .foregroundColor(th.primary)
                            Text(composed.breakdown)
                                .font(.caption2)
                                .foregroundColor(th.textSecondary)
                        }
                        Spacer()
                        GoogleIcon(name: "gicon_volume_up", size: 22, color: th.primary)
                    }
                    .padding(12)
                    .background(th.accentSoft)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(th.primary.opacity(0.35), lineWidth: 1))
                    .cornerRadius(12)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
            }
            .padding(14)
            .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
            .padding(.horizontal)

            VStack(spacing: 8) {
                ForEach(BasicFoundationData.coreNumbers) { entry in
                    HStack(spacing: 10) {
                        Text(entry.numeral)
                            .font(.subheadline.monospaced().weight(.bold))
                            .frame(width: 54, alignment: .leading)
                            .foregroundColor(th.textPrimary)

                        if entry.nativeKo.hasPrefix("—") {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.nativeKo)
                                    .font(.caption.weight(.medium))
                                    .foregroundColor(th.textSecondary.opacity(0.65))
                                Text(entry.nativeRom)
                                    .font(.caption2.monospaced())
                                    .foregroundColor(th.textSecondary.opacity(0.5))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                        } else {
                            Button {
                                AppHaptics.lightTap()
                                let spoken = entry.nativeKo.components(separatedBy: " ").first ?? entry.nativeKo
                                speech.speak(spoken, rate: store.settings.ttsRate)
                            } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(entry.nativeKo)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(th.primary)
                                    Text(entry.nativeRom)
                                        .font(.caption2.monospaced())
                                        .foregroundColor(th.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 6)
                                .padding(.horizontal, 8)
                                .background(th.cardAlt)
                                .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            AppHaptics.lightTap()
                            speech.speak(entry.sinoKo, rate: store.settings.ttsRate)
                        } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.sinoKo)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(th.accent)
                                Text(entry.sinoRom)
                                    .font(.caption2.monospaced())
                                    .foregroundColor(th.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .background(th.cardAlt)
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: false)
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 10)
    }

    private func foundationPhraseList(
        items: [FoundationPhraseItem],
        introTitle: String,
        introBody: String,
        theme th: AppThemePalette
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(introTitle)
                    .font(th.editorialHeadingFont(size: 17, weight: .bold))
                    .foregroundColor(th.textPrimary)
                Text(introBody)
                    .font(.caption)
                    .foregroundColor(th.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
            .padding(.horizontal)

            ForEach(items) { item in
                Button {
                    AppHaptics.lightTap()
                    speech.speak(item.korean, rate: store.settings.ttsRate)
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(item.title)
                                .font(th.editorialHeadingFont(size: 15, weight: .bold))
                                .foregroundColor(th.textPrimary)
                            Spacer()
                            EditorialIssueBadge(
                                text: item.tag,
                                theme: th,
                                tint: th.accent,
                                softFill: th.slateSoft
                            )
                        }

                        if !item.subtitle.isEmpty {
                            Text(item.subtitle)
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                        }

                        HStack(alignment: .center) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.korean)
                                    .font(.title3.weight(.bold))
                                    .foregroundColor(th.primary)
                                Text("[\(item.romanization)]")
                                    .font(th.indexTagFont(size: 11, weight: .medium))
                                    .foregroundColor(th.textSecondary)
                                Text(item.meaning)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(th.textPrimary)
                            }
                            Spacer()
                            GoogleIcon(name: "gicon_volume_up", size: 22, color: th.primary)
                        }
                        .padding(10)
                        .background(th.cardAlt)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(th.isEditorial ? th.subtleRule : Color.clear, lineWidth: 1)
                        )
                        .cornerRadius(10)

                        if !item.tip.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                GoogleIcon(name: "gicon_lightbulb", size: 14, color: th.warning)
                                Text(item.tip)
                                    .font(.caption)
                                    .foregroundColor(th.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 10)
    }
}
