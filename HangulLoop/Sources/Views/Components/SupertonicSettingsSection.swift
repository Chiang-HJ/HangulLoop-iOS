import SwiftUI

struct SupertonicSettingsSection: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var modelManager: SupertonicModelManager
    @ObservedObject private var supertonicPlayer = SupertonicPlaybackController.shared

    @State private var showDeleteConfirm = false

    var body: some View {
        Section {
            HStack(spacing: 12) {
                GoogleIcon(
                    name: modelManager.isModelReady ? "gicon_graphic_eq" : "gicon_cloud_download",
                    size: 26,
                    color: modelManager.isModelReady ? store.theme.success : store.theme.primary
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(modelManager.isModelReady ? "Supertonic 2 離線語音已就緒" : "Supertonic 2 離線語音包")
                        .font(.subheadline.weight(.semibold))

                    if modelManager.isDownloading {
                        Text(modelManager.currentFileLabel)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else if modelManager.isModelReady {
                        Text(String(format: "完全離線 · 模型 %.1f MB · 快取 %.1f MB", modelManager.diskUsageMB, modelManager.cacheUsageMB))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("約 264 MB（含 M1 男聲 / F1 女聲），下載一次後離線使用")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.vertical, 2)

            if modelManager.isDownloading {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: modelManager.progress)
                        .tint(.accentColor)

                    HStack {
                        let doneMB = Double(modelManager.downloadedBytes) / (1024.0 * 1024.0)
                        let totalMB = Double(modelManager.totalBytes) / (1024.0 * 1024.0)
                        Text(String(format: "%.1f / %.1f MB（%.0f%%）", doneMB, totalMB, modelManager.progress * 100))
                            .font(.caption.monospaced())
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("取消", role: .destructive) {
                            modelManager.cancelDownload()
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
                .padding(.vertical, 4)
            } else if !modelManager.isModelReady {
                Button {
                    modelManager.startDownload()
                } label: {
                    GoogleIconLabel(title: "下載 M1 / F1 離線語音包（建議 Wi-Fi）", icon: "gicon_cloud_download", size: 18)
                        .font(.subheadline.weight(.semibold))
                }
            }

            if let error = modelManager.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            if let runtimeError = supertonicPlayer.lastPlaybackError {
                Text("引擎提示：\(runtimeError)")
                    .font(.caption)
                    .foregroundColor(.orange)
            }

            Toggle("已下載時優先使用 Supertonic 2", isOn: $store.settings.preferSupertonicTTS)

            Picker("發音人音色", selection: $store.settings.supertonicVoiceStyle) {
                Text("M1 自然男聲（推薦）").tag("M1")
                Text("F1 清晰女聲").tag("F1")
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Supertonic 2 語速")
                    Spacer()
                    Text(String(format: "%.2fx", store.settings.supertonicSpeed))
                        .font(.caption.monospaced())
                        .foregroundColor(.secondary)
                }
                Slider(value: $store.settings.supertonicSpeed, in: 0.75...1.25, step: 0.05)
            }

            Button {
                speech.speak("안녕하세요, 만나서 반가워요.", rate: store.settings.ttsRate)
            } label: {
                HStack {
                    GoogleIconLabel(title: "試聽目前語音（안녕하세요）", icon: "gicon_play_circle", size: 18)
                    Spacer()
                    if supertonicPlayer.isSynthesizing {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
            }

            if modelManager.isModelReady {
                Button {
                    modelManager.clearAudioCache()
                } label: {
                    GoogleIconLabel(title: "清除快取音訊", icon: "gicon_auto_awesome", size: 17)
                }

                Button(role: .destructive) {
                    showDeleteConfirm = true
                } label: {
                    GoogleIconLabel(title: "移除語音模型（釋放空間）", icon: "gicon_delete", size: 17)
                }
            }
        } header: {
            Text("離線 AI 真人發音（Supertonic 2）")
        } footer: {
            Text("支援 40 音與全庫 8,729 個單字／例句即時離線合成。首次點擊單字會進行 44.1 kHz 神經合成並自動快取，之後點擊立即秒播。若尚未下載則自動暫用 iOS 系統語音。")
        }
        .confirmationDialog(
            "確定刪除離線 Supertonic 2 語音模型？",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("確定刪除（釋放約 264 MB）", role: .destructive) {
                Task {
                    await modelManager.deleteDownloadedModels()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("刪除後仍可隨時於 Wi-Fi 重新下載，學習進度與自訂單字完全不受影響。")
        }
    }
}

struct SupertonicDownloadBanner: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var modelManager: SupertonicModelManager
    @AppStorage("hangulloop_dismiss_voice_banner") private var isDismissed = false

    var body: some View {
        if !modelManager.isModelReady && !isDismissed {
            let th = store.theme
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    GoogleIcon(name: "gicon_graphic_eq", size: 22, color: th.primary)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(modelManager.isDownloading ? "正在下載 Supertonic 2 離線語音" : "可下載 M1 離線韓語語音包")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(th.textPrimary)

                        if modelManager.isDownloading {
                            Text("\(modelManager.currentFileLabel) · \(Int(modelManager.progress * 100))%")
                                .font(.caption2.monospaced())
                                .foregroundColor(th.textSecondary)
                        } else {
                            Text("約 264 MB（下載一次即可離線發音）")
                                .font(.caption2)
                                .foregroundColor(th.textSecondary)
                        }
                    }

                    Spacer(minLength: 4)

                    if !modelManager.isDownloading {
                        Button {
                            isDismissed = true
                        } label: {
                            GoogleIcon(name: "gicon_close", size: 16, color: th.textSecondary)
                                .padding(4)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if modelManager.isDownloading {
                    HStack(spacing: 8) {
                        ProgressView(value: modelManager.progress)
                            .tint(th.primary)
                        Button("取消") {
                            modelManager.cancelDownload()
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(th.danger)
                    }
                } else {
                    HStack(spacing: 8) {
                        Button {
                            modelManager.startDownload()
                        } label: {
                            GoogleIconLabel(title: "Wi-Fi 下載 (M1)", icon: "gicon_cloud_download", size: 14)
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(th.primary)
                        .controlSize(.small)

                        Button("前往設定") {
                            store.selectedTab = LearningStore.Tab.settings.rawValue
                        }
                        .font(.caption.weight(.medium))
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if let err = modelManager.errorMessage {
                    Text(err)
                        .font(.caption2)
                        .foregroundColor(th.danger)
                }
            }
            .padding(10)
            .background(th.card)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(th.border, lineWidth: 1)
            )
            .cornerRadius(12)
        }
    }
}
