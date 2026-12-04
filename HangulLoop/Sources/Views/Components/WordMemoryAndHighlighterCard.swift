import SwiftUI

struct WordMemoryAndHighlighterCard: View {
    let word: VocabWord
    let onSpeak: (String) -> Void

    @EnvironmentObject private var store: LearningStore

    private func highlightColor(for index: Int, theme th: AppThemePalette) -> Color {
        let palette: [Color] = [
            th.primary,
            th.accent,
            th.success,
            th.warning,
            Color(red: 0.56, green: 0.36, blue: 0.72)
        ]
        return palette[abs(index) % palette.count]
    }

    var body: some View {
        let th = store.theme

        VStack(alignment: .leading, spacing: 10) {
            // 1. Memory Technique
            if !word.memoryTip.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    GoogleIconLabel(title: "聯想記憶法", icon: "gicon_lightbulb", size: 14)
                        .font(.caption.weight(.bold))
                        .foregroundColor(th.warning)

                    Text(word.memoryTip)
                        .font(.caption)
                        .foregroundColor(th.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                        .fill(th.isEditorial ? th.accentSoft : th.warning.opacity(0.11))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: th.controlCornerRadius, style: .continuous)
                        .stroke(th.isEditorial ? th.primary.opacity(0.35) : th.warning.opacity(0.28), lineWidth: 1)
                )
            }

            // 2. Color-Highlighted Example & Translation
            if store.settings.showExample && !word.exampleKorean.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        GoogleIconLabel(title: "例句逐字對應", icon: "gicon_menu_book", size: 14)
                            .font(.caption.weight(.bold))
                            .foregroundColor(th.accent)

                        Spacer()

                        Button {
                            AppHaptics.lightTap()
                            onSpeak(word.exampleKorean)
                        } label: {
                            GoogleIconLabel(title: "朗讀例句", icon: "gicon_volume_up", size: 13)
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(th.accentSoft))
                                .foregroundColor(th.primary)
                                .overlay(
                                    Capsule()
                                        .stroke(th.isEditorial ? th.primary.opacity(0.4) : Color.clear, lineWidth: 1)
                                )
                        }
                        .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
                    }

                    if !word.tokenAlignments.isEmpty {
                        Text(attributedKoreanTokens(word.tokenAlignments, theme: th))
                            .font(.body.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)

                        Text(attributedChineseTokens(word.tokenAlignments, theme: th))
                            .font(.subheadline.weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)

                        if !word.exampleMeaning.isEmpty {
                            Text("完整句意：\(word.exampleMeaning)")
                                .font(.caption)
                                .foregroundColor(th.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 6)], spacing: 6) {
                            ForEach(Array(word.tokenAlignments.enumerated()), id: \.offset) { _, pair in
                                let col = highlightColor(for: pair.colorIndex, theme: th)
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(col)
                                        .frame(width: 7, height: 7)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(pair.ko) → \(pair.zh)")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundColor(th.textPrimary)
                                            .lineLimit(2)
                                        if !pair.role.isEmpty {
                                            Text(pair.role)
                                                .font(.system(size: 10))
                                                .foregroundColor(th.textSecondary)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(col.opacity(0.10))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(col.opacity(0.28), lineWidth: 1))
                                .cornerRadius(8)
                            }
                        }
                    } else {
                        Text(attributedExampleStem(word.exampleKorean, targetWord: word.korean, theme: th))
                            .font(.body.weight(.medium))
                            .fixedSize(horizontal: false, vertical: true)

                        if !word.exampleMeaning.isEmpty {
                            Text(word.exampleMeaning)
                                .font(.subheadline)
                                .foregroundColor(th.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    // 3. Grammar / Sentence Pattern
                    if !word.grammarPattern.isEmpty {
                        HStack(alignment: .top, spacing: 6) {
                            Text("句型")
                                .font(th.indexTagFont(size: 10, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(th.slateSoft)
                                .foregroundColor(th.accent)
                                .cornerRadius(5)

                            Text(word.grammarPattern)
                                .font(.caption)
                                .foregroundColor(th.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(12)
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

    private func attributedKoreanTokens(_ pairs: [ExampleTokenPair], theme th: AppThemePalette) -> AttributedString {
        var combined = AttributedString()
        for (idx, pair) in pairs.enumerated() {
            if idx > 0 {
                combined.append(AttributedString(" "))
            }
            var chunk = AttributedString(" \(pair.ko) ")
            let col = highlightColor(for: pair.colorIndex, theme: th)
            chunk.backgroundColor = col.opacity(0.24)
            chunk.foregroundColor = th.textPrimary
            combined.append(chunk)
        }
        return combined
    }

    private func attributedChineseTokens(_ pairs: [ExampleTokenPair], theme th: AppThemePalette) -> AttributedString {
        var combined = AttributedString()
        for (idx, pair) in pairs.enumerated() {
            if idx > 0 {
                combined.append(AttributedString(" "))
            }
            var chunk = AttributedString(" \(pair.zh) ")
            let col = highlightColor(for: pair.colorIndex, theme: th)
            chunk.backgroundColor = col.opacity(0.22)
            chunk.foregroundColor = th.textPrimary
            combined.append(chunk)
        }
        return combined
    }

    private func attributedExampleStem(_ sentence: String, targetWord: String, theme th: AppThemePalette) -> AttributedString {
        var result = AttributedString(sentence)
        result.foregroundColor = th.textPrimary

        let cleanTarget = targetWord.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidates: [String] = [cleanTarget]
        if cleanTarget.hasSuffix("다") && cleanTarget.count >= 2 {
            let stem = String(cleanTarget.dropLast())
            candidates.append(stem)
            if cleanTarget.hasSuffix("하다") && cleanTarget.count >= 3 {
                let root = String(cleanTarget.dropLast(2))
                candidates.append(root + "해")
                candidates.append(root + "했")
                candidates.append(root + "할")
                candidates.append(root + "하")
            }
        }

        for cand in candidates where !cand.isEmpty {
            if let range = result.range(of: cand) {
                result[range].backgroundColor = th.warning.opacity(0.28)
                break
            }
        }
        return result
    }
}
