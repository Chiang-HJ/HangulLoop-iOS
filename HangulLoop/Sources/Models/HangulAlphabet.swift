import Foundation

enum HangulLetterCategory: String, CaseIterable, Identifiable {
    case basicConsonant = "基本子音／輔音 (14)"
    case basicVowel = "基本母音／元音 (10)"
    case doubleConsonant = "雙子音／緊音輔音 (5)"
    case compoundVowel = "複合母音／複元音 (11)"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .basicConsonant: return "基本子音(輔音)"
        case .doubleConsonant: return "雙子音／緊音"
        case .basicVowel: return "基本母音(元音)"
        case .compoundVowel: return "複合母音(元音)"
        }
    }

    var isVowel: Bool {
        self == .basicVowel || self == .compoundVowel
    }
}

struct HangulLetter: Identifiable, Hashable {
    let id: String
    let symbol: String
    let letterName: String
    let sampleSyllable: String
    let romanization: String
    let mandarinTip: String
    let memoryTip: String
    let structureTip: String
    let strokeGuide: String
    let category: HangulLetterCategory
    let jamoIndex: Int
}

struct BatchimRule: Identifiable {
    let id = UUID()
    let consonants: String
    let representative: String
    let soundTip: String
    let example: String
    let exampleMeaning: String
}

struct SoundChangeRule: Identifiable {
    let id = UUID()
    let title: String
    let ruleSummary: String
    let exampleWritten: String
    let exampleSpoken: String
    let exampleMeaning: String
}

struct ConsonantContrastRow: Identifiable {
    let id = UUID()
    let groupName: String
    let plain: String
    let aspirated: String?
    let tense: String
}

enum HangulAlphabetData {
    static let allLetters: [HangulLetter] = basicConsonants + basicVowels + doubleConsonants + compoundVowels

    static let consonantContrasts: [ConsonantContrastRow] = [
        ConsonantContrastRow(groupName: "g / k 音組", plain: "가", aspirated: "카", tense: "까"),
        ConsonantContrastRow(groupName: "d / t 音組", plain: "다", aspirated: "타", tense: "따"),
        ConsonantContrastRow(groupName: "b / p 音組", plain: "바", aspirated: "파", tense: "빠"),
        ConsonantContrastRow(groupName: "s 音組", plain: "사", aspirated: nil, tense: "싸"),
        ConsonantContrastRow(groupName: "j / ch 音組", plain: "자", aspirated: "차", tense: "짜")
    ]

