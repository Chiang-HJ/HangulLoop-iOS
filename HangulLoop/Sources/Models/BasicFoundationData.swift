import Foundation

enum BasicFoundationTopic: String, CaseIterable, Identifiable {
    case hangul = "40音拼字"
    case numbers = "數字系統"
    case counters = "常用量詞"
    case timeCalendar = "星期時間"
    case particles = "基礎助詞"
    case pronounsPoliteness = "代名詞敬語"
    case starterPhrases = "實用句型"

    var id: String { rawValue }
}

struct FoundationPhraseItem: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let subtitle: String
    let korean: String
    let romanization: String
    let meaning: String
    let tip: String
    let tag: String
}

struct KoreanNumberEntry: Identifiable, Hashable {
    let id: Int
    let numeral: String
    let nativeKo: String
    let nativeRom: String
    let sinoKo: String
    let sinoRom: String
}

enum BasicFoundationData {
    // 1. 固有詞 vs 漢字詞 數字對照
    static let coreNumbers: [KoreanNumberEntry] = [
        KoreanNumberEntry(id: 1, numeral: "1", nativeKo: "하나 (한)", nativeRom: "ha-na (han)", sinoKo: "일", sinoRom: "il"),
        KoreanNumberEntry(id: 2, numeral: "2", nativeKo: "둘 (두)", nativeRom: "dul (du)", sinoKo: "이", sinoRom: "i"),
        KoreanNumberEntry(id: 3, numeral: "3", nativeKo: "셋 (세)", nativeRom: "set (se)", sinoKo: "삼", sinoRom: "sam"),
        KoreanNumberEntry(id: 4, numeral: "4", nativeKo: "넷 (네)", nativeRom: "net (ne)", sinoKo: "사", sinoRom: "sa"),
        KoreanNumberEntry(id: 5, numeral: "5", nativeKo: "다섯", nativeRom: "da-seot", sinoKo: "오", sinoRom: "o"),
        KoreanNumberEntry(id: 6, numeral: "6", nativeKo: "여섯", nativeRom: "yeo-seot", sinoKo: "육", sinoRom: "yuk"),
        KoreanNumberEntry(id: 7, numeral: "7", nativeKo: "일곱", nativeRom: "il-gop", sinoKo: "칠", sinoRom: "chil"),
        KoreanNumberEntry(id: 8, numeral: "8", nativeKo: "여덟", nativeRom: "yeo-deol", sinoKo: "팔", sinoRom: "pal"),
        KoreanNumberEntry(id: 9, numeral: "9", nativeKo: "아홉", nativeRom: "a-hop", sinoKo: "구", sinoRom: "gu"),
        KoreanNumberEntry(id: 10, numeral: "10", nativeKo: "열", nativeRom: "yeol", sinoKo: "십", sinoRom: "sip"),
        KoreanNumberEntry(id: 20, numeral: "20", nativeKo: "스물 (스무)", nativeRom: "seu-mul (seu-mu)", sinoKo: "이십", sinoRom: "i-sip"),
        KoreanNumberEntry(id: 30, numeral: "30", nativeKo: "서른", nativeRom: "seo-reun", sinoKo: "삼십", sinoRom: "sam-sip"),
        KoreanNumberEntry(id: 40, numeral: "40", nativeKo: "마흔", nativeRom: "ma-heun", sinoKo: "사십", sinoRom: "sa-sip"),
        KoreanNumberEntry(id: 50, numeral: "50", nativeKo: "쉰", nativeRom: "swin", sinoKo: "오십", sinoRom: "o-sip"),
        KoreanNumberEntry(id: 100, numeral: "100", nativeKo: "—（用漢字詞）", nativeRom: "—", sinoKo: "백", sinoRom: "baek"),
        KoreanNumberEntry(id: 1000, numeral: "1,000", nativeKo: "—（用漢字詞）", nativeRom: "—", sinoKo: "천", sinoRom: "cheon"),
        KoreanNumberEntry(id: 10000, numeral: "10,000", nativeKo: "—（用漢字詞）", nativeRom: "—", sinoKo: "만", sinoRom: "man")
    ]

    static let nativeHourWords = ["", "한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열", "열한", "열두"]
    static let sinoTenWords = ["", "십", "이십", "삼십", "사십", "오십"]
    static let sinoDigitWords = ["", "일", "이", "삼", "사", "오", "육", "칠", "팔", "구"]

    static func composeTimeExpression(hour: Int, minute: Int) -> (korean: String, breakdown: String) {
        let h = min(max(hour, 1), 12)
        let m = min(max(minute, 0), 59)
        let hKo = nativeHourWords[h]
        if m == 0 {
            return ("\(hKo) 시", "\(hKo)(固有詞) + 시(點)")
        }
        let tens = m / 10
        let ones = m % 10
        let mKo = sinoTenWords[tens] + sinoDigitWords[ones]
        return ("\(hKo) 시 \(mKo) 분", "\(hKo)(固有詞) 시 + \(mKo)(漢字詞) 분")
    }

