import Foundation

// MARK: - 1. Korean -다 Verb & Adjective 3-Tense Polite Conjugator

struct ConjugatedForm: Identifiable, Equatable {
    let id: String
    let label: String
    let korean: String
    let romanization: String
    let note: String
}

enum KoreanConjugator {
    private static let initials = ["ㄱ", "ㄲ", "ㄴ", "ㄷ", "ㄸ", "ㄹ", "ㅁ", "ㅂ", "ㅃ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅉ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
    private static let medials = ["ㅏ", "ㅐ", "ㅑ", "ㅒ", "ㅓ", "ㅔ", "ㅕ", "ㅖ", "ㅗ", "ㅘ", "ㅙ", "ㅚ", "ㅛ", "ㅜ", "ㅝ", "ㅞ", "ㅟ", "ㅠ", "ㅡ", "ㅢ", "ㅣ"]
    private static let finals = ["", "ㄱ", "ㄲ", "ㄳ", "ㄴ", "ㄵ", "ㄶ", "ㄷ", "ㄹ", "ㄺ", "ㄻ", "ㄼ", "ㄽ", "ㄾ", "ㄿ", "ㅀ", "ㅁ", "ㅂ", "ㅄ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]

    private static let nonVerbDaExceptions: Set<String> = [
        "바다", "사이다", "캐나다", "판다", "팬더", "소다", "아젠다", "다", "마다", "보다"
    ]

    private static let bIrregulars: Set<String> = [
        "춥다", "덥다", "쉽다", "어렵다", "맵다", "고맙다", "아름답다", "돕다", "곱다",
        "무겁다", "가볍다", "귀엽다", "즐겁다", "반갑다", "부럽다", "아깝다", "어지럽다",
        "무섭다", "차갑다", "뜨겁다", "가깝다", "싱겁다", "부드럽다", "외롭다", "괴롭다",
        "새롭다", "시끄럽다", "눕다", "굽다", "더럽다", "놀랍다", "그립다", "미웁다", "밉다",
        "자랑스럽다", "사랑스럽다", "부끄럽다", "자연스럽다", "다행스럽다", "걱정스럽다", "만족스럽다"
    ]

    private static let dIrregulars: Set<String> = [
        "듣다", "걷다", "묻다", "싣다", "깨닫다", "일컫다"
    ]

    private static let sIrregulars: Set<String> = [
        "낫다", "짓다", "붓다", "잇다", "젓다", "긋다"
    ]

    private static let reuIrregulars: Set<String> = [
        "모르다", "빠르다", "다르다", "부르다", "고르다", "흐르다", "자르다", "기르다",
        "오르다", "마르다", "누르다", "바르다", "서두르다", "구르다", "나르다", "지르다",
        "게으르다", "배부르다", "서투르다", "올바르다"
    ]

    private static let hIrregulars: Set<String> = [
        "빨갛다", "노랗다", "파랗다", "하얗다", "까맣다",
        "그렇다", "이렇다", "저렇다", "어떻다", "동그랗다", "커다랗다"
    ]

    static func conjugate(_ word: VocabWord) -> [ConjugatedForm]? {
        let ko = word.korean.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ko.count >= 2, ko.hasSuffix("다") else { return nil }
        if nonVerbDaExceptions.contains(ko) {
            // Allow 보다 when it is the verb "看", reject only non-verb nouns
            if ko != "보다" || !word.meaning.contains("看") {
                return nil
            }
        }
        // Ensure pure Hangul characters (single verb/adjective token)
        guard ko.unicodeScalars.allSatisfy({ $0.value >= 0xAC00 && $0.value <= 0xD7A3 }) else {
            return nil
        }

        if ko == "이다" {
            return [
                ConjugatedForm(id: "pres", label: "現在敬語", korean: "이에요 / 예요", romanization: "i-e-yo / ye-yo", note: "名詞結尾"),
                ConjugatedForm(id: "past", label: "過去敬語", korean: "이었어요", romanization: "i-eo-sseo-yo", note: "過去式"),
                ConjugatedForm(id: "fut", label: "未來推測", korean: "일 거예요", romanization: "il geo-ye-yo", note: "推測/未來")
            ]
        }
        if ko == "아니다" {
            return [
                ConjugatedForm(id: "pres", label: "現在敬語", korean: "아니에요", romanization: "a-ni-e-yo", note: "固定否定"),
                ConjugatedForm(id: "past", label: "過去敬語", korean: "아니었어요", romanization: "a-ni-eo-sseo-yo", note: "過去式"),
                ConjugatedForm(id: "fut", label: "未來推測", korean: "아닐 거예요", romanization: "a-nil geo-ye-yo", note: "推測/未來")
            ]
        }

        let stem = String(ko.dropLast())
        guard let lastChar = stem.last, let lastParts = splitSyllable(lastChar) else { return nil }
        let prefix = String(stem.dropLast())

        var present = ""
        var past = ""
        var future = ""
        var irregularNote = "規則活用"

        // 1. 하다 compounds
        if stem.hasSuffix("하") {
            present = prefix + "해요"
            past = prefix + "했어요"
            future = prefix + "할 거예요"
            irregularNote = "하다 變化"
        }
        // 2. ㅂ irregular (including -스럽다)
        else if bIrregulars.contains(ko) || ko.hasSuffix("스럽다") {
            let baseChar = composeSyllable(i: lastParts.i, m: lastParts.m, f: 0)
            let isBrightSpecial = (ko == "돕다" || ko == "곱다")
            present = prefix + baseChar + (isBrightSpecial ? "와요" : "워요")
            past = prefix + baseChar + (isBrightSpecial ? "왔어요" : "웠어요")
            future = prefix + baseChar + "울 거예요"
            irregularNote = "ㅂ 不規則"
        }
        // 3. ㄷ irregular
        else if dIrregulars.contains(ko) && lastParts.f == 7 {
            let lChar = composeSyllable(i: lastParts.i, m: lastParts.m, f: 8)
            let bright = isBrightVowel(lastParts.m)
            present = prefix + lChar + (bright ? "아요" : "어요")
            past = prefix + lChar + (bright ? "았어요" : "었어요")
            future = prefix + lChar + "을 거예요"
            irregularNote = "ㄷ 不規則"
        }
        // 4. ㅅ irregular
        else if sIrregulars.contains(ko) && lastParts.f == 19 {
            let openChar = composeSyllable(i: lastParts.i, m: lastParts.m, f: 0)
            let bright = isBrightVowel(lastParts.m)
            present = prefix + openChar + (bright ? "아요" : "어요")
            past = prefix + openChar + (bright ? "았어요" : "었어요")
            future = prefix + openChar + "을 거예요"
            irregularNote = "ㅅ 不規則"
        }
        // 5. 르 irregular
        else if reuIrregulars.contains(ko) && stem.hasSuffix("르"),
                let prevChar = prefix.last, let prevParts = splitSyllable(prevChar) {
            let prePrefix = String(prefix.dropLast())
            let prevWithL = composeSyllable(i: prevParts.i, m: prevParts.m, f: 8)
            let bright = isBrightVowel(prevParts.m)
            present = prePrefix + prevWithL + (bright ? "라요" : "러요")
            past = prePrefix + prevWithL + (bright ? "랐어요" : "렀어요")
            future = stem + "ㄹ"
            if let rFut = attachFinalL(to: lastParts) {
                future = prefix + rFut + " 거예요"
            } else {
                future = stem + "을 거예요"
            }
            irregularNote = "르 不規則"
        }
        // 6. ㅎ irregular adjectives
        else if hIrregulars.contains(ko) && lastParts.f == 27 {
            let aeMedial = (lastParts.m == 2 || lastParts.m == 6) ? 3 : 1 // ㅑ/ㅕ -> ㅒ, ㅏ/ㅓ -> ㅐ
            let presBase = composeSyllable(i: lastParts.i, m: aeMedial, f: 0)
            let pastBase = composeSyllable(i: lastParts.i, m: aeMedial, f: 20)
            let futBase = composeSyllable(i: lastParts.i, m: lastParts.m, f: 8)
            present = prefix + presBase + "요"
            past = prefix + pastBase + "어요"
            future = prefix + futBase + " 거예요"
            irregularNote = "ㅎ 不規則"
        }
        // 7. Regular + ㅡ drop + vowel contraction + ㄹ stem
        else {
            // Future -(으)ㄹ 거예요
            if lastParts.f == 0 {
                future = prefix + composeSyllable(i: lastParts.i, m: lastParts.m, f: 8) + " 거예요"
            } else if lastParts.f == 8 {
                future = stem + " 거예요"
            } else {
                future = stem + "을 거예요"
            }

            if lastParts.f > 0 {
                // Closed syllable stem (has final consonant)
                let bright = isBrightVowel(lastParts.m)
                present = stem + (bright ? "아요" : "어요")
                past = stem + (bright ? "았어요" : "었어요")
            } else {
                // Open syllable vowel contraction
                switch lastParts.m {
                case 0: // ㅏ (가다 -> 가요 / 갔어요)
                    present = stem + "요"
                    past = prefix + composeSyllable(i: lastParts.i, m: 0, f: 20) + "어요"
                case 4: // ㅓ (서다 -> 서요 / 섰어요)
                    present = stem + "요"
                    past = prefix + composeSyllable(i: lastParts.i, m: 4, f: 20) + "어요"
                case 1, 5, 3, 7: // ㅐ, ㅔ, ㅒ, ㅖ (보내다 -> 보내요 / 보냈어요)
                    present = stem + "요"
                    past = prefix + composeSyllable(i: lastParts.i, m: lastParts.m, f: 20) + "어요"
                case 8: // ㅗ (보다 -> 봐요 / 봤어요)
                    present = prefix + composeSyllable(i: lastParts.i, m: 9, f: 0) + "요"
                    past = prefix + composeSyllable(i: lastParts.i, m: 9, f: 20) + "어요"
                case 13: // ㅜ (배우다 -> 배워요 / 배웠어요)
                    present = prefix + composeSyllable(i: lastParts.i, m: 14, f: 0) + "요"
                    past = prefix + composeSyllable(i: lastParts.i, m: 14, f: 20) + "어요"
                case 20: // ㅣ (마시다 -> 마셔요 / 마셨어요)
                    present = prefix + composeSyllable(i: lastParts.i, m: 6, f: 0) + "요"
                    past = prefix + composeSyllable(i: lastParts.i, m: 6, f: 20) + "어요"
                case 18: // ㅡ drop (바쁘다 -> 바빠요, 쓰다 -> 써요)
                    let prevBright: Bool = {
                        if let prevChar = prefix.last, let pp = splitSyllable(prevChar) {
                            return isBrightVowel(pp.m)
                        }
                        return false
                    }()
                    let newM = prevBright ? 0 : 4
                    present = prefix + composeSyllable(i: lastParts.i, m: newM, f: 0) + "요"
                    past = prefix + composeSyllable(i: lastParts.i, m: newM, f: 20) + "어요"
                    irregularNote = "ㅡ 脫落"
                default:
                    let bright = isBrightVowel(lastParts.m)
                    present = stem + (bright ? "아요" : "어요")
                    past = stem + (bright ? "았어요" : "었어요")
                }
            }
        }

        return [
            ConjugatedForm(id: "pres", label: "現在敬語", korean: present, romanization: romanize(present), note: irregularNote),
            ConjugatedForm(id: "past", label: "過去敬語", korean: past, romanization: romanize(past), note: "過去式"),
            ConjugatedForm(id: "fut", label: "未來計畫", korean: future, romanization: romanize(future), note: "將要 / 推測")
        ]
    }

    private static func isBrightVowel(_ medialIndex: Int) -> Bool {
        medialIndex == 0 || medialIndex == 8 // ㅏ, ㅗ
    }

    private static func splitSyllable(_ ch: Character) -> (i: Int, m: Int, f: Int)? {
        guard let scalar = ch.unicodeScalars.first, scalar.value >= 0xAC00, scalar.value <= 0xD7A3 else {
            return nil
        }
        let offset = Int(scalar.value - 0xAC00)
        return (offset / 588, (offset % 588) / 28, offset % 28)
    }

    private static func composeSyllable(i: Int, m: Int, f: Int) -> String {
        let code = 0xAC00 + (i * 588) + (m * 28) + f
        guard let scalar = UnicodeScalar(code) else { return "" }
        return String(scalar)
    }

    private static func attachFinalL(to parts: (i: Int, m: Int, f: Int)) -> String? {
        guard parts.f == 0 else { return nil }
        return composeSyllable(i: parts.i, m: parts.m, f: 8)
    }

    private static let romanInitials = ["g", "kk", "n", "d", "tt", "r", "m", "b", "pp", "s", "ss", "", "j", "jj", "ch", "k", "t", "p", "h"]
    private static let romanMedials = ["a", "ae", "ya", "yae", "eo", "e", "yeo", "ye", "o", "wa", "wae", "oe", "yo", "u", "wo", "we", "wi", "yu", "eu", "ui", "i"]
    private static let romanFinals = ["", "k", "k", "k", "n", "n", "n", "t", "l", "k", "m", "l", "l", "l", "p", "l", "m", "p", "p", "t", "t", "ng", "t", "t", "k", "t", "p", "t"]

    static func romanize(_ text: String) -> String {
        var wordsOut: [String] = []
        for token in text.split(separator: " ") {
            var syllables: [String] = []
            for ch in token {
                if let p = splitSyllable(ch) {
                    syllables.append(romanInitials[p.i] + romanMedials[p.m] + romanFinals[p.f])
                } else {
                    syllables.append(String(ch))
                }
            }
            wordsOut.append(syllables.joined(separator: "-"))
        }
        return wordsOut.joined(separator: " ")
    }
}

// MARK: - 2. Cloze Sentence Context Builder

struct ClozePrompt: Equatable {
    let blankedSentence: String
    let originalSentence: String
    let hiddenSurfaceForm: String
    let sentenceMeaning: String
    let hasExampleSentence: Bool
}

enum ClozeSentenceBuilder {
    static func build(for word: VocabWord) -> ClozePrompt {
        let sentence = word.exampleKorean.trimmingCharacters(in: .whitespacesAndNewlines)
        let meaning = word.exampleMeaning.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !sentence.isEmpty else {
            return ClozePrompt(
                blankedSentence: "（本詞暫無例句，請依詞義選擇正確韓文）",
                originalSentence: word.korean,
                hiddenSurfaceForm: word.korean,
                sentenceMeaning: word.meaning,
                hasExampleSentence: false
            )
        }

        let target = word.korean.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidates: [String] = [target]

        if let forms = KoreanConjugator.conjugate(word) {
            for form in forms {
                let firstToken = form.korean.split(separator: " ").first.map(String.init) ?? form.korean
                if firstToken.count >= 2 {
                    candidates.append(firstToken)
                    if firstToken.hasSuffix("요") && firstToken.count >= 3 {
                        candidates.append(String(firstToken.dropLast()))
                    }
                }
            }
        }

        if target.hasSuffix("다") && target.count >= 2 {
            let stem = String(target.dropLast())
            candidates.append(stem)
            if target.hasSuffix("하다") && target.count >= 3 {
                let root = String(target.dropLast(2))
                candidates.append(contentsOf: [root + "해요", root + "했어요", root + "합니다", root + "해", root + "했", root + "할", root + "하"])
            }
        }

        // Longest candidates first so full conjugated form blanks cleanly
        var uniqueCandidates: [String] = []
        var seen = Set<String>()
        for c in candidates where !c.isEmpty {
            if seen.insert(c).inserted {
                uniqueCandidates.append(c)
            }
        }
        uniqueCandidates.sort { $0.count > $1.count }

        for cand in uniqueCandidates {
            if let range = sentence.range(of: cand) {
                // Expand slightly to cover attached verb ending within the same space-delimited token if stem match
                let tokenRange = expandToWordTokenPrefix(in: sentence, matchRange: range, isExact: cand == target)
                let hidden = String(sentence[tokenRange])
                var blanked = sentence
                blanked.replaceSubrange(tokenRange, with: " [ ____ ] ")
                blanked = blanked.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
                return ClozePrompt(
                    blankedSentence: blanked,
                    originalSentence: sentence,
                    hiddenSurfaceForm: hidden,
                    sentenceMeaning: meaning.isEmpty ? word.meaning : meaning,
                    hasExampleSentence: true
                )
            }
        }

        // Fallback: if surface stem is heavily irregular and didn't match verbatim, still show sentence meaning & blank prompt
        return ClozePrompt(
            blankedSentence: sentence + "  →  目標詞：[ ____ ]",
            originalSentence: sentence,
            hiddenSurfaceForm: target,
            sentenceMeaning: meaning.isEmpty ? word.meaning : meaning,
            hasExampleSentence: true
        )
    }

    private static func expandToWordTokenPrefix(in text: String, matchRange: Range<String.Index>, isExact: Bool) -> Range<String.Index> {
        if isExact { return matchRange }
        var end = matchRange.upperBound
        var steps = 0
        while end < text.endIndex && steps < 3 {
            let ch = text[end]
            if ch.isWhitespace || ch == "." || ch == "," || ch == "?" || ch == "!" {
                break
            }
            end = text.index(after: end)
            steps += 1
        }
        return matchRange.lowerBound..<end
    }
}

// MARK: - 3. Confusable 4-Choice Distractor Builder

enum QuizDistractorBuilder {
    static func buildOptions(
        for target: VocabWord,
        learnedPool: [VocabWord],
        fallbackPool: [VocabWord],
        count: Int = 4
    ) -> [VocabWord] {
        let targetMeanNorm = target.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetJamo = HangulAnalyzer.phoneticJamo(for: target.korean)

        var seenIDs: Set<UUID> = [target.id]
        var seenMeanings: Set<String> = [targetMeanNorm]
        var seenKoreans: Set<String> = [target.korean]

        func collectCandidates(from pool: [VocabWord], sampleCap: Int) -> [VocabWord] {
            var filtered: [VocabWord] = []
            for w in pool {
                if seenIDs.contains(w.id) || seenKoreans.contains(w.korean) { continue }
                let m = w.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
                if m.isEmpty || seenMeanings.contains(m) { continue }
                filtered.append(w)
            }
            if filtered.count > sampleCap {
                // Prioritize same category / same level first, then sample
                let sameCat = filtered.filter { $0.category == target.category }
                let sameLvl = filtered.filter { $0.level == target.level && $0.category != target.category }
                let rest = filtered.filter { $0.level != target.level }
                let combined = Array(sameCat.shuffled().prefix(sampleCap / 2))
                    + Array(sameLvl.shuffled().prefix(sampleCap / 3))
                    + Array(rest.shuffled().prefix(sampleCap / 3))
                filtered = combined
            }
            return filtered
        }

        let need = max(0, count - 1)
        var picked: [VocabWord] = []

        func pickConfusables(from pool: [VocabWord]) {
            guard picked.count < need else { return }
            let candidates = collectCandidates(from: pool, sampleCap: 120)
            let scored = candidates.map { w -> (VocabWord, Int) in
                let sim = HangulAnalyzer.scoreJamoSimilarity(
                    expectedJamo: targetJamo,
                    actualJamo: HangulAnalyzer.phoneticJamo(for: w.korean)
                )
                let catBonus = (w.category == target.category) ? 14 : 0
                let lenBonus = (abs(w.korean.count - target.korean.count) <= 1) ? 8 : 0
                let jitter = Int.random(in: 0...12)
                return (w, sim + catBonus + lenBonus + jitter)
            }
            .sorted { $0.1 > $1.1 }

            for (w, _) in scored {
                guard picked.count < need else { break }
                let m = w.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
                if seenIDs.contains(w.id) || seenKoreans.contains(w.korean) || seenMeanings.contains(m) {
                    continue
                }
                seenIDs.insert(w.id)
                seenKoreans.insert(w.korean)
                seenMeanings.insert(m)
                picked.append(w)
            }
        }

        // First pick from learned words (trains discrimination among words you know), then fill from fallback pool
        pickConfusables(from: learnedPool)
        if picked.count < need {
            pickConfusables(from: fallbackPool)
        }

        var options = [target] + picked
        options.shuffle()
        return options
    }
}
