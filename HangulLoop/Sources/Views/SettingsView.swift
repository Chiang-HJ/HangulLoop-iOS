import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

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
                            Text(kind.rawValue).tag(kind)
                        }
                    }

                    Picker("每日學習目標", selection: $store.settings.dailyGoalTarget) {
                        ForEach([10, 15, 20, 30], id: \.self) { count in
                            Text("每天 \(count) 個單字").tag(count)
                        }
                    }

                    Toggle("單字練習換卡時自動發音", isOn: $store.settings.autoPlayOnStudyCardAdvance)
                }

                Section("離線語音引擎診斷") {
                    statusRow(
                        title: "韓語語音朗讀 (TTS)",
                        ready: speech.hasHighQualityKoreanVoice,
                        readyText: "已使用高品質人聲（\(speech.activeVoiceDisplayName)）",
                        notReadyText: speech.hasKoreanTTSVoice
                            ? "目前僅偵測到基礎壓縮音（\(speech.activeVoiceDisplayName)），聲音會偏生硬。建議至 iPhone「設定 → 輔助使用 → 朗讀內容 → 聲音 → 韓文」免費下載進階／優化音質（例如 Yuna 進階）。"
                            : "未偵測到系統韓語聲音，請至 iPhone 設定 → 輔助使用 → 朗讀內容 → 聲音 下載韓語"
                    )
                    statusRow(
                        title: "裝置端離線辨識 (ko-KR)",
                        ready: speech.supportsOnDeviceKoreanSTT,
                        readyText: "已就緒（飛航模式也能評分）",
                        notReadyText: "尚未快取離線模型，請連網開啟備忘錄用韓文鍵盤麥克風聽寫一次"
                    )
                    statusRow(
                        title: "麥克風與語音權限",
                        ready: speech.micAuthorized && speech.speechAuthorized,
                        readyText: "已授權",
                        notReadyText: "尚未完整授權，點擊下方按鈕請求權限"
                    )

                    Button("請求權限並重新檢查") {
                        Task {
                            _ = await speech.requestPermissionsIfNeeded()
                            speech.refreshCapabilities()
                        }
                    }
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

                    if !speech.availableKoreanVoices.isEmpty {
                        Picker("韓語發音人聲", selection: $store.settings.preferredVoiceIdentifier) {
                            Text("自動挑最高音質").tag("")
                            ForEach(speech.availableKoreanVoices) { voice in
                                Text("\(voice.name)（\(voice.qualityLabel)）").tag(voice.id)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("韓語朗讀速度")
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

                        Button("試聽：안녕하세요, 감사합니다") {
                            speech.speak("안녕하세요, 감사합니다", rate: store.settings.ttsRate)
                        }
                        .font(.caption.weight(.semibold))
                    }

                    Toggle("單字背面顯示韓文例句", isOn: $store.settings.showExample)
                    Toggle("若無離線辨識包，允許暫時連線辨識", isOn: $store.settings.allowOnlineSpeechFallback)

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

                SupertonicSettingsSection()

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
                    Text("只要用 Sideloadly 以相同 Bundle ID 覆蓋安裝，進度會自動保留；若過期刪除 App 重裝，可用上方 JSON 備份還原。\n分級詞庫參考資料：韓國國立國語院《韓國語基礎詞典》(CC BY-SA 2.0 KR)。")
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