    // 2. 常用單位量詞
    static let counters: [FoundationPhraseItem] = [
        FoundationPhraseItem(
            title: "개（個）", subtitle: "物品通用個數",
            korean: "사과 세 개 주세요.", romanization: "sa-gwa se gae ju-se-yo",
            meaning: "請給我三個蘋果。", tip: "搭配固有詞數字（한 개, 두 개, 세 개, 네 개）", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "잔（杯）", subtitle: "咖啡、茶、酒等杯裝飲料",
            korean: "아메리카노 두 잔 주세요.", romanization: "a-me-ri-ka-no du jan ju-se-yo",
            meaning: "請給我兩杯美式咖啡。", tip: "둘 接量詞時簡化為 두（하나→한, 둘→두, 셋→세, 넷→네）", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "병（瓶）", subtitle: "瓶裝水、飲料",
            korean: "물 한 병 샀어요.", romanization: "mul han byeong sa-sseo-yo",
            meaning: "買了一瓶水。", tip: "漢字詞「瓶」但數量配固有詞數字", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "명 / 분（位／人）", subtitle: "計算人數（분為敬語）",
            korean: "네 명이에요.", romanization: "ne myeong-i-e-yo",
            meaning: "我們有四個人。", tip: "餐廳候位說 네 명（4位）；對長輩或客人禮貌改說 네 분", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "마리（隻／條）", subtitle: "動物、寵物、魚",
            korean: "강아지 두 마리가 있어요.", romanization: "gang-a-ji du ma-ri-ga i-sseo-yo",
            meaning: "有兩隻小狗。", tip: "寵物與動物專用量詞", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "권（本）", subtitle: "書籍、筆記本",
            korean: "책 다섯 권 읽었어요.", romanization: "chaek da-seot gwon il-geo-sseo-yo",
            meaning: "讀了五本書。", tip: "書籍量詞用 권（漢字「卷」）", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "장（張）", subtitle: "票券、紙張、照片",
            korean: "표 두 장 주세요.", romanization: "pyo du jang ju-se-yo",
            meaning: "請給我兩張票。", tip: "買車票或電影票必用", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "살（歲）", subtitle: "計算年齡",
            korean: "스물다섯 살이에요.", romanization: "seu-mul-da-seot sa-ri-e-yo",
            meaning: "我二十五歲。", tip: "20 歲說 스무 살（스물 遇到量詞簡化為 스무）", tag: "搭配固有詞"
        ),
        FoundationPhraseItem(
            title: "층（樓層）", subtitle: "大樓樓層",
            korean: "삼 층에 있어요.", romanization: "sam cheung-e i-sseo-yo",
            meaning: "在三樓。", tip: "樓層改用漢字詞（일 층, 이 층, 삼 층），地下一樓為 지하 일 층", tag: "搭配漢字詞"
        ),
        FoundationPhraseItem(
            title: "원（韓元）", subtitle: "韓國貨幣金額",
            korean: "오천 원이에요.", romanization: "o-cheon wo-ni-e-yo",
            meaning: "五千韓元。", tip: "價格與金額一律用漢字詞（천 千、만 萬）", tag: "搭配漢字詞"
        ),
        FoundationPhraseItem(
            title: "번（號／次）", subtitle: "號碼或次數",
            korean: "삼 번 출구로 가세요.", romanization: "sam beon chul-gu-ro ga-se-yo",
            meaning: "請往三號出口走。", tip: "幾號出口、公車幾號用漢字詞（삼 번）；「三次」則用固有詞 세 번", tag: "視語意區分"
        )
    ]