    static let basicConsonants: [HangulLetter] = [
        HangulLetter(
            id: "c_g", symbol: "ㄱ", letterName: "기역", sampleSyllable: "가", romanization: "g / k",
            mandarinTip: "字首輕唸近「ㄍ」(不送氣)；夾在母音間帶點濁音；字尾收音呈 [k] 止住氣流。",
            memoryTip: "字形像彎曲的鐮刀或「勾 (`g`)」，勾住舌根發聲；放字尾變成止住氣流的 [k]。",
            structureTip: "子音／輔音 (平音・不送氣)", strokeGuide: "1 筆：由左向右畫橫後直接向下折。",
            category: .basicConsonant, jamoIndex: 0
        ),
        HangulLetter(
            id: "c_n", symbol: "ㄴ", letterName: "니은", sampleSyllable: "나", romanization: "n",
            mandarinTip: "舌尖輕抵上齒齦，類似中文「ㄋ」。",
            memoryTip: "字形像側臉的鼻子 (`Nose`) 與往上頂的舌尖，聯想英文 N / 中文「ㄋ」。",
            structureTip: "子音／輔音 (鼻音)", strokeGuide: "1 筆：由上向下畫豎後直接向右折。",
            category: .basicConsonant, jamoIndex: 2
        ),
        HangulLetter(
            id: "c_d", symbol: "ㄷ", letterName: "디귿", sampleSyllable: "다", romanization: "d / t",
            mandarinTip: "字首不送氣近「ㄉ」；字尾收音呈 [t] 舌尖抵住不爆破。",
            memoryTip: "像向右開口的門 (`Door`)，把 ㄴ 頭上多加一橫門楣蓋起來，唸「ㄉ (Door)」。",
            structureTip: "子音／輔音 (平音・不送氣)", strokeGuide: "2 筆：① 先畫上方短橫 ② 寫成 ㄴ 接上封左側。",
            category: .basicConsonant, jamoIndex: 3
        ),
        HangulLetter(
            id: "c_r", symbol: "ㄹ", letterName: "리을", sampleSyllable: "라", romanization: "r / l",
            mandarinTip: "字首或母音間像輕彈一下的「r/l」；字尾收音舌尖貼上顎唸「l」。",
            memoryTip: "彎彎曲曲像蛇行的小河 (`River`) 或捲動的舌頭，字首輕彈、字尾唸 `l`。",
            structureTip: "子音／輔音 (流音)", strokeGuide: "3 筆：① 寫 ㄱ ② 中間短橫 ③ 左下寫 ㄴ 接成 S 形。",
            category: .basicConsonant, jamoIndex: 5
        ),
        HangulLetter(
            id: "c_m", symbol: "ㅁ", letterName: "미음", sampleSyllable: "마", romanization: "m",
            mandarinTip: "像方框嘴巴，雙唇閉合唸「ㄇ」。",
            memoryTip: "正正方方就像一張嘴巴 (`Mouth`)，雙唇閉起來發出「ㄇ (Mouth)」。",
            structureTip: "子音／輔音 (鼻音)", strokeGuide: "3 筆：① 先左豎 ② 上橫折右豎 ③ 下橫封口。",
            category: .basicConsonant, jamoIndex: 6
        ),
        HangulLetter(
            id: "c_b", symbol: "ㅂ", letterName: "비읍", sampleSyllable: "바", romanization: "b / p",
            mandarinTip: "不送氣的「ㄅ」；字尾收音雙唇閉緊呈 [p] 不送氣。",
            memoryTip: "像盛水的小水桶／水杯 (`Bucket`) 兩旁豎起提耳，唸「ㄅ (Bucket)」。",
            structureTip: "子音／輔音 (平音・不送氣)", strokeGuide: "4 筆：① 左豎 ② 右豎 ③ 中間橫 ④ 底部橫封口。",
            category: .basicConsonant, jamoIndex: 7
        ),
        HangulLetter(
            id: "c_s", symbol: "ㅅ", letterName: "시옷", sampleSyllable: "사", romanization: "s / sh",
            mandarinTip: "平緩送氣唸「ㄙ」；遇見 ㅣ、ㅑ、ㅕ、ㅛ、ㅠ 時帶點「ㄒ(sh)」音。",
            memoryTip: "像站的兩腿「人 (`ㅅ`)」或尖尖的牙齒，氣流從門牙縫「絲絲 (`s`)」跑出來。",
            structureTip: "子音／輔音 (摩擦音)", strokeGuide: "2 筆：① 先寫左撇 ② 從中段向右下方寫捺。",
            category: .basicConsonant, jamoIndex: 9
        ),
        HangulLetter(
            id: "c_ng", symbol: "ㅇ", letterName: "이응", sampleSyllable: "아", romanization: "無聲 / ng",
            mandarinTip: "在字首不發音（佔位符）；在字尾收音唸「ㄤ/ㄥ」後鼻音 [ng]。",
            memoryTip: "長得像數字「0」：放字首是零子音（不發音，用來襯托母音）；放字尾是共鳴圓孔 `[ng]`。",
            structureTip: "子音／輔音 (零聲母／鼻尾音)", strokeGuide: "1 筆：從正上方起筆，逆時針畫一圈封口。",
            category: .basicConsonant, jamoIndex: 11
        ),
        HangulLetter(
            id: "c_j", symbol: "ㅈ", letterName: "지읒", sampleSyllable: "자", romanization: "j",
            mandarinTip: "不送氣的「ㄐ/ㄗ」，舌面輕貼上顎。",
            memoryTip: "像 `ㅅ` 頭上戴頂平帽（擋住氣流），阻氣後鬆開唸不吐氣的「ㄗ／ㄐ (`j`)」。",
            structureTip: "子音／輔音 (平音・不送氣)", strokeGuide: "2 筆：① 橫後直接撇向左下 ② 從中段寫右捺。",
            category: .basicConsonant, jamoIndex: 12
        ),
        HangulLetter(
            id: "c_ch", symbol: "ㅊ", letterName: "치읓", sampleSyllable: "차", romanization: "ch",
            mandarinTip: "強送氣（激音）的「ㄑ/ㄘ」，氣流明顯吐出。",
            memoryTip: "在 `ㅈ` 頭頂多冒出一小撇氣流 → `ㅈ` 的強噴氣升級版，唸「ㄘ／ㄑ (`ch`)」。",
            structureTip: "子音／輔音 (激音・強送氣)", strokeGuide: "3 筆：① 頂端一點或短橫 ② 寫 ㅈ。",
            category: .basicConsonant, jamoIndex: 14
        ),
        HangulLetter(
            id: "c_k", symbol: "ㅋ", letterName: "키읔", sampleSyllable: "카", romanization: "k",
            mandarinTip: "強送氣的「ㄎ」，手放嘴前要有明顯氣流。",
            memoryTip: "把 `ㄱ` 中間再刺出一條噴氣線 → `ㄱ` 的強送氣版，唸「ㄎ (`k`)」。",
            structureTip: "子音／輔音 (激音・強送氣)", strokeGuide: "2 筆：① 寫 ㄱ ② 中間補一短橫。",
            category: .basicConsonant, jamoIndex: 15
        ),
        HangulLetter(
            id: "c_t", symbol: "ㅌ", letterName: "티읕", sampleSyllable: "타", romanization: "t",
            mandarinTip: "強送氣的「ㄊ」，吐氣感明顯。",
            memoryTip: "在 `ㄷ` 中間加一橫像英文大寫 `E` → `ㄷ` 的噴氣升級版，用力吐氣唸「ㄊ (`t`)」。",
            structureTip: "子音／輔音 (激音・強送氣)", strokeGuide: "3 筆：① 上橫 ② 中橫 ③ 寫 ㄴ 接上左側。",
            category: .basicConsonant, jamoIndex: 16
        ),
        HangulLetter(
            id: "c_p", symbol: "ㅍ", letterName: "피읖", sampleSyllable: "파", romanization: "p",
            mandarinTip: "強送氣的「ㄆ」，雙唇用力爆破送氣。",
            memoryTip: "把 `ㅂ` 拆成上下兩橫、兩根柱子撐起像字母「ㅠ/ㅍ」→ `ㅂ` 的爆破噴氣版，唸「ㄆ (`p`)」。",
            structureTip: "子音／輔音 (激音・強送氣)", strokeGuide: "4 筆：① 上橫 ② 左豎 ③ 右豎 ④ 下橫。",
            category: .basicConsonant, jamoIndex: 17
        ),
        HangulLetter(
            id: "c_h", symbol: "ㅎ", letterName: "히읗", sampleSyllable: "하", romanization: "h",
            mandarinTip: "從喉嚨輕呼氣的「ㄏ」。",
            memoryTip: "底下喉嚨 `ㅇ` 上面戴著一頂小帽（`Hat`）→ 聯想 `Hat` 戴帽子哈氣唸「ㄏ (`h`)」。",
            structureTip: "子音／輔音 (喉擦音)", strokeGuide: "3 筆：① 頂端短橫或點 ② 長橫 ③ 下方畫圓圈 ㅇ。",
            category: .basicConsonant, jamoIndex: 18
        )
    ]

