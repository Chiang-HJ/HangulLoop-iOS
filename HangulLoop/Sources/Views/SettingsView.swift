import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var modelManager: SupertonicModelManager
    @EnvironmentObject private var whisperManager: WhisperModelManager

    @State private var showRestoreSheet = false
    @State private var showResetConfirm = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var showAlert = false

    private let batchSizes = [3, 5, 8, 10]

    var body: some View {
        NavigationView {
            Form {
                Section("外觀主題與學習節奏") {
                    Picker("介面主題風格", selection: $store.settings.appTheme) {
                        ForEach(AppThemeKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }

                    Picker("每日學習目標", selection: $store.settings.dailyGoalTarget) {
                        ForEach([10, 15, 20, 30], id: \.self) { count in
                            Text("每天 \(count) 個單字").tag(count)
                        }
                    }

                    Toggle("字卡出現時自動先播放發音", isOn: $store.settings.autoPlayOnStudyCardAdvance)
                }

                SupertonicSettingsSection()

                LockScreenWidgetSettingsSection { title, message in
                    alertTitle = title
                    alertMessage = message
                    showAlert = true
                }

                Section("學習與練習偏好（自動保存）") {
                    Picker("單字學習每組詞數", selection: $store.settings.studyBatchSize) {
                        ForEach(batchSizes, id: \.self) { size in
                            Text("\(size) 個單字").tag(size)
                        }
                    }
                    .onChange(of: store.settings.studyBatchSize) { _ in
                        store.loadNextStudyBatch(prioritizeUnlearned: true)
                    }

                    Picker("強化記憶出題方式", selection: $store.settings.reinforcePromptMode) {
                        ForEach(ReinforcePromptMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }

                    Picker("強化記憶抽題範圍", selection: $store.settings.reinforcePoolMode) {
                        ForEach(ReinforcePoolMode.allCases) { pool in
                            Text(pool.rawValue).tag(pool)
                        }
                    }
                    .onChange(of: store.settings.reinforcePoolMode) { _ in
                        store.rebuildReinforceQueue()
                    }

                    Toggle("單字背面顯示韓文例句與逐詞解析", isOn: $store.settings.showExample)

                    if !speech.availableChineseVoices.isEmpty {
                        Picker("隨身聽中文聲線 (zh-TW)", selection: $store.settings.preferredChineseVoiceIdentifier) {
                            Text("自動挑台灣繁中最高音質").tag("")
                            ForEach(speech.availableChineseVoices) { voice in
                                Text("\(voice.name)（\(voice.qualityLabel)）").tag(voice.id)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("隨身聽中文朗讀速度")
                            Spacer()
                            Text(String(format: "%.2f", store.settings.chineseTTSRate))
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $store.settings.chineseTTSRate, in: 0.38...0.60, step: 0.02)
                    }
                }

                Section {
                    statusRow(
                        title: "離線 AI 模組總覽",
                        ready: modelManager.isModelReady && whisperManager.isModelReady,
                        readyText: "Supertonic 2 發音與 Whisper AI 聽寫皆已就緒，可完全離線使用。",
                        notReadyText: "尚未下載全部 AI 模組時，系統將暫時由 iPhone 內建語音提供基礎發音與無提示辨識。"
                    )

                    if !(modelManager.isModelReady && store.settings.preferSupertonicTTS) {
                        statusRow(
                            title: "系統韓語朗讀備援 (TTS)",
                            ready: speech.hasHighQualityKoreanVoice,
                            readyText: "已使用系統高音質韓語聲音（\(speech.activeVoiceDisplayName)）",
                            notReadyText: speech.hasKoreanTTSVoice
                                ? "目前使用系統基礎韓語聲（\(speech.activeVoiceDisplayName)），建議優先下載上方 Supertonic 2 離線 AI 發音。"
                                : "未偵測到系統韓語聲音，建議直接下載上方 Supertonic 2 離線 AI 發音包。"
                        )

                        if !speech.availableKoreanVoices.isEmpty {
                            Picker("系統韓語備援人聲", selection: $store.settings.preferredVoiceIdentifier) {
                                Text("自動挑最高音質").tag("")
                                ForEach(speech.availableKoreanVoices) { voice in
                                    Text("\(voice.name)（\(voice.qualityLabel)）").tag(voice.id)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("系統韓語備援語速")
                            Spacer()
                            Text(String(format: "%.2f", store.settings.ttsRate))
                                .font(.caption.monospaced())
                                .foregroundColor(.secondary)
                        }
                        Slider(value: $store.settings.ttsRate, in: 0.30...0.58, step: 0.02)
                        HStack(spacing: 8) {
                            Button("慢速(0.40)") { store.settings.ttsRate = 0.40 }
                            Button("自然(0.49)") { store.settings.ttsRate = 0.49 }
                            Button("流暢(0.54)") { store.settings.ttsRate = 0.54 }
                        }
                        .font(.caption2.weight(.semibold))
                        .buttonStyle(.bordered)
                    }

                    Toggle("若尚未下載 Whisper AI，允許暫時連線系統辨識", isOn: $store.settings.allowOnlineSpeechFallback)

                    statusRow(
                        title: whisperManager.isModelReady && store.settings.preferWhisperASR ? "麥克風權限（Whisper AI 模式）" : "麥克風與系統辨識權限",
                        ready: whisperManager.isModelReady && store.settings.preferWhisperASR ? speech.micAuthorized : (speech.micAuthorized && speech.speechAuthorized),
                        readyText: "已授權",
                        notReadyText: "尚未完整授權，點擊下方按鈕請求權限"
                    )

                    Button("請求權限並重新檢查") {
                        Task {
                            _ = await speech.requestPermissionsIfNeeded()
                            speech.refreshCapabilities()
                        }
                    }
                } header: {
                    Text("系統語音備援（未下載 AI 模型時使用）")
                }

                Section {
                    HStack {
                        Text("總單字數")
                        Spacer()
                        Text("\(store.allWords.count) 個（自訂 \(store.customWords.count)）")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("分級數量")
                        Spacer()
                        Text("入門 \(store.countForLevel("入門精選")) · 初 \(store.countForLevel("初級")) · 中 \(store.countForLevel("中級")) · 高 \(store.countForLevel("高級"))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("今日進度 · 連續天數")
                        Spacer()
                        Text("\(store.todayCompletedCount)/\(store.settings.dailyGoalTarget) · \(store.streakDays) 天")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("已學習單字")
                        Spacer()
                        Text("\(store.learnedCount) 個")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("已熟記（間隔 ≥ 14 天）")
                        Spacer()
                        Text("\(store.masteredCount) 個")
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("隨身聽收藏單字")
                        Spacer()
                        Text("\(store.favoriteCount) 個")
                            .foregroundColor(.secondary)
                    }

                    Button {
                        if let json = store.exportFullBackupJSON() {
                            UIPasteboard.general.string = json
                            alertTitle = "備份已複製"
                            alertMessage = "已將所有自訂單字、複習進度與設定複製成 JSON，建議貼到備忘錄保存，換機或重簽重裝時可隨時還原。"
                        } else {
                            alertTitle = "備份失敗"
                            alertMessage = "無法序列化學習進度。"
                        }
                        showAlert = true
                    } label: {
                        Label("一鍵複製完整備份 (JSON)", systemImage: "doc.on.doc")
                    }

                    Button {
                        showRestoreSheet = true
                    } label: {
                        Label("貼上備份還原進度", systemImage: "arrow.down.doc")
                    }

                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        GoogleIconLabel(title: "重置全部學習進度", icon: "gicon_delete", size: 17)
                    }
                } header: {
                    Text("進度統計與 Sideloadly 重裝防遺失備份")
                } footer: {
                    Text("只要用 Sideloadly 以相同 Bundle ID 覆蓋安裝，進度會自動保留；若過期刪除 App 重裝，可用上方 JSON 備份還原。\n分級詞庫參考資料：韓國國立國語院《韓國語基礎詞典》(CC BY-SA 2.0 KR)。\n40 音真人發音來源：世宗學堂財團《세종한국어 입문》（공공누리 4유형）。")
                }
            }
            .navigationTitle("設定與備份")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                speech.refreshCapabilities()
            }
            .sheet(isPresented: $showRestoreSheet) {
                RestoreBackupSheet()
                    .environmentObject(store)
            }
            .alert(alertTitle, isPresented: $showAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
            .alert("確定重置進度嗎？", isPresented: $showResetConfirm) {
                Button("取消", role: .cancel) {}
                Button("確定重置", role: .destructive) {
                    store.resetAllProgress()
                }
            } message: {
                Text("這會清除所有單字的複習紀錄與最佳發音分數（自訂單字本身會保留）。")
            }
        }
        .navigationViewStyle(.stack)
    }

    private func statusRow(title: String, ready: Bool, readyText: String, notReadyText: String) -> some View {
        let th = store.theme
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                GoogleIcon(
                    name: ready ? "gicon_check_circle" : "gicon_warning",
                    size: 18,
                    color: ready ? th.success : th.warning
                )
            }
            Text(ready ? readyText : notReadyText)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
    }
}

private struct LockScreenWidgetSettingsSection: View {
    @EnvironmentObject private var store: LearningStore
    let onShowAlert: (String, String) -> Void

    @State private var showSetupGuide = false

    private static let syncTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        let todayCount = store.todayLearnedAllWords.count
        let syncLabel: String = {
            if let syncedAt = store.lastWidgetSyncAt {
                return Self.syncTimeFormatter.string(from: syncedAt)
            }
            return "尚未同步"
        }()

        Section {
            HStack {
                Text("今日已記住同步單字")
                Spacer()
                Text("\(todayCount) 個")
                    .foregroundColor(todayCount > 0 ? store.theme.primary : .secondary)
                    .fontWeight(todayCount > 0 ? .semibold : .regular)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("同步檔案路徑")
                        .font(.subheadline)
                    Spacer()
                    Text("更新：\(syncLabel)")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
                Text(LockScreenWidgetScript.fileDisplayPath)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 2)

            Button {
                store.syncTodayWordsWidgetFile()
                UIPasteboard.general.string = LockScreenWidgetScript.scriptableSource
                AppHaptics.success()
                onShowAlert(
                    "已複製 Scriptable 腳本",
                    "同步檔已一併更新（目前 \(store.todayLearnedAllWords.count) 個今日已記住單字）。\n\n請到 App Store 免費《Scriptable》新增腳本貼上，並在 File Bookmarks 新增名稱為「\(LockScreenWidgetScript.bookmarkName)」的書籤指向「我的 iPhone → 韓語記憶卡」資料夾（或其中的 today_words.json）。"
                )
            } label: {
                Label("一鍵複製 Scriptable 小工具腳本", systemImage: "doc.on.doc")
            }

            Button {
                UIPasteboard.general.string = LockScreenWidgetScript.bookmarkName
                AppHaptics.selection()
                onShowAlert(
                    "已複製書籤名稱",
                    "已複製「\(LockScreenWidgetScript.bookmarkName)」。\n請在 Scriptable → 設定 → File Bookmarks 新增書籤時直接貼上作為名稱。"
                )
            } label: {
                Label("複製書籤名稱（\(LockScreenWidgetScript.bookmarkName)）", systemImage: "bookmark")
            }

            Button {
                let ok = store.syncTodayWordsWidgetFile()
                if ok {
                    AppHaptics.success()
                    onShowAlert(
                        "同步檔已更新",
                        "已寫入 \(store.todayLearnedAllWords.count) 個今日已記住單字至 today_words.json。"
                    )
                } else {
                    onShowAlert("同步失敗", "無法寫入 today_words.json，請稍後再試。")
                }
            } label: {
                Label("立即更新同步檔（today_words.json）", systemImage: "arrow.triangle.2.circlepath")
            }

            DisclosureGroup("首次設定步驟（4 步，需 iOS 16+，設完自動同步）", isExpanded: $showSetupGuide) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("1. 到 App Store 安裝免費正版《Scriptable》。")
                    Text("2. 開啟 Scriptable → 左上角設定 → File Bookmarks → 點右上角 + → 選擇「我的 iPhone → 韓語記憶卡」資料夾（最不易掉鏈，或選 today_words.json 亦可），名稱填「\(LockScreenWidgetScript.bookmarkName)」。")
                    Text("3. 回 Scriptable 首頁點右上角 + 新增腳本，貼上上方複製的腳本並存檔。")
                    Text("4. 長按 iPhone 鎖定畫面 → 自訂 → 鎖定畫面 → 點時間下方小工具區 → 加入 Scriptable 矩形小工具並選擇剛剛的腳本。")
                }
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.vertical, 4)
            }
        } header: {
            Text("鎖定畫面今日單字小工具（Scriptable）")
        } footer: {
            Text("不改桌布、零通知、不佔免費 Apple ID 額外名額。僅輪播今日已按過「記住了」的單字；每次學習按記住了或隔日開啟 App 都會自動更新同步檔，鎖定畫面將依系統排程約每 15–30 分鐘靜默切換。")
        }
    }
}

private struct RestoreBackupSheet: View {
    @EnvironmentObject private var store: LearningStore
    @Environment(\.dismiss) private var dismiss

    @State private var jsonInput = ""
    @State private var feedbackMessage: String?
    @State private var isSuccess = false

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                Text("請貼上先前複製的 JSON 備份內容：")
                    .font(.subheadline.weight(.semibold))

                TextEditor(text: $jsonInput)
                    .font(.caption.monospaced())
                    .padding(6)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    )

                if let msg = feedbackMessage {
                    Text(msg)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(isSuccess ? .green : .red)
                }

                Button {
                    if store.restoreFullBackupJSON(jsonInput) {
                        isSuccess = true
                        feedbackMessage = "還原成功！您的自訂單字與學習進度已回復。"
                    } else {
                        isSuccess = false
                        feedbackMessage = "JSON 格式不正確，請確認貼入完整的備份文字。"
                    }
                } label: {
                    Text("確認還原")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .disabled(jsonInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
            .navigationTitle("還原備份")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉") { dismiss() }
                }
            }
        }
    }
}
