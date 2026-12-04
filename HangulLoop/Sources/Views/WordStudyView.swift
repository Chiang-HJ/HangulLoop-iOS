import SwiftUI

struct WordStudyView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    @State private var showRomanization = false
    @State private var isFlipped = false
    @State private var revealedViaForgot = false
    @State private var dragOffsetX: CGFloat = 0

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
            .onChange(of: store.currentStudyWord?.id) { _ in
                showRomanization = false
                isFlipped = false
                revealedViaForgot = false
                dragOffsetX = 0
                if store.settings.autoPlayOnStudyCardAdvance, let word = store.currentStudyWord {
                    speech.speak(word.korean, rate: store.settings.ttsRate)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Daily Micro Goal Header

    private func dailyGoalHeader(theme th: AppThemePalette) -> some View {
        let target = max(1, store.settings.dailyGoalTarget)
        let done = store.todayCompletedCount
        let ratio = min(1.0, Double(done) / Double(target))
        let remaining = max(0, target - done)

        return HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(th.chipBackground, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: ratio)
                    .stroke(ratio >= 1.0 ? th.success : th.primary, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.35), value: ratio)
                Text("\(done)/\(target)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(ratio >= 1.0 ? th.success : th.primary)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text("今日學習進度")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(th.textPrimary)
                Text(remaining == 0 ? "已達成今日目標，可依節奏繼續複習" : "剩餘 \(remaining) 個單字完成今日目標")
                    .font(.caption2)
                    .foregroundColor(th.textSecondary)
            }

            Spacer()

            HStack(spacing: 4) {
                GoogleIcon(name: "gicon_fire", size: 14, color: th.accent)
                Text("\(max(store.streakDays, store.todayCompletedCount > 0 ? 1 : 0)) 天")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(th.accent)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(th.accent.opacity(0.14))
            .cornerRadius(14)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(th.card)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(th.border, lineWidth: 1)
        )
        .cornerRadius(14)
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
                            .font(.caption.weight(.semibold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(lvlColor.opacity(0.14))
                    .foregroundColor(lvlColor)
                    .cornerRadius(10)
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
                    HStack(spacing: 4) {
                        GoogleIcon(name: "gicon_folder", size: 13, color: th.textSecondary)
                        Text(store.settings.selectedCategory)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(th.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(th.card)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(th.border, lineWidth: 1))
                    .cornerRadius(10)
                }

                Spacer()

                if store.studyBatchIndex > 0 && !store.isStudyBatchCompleted {
                    Button {
                        AppHaptics.lightTap()
                        store.moveToPreviousStudyCard()
                    } label: {
                        GoogleIcon(name: "gicon_chevron_left", size: 16, color: th.textPrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 5)
                            .background(th.card)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(th.border, lineWidth: 1))
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }

                if !store.studyBatch.isEmpty && !store.isStudyBatchCompleted {
                    Text("\(store.studyBatchIndex + 1)/\(store.studyBatch.count)")
                        .font(.caption.monospaced().weight(.bold))
                        .foregroundColor(th.primary)
                }

                Button {
                    AppHaptics.lightTap()
                    store.loadNextStudyBatch(prioritizeUnlearned: true)
                } label: {
                    HStack(spacing: 4) {
                        GoogleIcon(name: "gicon_refresh", size: 14, color: th.primary)
                        Text("換一組")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(th.primary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(th.card)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(th.border, lineWidth: 1))
                    .cornerRadius(10)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Interactive Swipe + Flip Flashcard

    private func studyCard(for word: VocabWord, theme th: AppThemePalette) -> some View {
        let lvlColor = th.levelColor(for: word.level)
        let swipeHintOpacity = min(1.0, abs(dragOffsetX) / 90.0)

        return ZStack {
            VStack(spacing: 0) {
                // Upper Zone: Card header (star button kept outside speak button to avoid nested Buttons)
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Text("\(word.level) · \(word.category)")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(lvlColor.opacity(0.14))
                            .foregroundColor(lvlColor)
                            .cornerRadius(7)

                        Spacer()

                        HStack(spacing: 4) {
                            GoogleIcon(name: "gicon_volume_up", size: 13, color: th.textSecondary)
                            Text(SupertonicModelManager.shared.isModelReady ? store.settings.supertonicVoiceStyle : "TTS")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(th.textSecondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(th.chipBackground)
                        .cornerRadius(10)

                        Button {
                            AppHaptics.selection()
                            store.toggleFavorite(word)
                        } label: {
                            GoogleIcon(
                                name: store.isFavorite(word) ? "gicon_star_filled" : "gicon_star",
                                size: 20,
                                color: store.isFavorite(word) ? th.accent : th.textSecondary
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
                            Spacer(minLength: 6)

                            Text(word.korean)
                                .font(.system(size: 44, weight: .bold))
                                .foregroundColor(th.textPrimary)
                                .multilineTextAlignment(.center)

                            if showRomanization {
                                VStack(spacing: 4) {
                                    if !word.romanization.isEmpty {
                                        Text("[\(word.romanization)]")
                                            .font(.title3.monospaced().weight(.semibold))
                                            .foregroundColor(th.primary)
                                    }
                                    if !word.pronunciationNote.isEmpty {
                                        Text(word.pronunciationNote)
                                            .font(.caption)
                                            .foregroundColor(th.warning)
                                            .multilineTextAlignment(.center)
                                    }
                                }
                                .transition(.opacity)
                            } else {
                                HStack(spacing: 5) {
                                    GoogleIcon(name: "gicon_volume_up", size: 13, color: th.textSecondary)
                                    Text("點擊韓文播放發音與羅馬拼音")
                                        .font(.caption)
                                        .foregroundColor(th.textSecondary)
                                }
                            }

                            Spacer(minLength: 8)
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                        .frame(maxWidth: .infinity, minHeight: 150)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Rectangle()
                    .fill(th.border)
                    .frame(height: 1)
                    .padding(.horizontal, 16)

                // Lower Zone: Closed state is a tap Button; open state avoids outer onTapGesture so inner speak Button never gets swallowed
                if isFlipped {
                    VStack(spacing: 12) {
                        Text(word.meaning)
                            .font(.title2.weight(.bold))
                            .foregroundColor(th.textPrimary)
                            .multilineTextAlignment(.center)

                        if !word.definition.isEmpty {
                            Text("釋義：\(word.definition)")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                                .multilineTextAlignment(.center)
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
                                .padding(.vertical, 4)
                                .padding(.horizontal, 12)
                                .background(th.cardAlt)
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
                    } label: {
                        VStack(spacing: 12) {
                            Spacer(minLength: 18)
                            GoogleIcon(name: "gicon_touch_app", size: 22, color: th.textSecondary)
                            Text("點擊此區查看中文與例句")
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(th.textSecondary)
                            Spacer(minLength: 18)
                            Text("左右滑動切換卡片 · 點擊韓文重複發音")
                                .font(.caption2)
                                .foregroundColor(th.textSecondary.opacity(0.8))
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, minHeight: 185)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(th.card)
            .overlay(
                RoundedRectangle(cornerRadius: 22)
                    .stroke(th.border, lineWidth: 1)
            )
            .cornerRadius(22)
            .shadow(color: Color.black.opacity(th.preferredColorScheme == .dark ? 0.25 : 0.06), radius: 10, x: 0, y: 4)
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
                                        .background(th.success.opacity(0.9))
                                        .foregroundColor(.white)
                                        .cornerRadius(8)
                                    Spacer()
                                } else {
                                    Spacer()
                                    Text(store.studyBatchIndex > 0 ? "上一張" : "重看")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(th.primary.opacity(0.9))
                                        .foregroundColor(.white)
                                        .cornerRadius(8)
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
        HStack(spacing: 10) {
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
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    GoogleIcon(
                        name: revealedViaForgot ? "gicon_refresh" : "gicon_lightbulb",
                        size: 16,
                        color: revealedViaForgot ? .white : th.warning
                    )
                    Text(revealedViaForgot ? "下一張 (稍後重練)" : "忘記了")
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(revealedViaForgot ? th.warning : th.warning.opacity(0.12))
                .foregroundColor(revealedViaForgot ? .white : th.warning)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(th.warning.opacity(0.45), lineWidth: revealedViaForgot ? 0 : 1)
                )
                .cornerRadius(14)
            }
            .buttonStyle(.plain)

            Button {
                AppHaptics.lightTap()
                store.markCurrentWordStudiedAndAdvance()
            } label: {
                HStack(spacing: 6) {
                    Text(store.studyBatchIndex + 1 == store.studyBatch.count ? "完成這組" : (revealedViaForgot ? "還是記住了" : "記住了"))
                    GoogleIcon(name: "gicon_check", size: 16, color: .white)
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(th.primary)
                .foregroundColor(.white)
                .cornerRadius(14)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal)
        .padding(.bottom, 10)
    }

    // MARK: - Batch Completion Summary

    private func batchCompletedView(theme th: AppThemePalette) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                GoogleIcon(name: "gicon_check_circle", size: 48, color: th.success)
                    .padding(.top, 12)

                Text("完成這組 \(store.studyBatch.count) 個單字")
                    .font(.title3.weight(.bold))
                    .foregroundColor(th.textPrimary)

                VStack(spacing: 8) {
                    ForEach(store.studyBatch) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.korean)
                                    .font(.headline)
                                    .foregroundColor(th.textPrimary)
                                if !item.romanization.isEmpty {
                                    Text("[\(item.romanization)]")
                                        .font(.caption2.monospaced())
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
                                GoogleIcon(name: "gicon_volume_up", size: 18, color: th.primary)
                                    .padding(6)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(th.card)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(th.border, lineWidth: 1))
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal)

                VStack(spacing: 10) {
                    Button {
                        store.startBatchReinforce(words: store.studyBatch)
                    } label: {
                        HStack(spacing: 6) {
                            GoogleIcon(name: "gicon_mic", size: 17, color: .white)
                            Text("用這 \(store.studyBatch.count) 個字進行強化練習")
                        }
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(th.primary)
                        .foregroundColor(.white)
                        .cornerRadius(14)
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.loadNextStudyBatch(prioritizeUnlearned: true)
                    } label: {
                        HStack(spacing: 6) {
                            GoogleIcon(name: "gicon_chevron_right", size: 16, color: th.textPrimary)
                            Text("繼續下一組 \(store.settings.studyBatchSize) 個單字")
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(th.card)
                        .foregroundColor(th.textPrimary)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(th.border, lineWidth: 1))
                        .cornerRadius(14)
                    }
                    .buttonStyle(.plain)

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
            .padding(.bottom, 20)
        }
    }
}