    static let doubleConsonants: [HangulLetter] = [
        HangulLetter(
            id: "dc_kk", symbol: "ㄲ", letterName: "쌍기역", sampleSyllable: "까", romanization: "kk",
            mandarinTip: "喉嚨緊繃、不吐氣且音調略高的重音「ㄍ」。",
            memoryTip: "兩個 `ㄱ` 緊緊擠在一起 → 把「ㄍ」憋緊不吐氣、用力彈出高重音。",
            structureTip: "雙子音／緊音輔音 (不送氣)", strokeGuide: "2 筆：連續寫兩個靠緊的 ㄱ（先左後右）。",
            category: .doubleConsonant, jamoIndex: 1
        ),
        HangulLetter(
            id: "dc_tt", symbol: "ㄸ", letterName: "쌍디귿", sampleSyllable: "따", romanization: "tt",
            mandarinTip: "喉嚨緊繃用力唸出不吐氣的「ㄉ」，音高微升。",
            memoryTip: "兩個 `ㄷ` 並肩貼緊 → 舌尖用力頂住不吐氣、重壓發「ㄉ (`tt`)」。",
            structureTip: "雙子音／緊音輔音 (不送氣)", strokeGuide: "4 筆：依序寫兩個靠緊的 ㄷ（先左後右）。",
            category: .doubleConsonant, jamoIndex: 4
        ),
        HangulLetter(
            id: "dc_pp", symbol: "ㅃ", letterName: "쌍비읍", sampleSyllable: "빠", romanization: "pp",
            mandarinTip: "雙唇緊閉蓄力後不送氣彈出「ㄅ」。",
            memoryTip: "兩個 `ㅂ` 並肩貼緊 → 雙唇緊閉蓄滿力，不漏氣硬彈出「ㄅ (`pp`)」（像 `오빠`）。",
            structureTip: "雙子音／緊音輔音 (不送氣)", strokeGuide: "8 筆：依序寫兩個窄版的 ㅂ（先左後右）。",
            category: .doubleConsonant, jamoIndex: 8
        ),
        HangulLetter(
            id: "dc_ss", symbol: "ㅆ", letterName: "쌍시옷", sampleSyllable: "싸", romanization: "ss",
            mandarinTip: "牙縫緊縮、氣流集中且音調較高的「ㄙ」。",
            memoryTip: "兩個 `ㅅ` 並肩站立 → 牙齒咬緊集中擠出銳利的「ㄙ (`ss`)」（如 `비싸다` 貴、`싸다` 便宜）。",
            structureTip: "雙子音／緊音輔音 (緊音)", strokeGuide: "4 筆：依序寫兩個 ㅅ（先左後右）。",
            category: .doubleConsonant, jamoIndex: 10
        ),
        HangulLetter(
            id: "dc_jj", symbol: "ㅉ", letterName: "쌍지읒", sampleSyllable: "짜", romanization: "jj",
            mandarinTip: "喉部用力不吐氣的重音「ㄐ/ㄗ」。",
            memoryTip: "兩個 `ㅈ` 並肩擠緊 → 用力彈出不吐氣的「ㄗ／ㄐ (`jj`)」（如 `진짜` 真的、`짜다` 鹹）。",
            structureTip: "雙子音／緊音輔音 (不送氣)", strokeGuide: "4 筆：依序寫兩個 ㅈ（先左後右）。",
            category: .doubleConsonant, jamoIndex: 13
        )
    ]

