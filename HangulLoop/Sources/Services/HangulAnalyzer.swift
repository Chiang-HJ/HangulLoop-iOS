import Foundation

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

    static func evaluatePronunciation(
        target: String,
        recognized: String,
        confidence: Float?,
        usedOnDeviceEngine: Bool
    ) -> SpeechComparisonResult {
        let trimmedTarget = target.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedHeard = recognized.trimmingCharacters(in: .whitespacesAndNewlines)

        let targetChars = cleanComparableCharacters(trimmedTarget)
        let heardChars = cleanComparableCharacters(trimmedHeard)

        let targetJamo = decomposeToJamo(trimmedTarget)
        let heardJamo = decomposeToJamo(trimmedHeard)

        let accuracy: Int
        if targetJamo.isEmpty {
            accuracy = 0
        } else if heardJamo.isEmpty {
            accuracy = 0
        } else {
            let maxLen = max(targetJamo.count, heardJamo.count)
            let dist = levenshteinDistance(targetJamo, heardJamo)
            let raw = max(0.0, 1.0 - Double(dist) / Double(maxLen))
            accuracy = Int((raw * 100.0).rounded())
        }

        let confidencePercent: Int? = confidence.flatMap { value in
            value > 0 ? Int((min(max(value, 0), 1) * 100).rounded()) : nil
        }

        var diffs: [SyllableDiff] = []
        for (idx, tChar) in targetChars.enumerated() {
            let hChar = idx < heardChars.count ? heardChars[idx] : nil
            if let hChar = hChar {
                if tChar == hChar {
                    diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: hChar, status: .exact, note: "完全符合"))
                } else {
                    let tj = decomposeToJamo(tChar)
                    let hj = decomposeToJamo(hChar)
                    let shared = Set(tj).intersection(Set(hj))
                    if !shared.isEmpty {
                        let detail = describeDifference(targetJamo: tj, heardJamo: hj)
                        diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: hChar, status: .partial, note: detail))
                    } else {
                        diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: hChar, status: .missing, note: "聽成 \(hChar)"))
                    }
                }
            } else {
                diffs.append(SyllableDiff(index: idx, targetChar: tChar, heardChar: nil, status: .missing, note: "未偵測到"))
            }
        }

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
            recognizedText: trimmedHeard.isEmpty ? "（未偵測到語音）" : trimmedHeard,
            accuracyPercent: accuracy,
            confidencePercent: confidencePercent,
            syllableDiffs: diffs,
            usedOnDeviceEngine: usedOnDeviceEngine,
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
