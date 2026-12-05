import SwiftUI

// MARK: - Persistent Mini Bar / Entry Inside WordBankView

struct WordBankAudioBookBar: View {
    let filteredWords: [VocabWord]
    let filterSummary: String
    let onOpenFullPlayer: () -> Void

    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var audioBook: WordAudioBookPlayer

    var body: some View {
        let th = store.theme

        VStack(spacing: 8) {
            if let current = audioBook.currentWord, !audioBook.queue.isEmpty {
                HStack(spacing: 10) {
                    Button(action: onOpenFullPlayer) {
                        HStack(spacing: 10) {
                            GoogleIcon(
                                name: audioBook.isPlaying ? "gicon_graphic_eq" : "gicon_headphones",
                                size: 20,
                                color: th.primary
                            )
                            .frame(width: 36, height: 36)
                            .background(th.primary.opacity(0.14))
                            .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(current.korean)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundColor(th.textPrimary)
                                        .lineLimit(1)
                                    Text(current.meaning)
                                        .font(.caption)
                                        .foregroundColor(th.textSecondary)
                                        .lineLimit(1)
                                }

                                Text("\(audioBook.currentStepBadge) · \(audioBook.currentIndex + 1)/\(audioBook.queue.count)")
                                    .font(.caption2)
                                    .foregroundColor(th.primary)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        AppHaptics.lightTap()
                        audioBook.togglePlayPause()
                    } label: {
                        GoogleIcon(
                            name: audioBook.isPlaying ? "gicon_pause" : "gicon_play",
                            size: 18,
                            color: .white
                        )
                        .frame(width: 34, height: 34)
                        .background(th.primary)
                        .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        AppHaptics.lightTap()
                        audioBook.nextWord()
                    } label: {
                        GoogleIcon(name: "gicon_skip_next", size: 17, color: th.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(th.cardAlt)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                HStack(spacing: 10) {
                    GoogleIcon(name: "gicon_headphones", size: 22, color: th.primary)
                        .frame(width: 36, height: 36)
                        .background(th.primary.opacity(0.12))
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("EP.\(String(format: "%02d", audioBook.currentEpisodeIndex + 1)) · 隨身聽（支援鎖屏）")
                            .font(th.indexTagFont(size: 10, weight: .bold))
                            .foregroundColor(th.primary)
                        Text("韓文 \(store.settings.supertonicVoiceStyle) ＋ 中文 · \(filteredWords.count) 詞選輯")
                            .font(th.editorialHeadingFont(size: 13, weight: .bold))
                            .foregroundColor(th.textPrimary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    if !filteredWords.isEmpty {
                        Button {
                            AppHaptics.lightTap()
                            let episodes = store.sliceIntoEpisodes(
                                filteredWords,
                                episodeSize: store.settings.audioBookEpisodeSize
                            )
                            audioBook.applySettings(store.settings)
                            audioBook.startPlaylist(
                                episodes: episodes,
                                startEpisodeIndex: 0,
                                scopeTitle: "單字庫篩選（\(filterSummary)）"
                            )
                        } label: {
                            GoogleIconLabel(title: "播 \(filteredWords.count)", icon: "gicon_play", size: 13)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .editorialStampSurface(
                                    theme: th,
                                    background: th.primary,
                                    foreground: .white,
                                    cornerRadius: 10,
                                    showShadow: th.isEditorial
                                )
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }

                    Button {
                        onOpenFullPlayer()
                    } label: {
                        Text("分類")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(th.cardAlt)
                            .foregroundColor(th.textPrimary)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(th.isEditorial ? th.subtleRule : Color.clear, lineWidth: 1))
                            .cornerRadius(10)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .editorialCard(theme: th, cornerRadius: th.cardCornerRadius, elevated: true)
    }
}

// MARK: - Full Audiobook Player & Multi-Filter Playlist Builder

struct WordAudioBookSheet: View {
    let wordBankFilteredWords: [VocabWord]
    let wordBankFilterSummary: String

    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var audioBook: WordAudioBookPlayer
    @Environment(\.dismiss) private var dismiss

    @State private var showTrackList = false
    @State private var cachedBasePool: [VocabWord] = []
    @State private var cachedEpisodes: [[VocabWord]] = []

    private var availableCategories: [String] {
        store.audioBookCategories(forLevels: store.settings.audioBookSelectedLevels)
    }

    private var computedBasePool: [VocabWord] {
        cachedBasePool
    }

    private var computedEpisodes: [[VocabWord]] {
        cachedEpisodes
    }

    private func refreshAudioBookPool() {
        let cats = availableCategories
        let activeCategory = cats.contains(store.settings.audioBookSelectedCategory)
            ? store.settings.audioBookSelectedCategory
            : "全部"
        let pool = store.buildAudioBookPool(
            selectedLevels: store.settings.audioBookSelectedLevels,
            selectedCategory: activeCategory,
            studyFilter: store.settings.audioBookStudyFilter,
            onlyWithExample: store.settings.audioBookOnlyWithExample,
            sortOrder: store.settings.audioBookSortOrder
        )
        cachedBasePool = pool
        cachedEpisodes = store.sliceIntoEpisodes(pool, episodeSize: store.settings.audioBookEpisodeSize)
    }

    private var clampedEpisodeIndex: Int {
        guard !computedEpisodes.isEmpty else { return 0 }
        return min(max(store.settings.audioBookEpisodeIndex, 0), computedEpisodes.count - 1)
    }

    private var targetEpisodeWordCount: Int {
        guard !computedEpisodes.isEmpty else { return 0 }
        return computedEpisodes[clampedEpisodeIndex].count
    }

    var body: some View {
        let th = store.theme

        NavigationView {
            ZStack {
                th.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        nowPlayingCard(theme: th)
                        playlistBuilderCard(theme: th)
                        playbackRhythmCard(theme: th)
                        if !audioBook.queue.isEmpty {
                            episodeTrackListCard(theme: th)
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("單字隨身聽")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("縮小") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !audioBook.queue.isEmpty {
                        Button("停止", role: .destructive) {
                            audioBook.stopAndClear()
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
            }
        }
        .preferredColorScheme(th.preferredColorScheme)
        .accentColor(th.primary)
        .onAppear {
            refreshAudioBookPool()
        }
        .onChange(of: store.settings.audioBookSelectedLevels) { _ in
            if !availableCategories.contains(store.settings.audioBookSelectedCategory) {
                store.settings.audioBookSelectedCategory = "全部"
            }
            store.settings.audioBookEpisodeIndex = 0
            refreshAudioBookPool()
        }
        .onChange(of: store.settings.audioBookSelectedCategory) { _ in
            store.settings.audioBookEpisodeIndex = 0
            refreshAudioBookPool()
        }
        .onChange(of: store.settings.audioBookStudyFilter) { _ in
            store.settings.audioBookEpisodeIndex = 0
            refreshAudioBookPool()
        }
        .onChange(of: store.settings.audioBookOnlyWithExample) { _ in
            store.settings.audioBookEpisodeIndex = 0
            refreshAudioBookPool()
        }
        .onChange(of: store.settings.audioBookSortOrder) { _ in
            store.settings.audioBookEpisodeIndex = 0
            refreshAudioBookPool()
        }
        .onChange(of: store.settings.audioBookEpisodeSize) { _ in
            store.settings.audioBookEpisodeIndex = 0
            refreshAudioBookPool()
        }
        .onChange(of: store.allWords.count) { _ in
            refreshAudioBookPool()
        }
        .onChange(of: store.favoriteWordIDs.count) { _ in
            if store.settings.audioBookStudyFilter == .favorites {
                refreshAudioBookPool()
            }
        }
    }

    // MARK: - Now Playing Hero Card

    private func nowPlayingCard(theme th: AppThemePalette) -> some View {
        VStack(spacing: 12) {
            HStack {
                GoogleIconLabel(title: audioBook.currentStepBadge, icon: audioBook.currentStepIcon, size: 14)
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(th.primary.opacity(0.14))
                    .foregroundColor(th.primary)
                    .cornerRadius(12)

                Spacer()

                Menu {
                    ForEach(AudioSleepTimerOption.allCases) { opt in
                        Button {
                            audioBook.sleepTimerOption = opt
                        } label: {
                            if audioBook.sleepTimerOption == opt {
                                Label(opt.rawValue, systemImage: "checkmark")
                            } else {
                                Text(opt.rawValue)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        GoogleIcon(
                            name: "gicon_bedtime",
                            size: 13,
                            color: audioBook.sleepTimerOption == .off ? th.textSecondary : th.primary
                        )
                        Text(audioBook.sleepRemainingText ?? audioBook.sleepTimerOption.rawValue)
                    }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(audioBook.sleepTimerOption == .off ? th.cardAlt : th.primary.opacity(0.16))
                    .foregroundColor(audioBook.sleepTimerOption == .off ? th.textSecondary : th.primary)
                    .cornerRadius(12)
                }

                if let word = audioBook.currentWord {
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
            }

            if let word = audioBook.currentWord {
                VStack(spacing: 6) {
                    Text(word.korean)
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(th.textPrimary)
                        .multilineTextAlignment(.center)

                    if !word.romanization.isEmpty {
                        Text("[\(word.romanization)]")
                            .font(.subheadline.monospaced())
                            .foregroundColor(th.primary)
                    }

                    if !word.pronunciationNote.isEmpty {
                        Text(word.pronunciationNote)
                            .font(.caption)
                            .foregroundColor(th.warning)
                    }

                    Text(word.meaning)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(th.textPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)

                    if !word.exampleKorean.isEmpty {
                        VStack(spacing: 3) {
                            Text(word.exampleKorean)
                                .font(.caption.weight(.medium))
                                .foregroundColor(th.textPrimary)
                                .multilineTextAlignment(.center)
                            if !word.exampleMeaning.isEmpty {
                                Text(word.exampleMeaning)
                                    .font(.caption2)
                                    .foregroundColor(th.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(th.cardAlt)
                        .cornerRadius(10)
                    }
                }
                .padding(.vertical, 4)

                VStack(spacing: 4) {
                    ProgressView(
                        value: Double(audioBook.currentIndex + 1),
                        total: Double(max(1, audioBook.queue.count))
                    )
                    .tint(th.primary)

                    HStack {
                        Text(audioBook.scopeTitle)
                            .lineLimit(1)
                        Spacer()
                        Text("\(audioBook.episodeTitle) · \(audioBook.currentIndex + 1)/\(audioBook.queue.count)")
                    }
                    .font(.caption2)
                    .foregroundColor(th.textSecondary)
                }
            } else {
                VStack(spacing: 8) {
                    GoogleIcon(name: "gicon_headphones", size: 36, color: th.primary)
                    Text("尚未開始隨身聽")
                        .font(.headline)
                        .foregroundColor(th.textPrimary)
                    Text("在下方選擇分級、主題、記憶狀態或單字庫目前結果即可開始播放")
                        .font(.caption)
                        .foregroundColor(th.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 16)
            }

            HStack(spacing: 28) {
                Button {
                    AppHaptics.lightTap()
                    audioBook.previousWord()
                } label: {
                    GoogleIcon(
                        name: "gicon_skip_prev",
                        size: 28,
                        color: audioBook.queue.isEmpty ? th.textSecondary.opacity(0.4) : th.textPrimary
                    )
                }
                .buttonStyle(.plain)
                .disabled(audioBook.queue.isEmpty)

                Button {
                    AppHaptics.lightTap()
                    if audioBook.queue.isEmpty {
                        startSelectedPlaylist()
                    } else {
                        audioBook.togglePlayPause()
                    }
                } label: {
                    GoogleIcon(
                        name: audioBook.isPlaying ? "gicon_pause_circle" : "gicon_play_circle",
                        size: 58,
                        color: (audioBook.queue.isEmpty && computedBasePool.isEmpty) ? th.textSecondary.opacity(0.4) : th.primary
                    )
                }
                .buttonStyle(.plain)
                .disabled(audioBook.queue.isEmpty && computedBasePool.isEmpty)

                Button {
                    AppHaptics.lightTap()
                    audioBook.nextWord()
                } label: {
                    GoogleIcon(
                        name: "gicon_skip_next",
                        size: 28,
                        color: audioBook.queue.isEmpty ? th.textSecondary.opacity(0.4) : th.textPrimary
                    )
                }
                .buttonStyle(.plain)
                .disabled(audioBook.queue.isEmpty)
            }

            Picker("播報模式", selection: $store.settings.audioBookNarrationMode) {
                Text("標準 韓→中→韓").tag(AudioBookNarrationMode.standardMemory)
                Text("回想 韓→留白→中").tag(AudioBookNarrationMode.thinkAndRecall)
                Text("例句 雙語完整").tag(AudioBookNarrationMode.fullWithExample)
            }
            .pickerStyle(.segmented)
        }
        .padding()
        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
    }

    // MARK: - Multi-Dimension Playlist Builder

    private func playlistBuilderCard(theme th: AppThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                GoogleIconLabel(title: "播放清單分類", icon: "gicon_tune", size: 17)
                    .font(.headline)
                    .foregroundColor(th.textPrimary)
                Spacer()
                Text("符合 \(computedBasePool.count) 字")
                    .font(.caption.weight(.bold))
                    .foregroundColor(th.primary)
            }

            if !wordBankFilteredWords.isEmpty {
                Button {
                    let eps = store.sliceIntoEpisodes(
                        wordBankFilteredWords,
                        episodeSize: store.settings.audioBookEpisodeSize
                    )
                    audioBook.applySettings(store.settings)
                    audioBook.startPlaylist(
                        episodes: eps,
                        startEpisodeIndex: 0,
                        scopeTitle: "單字庫結果（\(wordBankFilterSummary)）"
                    )
                } label: {
                    HStack {
                        GoogleIcon(name: "gicon_list", size: 16, color: th.primary)
                        Text("播單字庫目前結果（\(wordBankFilteredWords.count) 字）")
                        Spacer()
                        GoogleIcon(name: "gicon_play", size: 16, color: th.primary)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(th.cardAlt)
                    .foregroundColor(th.textPrimary)
                    .cornerRadius(10)
                }
                .buttonStyle(.plain)
            }

            // 1. Multi-select Levels
            VStack(alignment: .leading, spacing: 6) {
                Text("1. 程度分級（可多選）")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(th.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.levels, id: \.self) { lvl in
                            let selected = isLevelSelected(lvl)
                            let lvlColor = lvl == "全部" ? th.primary : th.levelColor(for: lvl)
                            Button {
                                toggleLevel(lvl)
                            } label: {
                                Text("\(lvl) \(store.countForLevel(lvl))")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(selected ? lvlColor : th.cardAlt)
                                    .foregroundColor(selected ? .white : th.textPrimary)
                                    .cornerRadius(14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // 2. Semantic Category Menu
            HStack {
                Text("2. 主題分類")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(th.textSecondary)
                Spacer()
                Menu {
                    ForEach(availableCategories, id: \.self) { cat in
                        Button {
                            store.settings.audioBookSelectedCategory = cat
                        } label: {
                            let labelText = categoryLabelWithCount(cat)
                            if store.settings.audioBookSelectedCategory == cat {
                                Label(labelText, systemImage: "checkmark")
                            } else {
                                Text(labelText)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        GoogleIcon(name: "gicon_folder", size: 14, color: th.primary)
                        Text(categoryLabelWithCount(store.settings.audioBookSelectedCategory))
                            .font(.caption.weight(.semibold))
                            .foregroundColor(th.textPrimary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(th.cardAlt)
                    .cornerRadius(8)
                }
            }

            // 3. Smart Learning-Status Playlists
            VStack(alignment: .leading, spacing: 6) {
                Text("3. 記憶狀態清單")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(th.textSecondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(AudioBookStudyFilter.allCases) { filter in
                            let isSelected = store.settings.audioBookStudyFilter == filter
                            Button {
                                store.settings.audioBookStudyFilter = filter
                            } label: {
                                let title = filter == .favorites ? "我的收藏 (\(store.favoriteCount))" : filter.rawValue
                                HStack(spacing: 4) {
                                    if filter == .favorites {
                                        GoogleIcon(
                                            name: "gicon_star_filled",
                                            size: 12,
                                            color: isSelected ? .white : th.accent
                                        )
                                    }
                                    Text(title)
                                        .font(.caption.weight(.semibold))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(isSelected ? th.primary : th.cardAlt)
                                .foregroundColor(isSelected ? .white : th.textPrimary)
                                .cornerRadius(14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Toggle("僅包含有韓文例句的單字", isOn: $store.settings.audioBookOnlyWithExample)
                .font(.subheadline)
                .foregroundColor(th.textPrimary)

            // 4. Sort & Audiobook Episodes
            VStack(alignment: .leading, spacing: 8) {
                Text("4. 排序與分集")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(th.textSecondary)

                Picker("排序", selection: $store.settings.audioBookSortOrder) {
                    ForEach(AudioBookSortOrder.allCases) { ord in
                        Text(ord.rawValue).tag(ord)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("每集字數")
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                    Spacer()
                    Picker("每集字數", selection: $store.settings.audioBookEpisodeSize) {
                        Text("整批").tag(0)
                        Text("20字").tag(20)
                        Text("30字").tag(30)
                        Text("50字").tag(50)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 230)
                }

                if computedEpisodes.count > 1 {
                    HStack {
                        Text("章節集數")
                            .font(.subheadline)
                            .foregroundColor(th.textPrimary)
                        Spacer()
                        Menu {
                            ForEach(0..<computedEpisodes.count, id: \.self) { epIdx in
                                Button {
                                    store.settings.audioBookEpisodeIndex = epIdx
                                } label: {
                                    let epWords = computedEpisodes[epIdx]
                                    let preview = "\(epWords.first?.korean ?? "") ~ \(epWords.last?.korean ?? "")"
                                    let title = "第 \(epIdx + 1) 集（\(epWords.count)字：\(preview)）"
                                    if clampedEpisodeIndex == epIdx {
                                        Label(title, systemImage: "checkmark")
                                    } else {
                                        Text(title)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                GoogleIcon(name: "gicon_list", size: 14, color: th.primary)
                                Text("第 \(clampedEpisodeIndex + 1) / \(computedEpisodes.count) 集（\(targetEpisodeWordCount)字）")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(th.textPrimary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(th.cardAlt)
                            .cornerRadius(8)
                        }
                    }
                }

                Toggle("單集循環（關閉則接續下一集）", isOn: $store.settings.audioBookLoopEpisode)
                    .font(.subheadline)
                    .foregroundColor(th.textPrimary)
            }

            Button {
                startSelectedPlaylist()
            } label: {
                GoogleIconLabel(
                    title: computedBasePool.isEmpty
                        ? "目前條件沒有單字"
                        : "套用並播放（第 \(clampedEpisodeIndex + 1) 集 · \(targetEpisodeWordCount) 字）",
                    icon: "gicon_play",
                    size: 16
                )
                .font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .editorialStampSurface(
                    theme: th,
                    background: computedBasePool.isEmpty ? th.chipBackground : th.primary,
                    foreground: computedBasePool.isEmpty ? th.textSecondary : .white,
                    cornerRadius: 12,
                    showShadow: th.isEditorial && !computedBasePool.isEmpty
                )
            }
            .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial && !computedBasePool.isEmpty))
            .disabled(computedBasePool.isEmpty)
        }
        .padding()
        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
    }

    // MARK: - Rhythm & Chinese Voice Settings

    private func playbackRhythmCard(theme th: AppThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            GoogleIconLabel(title: "雙語節奏與中文聲音", icon: "gicon_volume_up", size: 17)
                .font(.headline)
                .foregroundColor(th.textPrimary)

            HStack {
                Text("韓文重複次數")
                    .font(.subheadline)
                    .foregroundColor(th.textPrimary)
                Spacer()
                Picker("韓文重複", selection: $store.settings.audioBookKoreanRepeat) {
                    Text("1 次").tag(1)
                    Text("2 次").tag(2)
                    Text("3 次").tag(3)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 190)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("思考留白時間（回想模式）")
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                    Spacer()
                    Text(String(format: "%.1f 秒", store.settings.audioBookThinkPauseSeconds))
                        .font(.caption.monospaced())
                        .foregroundColor(th.textSecondary)
                }
                Slider(value: $store.settings.audioBookThinkPauseSeconds, in: 1.0...4.0, step: 0.5)
                    .tint(th.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("字與字之間間隔")
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                    Spacer()
                    Text(String(format: "%.1f 秒", store.settings.audioBookWordGapSeconds))
                        .font(.caption.monospaced())
                        .foregroundColor(th.textSecondary)
                }
                Slider(value: $store.settings.audioBookWordGapSeconds, in: 0.5...3.0, step: 0.5)
                    .tint(th.primary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("中文朗讀速度")
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                    Spacer()
                    Text(String(format: "%.2f", store.settings.chineseTTSRate))
                        .font(.caption.monospaced())
                        .foregroundColor(th.textSecondary)
                }
                Slider(value: $store.settings.chineseTTSRate, in: 0.38...0.60, step: 0.02)
                    .tint(th.primary)
            }

            if !speech.availableChineseVoices.isEmpty {
                HStack {
                    Text("中文聲線")
                        .font(.subheadline)
                        .foregroundColor(th.textPrimary)
                    Spacer()
                    Picker("中文聲線", selection: $store.settings.preferredChineseVoiceIdentifier) {
                        Text("自動挑台灣中文最高音質").tag("")
                        ForEach(speech.availableChineseVoices) { voice in
                            Text("\(voice.name)（\(voice.qualityLabel)）").tag(voice.id)
                        }
                    }
                    .labelsHidden()
                }
            }

            Text("韓文語音會使用設定中的 Supertonic 2（\(store.settings.supertonicVoiceStyle)）或系統備援；隨身聽模式不會更動記憶曲線排程。")
                .font(.caption)
                .foregroundColor(th.textSecondary)
        }
        .padding()
        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
    }

    // MARK: - Current Episode Track List

    private func episodeTrackListCard(theme th: AppThemePalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showTrackList.toggle()
                }
            } label: {
                HStack {
                    GoogleIconLabel(title: "本集曲目表（\(audioBook.queue.count) 字）", icon: "gicon_list", size: 17)
                        .font(.headline)
                        .foregroundColor(th.textPrimary)
                    Spacer()
                    GoogleIcon(
                        name: showTrackList ? "gicon_chevron_up" : "gicon_chevron_down",
                        size: 18,
                        color: th.textSecondary
                    )
                }
            }
            .buttonStyle(.plain)

            if showTrackList {
                if audioBook.totalEpisodesCount > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(0..<audioBook.totalEpisodesCount, id: \.self) { idx in
                                Button {
                                    audioBook.selectEpisode(idx, autoPlay: true)
                                    store.settings.audioBookEpisodeIndex = idx
                                } label: {
                                    Text("第 \(idx + 1) 集")
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(audioBook.currentEpisodeIndex == idx ? th.primary : th.cardAlt)
                                        .foregroundColor(audioBook.currentEpisodeIndex == idx ? .white : th.textPrimary)
                                        .cornerRadius(12)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                LazyVStack(spacing: 6) {
                    ForEach(Array(audioBook.queue.enumerated()), id: \.element.id) { idx, word in
                        let isActive = (idx == audioBook.currentIndex)
                        Button {
                            audioBook.jumpToWord(at: idx)
                        } label: {
                            HStack(spacing: 10) {
                                Text("\(idx + 1)")
                                    .font(.caption.monospaced())
                                    .foregroundColor(isActive ? th.primary : th.textSecondary)
                                    .frame(width: 28, alignment: .trailing)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(word.korean)
                                        .font(.subheadline.weight(isActive ? .bold : .medium))
                                        .foregroundColor(isActive ? th.primary : th.textPrimary)
                                    Text(word.meaning)
                                        .font(.caption)
                                        .foregroundColor(th.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                if isActive && audioBook.isPlaying {
                                    GoogleIcon(name: "gicon_volume_up", size: 16, color: th.primary)
                                }
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 8)
                            .background(isActive ? th.primary.opacity(0.10) : Color.clear)
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding()
        .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
    }

    // MARK: - Helpers

    private func isLevelSelected(_ level: String) -> Bool {
        let selected = store.settings.audioBookSelectedLevels
        if level == "全部" {
            return selected.isEmpty || selected.contains("全部")
        }
        return !selected.contains("全部") && selected.contains(level)
    }

    private func toggleLevel(_ level: String) {
        if level == "全部" {
            store.settings.audioBookSelectedLevels = ["全部"]
            return
        }
        var current = store.settings.audioBookSelectedLevels.filter { $0 != "全部" }
        if let idx = current.firstIndex(of: level) {
            current.remove(at: idx)
        } else {
            current.append(level)
        }
        store.settings.audioBookSelectedLevels = current.isEmpty ? ["全部"] : current
    }

    private func categoryLabelWithCount(_ cat: String) -> String {
        let levelPool = store.wordsForSelectedLevels(store.settings.audioBookSelectedLevels)
        let count = (cat == "全部") ? levelPool.count : levelPool.filter { $0.category == cat }.count
        return "\(cat) (\(count))"
    }

    private func startSelectedPlaylist() {
        let eps = computedEpisodes
        guard !eps.isEmpty else { return }
        let levelsLabel = store.settings.audioBookSelectedLevels.contains("全部")
            ? "全部"
            : store.settings.audioBookSelectedLevels.joined(separator: "+")
        let catLabel = store.settings.audioBookSelectedCategory == "全部"
            ? ""
            : "·\(store.settings.audioBookSelectedCategory)"
        let filterLabel = store.settings.audioBookStudyFilter == .all
            ? ""
            : "·\(store.settings.audioBookStudyFilter.rawValue)"

        audioBook.applySettings(store.settings)
        audioBook.startPlaylist(
            episodes: eps,
            startEpisodeIndex: clampedEpisodeIndex,
            scopeTitle: "\(levelsLabel)\(catLabel)\(filterLabel)"
        )
    }
}