    static let basicVowels: [HangulLetter] = [
        HangulLetter(
            id: "v_a", symbol: "ㅏ", letterName: "아", sampleSyllable: "아", romanization: "a",
            mandarinTip: "嘴巴自然張大唸「啊」。",
            memoryTip: "人 (`ㅣ`) 的右外側升起太陽 (`短橫`) → 面向陽光開心張口大喊「啊 (`a`)」（口訣：**朝右＝啊**）。",
            structureTip: "母音／元音 (接在子音右邊)", strokeGuide: "2 筆：① 由上向下畫長豎 ② 中間向右畫短橫。",
            category: .basicVowel, jamoIndex: 0
        ),
        HangulLetter(
            id: "v_ya", symbol: "ㅑ", letterName: "야", sampleSyllable: "야", romanization: "ya",
            mandarinTip: "「ㄧ」快速滑向「啊」，唸「呀」。",
            memoryTip: "`ㅏ` 多加一橫（加 `y-` 音）→ 兩橫朝右，像驚訝喊兩聲「呀 (`ya`)」。",
            structureTip: "母音／元音 (接在子音右邊)", strokeGuide: "3 筆：① 長豎 ② 上方右短橫 ③ 下方右短橫。",
            category: .basicVowel, jamoIndex: 2
        ),
        HangulLetter(
            id: "v_eo", symbol: "ㅓ", letterName: "어", sampleSyllable: "어", romanization: "eo",
            mandarinTip: "嘴型放鬆微張唸「哦」（似英文 up 的母音，嘴唇不要噘圓）。",
            memoryTip: "短橫縮到人 (`ㅣ`) 的左側裏面 → 嘴放鬆往內收唸「哦 (`eo`)」（口訣：**朝左＝哦**）。",
            structureTip: "母音／元音 (接在子音右邊)", strokeGuide: "2 筆：① 先寫左側短橫 ② 再畫右側長豎。",
            category: .basicVowel, jamoIndex: 4
        ),
        HangulLetter(
            id: "v_yeo", symbol: "ㅕ", letterName: "여", sampleSyllable: "여", romanization: "yeo",
            mandarinTip: "「ㄧ」快速滑向「ㅓ」，嘴不噘圓。",
            memoryTip: "`ㅓ` 多加一橫（加 `y-` 音）→ 兩短橫都在左側，從 `i` 滑向放鬆的「哦 (`yeo`)」。",
            structureTip: "母音／元音 (接在子音右邊)", strokeGuide: "3 筆：① 上短橫 ② 下短橫 ③ 右側長豎。",
            category: .basicVowel, jamoIndex: 6
        ),
        HangulLetter(
            id: "v_o", symbol: "ㅗ", letterName: "오", sampleSyllable: "오", romanization: "o",
            mandarinTip: "嘴唇收成小圓形唸「歐」（不帶尾音 u）。",
            memoryTip: "太陽站在大地 (`ㅡ`) 上面 (`On`) → 聯想 `On / Over` 嘴巴收圓唸「歐 (`o`)」。",
            structureTip: "母音／元音 (接在子音下面)", strokeGuide: "2 筆：① 上方中間畫短豎 ② 下方由左向右畫長橫。",
            category: .basicVowel, jamoIndex: 8
        ),
        HangulLetter(
            id: "v_yo", symbol: "ㅛ", letterName: "요", sampleSyllable: "요", romanization: "yo",
            mandarinTip: "「ㄧ」滑向圓唇「ㅗ」，唸「優/約(圓唇)」。",
            memoryTip: "`ㅗ` 上方多一豎（加 `y-` 音）→ 兩柱朝上像端上敬語，唸圓唇「優 (`yo`)」（敬語 `-요` 就是它）。",
            structureTip: "母音／元音 (接在子音下面)", strokeGuide: "3 筆：① 左短豎 ② 右短豎 ③ 底部長橫。",
            category: .basicVowel, jamoIndex: 12
        ),
        HangulLetter(
            id: "v_u", symbol: "ㅜ", letterName: "우", sampleSyllable: "우", romanization: "u",
            mandarinTip: "嘴唇明顯向前噘起唸「烏」。",
            memoryTip: "太陽沉到大地 (`ㅡ`) 下面 (`Under`) → 聯想 `Under` 嘴往前嘟起唸「烏 (`u`)」。",
            structureTip: "母音／元音 (接在子音下面)", strokeGuide: "2 筆：① 先畫上方長橫 ② 中間向下畫短豎。",
            category: .basicVowel, jamoIndex: 13
        ),
        HangulLetter(
            id: "v_yu", symbol: "ㅠ", letterName: "유", sampleSyllable: "유", romanization: "yu",
            mandarinTip: "「ㄧ」滑向噘嘴「ㅜ」，近似「憂/於」。",
            memoryTip: "就像表情符號「`ㅠ_ㅠ`」兩行眼淚往下掉 → 哭哭發出「嗚／於 (`yu`)」的聲音。",
            structureTip: "母音／元音 (接在子音下面)", strokeGuide: "3 筆：① 上方長橫 ② 左短豎 ③ 右短豎。",
            category: .basicVowel, jamoIndex: 17
        ),
        HangulLetter(
            id: "v_eu", symbol: "ㅡ", letterName: "으", sampleSyllable: "으", romanization: "eu",
            mandarinTip: "嘴角向左右平拉、牙齒微合，發出「資/思」後面的扁唇韻母。",
            memoryTip: "一條平平的大地線 (`ㅡ`) → 照著字形把嘴巴橫橫拉平（微笑微合齒）唸「으 (`eu`)」。",
            structureTip: "母音／元音 (接在子音下面)", strokeGuide: "1 筆：由左向右畫一長橫。",
            category: .basicVowel, jamoIndex: 18
        ),
        HangulLetter(
            id: "v_i", symbol: "ㅣ", letterName: "이", sampleSyllable: "이", romanization: "i",
            mandarinTip: "嘴角拉開微笑狀唸「依」。",
            memoryTip: "站直的人 (`ㅣ`) 也長得像國字／數字「1 (一)」→ 直接唸「一 (`i`)」。",
            structureTip: "母音／元音 (接在子音右邊)", strokeGuide: "1 筆：由上向下畫一長豎。",
            category: .basicVowel, jamoIndex: 20
        )
    ]

