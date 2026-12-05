import SwiftUI

struct WordStudyView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var audioBook: WordAudioBookPlayer

    @State private var showRomanization = false
    @State private var isFlipped = false
    @State private var revealedViaForgot = false
    @State private var dragOffsetX: CGFloat = 0
    @State private var lastAutoSpokenID: UUID?
    @State private var lastAutoSpokenAt: Date = .distantPast

    var body: some View {
        let th = store.theme

        NavigationView {
            ZStack {
                th.background.ignoresSafeArea()

                VStack(spacing: 10) {
                    dailyGoalHeader(theme: th)
                    filterStrip(theme: th)

                    SupertonicDownloadBanner()
                        .padding(.horizontal)

                    if store.isStudyBatchCompleted {
                        batchCompletedView(theme: th)
                    } else if let word = store.currentStudyWord {
                        ScrollView(showsIndicators: false) {
                            studyCard(for: word, theme: th)
                        }
                        bottomControls(theme: th)
                    } else {
                        Spacer()
                        VStack(spacing: 12) {
                            Text(store.isVocabularyLoaded ? "目前篩選條件沒有單字" : "正在載入分級單字庫")
                                .foregroundColor(th.textSecondary)
                            if store.isVocabularyLoaded {
                                Button("切回全部主題") {
                                    store.settings.selectedCategory = "全部"
                                    store.loadNextStudyBatch(prioritizeUnlearned: true)
                                    store.rebuildReinforceQueue()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(th.primary)
                            }
                        }
                        Spacer()
                    }
                }
                .padding(.top, 6)
            }
            .navigationTitle("單字練習")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                autoPlayCurrentStudyWordIfVisible()
            }
            .onChange(of: store.selectedTab) { newTab in
                if newTab == LearningStore.Tab.study.rawValue {
                    autoPlayCurrentStudyWordIfVisible()
                }
            }
            .onChange(of: store.currentStudyWord?.id) { _ in
                showRomanization = false
                isFlipped = false
                revealedViaForgot = false
                dragOffsetX = 0
                autoPlayCurrentStudyWordIfVisible()
            }
            .onChange(of: store.studyCardReplayToken) { _ in
                showRomanization = false
                isFlipped = false
                revealedViaForgot = false
                dragOffsetX = 0
                lastAutoSpokenID = nil
                autoPlayCurrentStudyWordIfVisible()
            }
        }
        .navigationViewStyle(.stack)
    }

    private func autoPlayCurrentStudyWordIfVisible() {
        guard store.settings.autoPlayOnStudyCardAdvance,
              !audioBook.isPlaying,
              store.selectedTab == LearningStore.Tab.study.rawValue,
              !store.isStudyBatchCompleted,
              let word = store.currentStudyWord else {
            return
        }
        let now = Date()
        if lastAutoSpokenID == word.id && now.timeIntervalSince(lastAutoSpokenAt) < 0.6 {
            return
        }
        lastAutoSpokenID = word.id
        lastAutoSpokenAt = now
        speech.speak(word.korean, rate: store.settings.ttsRate)
    }

    // MARK: - Daily Micro Goal Header

    private func dailyGoalHeader(theme th: AppThemePalette) -> some View {
        let target = max(1, store.settings.dailyGoalTarget)
        let done = store.todayCompletedCount
        let ratio = min(1.0, Double(done) / Double(target))
        let remaining = max(0, target - done)
        let streak = max(store.streakDays, store.todayCompletedCount > 0 ? 1 : 0)

        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(th.chipBackground, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: ratio)
                    .stroke(
                        ratio >= 1.0 ? th.success : th.primary,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.35), value: ratio)
                Text("\(done)/\(target)")
                    .font(th.indexTagFont(size: 10, weight: .bold))
                    .foregroundColor(ratio >= 1.0 ? th.success : th.primary)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("VOL.01 · \(store.settings.selectedLevel)")
                        .font(th.indexTagFont(size: 10, weight: .bold))
                        .foregroundColor(th.accent)
                    Text("•")
                        .font(.caption2)
                        .foregroundColor(th.textSecondary)
                    Text("今日詞彙手帳")
                        .font(th.indexTagFont(size: 10, weight: .semibold))
                        .foregroundColor(th.textSecondary)
                }

                Text(remaining == 0 ? "今日目標已達成" : "今日學習進度")
                    .font(th.editorialHeadingFont(size: 16, weight: .bold))
                    .foregroundColor(th.textPrimary)

                Text(remaining == 0 ? "已完成 \(done) 個詞，可依節奏繼續加碼複習" : "尚餘 \(remaining) 個單字完成每日配額")
                    .font(.caption2)
                    .foregroundColor(th.textSecondary)
            }

            Spacer(minLength: 4)

            HStack(spacing: 4) {
                GoogleIcon(name: "gicon_fire", size: 13, color: th.primary)
                Text("\(streak) 天")
                    .font(th.indexTagFont(size: 11, weight: .bold))
                    .foregroundColor(th.primary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(th.accentSoft))
            .overlay(
                Capsule()
                    .stroke(th.isEditorial ? th.primary.opacity(0.45) : Color.clear, lineWidth: 1)
            )
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
        .padding(.horizontal)
    }

    // MARK: - Filter Strip

    private func filterStrip(theme th: AppThemePalette) -> some View {
        let lvlColor = th.levelColor(for: store.settings.selectedLevel)

        return VStack(spacing: 6) {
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
                    HStack(spacing: 4) {
                        GoogleIcon(name: "gicon_school", size: 13, color: lvlColor)
                        Text(store.settings.selectedLevel)
                            .font(.caption.weight(.bold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                            .fill(lvlColor.opacity(th.isEditorial ? 0.12 : 0.14))
                    )
                    .foregroundColor(lvlColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                            .stroke(th.isEditorial ? lvlColor.opacity(0.55) : Color.clear, lineWidth: 1.2)
                    )
                }

                Menu {
                    ForEach(store.categoriesForSelectedLevel, id: \.self) { cat in
                        Button {
                            store.settings.selectedCategory = cat
                            store.loadNextStudyBatch(prioritizeUnlearned: true)
                            store.rebuildReinforceQueue()
                        } label: {
                            if store.settings.selectedCategory == cat {
                                Label(cat, systemImage: "checkmark")
                            } else {
                                Text(cat)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        GoogleIcon(name: "gicon_folder", size: 13, color: th.accent)
                        Text(store.settings.selectedCategory)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(th.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .editorialCard(theme: th, cornerRadius: th.controlCornerRadius, elevated: false)
                }

                Spacer()

                if store.studyBatchIndex > 0 && !store.isStudyBatchCompleted {
                    Button {
                        AppHaptics.lightTap()
                        store.moveToPreviousStudyCard()
                    } label: {
                        GoogleIcon(name: "gicon_chevron_left", size: 16, color: th.textPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .editorialCard(theme: th, cornerRadius: 8, elevated: false)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                }

                if !store.studyBatch.isEmpty && !store.isStudyBatchCompleted {
                    Text(String(format: "#%02d/%02d", store.studyBatchIndex + 1, store.studyBatch.count))
                        .font(th.indexTagFont(size: 11, weight: .bold))
                        .foregroundColor(th.primary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 6).fill(th.accentSoft))
                }

                Button {
                    AppHaptics.lightTap()
                    let currentIDs = Set(store.studyBatch.map { $0.id })
                    store.loadNextStudyBatch(prioritizeUnlearned: true, excludingIDs: currentIDs)
                } label: {
                    HStack(spacing: 4) {
                        GoogleIcon(name: "gicon_refresh", size: 13, color: th.primary)
                        Text("換一組")
                            .font(.caption.weight(.bold))
                            .foregroundColor(th.primary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .editorialCard(theme: th, cornerRadius: th.controlCornerRadius, elevated: false)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Interactive Swipe + Flip Flashcard

    private func studyCard(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let lvlColor = th.levelColor(for: word.level)
        let swipeHintOpacity = min(1.0, abs(dragOffsetX) / 90.0)
        let specimenIndex = String(format: "#%03d", store.studyBatchIndex + 1)

        return ZStack {
            VStack(spacing: 0) {
                // Upper Zone: Card header (star button kept outside speak button to avoid nested Buttons)
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        EditorialIssueBadge(
                            text: "\(word.level) · \(word.category)",
                            theme: th,
                            tint: lvlColor,
                            softFill: lvlColor.opacity(th.isEditorial ? 0.12 : 0.14)
                        )

                        Spacer()

                        Text(specimenIndex)
                            .font(th.indexTagFont(size: 11, weight: .semibold))
                            .foregroundColor(th.textSecondary)

                        HStack(spacing: 4) {
                            GoogleIcon(name: "gicon_volume_up", size: 12, color: th.accent)
                            Text(SupertonicModelManager.shared.isModelReady ? store.settings.supertonicVoiceStyle : "TTS")
                                .font(th.indexTagFont(size: 10, weight: .bold))
                                .foregroundColor(th.accent)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(th.slateSoft))
                        .overlay(
                            Capsule()
                                .stroke(th.isEditorial ? th.accent.opacity(0.35) : Color.clear, lineWidth: 1)
                        )

                        Button {
                            AppHaptics.selection()
                            store.toggleFavorite(word)
                        } label: {
                            GoogleIcon(
                                name: store.isFavorite(word) ? "gicon_star_filled" : "gicon_star",
                                size: 20,
                                color: store.isFavorite(word) ? th.primary : th.textSecondary
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding([.horizontal, .top], 18)

                    Button {
                        AppHaptics.lightTap()
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showRomanization = true
                        }
                    } label: {
                        VStack(spacing: 10) {
                            Spacer(minLength: 8)

                            Text(word.korean)
                                .font(.system(size: 46, weight: .black))
                                .foregroundColor(th.textPrimary)
                                .multilineTextAlignment(.center)

                            if showRomanization {
                                VStack(spacing: 5) {
                                    if !word.romanization.isEmpty {
                                        Text("[\(word.romanization)]")
                                            .font(th.indexTagFont(size: 17, weight: .semibold))
                                            .foregroundColor(th.primary)
                                    }
                                    if !word.pronunciationNote.isEmpty {
                                        Text(word.pronunciationNote)
                                            .font(.caption.weight(.medium))
                                            .foregroundColor(th.warning)
                                            .multilineTextAlignment(.center)
                                    }
                                }
                                .transition(.opacity)
                            } else {
                                HStack(spacing: 5) {
                                    GoogleIcon(name: "gicon_volume_up", size: 13, color: th.primary)
                                    Text("聽標準發音 · 看拼音")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(th.primary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(th.accentSoft))
                                .overlay(
                                    Capsule()
                                        .stroke(th.isEditorial ? th.primary.opacity(0.4) : Color.clear, lineWidth: 1)
                                )
                            }

                            Spacer(minLength: 8)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                        .frame(maxWidth: .infinity, minHeight: 158)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                EditorialRuleDivider(theme: th)
                    .padding(.horizontal, 16)

                // Lower Zone: Closed state is a tap Button; open state avoids outer onTapGesture so inner speak Button never gets swallowed
                if isFlipped {
                    VStack(spacing: 12) {
                        Button {
                            AppHaptics.lightTap()
                            speech.speakChinese(word.meaning, rate: store.settings.chineseTTSRate)
                        } label: {
                            HStack(spacing: 6) {
                                Text(word.meaning)
                                    .font(th.editorialHeadingFont(size: 24, weight: .bold))
                                    .foregroundColor(th.textPrimary)
                                    .multilineTextAlignment(.center)
                                GoogleIcon(name: "gicon_volume_up", size: 16, color: th.primary)
                            }
                        }
                        .buttonStyle(.plain)

                        if !word.definition.isEmpty {
                            Text("釋義：\(word.definition)")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                                .multilineTextAlignment(.center)
                        }

                        ConjugationPracticeCard(word: word) { text in
                            speech.speak(text, rate: store.settings.ttsRate)
                        }

                        WordMemoryAndHighlighterCard(word: word) { text in
                            speech.speak(text, rate: store.settings.ttsRate)
                        }

                        Button {
                            AppHaptics.selection()
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                                isFlipped = false
                            }
                        } label: {
                            Text("收起中文與例句")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(th.textSecondary)
                                .padding(.vertical, 5)
                                .padding(.horizontal, 14)
                                .background(th.cardAlt)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(th.isEditorial ? th.subtleRule : Color.clear, lineWidth: 1)
                                )
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, minHeight: 185)
                } else {
                    Button {
                        AppHaptics.selection()
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                            isFlipped = true
                        }
                        speech.speakChinese(word.meaning, rate: store.settings.chineseTTSRate)
                    } label: {
                        VStack(spacing: 12) {
                            Spacer(minLength: 18)
                            GoogleIcon(name: "gicon_touch_app", size: 22, color: th.textSecondary)
                            Text("點擊此區翻閱中文與例句")
                                .font(th.editorialHeadingFont(size: 15, weight: .semibold))
                                .foregroundColor(th.textSecondary)
                            Spacer(minLength: 18)
                            Text("左右滑動切換卡片 · 點上方韓文重複發音")
                                .font(th.indexTagFont(size: 10, weight: .medium))
                                .foregroundColor(th.textSecondary.opacity(0.85))
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, minHeight: 185)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
            .overlay(
                Group {
                    if abs(dragOffsetX) > 24 {
                        VStack {
                            HStack {
                                if dragOffsetX > 0 {
                                    Text("記住了")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .editorialStampSurface(
                                            theme: th,
                                            background: th.success,
                                            foreground: .white,
                                            cornerRadius: 8,
                                            showShadow: false
                                        )
                                    Spacer()
                                } else {
                                    Spacer()
                                    Text(store.studyBatchIndex > 0 ? "上一張" : "重看")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .editorialStampSurface(
                                            theme: th,
                                            background: th.primary,
                                            foreground: .white,
                                            cornerRadius: 8,
                                            showShadow: false
                                        )
                                }
                            }
                            Spacer()
                        }
                        .padding(16)
                        .opacity(swipeHintOpacity)
                    }
                }
            )
            .offset(x: dragOffsetX)
            .rotationEffect(.degrees(Double(dragOffsetX) / 28.0))
            .gesture(
                DragGesture(minimumDistance: 22)
                    .onChanged { value in
                        if abs(value.translation.width) > abs(value.translation.height) {
                            dragOffsetX = value.translation.width
                        }
                    }
                    .onEnded { value in
                        let threshold: CGFloat = 85
                        if value.translation.width > threshold {
                            AppHaptics.lightTap()
                            withAnimation(.easeOut(duration: 0.16)) {
                                dragOffsetX = 0
                                store.markCurrentWordStudiedAndAdvance()
                            }
                        } else if value.translation.width < -threshold {
                            AppHaptics.lightTap()
                            withAnimation(.easeOut(duration: 0.16)) {
                                dragOffsetX = 0
                                if store.studyBatchIndex > 0 {
                                    store.moveToPreviousStudyCard()
                                } else {
                                    isFlipped = false
                                    showRomanization = false
                                }
                            }
                        } else {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                dragOffsetX = 0
                            }
                        }
                    }
            )
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    // MARK: - Bottom Controls

    private func bottomControls(theme th: AppThemePalette) -> some View {
        HStack(spacing: 12) {
            Button {
                AppHaptics.lightTap()
                if revealedViaForgot {
                    withAnimation(.easeOut(duration: 0.16)) {
                        store.requeueCurrentStudyWordAndAdvance()
                    }
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                        showRomanization = true
                        isFlipped = true
                        revealedViaForgot = true
                    }
                    if let word = store.currentStudyWord {
                        speech.speakChinese(word.meaning, rate: store.settings.chineseTTSRate)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    GoogleIcon(
                        name: revealedViaForgot ? "gicon_refresh" : "gicon_lightbulb",
                        size: 16,
                        color: revealedViaForgot ? .white : (th.isEditorial ? th.textPrimary : th.warning)
                    )
                    Text(revealedViaForgot ? "下一張 · 重練" : "沒記熟")
                }
                .font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .editorialStampSurface(
                    theme: th,
                    background: revealedViaForgot ? th.warning : (th.isEditorial ? th.card : th.warning.opacity(0.12)),
                    foreground: revealedViaForgot ? .white : (th.isEditorial ? th.textPrimary : th.warning),
                    cornerRadius: 12,
                    showShadow: th.isEditorial
                )
            }
            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

            Button {
                AppHaptics.lightTap()
                store.markCurrentWordStudiedAndAdvance()
            } label: {
                HStack(spacing: 6) {
                    Text(store.studyBatchIndex + 1 == store.studyBatch.count ? "完成這組" : (revealedViaForgot ? "還是記住了" : "記住了"))
                    GoogleIcon(name: "gicon_check", size: 16, color: .white)
                }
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
        }
        .padding(.horizontal)
        .padding(.bottom, 10)
    }

    // MARK: - Batch Completion Summary

    private func batchCompletedView(theme th: AppThemePalette) -> some View {
        let uniqueWords = store.uniqueStudyBatchWords

        return ScrollView {
            VStack(spacing: 16) {
                GoogleIcon(name: "gicon_check_circle", size: 46, color: th.success)
                    .padding(.top, 12)

                Text("完成這組 \(uniqueWords.count) 個單字")
                    .font(th.editorialHeadingFont(size: 20, weight: .bold))
                    .foregroundColor(th.textPrimary)

                VStack(spacing: 8) {
                    ForEach(Array(uniqueWords.enumerated()), id: \.element.id) { idx, item in
                        batchCompletedRow(index: idx, item: item, theme: th)
                    }
                }
                .padding(.horizontal)

                batchCompletedActions(words: uniqueWords, theme: th)
            }
            .padding(.bottom, 20)
        }
    }

    private func batchCompletedRow(index idx: Int, item: VocabWord, theme th: AppThemePalette) -> some View {
        HStack(spacing: 10) {
            Text(String(format: "%02d", idx + 1))
                .font(th.indexTagFont(size: 11, weight: .bold))
                .foregroundColor(th.textSecondary)
                .frame(width: 24, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.korean)
                    .font(.headline)
                    .foregroundColor(th.textPrimary)
                if !item.romanization.isEmpty {
                    Text("[\(item.romanization)]")
                        .font(th.indexTagFont(size: 11, weight: .medium))
                        .foregroundColor(th.textSecondary)
                }
            }
            Spacer()
            Text(item.meaning)
                .font(.subheadline)
                .foregroundColor(th.textSecondary)
                .lineLimit(2)
                .multilineTextAlignment(.trailing)

            Button {
                speech.speak(item.korean, rate: store.settings.ttsRate)
            } label: {
                GoogleIcon(name: "gicon_volume_up", size: 17, color: th.primary)
                    .padding(7)
                    .background(Circle().fill(th.accentSoft))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .editorialCard(theme: th, cornerRadius: th.tileRadius, elevated: false)
    }

    private func batchCompletedActions(words: [VocabWord], theme th: AppThemePalette) -> some View {
        VStack(spacing: 10) {
            Button {
                store.startBatchReinforce(words: words)
            } label: {
                HStack(spacing: 6) {
                    GoogleIcon(name: "gicon_mic", size: 17, color: .white)
                    Text("用這 \(words.count) 個字進行強化練習")
                }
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
                store.loadNextStudyBatch(prioritizeUnlearned: true)
            } label: {
                HStack(spacing: 6) {
                    GoogleIcon(name: "gicon_chevron_right", size: 16, color: th.textPrimary)
                    Text("繼續下一組 \(store.settings.studyBatchSize) 個單字")
                }
                .font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .editorialCard(theme: th, cornerRadius: 12, elevated: false)
                .foregroundColor(th.textPrimary)
            }
            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))

            Button {
                store.replayCurrentStudyBatch()
            } label: {
                HStack(spacing: 6) {
                    GoogleIcon(name: "gicon_refresh", size: 15, color: th.textSecondary)
                    Text("再瀏覽一次這組")
                }
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .foregroundColor(th.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal)
    }
}