    // 3. 星期、月份與時間詞
    static let timeAndCalendar: [FoundationPhraseItem] = [
        FoundationPhraseItem(
            title: "월요일 ～ 일요일", subtitle: "星期一到星期日",
            korean: "월요일, 화요일, 수요일, 목요일, 금요일, 토요일, 일요일",
            romanization: "wo-ryo-il, hwa-yo-il, su-yo-il, mo-gyo-il, geu-myo-il, to-yo-il, i-ryo-il",
            meaning: "週一、週二、週三、週四、週五、週六、週日",
            tip: "記憶方式：直接記「月火水木金土日」＋ 요일（曜日）", tag: "星期"
        ),
        FoundationPhraseItem(
            title: "6월 / 10월 發音特例", subtitle: "1～12 月用漢字詞＋월",
            korean: "유월, 시월", romanization: "yu-wol, si-wol",
            meaning: "六月、十月",
            tip: "1~12 月原則上為 漢字數字+월，但 6 月不是 육월 而是 유월，10 月不是 십월 而是 시월（去掉收音）", tag: "特例提醒"
        ),
        FoundationPhraseItem(
            title: "어제 · 오늘 · 내일", subtitle: "昨天 · 今天 · 明天",
            korean: "어제, 오늘, 내일", romanization: "eo-je, o-neul, nae-il",
            meaning: "昨天、今天、明天",
            tip: "搭配「去/來/做」時可不加時間助詞 에，直接放句首或主詞後", tag: "日常時間"
        ),
        FoundationPhraseItem(
            title: "아침 · 점심 · 저녁", subtitle: "早 · 午 · 晚（同時指三餐）",
            korean: "아침, 점심, 저녁", romanization: "a-chim, jeom-sim, jeo-nyeok",
            meaning: "早上/早餐、中午/午餐、傍晚/晚餐",
            tip: "點심（點心→午餐）、저녁 可指時段也可指晚餐：아침 먹었어요? = 吃早餐了嗎？", tag: "時段與三餐"
        ),
        FoundationPhraseItem(
            title: "봄 · 여름 · 가을 · 겨울", subtitle: "春夏秋冬四季",
            korean: "봄, 여름, 가을, 겨울", romanization: "bom, yeo-reum, ga-eul, gyeo-ul",
            meaning: "春、夏、秋、冬",
            tip: "四季皆為固有詞：봄(春)最簡短，여름(夏)、가을(秋)、겨울(冬)", tag: "季節"
        )
    ]

    // 4. 句型骨幹助詞
    static let particles: [FoundationPhraseItem] = [
        FoundationPhraseItem(
            title: "은 / 는（主題助詞）", subtitle: "交代話題焦點或對比",
            korean: "저는 학생이에요.", romanization: "jeo-neun hak-saeng-i-e-yo",
            meaning: "我是學生。（談論「我」這個主題）",
            tip: "前字有尾音收音接 은（예: 책은）；無收音接 는（예: 저는）", tag: "核心助詞"
        ),
        FoundationPhraseItem(
            title: "이 / 가（主格助詞）", subtitle: "標示動作主體或「有／沒有」的對象",
            korean: "날씨가 좋아요.", romanization: "nal-ssi-ga jo-a-yo",
            meaning: "天氣很好。",
            tip: "有收音接 이（예: 시간이）；無收音接 가（예: 날씨가）。常搭 있다 / 없다 / 좋다", tag: "核心助詞"
        ),
        FoundationPhraseItem(
            title: "을 / 를（受詞助詞）", subtitle: "接在被動作的名詞後面",
            korean: "한국어를 공부해요.", romanization: "han-gu-geo-reul gong-bu-hae-yo",
            meaning: "（我）學韓語。",
            tip: "有收音接 을（예: 밥을）；無收音接 를（예: 커피를）。口語常省略", tag: "核心助詞"
        ),
        FoundationPhraseItem(
            title: "에（時間／存在地點／目的地）", subtitle: "靜態位置或時間點",
            korean: "집에 있어요.", romanization: "ji-be i-sseo-yo",
            meaning: "在家裡。",
            tip: "表「在某處」搭 있다/없다、表「去某處」搭 가다/오다、表時間「在幾點」都用 에", tag: "地點與時間"
        ),
        FoundationPhraseItem(
            title: "에서（動作發生地點／從…）", subtitle: "在某處做某個動作",
            korean: "카페에서 커피를 마셔요.", romanization: "ka-pe-e-seo keo-pi-reul ma-syeo-yo",
            meaning: "在咖啡廳喝咖啡。",
            tip: "只要後面是「吃、喝、買、見面、讀書」等動作，地點一律用 에서（不是 에）", tag: "地點差異"
        ),
        FoundationPhraseItem(
            title: "도（也）", subtitle: "取代 은/는/이/가/을/를",
            korean: "저도 갈게요.", romanization: "jeo-do gal-ge-yo",
            meaning: "我也要去。",
            tip: "無分尾音一律接 도，但遇到 에 時可疊加為 에도（也在某地）", tag: "常用助詞"
        ),
        FoundationPhraseItem(
            title: "와/과 · (이)랑（和／跟）", subtitle: "連接兩個名詞",
            korean: "친구랑 밥을 먹었어요.", romanization: "chin-gu-rang ba-beul meo-geo-sseo-yo",
            meaning: "和朋友吃了飯。",
            tip: "口語多用 (이)랑（無尾音 랑 / 有尾音 이랑）；書面與正式多用 와/과", tag: "連接詞"
        )
    ]

