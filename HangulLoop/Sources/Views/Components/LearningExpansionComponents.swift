import SwiftUI

// MARK: - 1. Practical 3-Tense Polite Conjugation Card (-다 Verbs & Adjectives)

struct ConjugationPracticeCard: View {
    let word: VocabWord
    let onSpeak: (String) -> Void

    @EnvironmentObject private var store: LearningStore

    var body: some View {
        if let forms = KoreanConjugator.conjugate(word) {
            let th = store.theme
            let ruleNote = forms.first?.note ?? "實用活用"

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    GoogleIconLabel(title: "實戰三態活用（點字聽發音）", icon: "gicon_auto_awesome", size: 14)
                        .font(.caption.weight(.bold))
                        .foregroundColor(th.primary)

                    Spacer()

                    Text(ruleNote)
                        .font(th.indexTagFont(size: 10, weight: .semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(th.slateSoft))
                        .foregroundColor(th.accent)
                }

                HStack(spacing: 8) {
                    ForEach(forms) { form in
                        Button {
                            AppHaptics.lightTap()
                            onSpeak(form.korean)
                        } label: {
                            VStack(spacing: 4) {
                                Text(form.label)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(th.textSecondary)

                                Text(form.korean)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(th.textPrimary)
                                    .multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.72)
                                    .lineLimit(2)

                                Text("[\(form.romanization)]")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundColor(th.primary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.65)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, minHeight: 74)
                            .background(
                                RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                                    .fill(th.card)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                                    .stroke(th.isEditorial ? th.subtleRule : th.border, lineWidth: 1)
                            )
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .editorialCard(
                theme: th,
                cornerRadius: th.controlCornerRadius,
                backgroundColor: th.cardAlt,
                borderColor: th.subtleRule,
                elevated: false
            )
        }
    }
}

// MARK: - 2. Single-Hand 4-Choice Commute Quiz (Supports Blind Listening)

struct MultipleChoiceQuizSection: View {
    let word: VocabWord
    let options: [VocabWord]
    let usedHint: Bool
    @Binding var selectedOptionID: UUID?
    let onSubmit: (ReviewRating, Bool) -> Void

    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    private func optionBackground(answered: Bool, isAnswer: Bool, isPicked: Bool, theme th: AppThemePalette) -> Color {
        guard answered else { return th.card }
        if isAnswer { return th.successSoft }
        if isPicked { return th.danger.opacity(0.14) }
        return th.cardAlt
    }

    private func optionBorder(answered: Bool, isAnswer: Bool, isPicked: Bool, theme th: AppThemePalette) -> Color {
        guard answered else { return th.isEditorial ? th.inkBorder : th.border }
        if isAnswer { return th.success }
        if isPicked { return th.danger }
        return th.subtleRule
    }

    var body: some View {
        let th = store.theme
        let answered = (selectedOptionID != nil)
        let isCorrect = (selectedOptionID == word.id)

        VStack(spacing: 10) {
            VStack(spacing: 8) {
                ForEach(Array(options.enumerated()), id: \.element.id) { idx, opt in
                    let isPicked = (selectedOptionID == opt.id)
                    let isAnswer = (opt.id == word.id)
                    let bg = optionBackground(answered: answered, isAnswer: isAnswer, isPicked: isPicked, theme: th)
                    let borderCol = optionBorder(answered: answered, isAnswer: isAnswer, isPicked: isPicked, theme: th)

                    Button {
                        guard !answered else { return }
                        AppHaptics.lightTap()
                        selectedOptionID = opt.id
                        if opt.id == word.id {
                            AppHaptics.success()
                        }
                        speech.speakChinese(word.meaning, rate: store.settings.chineseTTSRate)
                    } label: {
                        HStack(spacing: 10) {
                            Text("\(idx + 1)")
                                .font(th.indexTagFont(size: 12, weight: .bold))
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(answered && isAnswer ? th.success : th.cardAlt))
                                .foregroundColor(answered && isAnswer ? .white : th.textSecondary)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(opt.meaning)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(th.textPrimary)
                                    .multilineTextAlignment(.leading)

                                if answered {
                                    Text("\(opt.korean)\(opt.romanization.isEmpty ? "" : " [\(opt.romanization)]")")
                                        .font(th.indexTagFont(size: 11, weight: .medium))
                                        .foregroundColor(isAnswer ? th.success : th.textSecondary)
                                }
                            }

                            Spacer()

                            if answered && isAnswer {
                                GoogleIcon(name: "gicon_check_circle", size: 18, color: th.success)
                            } else if answered && isPicked {
                                GoogleIcon(name: "gicon_close", size: 18, color: th.danger)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                                .fill(bg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                                .stroke(borderCol, lineWidth: answered && (isAnswer || isPicked) ? 1.6 : th.tileLineWidth)
                        )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial && !answered, pressOffset: 1))
                    .disabled(answered)
                }
            }
            .padding(.horizontal)

            if answered {
                HStack(spacing: 10) {
                    Button {
                        AppHaptics.lightTap()
                        speech.speak(word.korean, rate: store.settings.ttsRate)
                    } label: {
                        GoogleIconLabel(title: "重聽韓文", icon: "gicon_volume_up", size: 15)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .editorialCard(theme: th, cornerRadius: 12, backgroundColor: th.cardAlt, elevated: false)
                            .foregroundColor(th.textPrimary)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))

                    Button {
                        AppHaptics.lightTap()
                        let rating: ReviewRating = isCorrect ? (usedHint ? .hard : .good) : .again
                        onSubmit(rating, usedHint)
                    } label: {
                        Text(isCorrect ? (usedHint ? "記為勉強，下一題" : "答對了，下一題") : "排入重練，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialStampSurface(
                                theme: th,
                                background: isCorrect ? th.success : th.warning,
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
    }
}

// MARK: - 3. Cloze Sentence Context Quiz (Example Sentence Fill-in-the-Blank)

struct ClozeSentenceQuizSection: View {
    let word: VocabWord
    let cloze: ClozePrompt
    let options: [VocabWord]
    let blindMode: Bool
    @Binding var selectedOptionID: UUID?
    @Binding var usedAudioHint: Bool
    let onSubmit: (ReviewRating, Bool) -> Void

    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    var body: some View {
        let th = store.theme
        let answered = (selectedOptionID != nil)
        let isCorrect = (selectedOptionID == word.id)
        let lvlColor = th.levelColor(for: word.level)

        VStack(spacing: 12) {
            // Sentence Context Card
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    EditorialIssueBadge(
                        text: blindMode ? "例句盲聽克漏字" : "例句語境填空",
                        theme: th,
                        tint: th.accent,
                        softFill: th.slateSoft
                    )
                    EditorialIssueBadge(
                        text: "\(word.level) · \(word.category)",
                        theme: th,
                        tint: lvlColor,
                        softFill: lvlColor.opacity(th.isEditorial ? 0.12 : 0.14)
                    )
                    Spacer()
                    Button {
                        AppHaptics.selection()
                        store.toggleFavorite(word)
                    } label: {
                        GoogleIcon(
                            name: store.isFavorite(word) ? "gicon_star_filled" : "gicon_star",
                            size: 18,
                            color: store.isFavorite(word) ? th.primary : th.textSecondary
                        )
                    }
                    .buttonStyle(.plain)
                }

                if blindMode && !answered {
                    Button {
                        AppHaptics.lightTap()
                        speech.speak(cloze.originalSentence, rate: store.settings.ttsRate)
                    } label: {
                        VStack(spacing: 6) {
                            GoogleIcon(name: "gicon_volume_up", size: 26, color: th.primary)
                            Text("盲聽整句例句 · 點擊重播")
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(th.primary)
                            Text("句意：\(cloze.sentenceMeaning)")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(th.accentSoft))
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(answered ? cloze.originalSentence : cloze.blankedSentence)
                        .font(.title3.weight(.bold))
                        .foregroundColor(answered ? th.primary : th.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("句意：\(cloze.sentenceMeaning)")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(th.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if answered {
                    EditorialRuleDivider(theme: th)
                    HStack(spacing: 8) {
                        Text("\(word.korean)\(word.romanization.isEmpty ? "" : " [\(word.romanization)]")")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(th.success)
                        Text("·")
                            .foregroundColor(th.textSecondary)
                        Text(word.meaning)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(th.textPrimary)
                    }
                    if !word.pronunciationNote.isEmpty {
                        Text(word.pronunciationNote)
                            .font(.caption)
                            .foregroundColor(th.warning)
                    }
                } else if !blindMode {
                    HStack(spacing: 8) {
                        Button {
                            AppHaptics.lightTap()
                            usedAudioHint = true
                            speech.speak(cloze.originalSentence, rate: store.settings.ttsRate)
                        } label: {
                            GoogleIconLabel(
                                title: usedAudioHint ? "重聽例句" : "聽整句提示(加比重)",
                                icon: "gicon_volume_up",
                                size: 14
                            )
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(th.accentSoft))
                            .foregroundColor(th.primary)
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))

                        Spacer()
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .editorialCard(theme: th, cornerRadius: th.heroCornerRadius, elevated: true)
            .padding(.horizontal)

            // 4 Korean Word Choices
            VStack(spacing: 8) {
                ForEach(Array(options.enumerated()), id: \.element.id) { idx, opt in
                    let isPicked = (selectedOptionID == opt.id)
                    let isAnswer = (opt.id == word.id)
                    let bg = clozeOptionBackground(answered: answered, isAnswer: isAnswer, isPicked: isPicked, theme: th)
                    let borderCol = clozeOptionBorder(answered: answered, isAnswer: isAnswer, isPicked: isPicked, theme: th)

                    Button {
                        guard !answered else { return }
                        AppHaptics.lightTap()
                        selectedOptionID = opt.id
                        if opt.id == word.id {
                            AppHaptics.success()
                        }
                        speech.speak(cloze.originalSentence, rate: store.settings.ttsRate)
                    } label: {
                        HStack(spacing: 10) {
                            Text("\(idx + 1)")
                                .font(th.indexTagFont(size: 12, weight: .bold))
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(answered && isAnswer ? th.success : th.cardAlt))
                                .foregroundColor(answered && isAnswer ? .white : th.textSecondary)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(opt.korean)
                                    .font(.headline.weight(.bold))
                                    .foregroundColor(th.textPrimary)
                                if answered {
                                    Text(opt.meaning)
                                        .font(.caption)
                                        .foregroundColor(isAnswer ? th.success : th.textSecondary)
                                }
                            }

                            Spacer()

                            if answered && isAnswer {
                                GoogleIcon(name: "gicon_check_circle", size: 18, color: th.success)
                            } else if answered && isPicked {
                                GoogleIcon(name: "gicon_close", size: 18, color: th.danger)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                                .fill(bg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                                .stroke(borderCol, lineWidth: answered && (isAnswer || isPicked) ? 1.6 : th.tileLineWidth)
                        )
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial && !answered, pressOffset: 1))
                    .disabled(answered)
                }
            }
            .padding(.horizontal)

            if answered {
                HStack(spacing: 10) {
                    Button {
                        AppHaptics.lightTap()
                        speech.speak(cloze.originalSentence, rate: store.settings.ttsRate)
                    } label: {
                        GoogleIconLabel(title: "再聽整句", icon: "gicon_volume_up", size: 15)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .editorialCard(theme: th, cornerRadius: 12, backgroundColor: th.cardAlt, elevated: false)
                            .foregroundColor(th.textPrimary)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))

                    Button {
                        AppHaptics.lightTap()
                        let rating: ReviewRating = isCorrect ? (usedAudioHint ? .hard : .good) : .again
                        onSubmit(rating, usedAudioHint)
                    } label: {
                        Text(isCorrect ? (usedAudioHint ? "記為勉強，下一題" : "語境掌握，下一題") : "排入重練，下一題")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .editorialStampSurface(
                                theme: th,
                                background: isCorrect ? th.success : th.warning,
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
    }

    private func clozeOptionBackground(answered: Bool, isAnswer: Bool, isPicked: Bool, theme th: AppThemePalette) -> Color {
        guard answered else { return th.card }
        if isAnswer { return th.successSoft }
        if isPicked { return th.danger.opacity(0.14) }
        return th.cardAlt
    }

    private func clozeOptionBorder(answered: Bool, isAnswer: Bool, isPicked: Bool, theme th: AppThemePalette) -> Color {
        guard answered else { return th.isEditorial ? th.inkBorder : th.border }
        if isAnswer { return th.success }
        if isPicked { return th.danger }
        return th.subtleRule
    }
}
