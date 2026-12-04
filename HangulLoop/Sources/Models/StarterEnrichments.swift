import Foundation

struct StarterEnrichment {
    let memoryTip: String
    let grammarPattern: String
    let tokens: [ExampleTokenPair]
}

enum StarterEnrichments {
    static func apply(to word: VocabWord) -> VocabWord {
        var copy = word
        if let info = byWord[word.korean] {
            copy.memoryTip = info.memoryTip
            copy.grammarPattern = info.grammarPattern
            copy.tokenAlignments = info.tokens
        }
        return copy
    }

    private static func t(_ ko: String, _ zh: String, _ role: String = "", _ color: Int) -> ExampleTokenPair {
        ExampleTokenPair(ko: ko, zh: zh, role: role, colorIndex: color)
    }

    static let byWord: [String: StarterEnrichment] = [
        // 1. 基礎入門與拼字直讀
        "아이": StarterEnrichment(
            memoryTip: "純子母音拼讀 a-i，唸起來像「啊～一」，聯想小孩驚訝張口喊叫",
            grammarPattern: "N + 이/가 V-어요（名詞作主詞進行動作）",
            tokens: [t("아이가", "小孩", "主詞", 0), t("웃어요.", "在笑。", "動詞", 1)]
        ),
        "오이": StarterEnrichment(
            memoryTip: "母音 o-i，聯想小黃瓜長得圓滾又像字母「O」與「I」",
            grammarPattern: "N + 이/가 A-아/어요（形容事物狀態）",
            tokens: [t("오이가", "小黃瓜", "主詞", 0), t("신선해요.", "很新鮮。", "形容詞", 1)]
        ),
        "우유": StarterEnrichment(
            memoryTip: "圓唇母音 u-yu 聽起來像中文「牛乳」的連音",
            grammarPattern: "N + 을/를 V-어요（對受詞做某動作）",
            tokens: [t("우유를", "牛奶", "受詞", 0), t("마셔요.", "喝。", "動詞", 1)]
        ),
        "나무": StarterEnrichment(
            memoryTip: "音 na-mu，聯想砍樹「拿木」頭來做家具",
            grammarPattern: "A-(으)ㄴ N + 이/가 있어요（有某種特徵的事物）",
            tokens: [t("큰", "大的", "修飾", 0), t("나무가", "樹", "主詞", 1), t("있어요.", "有。", "存在動詞", 2)]
        ),
        "모자": StarterEnrichment(
            memoryTip: "漢字詞「帽子」，音近國語「帽子 (mo-ja)」",
            grammarPattern: "N + 을/를 + 過去式 -았/었어요（已經完成動作）",
            tokens: [t("모자를", "帽子", "受詞", 0), t("썼어요.", "戴了。", "過去式", 1)]
        ),
        "바다": StarterEnrichment(
            memoryTip: "音 ba-da，聯想世界有「八大」海洋",
            grammarPattern: "N + 이/가 A-아/어요（描寫名詞外觀）",
            tokens: [t("바다가", "大海", "主詞", 0), t("예뻐요.", "很美。", "形容詞", 1)]
        ),
        "구두": StarterEnrichment(
            memoryTip: "音 gu-du，聯想擦得亮晶晶的「古董」皮鞋",
            grammarPattern: "새 N + 을/를 샀어요（買了新的…）",
            tokens: [t("새", "新的", "修飾", 0), t("구두를", "皮鞋", "受詞", 1), t("샀어요.", "買了。", "過去式", 2)]
        ),
        "가수": StarterEnrichment(
            memoryTip: "漢字詞「歌手」，가(歌)＋수(手)，韓音與中文完全同源",
            grammarPattern: "V-는 N + 이에요/예요（是…的人或事物）",
            tokens: [t("좋아하는", "喜歡的", "動詞修飾", 0), t("가수예요.", "是歌手。", "身分結尾", 1)]
        ),
        "포도": StarterEnrichment(
            memoryTip: "漢字詞「葡萄」，포(葡)＋도(萄)，與台語/中文「葡萄」音近",
            grammarPattern: "N + 이/가 달아요（描述食物甜味）",
            tokens: [t("포도가", "葡萄", "主詞", 0), t("달아요.", "很甜。", "形容詞", 1)]
        ),
        "사자": StarterEnrichment(
            memoryTip: "漢字詞「獅子」，사(獅)＋자(子)",
            grammarPattern: "場所 + 에 N + 이/가 있어요（某地方有某物）",
            tokens: [t("동물원에", "動物園裡", "場所", 0), t("사자가", "獅子", "主詞", 1), t("있어요.", "有。", "存在動詞", 2)]
        ),
        "치마": StarterEnrichment(
            memoryTip: "音 chi-ma，聯想穿著裙子像「騎馬」一樣跨步很不方便",
            grammarPattern: "形容詞 + N + 을/를 입었어요（穿了…衣物）",
            tokens: [t("예쁜", "漂亮的", "修飾", 0), t("치마를", "裙子", "受詞", 1), t("입었어요.", "穿了。", "過去式", 2)]
        ),
        "커피": StarterEnrichment(
            memoryTip: "外來語源自「coffee」，因韓文無 f 音故轉為 ㅍ (p) 音「keo-pi」",
            grammarPattern: "N + 주세요（禮貌請求「請給我…」）",
            tokens: [t("따뜻한", "熱／溫熱的", "修飾", 0), t("커피", "咖啡", "名詞", 1), t("주세요.", "請給我。", "請求語尾", 2)]
        ),

        // 2. 日常問候與禮貌
        "안녕하세요": StarterEnrichment(
            memoryTip: "漢字詞「安寧 (안녕)」＋「做嗎 (하세요)」，原意是「您安好嗎？」",
            grammarPattern: "常用招呼語 + V-아/어서 반가워요（很高興…）",
            tokens: [t("안녕하세요,", "你好，", "問候", 0), t("만나서", "因為見面", "連接詞", 1), t("반가워요.", "很高興。", "心情", 2)]
        ),
        "감사합니다": StarterEnrichment(
            memoryTip: "漢字詞「感謝 (감사)」＋ 正式敬語「합니다」，遇 ㄴ 鼻音化唸 감사함니다",
            grammarPattern: "V-아/어 주셔서 감사합니다（謝謝您幫我做…）",
            tokens: [t("도와주셔서", "謝謝幫忙", "原因敬語", 0), t("감사합니다.", "非常感謝。", "正式結尾", 1)]
        ),
        "고마워요": StarterEnrichment(
            memoryTip: "固有詞「고맙다（感謝）」去掉ㅂ變為 우，接 어요 較親切口語",
            grammarPattern: "N + 정말 고마워요（真的很感謝…）",
            tokens: [t("선물", "禮物", "名詞", 0), t("정말", "真的", "副詞", 1), t("고마워요.", "謝謝。", "親切敬語", 2)]
        ),
        "죄송합니다": StarterEnrichment(
            memoryTip: "漢字詞「罪悚 (죄송)」＋ 正式敬語「합니다」，對長輩或工作場合致歉專用",
            grammarPattern: "原因 -아/어서 죄송합니다（因為…感到抱歉）",
            tokens: [t("늦어서", "因為遲到", "原因", 0), t("죄송합니다.", "很抱歉。", "致歉結尾", 1)]
        ),
        "미안해요": StarterEnrichment(
            memoryTip: "漢字詞「未安 (미안)」＋ 해요，字面意「內心未安」＝抱歉",
            grammarPattern: "잠깐만요, 미안해요（提醒＋致歉）",
            tokens: [t("잠깐만요,", "等一下，", "提醒", 0), t("미안해요.", "不好意思。", "致歉", 1)]
        ),
        "괜찮아요": StarterEnrichment(
            memoryTip: "口訣「管他啊～沒關係」，ㅎ 遇母音弱化發成「gwaen-cha-na-yo」",
            grammarPattern: "副詞 정말 + A-아/어요?（真的…嗎？）",
            tokens: [t("정말", "真的", "副詞", 0), t("괜찮아요?", "沒關係嗎？", "疑問句", 1)]
        ),
        "네": StarterEnrichment(
            memoryTip: "音 ne，輕短點頭回「네（對／好的）」，與中文「嗯」相似",
            grammarPattern: "回應詞 네, 알겠습니다（好的，知道了）",
            tokens: [t("네,", "好的，", "回應", 0), t("알겠습니다.", "我知道了。", "敬語", 1)]
        ),
        "아니요": StarterEnrichment(
            memoryTip: "아니다（不是）＋ 요，聽起來像台語/中文「啊哩唷～才不是」",
            grammarPattern: "否定回應 아니요, 괜찮습니다（不用了，沒關係）",
            tokens: [t("아니요,", "不用了，", "否定", 0), t("괜찮습니다.", "沒關係。", "正式敬語", 1)]
        ),
        "주세요": StarterEnrichment(
            memoryTip: "주다（給）＋ 敬語請託 -(으)세요（請…），點餐購物必背第一句型",
            grammarPattern: "N + 좀 주세요（請給我一點…）",
            tokens: [t("물", "水", "名詞", 0), t("좀", "一點／麻煩", "緩和副詞", 1), t("주세요.", "請給我。", "請求句型", 2)]
        ),
        "잠시만요": StarterEnrichment(
            memoryTip: "漢字詞「暫時 (잠시)」＋「只 (만)」＋「요」，字面即「就暫時一下」",
            grammarPattern: "잠시만요 + 動詞-(으)ㄹ게요（稍等，我馬上…）",
            tokens: [t("잠시만요,", "請稍等，", "禮貌提醒", 0), t("금방", "馬上", "副詞", 1), t("갈게요.", "就過去。", "承諾未來", 2)]
        ),
        "안녕히 계세요": StarterEnrichment(
            memoryTip: "關鍵區分：「계세요（在這裡）」→ 留給「留在原地」的人（例如店員、主人）",
            grammarPattern: "먼저 갈게요 + 告別語",
            tokens: [t("먼저", "先", "副詞", 0), t("갈게요.", "我要走了。", "動作", 1), t("안녕히 계세요.", "再見（請留步）。", "道別", 2)]
        ),
        "안녕히 가세요": StarterEnrichment(
            memoryTip: "關鍵區分：「가세요（走/去）」→ 送給「要離開去別處」的人",
            grammarPattern: "叮嚀 -세요 + 道別語",
            tokens: [t("조심히", "小心地", "副詞", 0), t("들어가세요.", "回去吧。", "敬語", 1), t("안녕히 가세요.", "路上小心再見。", "道別", 2)]
        ),

        // 3. 人物與稱謂
        "나": StarterEnrichment(
            memoryTip: "只有對朋友、晚輩才用的平語「我」，自言自語也用 나",
            grammarPattern: "나 + 는 N + 이에요（我是…）",
            tokens: [t("나는", "我是", "主題", 0), t("학생이에요.", "學生。", "身分", 1)]
        ),
        "저": StarterEnrichment(
            memoryTip: "對長輩、不熟對象謙稱「我」，比 나 降一格更有禮貌",
            grammarPattern: "저 + 는 N + 이에요（謙稱身分／國籍）",
            tokens: [t("저는", "我", "謙稱主題", 0), t("대만", "台灣", "國家", 1), t("사람이에요.", "是…人。", "身分", 2)]
        ),
        "너": StarterEnrichment(
            memoryTip: "對平輩朋友的「你」；注意對不熟的人直接喊 너 會非常沒禮貌",
            grammarPattern: "너 + 는 N + 이/가 뭐야?（平語問句）",
            tokens: [t("너는", "你", "主題", 0), t("이름이", "名字", "主詞", 1), t("뭐야?", "是什麼？", "平語疑問", 2)]
        ),
        "어머니": StarterEnrichment(
            memoryTip: "어머（媽媽呼喚感嘆音）＋ 니，正式尊稱母親",
            grammarPattern: "N + 이/가 V-을/를 잘해요（很擅長做…）",
            tokens: [t("어머니가", "媽媽", "主詞", 0), t("요리를", "料理", "受詞", 1), t("잘해요.", "很拿手。", "副詞＋動詞", 2)]
        ),
        "아버지": StarterEnrichment(
            memoryTip: "聯想韓劇常喊「아빠（爸爸）」，正式書面／禮貌稱呼則是 아버지",
            grammarPattern: "N + 은/는 職業 + 이에요（介紹職業）",
            tokens: [t("아버지는", "爸爸", "主題", 0), t("회사원이에요.", "是上班族。", "職業", 1)]
        ),
        "언니": StarterEnrichment(
            memoryTip: "女生專用來叫「姊姊」或親切稱呼年長女性店員",
            grammarPattern: "N + (이)랑 같이 가요（和某人一起去）",
            tokens: [t("언니랑", "和姊姊", "陪伴對象", 0), t("같이", "一起", "副詞", 1), t("가요.", "去。", "動詞", 2)]
        ),
        "오빠": StarterEnrichment(
            memoryTip: "女生對親哥哥或年長男性的稱呼",
            grammarPattern: "N + 이/가 V-아/어 줬어요（別人幫我做了…）",
            tokens: [t("오빠가", "哥哥", "主詞", 0), t("도와줬어요.", "幫忙了。", "過去助動詞", 1)]
        ),
        "누나": StarterEnrichment(
            memoryTip: "男生專用來叫「姊姊」（比自己年長女生）；和女生用的 언니 區分開",
            grammarPattern: "場所 + 에 살아요（居住在某地）",
            tokens: [t("누나가", "姊姊", "主詞", 0), t("서울에", "在首爾", "場所", 1), t("살아요.", "居住。", "動詞", 2)]
        ),
        "형": StarterEnrichment(
            memoryTip: "漢字詞「兄」，男生對哥哥的稱呼（唸 hyeong，音近閩南語/客語「兄」）",
            grammarPattern: "N + (이)랑 V-했어요（和某人一起做了…）",
            tokens: [t("형이랑", "和哥哥", "陪伴對象", 0), t("운동했어요.", "一起運動了。", "過去式", 1)]
        ),
        "동생": StarterEnrichment(
            memoryTip: "漢字詞「同生」，不分性別指弟弟妹妹，前面可加 남(男)/여(女) 區分",
            grammarPattern: "N + 이/가 量詞 있어요（有幾個家人）",
            tokens: [t("남동생이", "弟弟", "主詞", 0), t("한 명", "一位／一個", "數量詞", 1), t("있어요.", "有。", "存在", 2)]
        ),
        "친구": StarterEnrichment(
            memoryTip: "漢字詞「親舊」，韓語的 친구 通常嚴格指「同歲朋友」",
            grammarPattern: "時間 + N + 을/를 V-아요（何時見誰）",
            tokens: [t("오늘", "今天", "時間", 0), t("친구를", "朋友", "受詞", 1), t("만나요.", "見面。", "動詞", 2)]
        ),
        "선생님": StarterEnrichment(
            memoryTip: "漢字詞「先生 (선생)」＋ 敬語「님」，對老師、醫師皆可用",
            grammarPattern: "領域 + 선생님이에요（是…老師）",
            tokens: [t("한국어", "韓語", "修飾", 0), t("선생님이에요.", "是老師。", "身分", 1)]
        ),
        "학생": StarterEnrichment(
            memoryTip: "漢字詞「學生」，학(學)+생(生)，受前字收音影響唸 hak-ssaeng",
            grammarPattern: "저는 N + 입니다（正式自我介紹句）",
            tokens: [t("저는", "我", "主題", 0), t("한국어", "韓語", "修飾", 1), t("학생입니다.", "是學生。", "正式敬語", 2)]
        ),

        // 4. 數字與時間
        "하나": StarterEnrichment(
            memoryTip: "固有詞數字 1（聯想日韓混搭記憶「ha-na 一朵花」），接量詞時簡化為 한",
            grammarPattern: "N + 數字 + 주세요（點餐數量表達）",
            tokens: [t("사과", "蘋果", "名詞", 0), t("하나", "一個", "固有數詞", 1), t("주세요.", "請給我。", "請求", 2)]
        ),
        "둘": StarterEnrichment(
            memoryTip: "固有詞數字 2（音 dul 聯想 Double），接量詞時簡化為 두",
            grammarPattern: "N + 두 + 量詞 + 주세요（點兩個單位）",
            tokens: [t("커피", "咖啡", "名詞", 0), t("두 잔", "兩杯", "數詞量詞", 1), t("주세요.", "請給我。", "請求", 2)]
        ),
        "셋": StarterEnrichment(
            memoryTip: "固有詞數字 3，接在 시(點) 或 개(個) 前面時拿掉收音變 세",
            grammarPattern: "時刻 + 에 만나요（約定在幾點見面）",
            tokens: [t("세 시에", "在三點", "時間點", 0), t("만나요.", "見面。", "動詞", 1)]
        ),
        "넷": StarterEnrichment(
            memoryTip: "固有詞數字 4，接在量詞（명/개/시）前面時拿掉收音變 네",
            grammarPattern: "人數 + 이/가 왔어요（來了幾個人）",
            tokens: [t("네 명이", "四個人", "主詞數量", 0), t("왔어요.", "來了。", "過去式", 1)]
        ),
        "다섯": StarterEnrichment(
            memoryTip: "固有詞數字 5（聯想「五隻手指 대(다섯)」全打開），點數 5 用固有詞",
            grammarPattern: "時刻 + 에 끝나요（幾點結束）",
            tokens: [t("다섯 시에", "在五點", "時間點", 0), t("끝나요.", "結束。", "動詞", 1)]
        ),
        "일": StarterEnrichment(
            memoryTip: "漢字詞「一 / 日 / 事（일）」同音不同義，從情境判斷：編號/出口用漢字詞",
            grammarPattern: "號碼 + (으)로 나가세요（往某方向出去）",
            tokens: [t("일번", "一號", "序號", 0), t("출구로", "往出口", "方向助詞", 1), t("나가세요.", "請出去。", "敬語指令", 2)]
        ),
        "오늘": StarterEnrichment(
            memoryTip: "固有詞「今天」；音近 o-neul，想像清晨歐尼「O-neul」起床看今天天氣",
            grammarPattern: "時間 + N + 이/가 좋아요（今天狀態很好）",
            tokens: [t("오늘", "今天", "時間", 0), t("날씨가", "天氣", "主詞", 1), t("좋아요.", "很好。", "形容詞", 2)]
        ),
        "내일": StarterEnrichment(
            memoryTip: "漢字詞「來日」，在韓文裡 ㄹ 放字首時依頭音法則變成 ㄴ 音 (nae-il)",
            grammarPattern: "내일 다시 V-아/어요（明天再做…）",
            tokens: [t("내일", "明天", "時間", 0), t("다시", "再次", "副詞", 1), t("공부해요.", "學習。", "動詞", 2)]
        ),
        "어제": StarterEnrichment(
            memoryTip: "固有詞「昨天」；接動作時動詞必須配過去式 -았/었어요",
            grammarPattern: "어제 + N + 을/를 V-았/었어요（昨天做了…）",
            tokens: [t("어제", "昨天", "時間", 0), t("영화를", "電影", "受詞", 1), t("봤어요.", "看了。", "過去式", 2)]
        ),
        "지금": StarterEnrichment(
            memoryTip: "漢字詞「只今」，跟中文「如今／即今」同源",
            grammarPattern: "지금 몇 시예요?（詢問現在時刻）",
            tokens: [t("지금", "現在", "時間", 0), t("몇", "幾", "疑問數詞", 1), t("시예요?", "點呢？", "時間詢問", 2)]
        ),
        "아침": StarterEnrichment(
            memoryTip: "固有詞，同時代表「早上」與「早餐」",
            grammarPattern: "時段 + 에 N + 을/를 먹어요（在某時段吃…）",
            tokens: [t("아침에", "在早上", "時間點", 0), t("빵을", "麵包", "受詞", 1), t("먹어요.", "吃。", "動詞", 2)]
        ),
        "저녁": StarterEnrichment(
            memoryTip: "同時指「傍晚／晚上」和「晚餐」；下班後約吃飯必說 저녁",
            grammarPattern: "저녁에 같이 V-아요（共邀晚上做某事）",
            tokens: [t("저녁에", "晚上", "時間", 0), t("같이", "一起", "副詞", 1), t("밥 먹어요.", "吃飯吧。", "邀約", 2)]
        ),
        "시간": StarterEnrichment(
            memoryTip: "漢字詞「時間」，시(時)+간(間)",
            grammarPattern: "오늘 시간 있어요?（問對方今天有沒有空）",
            tokens: [t("오늘", "今天", "時間", 0), t("시간", "時間／空檔", "名詞", 1), t("있어요?", "有嗎？", "存在疑問", 2)]
        ),

        // 5. 飲食與餐廳
        "물": StarterEnrichment(
            memoryTip: "固有詞「水」，唇音 ㅁ 起頭像喝水閉唇「mul」",
            grammarPattern: "形容詞 N + 있어요?（詢問是否有…）",
            tokens: [t("차가운", "冰冷的", "修飾", 0), t("물", "水", "名詞", 1), t("있어요?", "有嗎？", "詢問", 2)]
        ),
        "밥": StarterEnrichment(
            memoryTip: "音 bap，「밥 먹었어요?」是韓國人最常見「吃飽沒？」式打招呼",
            grammarPattern: "N + V-았/었어요?（問做完某事了嗎）",
            tokens: [t("밥", "飯", "名詞", 0), t("먹었어요?", "吃了嗎？", "過去疑問", 1)]
        ),
        "빵": StarterEnrichment(
            memoryTip: "外來語源自葡萄牙語「pão（麵包）」，與台語「胖」同源好記",
            grammarPattern: "이 N + 이/가 맛있어요（稱讚這食物好吃）",
            tokens: [t("이", "這個", "指示詞", 0), t("빵이", "麵包", "主詞", 1), t("맛있어요.", "很好吃。", "形容詞", 2)]
        ),
        "고기": StarterEnrichment(
            memoryTip: "固有詞「肉」；不吃豬或牛前可接 불고기(烤肉)、물고기(水中肉＝魚)",
            grammarPattern: "N + 을/를 좋아해요（喜歡…）",
            tokens: [t("불고기를", "韓式烤肉", "受詞", 0), t("좋아해요.", "喜歡。", "動詞", 1)]
        ),
        "김치": StarterEnrichment(
            memoryTip: "聯想漢字詞「沈菜 (沉在鹽水裡的菜)」，音變成為 gim-chi",
            grammarPattern: "N + 이/가 조금 + 形容詞（描述稍微有點…）",
            tokens: [t("김치가", "泡菜", "主詞", 0), t("조금", "有一點", "程度副詞", 1), t("매워요.", "辣。", "形容詞", 2)]
        ),
        "라면": StarterEnrichment(
            memoryTip: "漢字/外來詞「拉麵 (라-면)」，在韓國便利店與宵夜主要指泡麵",
            grammarPattern: "時段 + 에 N + 을/를 V-았/었어요",
            tokens: [t("밤에", "在晚上", "時間", 0), t("라면을", "泡麵", "受詞", 1), t("먹었어요.", "吃了。", "過去式", 2)]
        ),
        "사과": StarterEnrichment(
            memoryTip: "「사과」有兩義：名詞「蘋果」或漢字詞「謝過 (道歉)」，靠句子區分",
            grammarPattern: "N + 이/가 아주 + 形容詞（非常…）",
            tokens: [t("사과가", "蘋果", "主詞", 0), t("아주", "非常", "副詞", 1), t("달아요.", "甜。", "形容詞", 2)]
        ),
        "딸기": StarterEnrichment(
            memoryTip: "硬音 ㄸ 起頭「ttal-gi」，點草莓牛奶 (딸기 우유) 常看到",
            grammarPattern: "N + 주세요（直接名詞加請給我）",
            tokens: [t("딸기 주스", "草莓汁", "複合名詞", 0), t("주세요.", "請給我。", "請求", 1)]
        ),
        "차": StarterEnrichment(
            memoryTip: "漢字詞「茶 / 車」皆唸 cha，靠動詞區分：喝 (마시다)＝茶、搭 (타다)＝車",
            grammarPattern: "N + 을/를 V-고 싶어요（想喝／想做…）",
            tokens: [t("녹차를", "綠茶", "受詞", 0), t("마시고 싶어요.", "想喝。", "願望句型", 1)]
        ),
        "맥주": StarterEnrichment(
            memoryTip: "漢字詞「麥酒 (맥-주)」，記得小麥做的酒＝啤酒；燒酒是 소주",
            grammarPattern: "修飾 + N + 한 잔 주세요（點一杯…）",
            tokens: [t("시원한", "冰涼的", "修飾", 0), t("맥주", "啤酒", "名詞", 1), t("한 잔", "一杯", "量詞", 2), t("주세요.", "請給我。", "請求", 3)]
        ),
        "메뉴": StarterEnrichment(
            memoryTip: "外來語源自「menu」，直接讀 me-nyu",
            grammarPattern: "N + 좀 보여 주세요（請給我看一下…）",
            tokens: [t("메뉴판", "菜單", "名詞", 0), t("좀", "麻煩", "語氣緩衝", 1), t("보여 주세요.", "請讓我看看。", "請求動作", 2)]
        ),
        "계산": StarterEnrichment(
            memoryTip: "漢字詞「計算」，結帳買單時說 계산해 주세요",
            grammarPattern: "場所 + N + 해 주세요（在這裡請求結帳）",
            tokens: [t("여기", "這裡", "地點", 0), t("계산해 주세요.", "麻煩結帳。", "請求結帳", 1)]
        ),

        // 6. 旅遊與交通
        "한국": StarterEnrichment(
            memoryTip: "漢字詞「韓國」，한(韓)+국(國)",
            grammarPattern: "場所 + 에 가고 싶어요（想去某地）",
            tokens: [t("한국에", "去韓國", "目的地", 0), t("가고 싶어요.", "想去。", "願望句型", 1)]
        ),
        "서울": StarterEnrichment(
            memoryTip: "固有地名，音 seo-ul，即首都「首爾」的音譯來源",
            grammarPattern: "N + 은/는 정말 + 形容詞",
            tokens: [t("서울은", "首爾", "主題", 0), t("정말", "真的", "副詞", 1), t("넓어요.", "很寬廣。", "形容詞", 2)]
        ),
        "대만": StarterEnrichment(
            memoryTip: "漢字詞「臺灣」，대(臺/大)+만(灣)",
            grammarPattern: "N + 이/가 맛있어요",
            tokens: [t("대만", "台灣", "國家修飾", 0), t("음식이", "食物", "主詞", 1), t("맛있어요.", "很好吃。", "形容詞", 2)]
        ),
        "공항": StarterEnrichment(
            memoryTip: "漢字詞「空港」，韓日同用「空港」指代飛機場",
            grammarPattern: "場所 + (으)로 가는 N（開往某地的車）",
            tokens: [t("공항으로 가는", "開往機場的", "方向修飾", 0), t("버스예요.", "是公車。", "身分結尾", 1)]
        ),
        "지하철": StarterEnrichment(
            memoryTip: "漢字詞「地下鐵」，지(地)+하(下)+철(鐵)",
            grammarPattern: "N + 이/가 어디예요?（問某地在哪裡）",
            tokens: [t("지하철역이", "地鐵站", "主詞", 0), t("어디예요?", "在哪裡？", "地點疑問", 1)]
        ),
        "버스": StarterEnrichment(
            memoryTip: "外來語源自「bus」，標準音 beo-seu",
            grammarPattern: "交通工具 + 을/를 타고 가요（搭…前往）",
            tokens: [t("버스를", "公車", "受詞", 0), t("타고 가요.", "搭著去。", "連接方式", 1)]
        ),
        "택시": StarterEnrichment(
            memoryTip: "外來語源自「taxi」，受ㄱ收音影響讀 taek-ssi",
            grammarPattern: "交通工具 + (으)로 + 時間 + 걸려요（搭某車需耗時…）",
            tokens: [t("택시로", "搭計程車", "工具助詞", 0), t("10분", "10分鐘", "時間長度", 1), t("걸려요.", "花費時間。", "動詞", 2)]
        ),
        "호텔": StarterEnrichment(
            memoryTip: "外來語源自「hotel」，韓文無輕聲 h/f 區別讀 ho-tel",
            grammarPattern: "N + (을/를) 예약했어요（已經預約了…）",
            tokens: [t("호텔", "飯店", "名詞", 0), t("예약했어요.", "預訂好了。", "過去式", 1)]
        ),
        "여권": StarterEnrichment(
            memoryTip: "漢字詞「旅券」，旅遊用的證件＝護照",
            grammarPattern: "N + 을/를 꼭 챙기세요（請務必帶好…）",
            tokens: [t("여권을", "護照", "受詞", 0), t("꼭", "務必", "副詞", 1), t("챙기세요.", "請收好帶齊。", "敬語建議", 2)]
        ),
        "지도": StarterEnrichment(
            memoryTip: "漢字詞「地圖」，지(地)+도(圖)",
            grammarPattern: "N + 을/를 보고 V-았/었어요（看了…之後做了…）",
            tokens: [t("지도를", "地圖", "受詞", 0), t("보고", "看了之後", "動作順序", 1), t("찾았어요.", "找到了。", "過去式", 2)]
        ),
        "화장실": StarterEnrichment(
            memoryTip: "漢字詞「化粧室」，韓語用化粧室委婉稱呼廁所",
            grammarPattern: "N + 이/가 어디에 있어요?（某處在哪裡？）",
            tokens: [t("화장실이", "洗手間", "主詞", 0), t("어디에", "在哪裡", "地點疑問", 1), t("있어요?", "在？", "存在", 2)]
        ),
        "얼마": StarterEnrichment(
            memoryTip: "音 eol-ma，購物指著商品問價必說「이거 얼마예요?」",
            grammarPattern: "指示詞 + 얼마예요?（這個多少錢？）",
            tokens: [t("이거", "這個", "指示代詞", 0), t("얼마예요?", "多少錢？", "詢價疑問", 1)]
        ),

        // 7. 生活常見名詞
        "집": StarterEnrichment(
            memoryTip: "單音節固有詞「家」(jip)，注意結尾雙唇緊閉收音 ㅂ",
            grammarPattern: "집에 가고 싶어요（經典想回家表達）",
            tokens: [t("집에", "回家／往家", "方向", 0), t("가고 싶어요.", "想去。", "願望", 1)]
        ),
        "방": StarterEnrichment(
            memoryTip: "漢字詞「房」，與「飯店/包廂 (노래방 練歌房 / PC방 網咖)」同字",
            grammarPattern: "N + 이/가 깨끗해요",
            tokens: [t("방이", "房間", "主詞", 0), t("깨끗해요.", "很乾淨。", "形容詞", 1)]
        ),
        "학교": StarterEnrichment(
            memoryTip: "漢字詞「學校」，학(學)+교(校)，發音時緊音化唸 hak-kkyo",
            grammarPattern: "場所 + 에 다녀요（固定通勤去上學／上班）",
            tokens: [t("학교에", "去學校", "固定場所", 0), t("다녀요.", "上學／就讀。", "習慣動詞", 1)]
        ),
        "회사": StarterEnrichment(
            memoryTip: "漢字詞「會社」，沿用傳統東方用語稱公司行號",
            grammarPattern: "회사에 출근해요（去公司上班）",
            tokens: [t("회사에", "往公司", "目的地", 0), t("출근해요.", "去上班。", "動詞", 1)]
        ),
        "병원": StarterEnrichment(
            memoryTip: "漢字詞「病院」，就是台灣的「醫院／診所」",
            grammarPattern: "條件 -(으)면 + 場所 + 에 가세요（若…請去…）",
            tokens: [t("아프면", "如果不舒服", "條件句型", 0), t("병원에", "往醫院", "目的地", 1), t("가세요.", "請去。", "敬語建議", 2)]
        ),
        "가게": StarterEnrichment(
            memoryTip: "固有詞「商店」，常看到過街旁小店稱作 가게",
            grammarPattern: "位置 + 에 N + 이/가 있어요",
            tokens: [t("집 앞에", "家門口／家前面", "方位場所", 0), t("가게가", "商店", "主詞", 1), t("있어요.", "有。", "存在", 2)]
        ),
        "책": StarterEnrichment(
            memoryTip: "漢字詞「冊」，讀音與台語「冊 (tsheh)」高度相近",
            grammarPattern: "修飾 + N + 을/를 읽어요（閱讀某書籍）",
            tokens: [t("한국어", "韓語", "修飾", 0), t("책을", "書", "受詞", 1), t("읽어요.", "閱讀。", "動詞", 2)]
        ),
        "노래": StarterEnrichment(
            memoryTip: "固有詞「歌」；KTV 在韓國叫做 노래방（歌＋房）",
            grammarPattern: "指示詞 + N + 이/가 좋아요",
            tokens: [t("이", "這", "指示詞", 0), t("노래가", "首歌", "主詞", 1), t("좋아요.", "很好聽／不錯。", "形容詞", 2)]
        ),
        "영화": StarterEnrichment(
            memoryTip: "漢字詞「映畫」（意即投影出的畫面＝電影）",
            grammarPattern: "時間 + N + 을/를 -(으)ㄹ 거예요（預計未來計畫）",
            tokens: [t("주말에", "週末", "時間", 0), t("영화를", "電影", "受詞", 1), t("볼 거예요.", "打算要看。", "未來計畫", 2)]
        ),
        "사진": StarterEnrichment(
            memoryTip: "漢字詞「寫真」，意即照片",
            grammarPattern: "V-아/어도 돼요?（詢問「可以做…嗎？」）",
            tokens: [t("사진", "照片", "名詞", 0), t("찍어도 돼요?", "可以拍嗎？", "請求許可", 1)]
        ),
        "이름": StarterEnrichment(
            memoryTip: "固有詞「名字」，見面禮貌會說 성함，日常則說 이름",
            grammarPattern: "이름이 뭐예요?（請問你叫什麼名字）",
            tokens: [t("이름이", "名字", "主詞", 0), t("뭐예요?", "是什麼？", "疑問", 1)]
        ),
        "날씨": StarterEnrichment(
            memoryTip: "固有詞「天氣」，跟「날(日子)」字根相關",
            grammarPattern: "時間 + N + 이/가 形容詞",
            tokens: [t("오늘", "今天", "時間", 0), t("날씨가", "天氣", "主詞", 1), t("추워요.", "很冷。", "形容詞", 2)]
        ),
        "돈": StarterEnrichment(
            memoryTip: "單音節固有詞「錢」，結尾收音 ㄴ（音 don 像台語發音圓潤短促）",
            grammarPattern: "方式 (으)로 + 내다（用某種方式付款）",
            tokens: [t("현금으로", "用現金", "手段助詞", 0), t("낼게요.", "我來付。", "主動未來", 1)]
        ),
        "휴대폰": StarterEnrichment(
            memoryTip: "「攜帶 (휴대)」＋「Phone (폰)」的韓漢英混合造字＝手機",
            grammarPattern: "N + 이/가 없어요（沒有電／沒有某物）",
            tokens: [t("휴대폰", "手機", "名詞", 0), t("배터리가", "電池電量", "主詞", 1), t("없어요.", "沒有了。", "否定", 2)]
        ),

        // 8. 必備常用動詞
        "가다": StarterEnrichment(
            memoryTip: "基礎去聲母動詞「去」，記憶「駕車 가다（去）」；敬語變為 가요",
            grammarPattern: "場所 + 에 가요（去某地）",
            tokens: [t("집에", "往家", "目的地", 0), t("가요.", "回去。", "動詞", 1)]
        ),
        "오다": StarterEnrichment(
            memoryTip: "與 가다 相對「來」；o + a 縮合為 와요（來）",
            grammarPattern: "主詞 + 場所 + 에 와요（來到某處）",
            tokens: [t("친구가", "朋友", "主詞", 0), t("집에", "來家裡", "目的地", 1), t("와요.", "來。", "動詞", 2)]
        ),
        "먹다": StarterEnrichment(
            memoryTip: "動作「吃」；動詞去 다 加 어요 變成 먹어요",
            grammarPattern: "副詞 -게 + V（吃得很香／做得很…）",
            tokens: [t("맛있게", "美味地", "副詞化", 0), t("먹어요.", "吃。", "動詞", 1)]
        ),
        "마시다": StarterEnrichment(
            memoryTip: "凡液體類（水/茶/咖啡/酒）動詞都用 마시다；變為 마셔요",
            grammarPattern: "N + 을/를 + 副詞 + 마셔요",
            tokens: [t("물을", "水", "受詞", 0), t("많이", "多多", "副詞", 1), t("마셔요.", "喝。", "動詞", 2)]
        ),
        "보다": StarterEnrichment(
            memoryTip: "看（見面/看書/看劇都用 보다）；o + a 縮合變成 봐요",
            grammarPattern: "N + 을/를 봐요（觀看某內容）",
            tokens: [t("드라마를", "韓劇", "受詞", 0), t("봐요.", "看。", "動詞", 1)]
        ),
        "듣다": StarterEnrichment(
            memoryTip: "ㄷ 不規則動詞！接母音 어요 時，尾音 ㄷ 會變成 ㄹ → 들어요",
            grammarPattern: "N + 을/를 들어요（收聽…）",
            tokens: [t("음악을", "音樂", "受詞", 0), t("들어요.", "聽。", "ㄷ不規則動詞", 1)]
        ),
        "말하다": StarterEnrichment(
            memoryTip: "「말(話)＋하다(做)」＝說話；常搭配 주세요 變為 말해 주세요",
            grammarPattern: "副詞 + V-아/어 주세요（請幫我以某方式做…）",
            tokens: [t("천천히", "慢慢地", "副詞", 0), t("말해 주세요.", "請說。", "請求動作", 1)]
        ),
        "읽다": StarterEnrichment(
            memoryTip: "雙收音 ㄺ 遇到子音唸 ㄱ (ik-da)，遇到母音 어요 連音唸 il-geo-yo",
            grammarPattern: "N + 을/를 크게 읽어요（大聲唸出來）",
            tokens: [t("단어를", "單字", "受詞", 0), t("크게", "大聲地", "副詞", 1), t("읽어요.", "朗讀。", "動詞", 2)]
        ),
        "쓰다": StarterEnrichment(
            memoryTip: "一字四義：寫文章／使用工具／戴帽子眼鏡／味道苦，靠名詞受詞區分",
            grammarPattern: "場所 + 에 써요（寫在某平面上）",
            tokens: [t("공책에", "在筆記本上", "地點", 0), t("써요.", "寫。", "動詞", 1)]
        ),
        "배우다": StarterEnrichment(
            memoryTip: "「學習新技能或語言」，變為 배워요（우+어→워）",
            grammarPattern: "語言 + 을/를 배워요",
            tokens: [t("한국어를", "韓語", "受詞", 0), t("배워요.", "學習。", "動詞", 1)]
        ),
        "공부하다": StarterEnrichment(
            memoryTip: "漢字詞「工夫 (공부)＋하다」＝讀書用功",
            grammarPattern: "頻率 + N + 을/를 공부해요",
            tokens: [t("매일", "每天", "時間頻率", 0), t("단어를", "單字", "受詞", 1), t("공부해요.", "學習／背誦。", "動詞", 2)]
        ),
        "사다": StarterEnrichment(
            memoryTip: "單音節動詞「買」（不要與 싸다 便宜搞混，買東西輕音 사다）",
            grammarPattern: "N + 을/를 샀어요（買了某物）",
            tokens: [t("선물을", "禮物", "受詞", 0), t("샀어요.", "買了。", "過去式", 1)]
        ),
        "주다": StarterEnrichment(
            memoryTip: "給（原型 주다）；加上請託敬語即變成點餐神句 주세요",
            grammarPattern: "N + 주세요（請給我…）",
            tokens: [t("영수증", "收據", "名詞", 0), t("주세요.", "請給我。", "請求", 1)]
        ),
        "자다": StarterEnrichment(
            memoryTip: "單音節「睡覺」，敬語是 자요（不要跟 차다 踢搞混）",
            grammarPattern: "副詞 + 자요（早點睡）",
            tokens: [t("일찍", "早點", "副詞", 0), t("자요.", "睡覺。", "動詞", 1)]
        ),
        "일어나다": StarterEnrichment(
            memoryTip: "「일어(起來)+나다(發生/起來)」，起床或某事發生都用這個詞",
            grammarPattern: "時間 + 에 일어나요（幾點起床）",
            tokens: [t("아침 7시에", "早上七點", "時刻", 0), t("일어나요.", "起床。", "連音動詞", 1)]
        ),
        "만나다": StarterEnrichment(
            memoryTip: "見面（唸 man-na-da）；點出地點＋에서 表示「在哪裡見面」",
            grammarPattern: "時間 + 場所 에서 만나요（何時在何處見面）",
            tokens: [t("내일", "明天", "時間", 0), t("카페에서", "在咖啡廳", "動作地點", 1), t("만나요.", "見面。", "動詞", 2)]
        ),
        "좋아하다": StarterEnrichment(
            memoryTip: "形容詞 좋다（好）加上 -아하다 變成他動詞「喜歡（某事物）」",
            grammarPattern: "N + 을/를 좋아해요（喜歡…）",
            tokens: [t("매운 음식을", "辣的食物", "受詞", 0), t("좋아해요.", "喜歡。", "動詞", 1)]
        ),
        "사랑하다": StarterEnrichment(
            memoryTip: "「사랑（愛）」＋「하다（做）」；韓劇經典臺詞 사랑해요（我愛你）",
            grammarPattern: "대상 + 을/를 사랑해요",
            tokens: [t("가족을", "家人", "受詞", 0), t("사랑해요.", "愛著。", "動詞", 1)]
        ),

        // 9. 必備常用形容詞
        "좋다": StarterEnrichment(
            memoryTip: "主觀覺得不錯／心情好；尾音 ㅎ 遇 다 變成氣音「조타」，加 아요 弱化唸「조아요」",
            grammarPattern: "N + 이/가 좋아요（…很好）",
            tokens: [t("기분이", "心情", "主詞", 0), t("좋아요.", "很好。", "形容詞", 1)]
        ),
        "나쁘다": StarterEnrichment(
            memoryTip: "ㅡ 不規則變化！加 어요 時去掉 ㅡ 變成 나빠요（不好）",
            grammarPattern: "N + 이/가 나빠요",
            tokens: [t("날씨가", "天氣", "主詞", 0), t("나빠요.", "不好。", "形容詞", 1)]
        ),
        "크다": StarterEnrichment(
            memoryTip: "ㅡ 脫落變化：크＋어요 → 커요（大／長高也用 크다）",
            grammarPattern: "N + 이/가 커요",
            tokens: [t("가방이", "包包", "主詞", 0), t("커요.", "很大。", "形容詞", 1)]
        ),
        "작다": StarterEnrichment(
            memoryTip: "小（體積／尺寸／字體大小用 작다；年紀小另用 어리다）",
            grammarPattern: "N + 이/가 너무 + 形容詞（太…了）",
            tokens: [t("글씨가", "字體", "主詞", 0), t("너무", "太", "程度副詞", 1), t("작아요.", "小了。", "形容詞", 2)]
        ),
        "많다": StarterEnrichment(
            memoryTip: "原型 많다 唸「만타」；接 아요 唸「마나요」（ㅎ 弱化脫落）",
            grammarPattern: "N + 이/가 많아요（…很多）",
            tokens: [t("사람이", "人", "主詞", 0), t("많아요.", "很多。", "形容詞", 1)]
        ),
        "적다": StarterEnrichment(
            memoryTip: "數量或時間少（與 많다 相反；若形容體積小是 작다）",
            grammarPattern: "N + 이/가 적어요（…很少）",
            tokens: [t("시간이", "時間", "主詞", 0), t("적어요.", "很少。", "形容詞", 1)]
        ),
        "비싸다": StarterEnrichment(
            memoryTip: "硬音 ㅆ 發音強調「貴」，跟 싸다（便宜）只差前面的 비（費）",
            grammarPattern: "조금 + 形容詞（有點…）",
            tokens: [t("조금", "有一點", "程度", 0), t("비싸요.", "貴。", "形容詞", 1)]
        ),
        "싸다": StarterEnrichment(
            memoryTip: "「便宜」，只有兩個字跟「비싸다（貴）」對照：少個 비 就代表便宜",
            grammarPattern: "場所 + 가 더 싸요（這裡更便宜）",
            tokens: [t("여기가", "這裡", "主詞", 0), t("더", "更", "比較副詞", 1), t("싸요.", "便宜。", "形容詞", 2)]
        ),
        "맛있다": StarterEnrichment(
            memoryTip: "「맛（味道）＋ 있다（有）」＝有味道的 → 好吃！",
            grammarPattern: "食物 + 이/가 맛있어요",
            tokens: [t("떡볶이가", "辣炒年糕", "主詞", 0), t("맛있어요.", "很好吃。", "複合形容詞", 1)]
        ),
        "맛없다": StarterEnrichment(
            memoryTip: "「맛（味道）＋ 없다（沒有）」＝沒味道／不好吃！唸 ma-deop-da",
            grammarPattern: "指示詞 + 은/는 좀 맛없어요",
            tokens: [t("이건", "這個", "主題縮寫", 0), t("좀", "有點", "副詞", 1), t("맛없어요.", "不好吃。", "複合形容詞", 2)]
        ),
        "예쁘다": StarterEnrichment(
            memoryTip: "ㅡ 脫落變化，예쁘다 → 예뻐요；韓劇最常聽見誇漂亮/可愛的形容詞",
            grammarPattern: "N + 이/가 정말 예뻐요",
            tokens: [t("꽃이", "花", "主詞", 0), t("정말", "真的", "副詞", 1), t("예뻐요.", "很漂亮。", "形容詞", 2)]
        ),
        "재미있다": StarterEnrichment(
            memoryTip: "「재미（趣味）＋ 있다（有）」＝有趣／好玩，也可寫成簡寫 재밌어요",
            grammarPattern: "N + 이/가 재미있어요",
            tokens: [t("한국어 공부가", "學韓語", "名詞組", 0), t("재미있어요.", "很有趣。", "複合形容詞", 1)]
        ),
        "어렵다": StarterEnrichment(
            memoryTip: "ㅂ 不規則！去 ㅂ 變成 우 後加 어요 → 어려워요（難）",
            grammarPattern: "N + 이/가 조금 어려워요",
            tokens: [t("발음이", "發音", "主詞", 0), t("조금", "有點", "副詞", 1), t("어려워요.", "難。", "ㅂ不規則", 2)]
        ),
        "쉽다": StarterEnrichment(
            memoryTip: "ㅂ 不規則！去 ㅂ 變 우 + 어요 → 쉬워요（簡單）",
            grammarPattern: "생각보다 + 形容詞（比想像中…）",
            tokens: [t("생각보다", "比想像中", "比較基準", 0), t("쉬워요.", "簡單。", "ㅂ不規則", 1)]
        ),
        "덥다": StarterEnrichment(
            memoryTip: "ㅂ 不規則（天氣熱/體感熱）→ 더워요（與「辣 맵다→매워요」同一套變化）",
            grammarPattern: "오늘 너무 더워요",
            tokens: [t("오늘", "今天", "時間", 0), t("너무", "太", "副詞", 1), t("더워요.", "熱了。", "ㅂ不規則", 2)]
        ),
        "춥다": StarterEnrichment(
            memoryTip: "ㅂ 不規則（天氣冷；物體摸起來冰另用 차갑다）→ 추워요",
            grammarPattern: "名詞-(이)라서 + 結果（因為是…所以…）",
            tokens: [t("겨울이라서", "因為是冬天", "原因", 0), t("추워요.", "很冷。", "ㅂ不規則", 1)]
        ),
        "바쁘다": StarterEnrichment(
            memoryTip: "ㅡ 脫落變化 → 바빠요（忙）；「爸爸(바빠)工作很忙」幫助記憶",
            grammarPattern: "요즘 조금 바빠요",
            tokens: [t("요즘", "最近", "時間", 0), t("조금", "有一點", "副詞", 1), t("바빠요.", "忙。", "形容詞", 2)]
        ),
        "피곤하다": StarterEnrichment(
            memoryTip: "漢字詞「疲困 (피곤)＋하다」，直接對照「疲困」兩個字記憶",
            grammarPattern: "조금 피곤해요",
            tokens: [t("조금", "有點", "副詞", 0), t("피곤해요.", "疲倦。", "形容詞", 1)]
        )
    ]
}
