import Foundation

struct KoreanTypingEvaluation {
    let isExactMatch: Bool
    let accuracyPercent: Int
    let syllableDiffs: [SyllableDiff]
    let feedback: String
}

enum HangulAnalyzer {
    static let choseong: [String] = [
        "ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ",
        "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"
    ]

    static let jungseong: [String] = [
        "ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅗ", "ㅘ",
        "ㅙ", "ㅚ", "ㅛ", "ㅜ", "ㅝ", "ㅞ", "ㅟ", "ㅠ", "ㅡ", "ㅢ", "ㅣ"
    ]

    static let jongseong: [String] = [
        "", "ㄱ", "ㄲ", "ㄳ", "ㄴ", "ㄵ", "ㄶ", "ㄷ", "ㄹ", "ㄺ",
        "ㄻ", "ㄼ", "ㄽ", "ㄾ", "ㄿ", "ㅀ", "ㅁ", "ㅂ", "ㅄ", "ㅅ",
        "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"
    ]

    private static let choseongRom: [String] = [
        "g", "kk", "n", "d", "tt", "r", "m", "b", "pp",
        "s", "ss", "", "j", "jj", "ch", "k", "t", "p", "h"
    ]

    private static let jungseongRom: [String] = [
        "a", "ae", "ya", "yae", "eo", "e", "yeo", "ye", "o", "wa",
        "wae", "oe", "yo", "u", "wo", "we", "wi", "yu", "eu", "ui", "i"
    ]

    private static let jongseongRom: [String] = [
        "", "k", "k", "k", "n", "n", "n", "t", "l", "k",
        "m", "p", "l", "l", "p", "l", "m", "p", "p", "t",
        "t", "ng", "t", "t", "k", "t", "p", "t"
    ]

    /// Assemble one Hangul syllable block from Unicode Jamo indices.
    static func composeSyllable(initialIndex: Int, medialIndex: Int, finalIndex: Int = 0) -> String {
        guard initialIndex >= 0, initialIndex < choseong.count,
              medialIndex >= 0, medialIndex < jungseong.count,
              finalIndex >= 0, finalIndex < jongseong.count else {
            return ""
        }
        let code = 0xAC00 + (initialIndex * 21 + medialIndex) * 28 + finalIndex
        guard let scalar = UnicodeScalar(code) else { return "" }
        return String(Character(scalar))
    }

    static func approximateRomanization(initialIndex: Int, medialIndex: Int, finalIndex: Int = 0) -> String {
        guard initialIndex >= 0, initialIndex < choseongRom.count,
              medialIndex >= 0, medialIndex < jungseongRom.count,
              finalIndex >= 0, finalIndex < jongseongRom.count else {
            return ""
        }
        return choseongRom[initialIndex] + jungseongRom[medialIndex] + jongseongRom[finalIndex]
    }