    static let compoundVowels: [HangulLetter] = [
        HangulLetter(
            id: "cv_ae", symbol: "ㅐ", letterName: "애", sampleSyllable: "애", romanization: "ae",
            mandarinTip: "嘴張開約兩指寬唸「ㄝ」（現代口語與 ㅔ 非常接近）。",
            memoryTip: "外框 `ㅏ` ＋ 豎線 `ㅣ` 合體 → 「`ㅏ + ㅣ`」想像寫成 `H` 形，唸「ㄝ (`ae`)」。",
            structureTip: "複合母音／元音 (接在子音右邊)", strokeGuide: "3 筆：先寫 ㅏ，再於右側加長豎 ㅣ。",
            category: .compoundVowel, jamoIndex: 1
        ),
        HangulLetter(
            id: "cv_yae", symbol: "ㅒ", letterName: "얘", sampleSyllable: "얘", romanization: "yae",
            mandarinTip: "「ㄧ」滑向「ㅐ」，唸「耶」。",
            memoryTip: "`ㅐ` 裡面多一橫（`ㅑ + ㅣ`）→ 加 `y-` 音唸「耶 (`yae`)」（如 `얘기` 談話）。",
            structureTip: "複合母音／元音 (接在子音右邊)", strokeGuide: "4 筆：先寫 ㅑ，再於右側加長豎 ㅣ。",
            category: .compoundVowel, jamoIndex: 3
        ),
        HangulLetter(
            id: "cv_e", symbol: "ㅔ", letterName: "에", sampleSyllable: "에", romanization: "e",
            mandarinTip: "嘴微張約一指寬唸「ㄝ」（似英文 egg 的母音）。",
            memoryTip: "`ㅓ` ＋ `ㅣ` 合體（短橫凸到外面左邊）→ 與 `ㅐ` 口語幾乎相近，唸「ㄝ (`e`)」（如 `에` 在某處）。",
            structureTip: "複合母音／元音 (接在子音右邊)", strokeGuide: "3 筆：先寫 ㅓ，再於右側加長豎 ㅣ。",
            category: .compoundVowel, jamoIndex: 5
        ),
        HangulLetter(
            id: "cv_ye", symbol: "ㅖ", letterName: "예", sampleSyllable: "예", romanization: "ye",
            mandarinTip: "「ㄧ」滑向「ㅔ」，唸「耶」。",
            memoryTip: "`ㅔ` 裡面多一橫（`ㅕ + ㅣ`）→ 唸禮貌同意的「耶 (`ye`)」（就是敬語 `예` 是的／好）。",
            structureTip: "複合母音／元音 (接在子音右邊)", strokeGuide: "4 筆：先寫 ㅕ，再於右側加長豎 ㅣ。",
            category: .compoundVowel, jamoIndex: 7
        ),
        HangulLetter(
            id: "cv_wa", symbol: "ㅘ", letterName: "와", sampleSyllable: "와", romanization: "wa",
            mandarinTip: "ㅗ + ㅏ，唸「哇」。",
            memoryTip: "拆字直接拼讀：`ㅗ(歐)` ＋ `ㅏ(啊)` 快速連起來 → 「歐＋啊 ＝ 哇 (`wa`)」！（如 `와요` 來了）。",
            structureTip: "複合母音／元音 (左下方包圍子音)", strokeGuide: "4 筆：先寫左下方 ㅗ，再在右側寫 ㅏ。",
            category: .compoundVowel, jamoIndex: 9
        ),
        HangulLetter(
            id: "cv_wae", symbol: "ㅙ", letterName: "왜", sampleSyllable: "왜", romanization: "wae",
            mandarinTip: "ㅗ + ㅐ，圓唇滑向「ㄝ」，唸「歪/威」。",
            memoryTip: "拆字直接拼讀：`ㅗ(歐)` ＋ `ㅐ(ㄝ)` 快速滑過去 → 韓劇最常喊的 `왜`（為什麼 `wae`）！",
            structureTip: "複合母音／元音 (左下方包圍子音)", strokeGuide: "5 筆：先寫 ㅗ，再在右側寫 ㅐ。",
            category: .compoundVowel, jamoIndex: 10
        ),
        HangulLetter(
            id: "cv_oe", symbol: "ㅚ", letterName: "외", sampleSyllable: "외", romanization: "oe",
            mandarinTip: "ㅗ + ㅣ，現代韓語多直接唸成「威/웨」。",
            memoryTip: "雖然寫成 `ㅗ(歐)+ㅣ(依)`，但口語幾乎都直接唸成「威 (`we`)」（如 `외국` 外國）。",
            structureTip: "複合母音／元音 (左下方包圍子音)", strokeGuide: "3 筆：先寫 ㅗ，再在右側畫長豎 ㅣ。",
            category: .compoundVowel, jamoIndex: 11
        ),
        HangulLetter(
            id: "cv_wo", symbol: "ㅝ", letterName: "워", sampleSyllable: "워", romanization: "wo",
            mandarinTip: "ㅜ + ㅓ，噘嘴「烏」滑向放鬆「哦」，唸「喔/窩」。",
            memoryTip: "拆字直接拼讀：`ㅜ(烏)` ＋ `ㅓ(哦)` 快速合音 → 「烏＋哦 ＝ 窩 (`wo`)」（如 `고마워요` 謝謝）。",
            structureTip: "複合母音／元音 (左下方包圍子音)", strokeGuide: "4 筆：先寫 ㅜ，再寫右側的 ㅓ。",
            category: .compoundVowel, jamoIndex: 14
        ),
        HangulLetter(
            id: "cv_we", symbol: "웨", letterName: "웨", sampleSyllable: "웨", romanization: "we",
            mandarinTip: "ㅜ + ㅔ，唸「威/喂」。",
            memoryTip: "拆字直接拼讀：`ㅜ(烏)` ＋ `ㅔ(ㄝ)` 快速合音 → 「威／喂 (`we`)」（常見於外來語如 `웨딩` wedding）。",
            structureTip: "複合母音／元音 (左下方包圍子音)", strokeGuide: "5 筆：先寫 ㅜ，再寫右側的 ㅔ。",
            category: .compoundVowel, jamoIndex: 15
        ),
        HangulLetter(
            id: "cv_wi", symbol: "ㅟ", letterName: "위", sampleSyllable: "위", romanization: "wi",
            mandarinTip: "ㅜ + ㅣ，唸「威/微」。",
            memoryTip: "拆字直接拼讀：`ㅜ(烏)` ＋ `ㅣ(依)` 嘴微圓滑過去 → 「微 (`wi`)」（`위` 剛好也是「上面」的意思）。",
            structureTip: "複合母音／元音 (左下方包圍子音)", strokeGuide: "3 筆：先寫 ㅜ，再在右側畫長豎 ㅣ。",
            category: .compoundVowel, jamoIndex: 16
        ),
        HangulLetter(
            id: "cv_ui", symbol: "ㅢ", letterName: "의", sampleSyllable: "의", romanization: "ui / eui",
            mandarinTip: "ㅡ + ㅣ，扁唇「ㅡ」滑向「ㅣ」；作「的」助詞時常讀「ㅔ」。",
            memoryTip: "拆字：`ㅡ(平拉)` ＋ `ㅣ(依)`；記口訣「字首唸 `으이`、字中簡讀 `이`、當助詞『的』讀 `에`」。",
            structureTip: "複合母音／元音 (左下方包圍子音)", strokeGuide: "2 筆：① 先畫左橫 ㅡ ② 再畫右側長豎 ㅣ。",
            category: .compoundVowel, jamoIndex: 19
        )
    ]