    // 5. 代名詞與敬語階
    static let pronounsAndPoliteness: [FoundationPhraseItem] = [
        FoundationPhraseItem(
            title: "저 vs 나（我）", subtitle: "禮貌謙稱 vs 平輩平語",
            korean: "저는 대만에서 왔어요.", romanization: "jeo-neun dae-ma-ne-seo wa-sseo-yo",
            meaning: "我來自台灣。",
            tip: "對不熟的人、長輩、店員一律用 저（我的＝제）；只對朋友與晚輩用 나（我的＝내）", tag: "人稱代詞"
        ),
        FoundationPhraseItem(
            title: "우리（我們）", subtitle: "韓語習慣用「我們」代替「我的」",
            korean: "우리 집, 우리나라", romanization: "u-ri jip, u-ri-na-ra",
            meaning: "我家、我們國家",
            tip: "韓國文化講家人、學校、國家常說「우리（我們）」，不用「我的」", tag: "文化語感"
        ),
        FoundationPhraseItem(
            title: "三階語尾對比：-습니다 / -요 / 平語", subtitle: "同一句話依對象切換禮貌程度",
            korean: "갑니다 · 가요 · 가", romanization: "gam-ni-da · ga-yo · ga",
            meaning: "我去（正式報告 · 日常親切敬語 · 朋友平語）",
            tip: "初學者平常說話全用「-요 體」（해요, 가요, 먹어요）最自然不失禮；對店員/公告常聽見「-습니다」", tag: "敬語階"
        ),
        FoundationPhraseItem(
            title: "避免直接說「你 (너)」", subtitle: "對不熟的人稱「너」非常沒禮貌",
            korean: "선생님, 사장님, 민수 씨", romanization: "seon-saeng-nim, sa-jang-nim, min-su ssi",
            meaning: "老師、老闆、民秀先生/小姐",
            tip: "韓語對話會改喊對方職稱、老闆(사장님)、小姐/先生(名字+씨)，避免直呼 너 或 당신", tag: "稱呼禮儀"
        )
    ]

    // 6. 實用句型模板
    static let starterPhrases: [FoundationPhraseItem] = [
        FoundationPhraseItem(
            title: "N + 주세요（請給我…）", subtitle: "點餐、購物最萬用請求句",
            korean: "물 좀 주세요.", romanization: "mul jom ju-se-yo",
            meaning: "請給我一點水。",
            tip: "加上 좀（一點／麻煩）語氣會立刻變得柔和客氣", tag: "萬用請求"
        ),
        FoundationPhraseItem(
            title: "N + 있어요? / 없어요（有嗎？／沒有）", subtitle: "詢問物品、時間或空位",
            korean: "자리 있어요?", romanization: "ja-ri i-sseo-yo",
            meaning: "請問有位子嗎？",
            tip: "把主詞換掉就能無限套用：시간 있어요?（有時間嗎）、메뉴판 있어요?（有菜單嗎）", tag: "詢問存在"
        ),
        FoundationPhraseItem(
            title: "N + 얼마예요?（多少錢？）", subtitle: "結帳、詢價句型",
            korean: "이거 전부 얼마예요?", romanization: "i-geo jeon-bu eol-ma-ye-yo",
            meaning: "這些全部多少錢？",
            tip: "指著近的東西說 이거（這個），稍微遠一點說 저거（那個）", tag: "購物詢價"
        ),
        FoundationPhraseItem(
            title: "V-고 싶어요（想做…）", subtitle: "表達願望與計畫",
            korean: "한국에 가고 싶어요.", romanization: "han-gu-ge ga-go si-peo-yo",
            meaning: "我想去韓國。",
            tip: "動詞去 다 直接加 -고 싶어요：먹고 싶어요（想吃）、보고 싶어요（想看/想見）", tag: "表達願望"
        ),
        FoundationPhraseItem(
            title: "N + (으)로 가고 싶어요（想去…）", subtitle: "搭車或問路",
            korean: "명동역으로 가 주세요.", romanization: "myeong-dong-yeo-geu-ro ga ju-se-yo",
            meaning: "請載我去明洞站。",
            tip: "方向/目的地接 (으)로（有尾音且非ㄹ接 으로；無尾音或ㄹ尾音接 로）", tag: "交通問路"
        ),
        FoundationPhraseItem(
            title: "V-(으)ㄹ 수 있어요?（可以…嗎？）", subtitle: "詢問能不能、是否可行",
            korean: "카드 계산할 수 있어요?", romanization: "ka-deu gye-san-hal su i-sseo-yo",
            meaning: "可以刷卡結帳嗎？",
            tip: "常用簡短說法也可用 돼요?（可以嗎？）：사진 찍어도 돼요?（可以拍照嗎）", tag: "詢問許可"
        )
    ]
}
