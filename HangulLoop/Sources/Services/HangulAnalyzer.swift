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

        // Also allow matching clean keyword against extra definition if >= 3 chars and not a generic stopword
        let genericDefStopwords: Set<String> = [
            "表示", "時候", "用來", "一種", "東西", "事情", "狀態", "動作", "樣子", "指的", "用於", "具有", "成為", "進行"
        ]
        let defNorm = normalizeZh(extraDefinition)
        if inputNorm.count >= 3 && !genericDefStopwords.contains(inputNorm) && defNorm.contains(inputNorm) {
            return true
        }

        return false
    }

    private static let doubleCodaSplit: [String: (String, String)] = [
        "ㄳ": ("ㄱ", "ㅅ"), "ㄵ": ("ㄴ", "ㅈ"), "ㄶ": ("ㄴ", "ㅎ"),
        "ㄺ": ("ㄹ", "ㄱ"), "ㄻ": ("ㄹ", "ㅁ"), "ㄼ": ("ㄹ", "ㅂ"),
        "ㄽ": ("ㄹ", "ㅅ"), "ㄾ": ("ㄹ", "ㅌ"), "ㄿ": ("ㄹ", "ㅍ"),
        "ㅀ": ("ㄹ", "ㅎ"), "ㅄ": ("ㅂ", "ㅅ")
    ]

    private static let neutralCodaMap: [String: String] = [
        "ㄱ": "ㄱ", "ㄲ": "ㄱ", "ㅋ": "ㄱ", "ㄳ": "ㄱ", "ㄺ": "ㄱ",
        "ㄴ": "ㄴ", "ㄵ": "ㄴ", "ㄶ": "ㄴ",
        "ㄷ": "ㄷ", "ㅌ": "ㄷ", "ㅅ": "ㄷ", "ㅆ": "ㄷ", "ㅈ": "ㄷ", "ㅊ": "ㄷ", "ㅎ": "ㄷ",
        "ㄹ": "ㄹ", "ㄼ": "ㄹ", "ㄽ": "ㄹ", "ㄾ": "ㄹ", "ㅀ": "ㄹ",
        "ㅁ": "ㅁ", "ㄻ": "ㅁ",
        "ㅂ": "ㅂ", "ㅍ": "ㅂ", "ㄿ": "ㅂ", "ㅄ": "ㅂ",
        "ㅇ": "ㅇ"
    ]

    private static let modernVowelMerger: [String: String] = [
        "ㅔ": "ㅐ",
        "ㅖ": "ㅒ",
        "ㅚ": "ㅙ",
        "ㅞ": "ㅙ"
    ]

    /// Produces a spoken-phonetics jamo sequence accounting for liaison, 7-coda neutralization,
    /// basic nasal assimilation, and modern Seoul vowel mergers (ㅐ=ㅔ, ㅙ=ㅚ=ㅞ).
    static func phoneticJamo(for text: String) -> [String] {
        struct SyllableParts {
            var initial: String
            var medial: String
            var final: String
            var raw: String?
        }

        var parts: [SyllableParts] = []
        for scalar in text.unicodeScalars {
            let v = scalar.value
            if v >= 0xAC00 && v <= 0xD7A3 {
                let offset = Int(v - 0xAC00)
                let iIdx = offset / 588
                let mIdx = (offset % 588) / 28
                let fIdx = offset % 28
                let medial = modernVowelMerger[jungseong[mIdx]] ?? jungseong[mIdx]
                parts.append(SyllableParts(initial: choseong[iIdx], medial: medial, final: jongseong[fIdx], raw: nil))
            } else if CharacterSet.alphanumerics.contains(scalar) {
                parts.append(SyllableParts(initial: "", medial: "", final: "", raw: String(scalar).lowercased()))
            }
        }

        if parts.count >= 2 {
            for idx in 0..<(parts.count - 1) {
                guard parts[idx].raw == nil, parts[idx + 1].raw == nil else { continue }
                let coda = parts[idx].final
                guard !coda.isEmpty else { continue }

                if parts[idx + 1].initial == "ㅇ" && coda != "ㅇ" {
                    if coda == "ㅎ" {
                        parts[idx].final = ""
                    } else if let split = doubleCodaSplit[coda] {
                        parts[idx].final = split.0
                        parts[idx + 1].initial = split.1
                    } else {
                        parts[idx].final = ""
                        parts[idx + 1].initial = coda
                    }
                } else {
                    let neutral = neutralCodaMap[coda] ?? coda
                    let nextInit = parts[idx + 1].initial
                    if nextInit == "ㄴ" || nextInit == "ㅁ" {
                        if neutral == "ㄱ" { parts[idx].final = "ㅇ" }
                        else if neutral == "ㄷ" { parts[idx].final = "ㄴ" }
                        else if neutral == "ㅂ" { parts[idx].final = "ㅁ" }
                    }
                }
            }
        }

        var out: [String] = []
        out.reserveCapacity(parts.count * 3)
        for p in parts {
            if let raw = p.raw {
                out.append(raw)
            } else {
                out.append(p.initial)
                out.append(p.medial)
                if !p.final.isEmpty {
                    out.append(neutralCodaMap[p.final] ?? p.final)
                }
            }
        }
        return out
    }

    static func scoreJamoSimilarity(expectedJamo: [String], actualJamo: [String]) -> Int {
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
        missingNote: String,
        allowPhoneticMatch: Bool = false
    ) -> [SyllableDiff] {
        var diffs: [SyllableDiff] = []
        for (idx, tChar) in targetChars.enumerated() {
            let aChar = idx < actualChars.count ? actualChars[idx] : nil
            if let aChar = aChar {
                if tChar == aChar {
                    diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: aChar, status: .exact, note: "完全符合"))
                } else if allowPhoneticMatch && phoneticJamo(for: tChar) == phoneticJamo(for: aChar) {
                    diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: aChar, status: .exact, note: "同音符合（\(aChar)）"))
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
        if actualChars.count > targetChars.count {
            for extraIdx in targetChars.count..<actualChars.count {
                let extraChar = actualChars[extraIdx]
                diffs.append(
                    SyllableDiff(
                        index: extraIdx,
                        targetChar: "+\(extraChar)",
                        heardChar: extraChar,
                        status: .missing,
                        note: "多餘字元：\(extraChar)"
                    )
                )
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
        let targetPhoneticJamo = phoneticJamo(for: trimmedTarget)
        let heardPhoneticJamo = phoneticJamo(for: trimmedHeard)

        var accuracy = max(
            scoreJamoSimilarity(expectedJamo: targetJamo, actualJamo: heardJamo),
            scoreJamoSimilarity(expectedJamo: targetPhoneticJamo, actualJamo: heardPhoneticJamo)
        )
        if let phonetic = phoneticTarget?.trimmingCharacters(in: .whitespacesAndNewlines), !phonetic.isEmpty {
            let pLiteral = scoreJamoSimilarity(expectedJamo: decomposeToJamo(phonetic), actualJamo: heardJamo)
            let pNorm = scoreJamoSimilarity(expectedJamo: phoneticJamo(for: phonetic), actualJamo: heardPhoneticJamo)
            accuracy = max(accuracy, max(pLiteral, pNorm))
        }

        // Best-window subsequence check when ASR catches extra breath/particle syllables around the target word
        var matchedHeardChars = heardChars
        if !targetChars.isEmpty && heardChars.count > targetChars.count && heardChars.count <= targetChars.count + 4 {
            let winLen = targetChars.count
            let extraPenalty = (heardChars.count - winLen) * 6
            var bestWindowScore = 0
            var bestWindowSlice = heardChars
            for start in 0...(heardChars.count - winLen) {
                let slice = Array(heardChars[start..<(start + winLen)])
                let sliceStr = slice.joined()
                var s = max(
                    scoreJamoSimilarity(expectedJamo: targetJamo, actualJamo: decomposeToJamo(sliceStr)),
                    scoreJamoSimilarity(expectedJamo: targetPhoneticJamo, actualJamo: phoneticJamo(for: sliceStr))
                )
                if let phonetic = phoneticTarget?.trimmingCharacters(in: .whitespacesAndNewlines), !phonetic.isEmpty {
                    s = max(s, scoreJamoSimilarity(expectedJamo: phoneticJamo(for: phonetic), actualJamo: phoneticJamo(for: sliceStr)))
                }
                let adjusted = max(0, s - extraPenalty)
                if adjusted > bestWindowScore {
                    bestWindowScore = adjusted
                    bestWindowSlice = slice
                }
            }
            if bestWindowScore > accuracy {
                accuracy = bestWindowScore
                matchedHeardChars = bestWindowSlice
            }
        }

        let confidencePercent: Int? = confidence.flatMap { value in
            value > 0 ? Int((min(max(value, 0), 1) * 100).rounded()) : nil
        }

        let diffs = buildSyllableDiffs(
            targetChars: targetChars,
            actualChars: matchedHeardChars,
            mismatchPrefix: "聽成",
            missingNote: "未偵測到",
            allowPhoneticMatch: true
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
