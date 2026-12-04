import SwiftUI

struct SupertonicSettingsSection: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var modelManager: SupertonicModelManager
    @EnvironmentObject private var whisperManager: WhisperModelManager
    @ObservedObject private var supertonicPlayer = SupertonicPlaybackController.shared

    @State private var showDeleteConfirm = false
    @State private var showDeleteWhisperConfirm = false

    var body: some View {
        Group {
            whisperSection
            supertonicSection
        }
    }

    private var whisperSection: some View {
        Section {
            HStack(spacing: 12) {
                GoogleIcon(
                    name: whisperManager.isModelReady ? "gicon_mic" : "gicon_cloud_download",
                    size: 26,
                    color: whisperManager.isModelReady ? store.theme.success : store.theme.primary
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(whisperManager.isModelReady ? "Whisper AI 離線辨識已就緒" : "Whisper AI 離線韓語聽寫")
                        .font(.subheadline.weight(.semibold))

                    if whisperManager.isDownloading {
                        Text(whisperManager.currentFileLabel)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else if whisperManager.isModelReady {
                        Text(String(format: "完全離線評分 · 占用 %.1f MB · 無語音提示偏誤", whisperManager.diskUsageMB))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    } else {
                        Text("約 41.6 MB（OpenAI Whisper Tiny ONNX），誠實辨識實際發音")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.vertical, 2)

            if whisperManager.isDownloading {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: whisperManager.progress)
                        .tint(.accentColor)

                    HStack {
                        let doneMB = Double(whisperManager.downloadedBytes) / (1024.0 * 1024.0)
                        let totalMB = Double(whisperManager.totalBytes) / (1024.0 * 1024.0)
                        Text(String(format: "%.1f / %.1f MB（%.0f%%）", doneMB, totalMB, whisperManager.progress * 100))
                            .font(.caption.monospaced())
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("取消", role: .destructive) {
                            whisperManager.cancelDownload()
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
                .padding(.vertical, 4)
            } else if !whisperManager.isModelReady {
                Button {
                    whisperManager.startDownload()
                } label: {
                    GoogleIconLabel(title: "下載 Whisper AI 離線辨識包（41.6 MB）", icon: "gicon_cloud_download", size: 18)
                        .font(.subheadline.weight(.semibold))
                }
            }

            if let error = whisperManager.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Toggle("已下載時優先使用 Whisper AI 離線辨識", isOn: $store.settings.preferWhisperASR)

            if whisperManager.isModelReady {
                Button(role: .destructive) {
                    showDeleteWhisperConfirm = true
                } label: {
                    GoogleIconLabel(title: "移除 Whisper AI 辨識模型（釋放空間）", icon: "gicon_delete", size: 17)
                }
            }
        } header: {
            Text("離線 AI 語音辨識（Whisper Tiny）")
        } footer: {
            Text("不使用目標單字作弊提示，直接聽寫您的真實發音並以機率信心值評分，徹底修正內建聽寫誤報 100% 問題。")
        }
        .confirmationDialog(
            "確定刪除 Whisper AI 離線辨識模型？",
            isPresented: $showDeleteWhisperConfirm,
            titleVisibility: .visible
        ) {
            Button("確定刪除（釋放約 41.6 MB）", role: .destructive) {
                Task {
                    await whisperManager.deleteDownloadedModels()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("刪除後會自動改用無偏誤的系統辨識引擎，隨時可重新下載。")
        }
    }

    private var supertonicSection: some View {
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

            if store.settings.preferSupertonicTTS {
                Toggle("1～2 字超短單字改用系統精準發音", isOn: $store.settings.useSystemTTSForShortWords)
            }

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
            Text("3 字以上單字與完整例句由 Supertonic M1／F1 即時離線合成（內建靜音洞自動重採樣）；開啟「超短單字改用系統發音」可避免 1～2 字短詞出現多餘尾音。")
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
    @EnvironmentObject private var whisperManager: WhisperModelManager
    @AppStorage("hangulloop_dismiss_voice_banner") private var isDismissed = false

    var body: some View {
        if (!modelManager.isModelReady || !whisperManager.isModelReady) && !isDismissed {
            let th = store.theme
            let onlyWhisperMissing = modelManager.isModelReady && !whisperManager.isModelReady
            let activeDownloading = modelManager.isDownloading || whisperManager.isDownloading

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    GoogleIcon(
                        name: onlyWhisperMissing ? "gicon_mic" : "gicon_graphic_eq",
                        size: 22,
                        color: th.primary
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        if modelManager.isDownloading {
                            Text("正在下載 Supertonic 2 離線語音")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(th.textPrimary)
                            Text("\(modelManager.currentFileLabel) · \(Int(modelManager.progress * 100))%")
                                .font(.caption2.monospaced())
                                .foregroundColor(th.textSecondary)
                        } else if whisperManager.isDownloading {
                            Text("正在下載 Whisper AI 離線辨識")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(th.textPrimary)
                            Text("\(whisperManager.currentFileLabel) · \(Int(whisperManager.progress * 100))%")
                                .font(.caption2.monospaced())
                                .foregroundColor(th.textSecondary)
                        } else if onlyWhisperMissing {
                            Text("可下載 Whisper AI 離線發音辨識")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(th.textPrimary)
                            Text("約 41.6 MB（離線精準評分，無內建引擎偏誤）")
                                .font(.caption2)
                                .foregroundColor(th.textSecondary)
                        } else {
                            Text("可下載 AI 離線發音與辨識模型")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(th.textPrimary)
                            Text("Supertonic 2 發音 (264 MB) · Whisper 辨識 (41.6 MB)")
                                .font(.caption2)
                                .foregroundColor(th.textSecondary)
                        }
                    }

                    Spacer(minLength: 4)

                    if !activeDownloading {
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
                } else if whisperManager.isDownloading {
                    HStack(spacing: 8) {
                        ProgressView(value: whisperManager.progress)
                            .tint(th.primary)
                        Button("取消") {
                            whisperManager.cancelDownload()
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(th.danger)
                    }
                } else {
                    HStack(spacing: 8) {
                        if !modelManager.isModelReady {
                            Button {
                                modelManager.startDownload()
                            } label: {
                                GoogleIconLabel(title: "下載發音 M1", icon: "gicon_cloud_download", size: 14)
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(th.primary)
                            .controlSize(.small)
                        }

                        if !whisperManager.isModelReady {
                            Button {
                                whisperManager.startDownload()
                            } label: {
                                GoogleIconLabel(title: "下載 Whisper AI", icon: "gicon_mic", size: 14)
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(th.accent)
                            .controlSize(.small)
                        }

                        Button("前往設定") {
                            store.selectedTab = LearningStore.Tab.settings.rawValue
                        }
                        .font(.caption.weight(.medium))
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                if let err = modelManager.errorMessage ?? whisperManager.errorMessage {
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
