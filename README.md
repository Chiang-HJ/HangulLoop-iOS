# HangulLoop（韓語記憶卡）

專為 0 基礎設計的離線韓文學習 iOS App，透過 GitHub Actions 自動打包成未簽名 `.ipa`，搭配 Sideloadly 安裝至 iPhone 使用。

## 主要功能
1. **40 音（看＋聽＋寫＋測驗）**：14 基本子音、10 基本母音、5 雙子音、11 複合母音、筆順臨摹／默寫手寫板、拼字積木、收音與 3 大常見變音規則、聽音辨字測驗。
2. **單字學習（5 個一組）**：卡片正面只顯示韓文，點韓文文字才發音並顯示羅馬拼音與實際讀音提示；點卡片下半部翻面看中文意思與例句。
3. **強化記憶練習**：支援階梯式出題（初學看韓文唸、熟悉後看中文回想唸）、即時語音辨識正確率與字母差異標記、錄音回放對比、依正確率自動計算下次複習天數（SRS），並含防誤殺重唸／手動過關按鈕與靜音自評模式。
4. **單字庫與進度備份**：內建 124 個分類常用詞，支援搜尋、單筆新增、批次逗號／Tab 清單匯入，以及一鍵複製／貼上完整進度 JSON 備份（避免 Sideloadly 7 天過期重裝遺失紀錄）。

## 使用 GitHub Actions 打包 `.ipa`
1. 在 GitHub 建立一個新 Repository（建議命名為 `HangulLoop-iOS`），將本專案全部檔案（包含隱藏資料夾 `.github`）上傳推送至 `main` 分支。
2. 打開該 Repository 的 **Actions** 分頁，等待 `Build Unsigned IPA` 執行完成（若未自動觸發可手動點 `Run workflow`）。
3. 在執行結果頁面底部的 **Artifacts** 下載 `HangulLoop-unsigned-ipa`，解壓得到 `HangulLoop-unsigned.ipa`。
4. 打開電腦版 **Sideloadly**，拖入 `HangulLoop-unsigned.ipa`，登入 Apple ID 即可安裝到 iPhone。

## 離線韓語語音小提醒
* 第一次安裝進 iPhone 後，建議在連網狀態下到「備忘錄」切換韓文鍵盤按一次麥克風聽寫，讓 iOS 系統自動快取韓文裝置端離線語音模型；之後開啟飛航模式即可完全離線偵測朗讀正確率。
* 若需要每 7 天用 Sideloadly 續簽，只要保持同一 Bundle ID **直接覆蓋安裝**，學習進度就會保留；也建議偶爾在 App「設定」內點一次「複製完整備份 (JSON)」保存。