    static let batchimOptions: [(label: String, jongIndex: Int, rom: String)] = [
        ("無收音", 0, ""),
        ("ㄱ [k]", 1, "k"),
        ("ㄴ [n]", 4, "n"),
        ("ㄷ [t]", 7, "t"),
        ("ㄹ [l]", 8, "l"),
        ("ㅁ [m]", 16, "m"),
        ("ㅂ [p]", 17, "p"),
        ("ㅇ [ng]", 21, "ng")
    ]

    static let batchimRules: [BatchimRule] = [
        BatchimRule(consonants: "ㄱ, ㅋ, ㄲ", representative: "[k]", soundTip: "舌根抵住軟顎止住氣流，不發出爆破音。", example: "책 (chaek)", exampleMeaning: "書"),
        BatchimRule(consonants: "ㄴ", representative: "[n]", soundTip: "舌尖輕抵上齒齦，帶出鼻音。", example: "눈 (nun)", exampleMeaning: "眼睛／雪"),
        BatchimRule(consonants: "ㄷ, ㅌ, ㅅ, ㅆ, ㅈ, ㅊ, ㅎ", representative: "[t]", soundTip: "這 7 個子音在字尾不連音時，全都只收成舌尖抵齒齦的 [t]。", example: "옷 (ot)", exampleMeaning: "衣服"),
        BatchimRule(consonants: "ㄹ", representative: "[l]", soundTip: "舌尖捲貼上顎，發像英文 ball 結尾的 [l]。", example: "물 (mul)", exampleMeaning: "水"),
        BatchimRule(consonants: "ㅁ", representative: "[m]", soundTip: "雙唇自然閉合，鼻音收尾。", example: "몸 (mom)", exampleMeaning: "身體"),
        BatchimRule(consonants: "ㅂ, ㅍ", representative: "[p]", soundTip: "雙唇緊閉擋住氣流不張開。", example: "밥 (bap)", exampleMeaning: "飯"),
        BatchimRule(consonants: "ㅇ", representative: "[ng]", soundTip: "與字首不發音不同！字尾 ㅇ 是厚實的後鼻音 [ng]。", example: "방 (bang)", exampleMeaning: "房間")
    ]