    /// Decompose a Hangul string into individual Jamo characters (skipping spaces and punctuation).
    static func decomposeToJamo(_ text: String) -> [String] {
        var result: [String] = []
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if v >= 0xAC00 && v <= 0xD7A3 {
                let idx = Int(v - 0xAC00)
                let jong = idx % 28
                let jung = ((idx - jong) / 28) % 21
                let cho = ((idx - jong) / 28) / 21
                result.append(choseong[cho])
                result.append(jungseong[jung])
                if jong > 0 {
                    result.append(jongseong[jong])
                }
            } else if isHangulJamoOrCompat(v) {
                result.append(String(scalar))
            } else if CharacterSet.decimalDigits.contains(scalar) || CharacterSet.letters.contains(scalar) {
                result.append(String(scalar).lowercased())
            }
        }
        return result
    }

    static func cleanComparableCharacters(_ text: String) -> [String] {
        text.unicodeScalars.compactMap { scalar in
            let v = scalar.value
            if (v >= 0xAC00 && v <= 0xD7A3) || isHangulJamoOrCompat(v) ||
                CharacterSet.decimalDigits.contains(scalar) || CharacterSet.letters.contains(scalar) {
                return String(scalar).lowercased()
            }
            return nil
        }
    }

    private static func isHangulJamoOrCompat(_ v: UInt32) -> Bool {
        (v >= 0x3131 && v <= 0x318E) || (v >= 0x1100 && v <= 0x11FF)
    }

    static func levenshteinDistance<T: Equatable>(_ lhs: [T], _ rhs: [T]) -> Int {
        if lhs.isEmpty { return rhs.count }
        if rhs.isEmpty { return lhs.count }

        var prev = Array(0...rhs.count)
        for i in 1...lhs.count {
            var curr = [i] + Array(repeating: 0, count: rhs.count)
            for j in 1...rhs.count {
                let cost = lhs[i - 1] == rhs[j - 1] ? 0 : 1
                curr[j] = min(
                    prev[j] + 1,
                    curr[j - 1] + 1,
                    prev[j - 1] + cost
                )
            }
            prev = curr
        }
        return prev[rhs.count]
    }

    static func extractActualPronunciation(from pronunciationNote: String) -> String? {
        let marker = "實際讀音："
        guard let range = pronunciationNote.range(of: marker) else { return nil }
        let after = pronunciationNote[range.upperBound...]
        let clean = after.split(whereSeparator: { ch in
            ch == "（" || ch == "(" || ch == "·" || ch == "\n"
        }).first.map(String.init)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return clean.isEmpty ? nil : clean
    }

    static func evaluateChineseAnswer(
        userInput: String,
        expectedMeaning: String,
        extraDefinition: String = ""
    ) -> Bool {
        func normalizeZh(_ s: String) -> String {
            var cleaned = s.trimmingCharacters(in: .whitespacesAndNewlines)
            // Strip parenthetical hints like （敬語） or (正式)
            cleaned = cleaned.replacingOccurrences(of: "（[^）]*）", with: "", options: .regularExpression)
            cleaned = cleaned.replacingOccurrences(of: "\\([^)]*\\)", with: "", options: .regularExpression)
            cleaned = cleaned.replacingOccurrences(of: "[\\s.,!?。，！？…「」『』]", with: "", options: .regularExpression)
            return cleaned.lowercased()
        }

        let inputNorm = normalizeZh(userInput)
        guard !inputNorm.isEmpty else { return false }

        let fullMeaningNorm = normalizeZh(expectedMeaning)
        if inputNorm == fullMeaningNorm {
            return true
        }

        let separators = CharacterSet(charactersIn: "、／/,，;；")
        let tokens = expectedMeaning.components(separatedBy: separators)
            .map { normalizeZh($0) }
            .filter { !$0.isEmpty }

        for tok in tokens {
            if tok == inputNorm {
                return true
            }
            if tok.count >= 2 && inputNorm.count >= 2 {
                if tok.contains(inputNorm) || inputNorm.contains(tok) {
                    return true
                }
            }
        }

        // Also allow matching clean keyword against extra definition if >= 2 characters
        let defNorm = normalizeZh(extraDefinition)
        if inputNorm.count >= 2 && defNorm.contains(inputNorm) {
            return true
        }

        return false
    }

    private static func scoreJamoSimilarity(expectedJamo: [String], actualJamo: [String]) -> Int {
        guard !expectedJamo.isEmpty, !actualJamo.isEmpty else { return 0 }
        let maxLen = max(expectedJamo.count, actualJamo.count)
        let dist = levenshteinDistance(expectedJamo, actualJamo)
        let raw = max(0.0, 1.0 - Double(dist) / Double(maxLen))
        return Int((raw * 100.0).rounded())
    }

    private static func buildSyllableDiffs(
        targetChars: [String],
        actualChars: [String],
        mismatchPrefix: String,
        missingNote: String
    ) -> [SyllableDiff] {
        var diffs: [SyllableDiff] = []
        for (idx, tChar) in targetChars.enumerated() {
            let aChar = idx < actualChars.count ? actualChars[idx] : nil
            if let aChar = aChar {
                if tChar == aChar {
                    diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: aChar, status: .exact, note: "完全符合"))
                } else {
                    let tj = decomposeToJamo(tChar)
                    let aj = decomposeToJamo(aChar)
                    let shared = Set(tj).intersection(Set(aj))
                    if !shared.isEmpty {
                        let detail = describeDifference(targetJamo: tj, heardJamo: aj)
                        diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: aChar, status: .partial, note: detail))
                    } else {
                        diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: aChar, status: .missing, note: "\(mismatchPrefix) \(aChar)"))
                    }
                }
            } else {
                diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: nil, status: .missing, note: missingNote))
            }
        }
        return diffs
    }

    static func evaluateKoreanTypingAnswer(
        userInput: String,
        expectedKorean: String
    ) -> KoreanTypingEvaluation {
        let normalizedTarget = expectedKorean.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedInput = userInput.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)

        let targetChars = cleanComparableCharacters(normalizedTarget)
        let typedChars = cleanComparableCharacters(normalizedInput)
        let isExact = !targetChars.isEmpty && targetChars == typedChars

        let accuracy = isExact ? 100 : scoreJamoSimilarity(
            expectedJamo: decomposeToJamo(normalizedTarget),
            actualJamo: decomposeToJamo(normalizedInput)
        )
        let diffs = buildSyllableDiffs(
            targetChars: targetChars,
            actualChars: typedChars,
            mismatchPrefix: "輸入為",
            missingNote: "未輸入"
        )

        let feedback: String
        if isExact {
            feedback = "拼寫完全正確！"
        } else if accuracy >= 70 {
            feedback = "非常接近！請對照上方橘色字母細微差異。"
        } else {
            feedback = "拼寫略有差異，建議對照正解與逐音節差異再複習一次。"
        }

        return KoreanTypingEvaluation(
            isExactMatch: isExact,
            accuracyPercent: accuracy,
            syllableDiffs: diffs,
            feedback: feedback
        )
    }

    static func evaluatePronunciation(
        target: String,
        phoneticTarget: String? = nil,
        recognized: String,
        confidence: Float?,
        usedOnDeviceEngine: Bool,
        engineLabel: String = ""
    ) -> SpeechComparisonResult {
        let trimmedTarget = target.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedHeard = recognized.trimmingCharacters(in: .whitespacesAndNewlines)

        let targetChars = cleanComparableCharacters(trimmedTarget)
        let heardChars = cleanComparableCharacters(trimmedHeard)

        let targetJamo = decomposeToJamo(trimmedTarget)
        let heardJamo = decomposeToJamo(trimmedHeard)

        var accuracy = scoreJamoSimilarity(expectedJamo: targetJamo, actualJamo: heardJamo)
        if let phonetic = phoneticTarget?.trimmingCharacters(in: .whitespacesAndNewlines), !phonetic.isEmpty {
            let phoneticScore = scoreJamoSimilarity(expectedJamo: decomposeToJamo(phonetic), actualJamo: heardJamo)
            accuracy = max(accuracy, phoneticScore)
        }

        let confidencePercent: Int? = confidence.flatMap { value in
            value > 0 ? Int((min(max(value, 0), 1) * 100).rounded()) : nil
        }

        let diffs = buildSyllableDiffs(
            targetChars: targetChars,
            actualChars: heardChars,
            mismatchPrefix: "聽成",
            missingNote: "未偵測到"
        )

        let feedback: String
        if accuracy >= 95 {
            feedback = "發音非常標準！辨識結果與目標完全一致。"
        } else if accuracy >= 75 {
            feedback = "很接近了！留意橘色標記的字母細節再唸一次。"
        } else if accuracy >= 40 {
            feedback = "已抓到部分音節，建議先聽標準發音再放慢跟讀。"
        } else if trimmedHeard.isEmpty {
            feedback = "沒有偵測到清晰韓文語音，請靠近麥克風再試一次。"
        } else {
            feedback = "辨識結果差異較大，試著重聽標準音並對比自己錄音。"
        }

        return SpeechComparisonResult(
            targetText: trimmedTarget,
            recognizedText: trimmedHeard.isEmpty ? "（未偵測到清晰韓文語音）" : trimmedHeard,
            accuracyPercent: accuracy,
            confidencePercent: confidencePercent,
            syllableDiffs: diffs,
            usedOnDeviceEngine: usedOnDeviceEngine,
            engineLabel: engineLabel.isEmpty ? (usedOnDeviceEngine ? "裝置離線" : "系統辨識") : engineLabel,
            feedback: feedback
        )
    }

    private static func describeDifference(targetJamo: [String], heardJamo: [String]) -> String {
        var notes: [String] = []
        if targetJamo.count >= 1 && heardJamo.count >= 1 && targetJamo[0] != heardJamo[0] {
            notes.append("子音 \(targetJamo[0])→\(heardJamo[0])")
        }
        if targetJamo.count >= 2 && heardJamo.count >= 2 && targetJamo[1] != heardJamo[1] {
            notes.append("母音 \(targetJamo[1])→\(heardJamo[1])")
        }
        let targetFinal = targetJamo.count >= 3 ? targetJamo[2] : ""
        let heardFinal = heardJamo.count >= 3 ? heardJamo[2] : ""
        if targetFinal != heardFinal {
            let tDesc = targetFinal.isEmpty ? "無收音" : targetFinal
            let hDesc = heardFinal.isEmpty ? "無收音" : heardFinal
            notes.append("收音 \(tDesc)→\(hDesc)")
        }
        return notes.isEmpty ? "音近差異" : notes.joined(separator: "、")
    }
}