    static let soundChangeRules: [SoundChangeRule] = [
        SoundChangeRule(
            title: "1. 連音規則（最常見！）",
            ruleSummary: "前一個字的收音（除了 ㅇ），如果後面緊接著無聲的 ㅇ 開頭，收音會直接「跳到後面當子音」唸出來。",
            exampleWritten: "얼음",
            exampleSpoken: "어름",
            exampleMeaning: "冰（ㄹ 連到 음 變成 름）"
        ),
        SoundChangeRule(
            title: "2. 鼻音化（ㅂ + ㄴ → ㅁ）",
            ruleSummary: "收音 ㅂ 遇到後面的 ㄴ 時，唸起來嘴巴來不及爆破，會直接變成鼻音 ㅁ。敬語句尾「-습니다 / -합니다」都會這樣唸！",
            exampleWritten: "감사합니다",
            exampleSpoken: "감사함니다",
            exampleMeaning: "謝謝（합 遇到 니 唸成 함니）"
        ),
        SoundChangeRule(
            title: "3. ㅎ 弱化／激音化",
            ruleSummary: "收音 ㅎ 遇見母音常常輕到幾乎聽不見（좋아요 → 조아요）；若遇見 ㄱ/ㄷ/ㅈ，則會合體成強送氣音 ㅋ/ㅌ/ㅊ！",
            exampleWritten: "좋아요",
            exampleSpoken: "조아요",
            exampleMeaning: "好（收音 ㅎ 遇母音 아 弱化不發音；遇 ㄱ/ㄷ/ㅈ 則合成 ㅋ/ㅌ/ㅊ）"
        )
    ]
}
