import SwiftUI

struct SpeechCheckPanel: View {
    let targetText: String
    let phoneticTarget: String?
    let showStandardButton: Bool
    let preferBundled40Pack: Bool
    let onEvaluated: ((SpeechComparisonResult) -> Void)?

    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @ObservedObject private var whisperManager = WhisperModelManager.shared

    init(
        targetText: String,
        phoneticTarget: String? = nil,
        showStandardButton: Bool = true,
        preferBundled40Pack: Bool = false,
        onEvaluated: ((SpeechComparisonResult) -> Void)? = nil
    ) {
        self.targetText = targetText
        self.phoneticTarget = phoneticTarget
        self.showStandardButton = showStandardButton
        self.preferBundled40Pack = preferBundled40Pack
        self.onEvaluated = onEvaluated
    }

    var body: some View {
        let th = store.theme

        VStack(alignment: .leading, spacing: 12) {
            if whisperManager.isModelReady {
                HStack(spacing: 6) {
                    Text(store.settings.preferWhisperASR ? "引擎：Whisper 離線 AI" : "引擎：系統韓語辨識")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(th.textSecondary)
                    Spacer()
                    Button {
                        AppHaptics.selection()
                        store.settings.preferWhisperASR.toggle()
                        speech.preferWhisperASR = store.settings.preferWhisperASR
                    } label: {
                        Text(store.settings.preferWhisperASR ? "改用系統辨識" : "改用 Whisper")
                            .font(.caption2.weight(.bold))
                            .foregroundColor(th.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(th.accentSoft))
                    }
                    .buttonStyle(.plain)
                    .disabled(speech.isRecording || speech.isTranscribing)
                }
            }

            HStack(spacing: 10) {
                if showStandardButton {
                    Button {
                        AppHaptics.lightTap()
                        speech.speak(targetText, rate: store.settings.ttsRate, preferBundled40Pack: preferBundled40Pack)
                    } label: {
                        GoogleIconLabel(title: "聽標準音", icon: "gicon_volume_up", size: 17)
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .editorialCard(theme: th, cornerRadius: 12, elevated: false)
                            .foregroundColor(th.textPrimary)
                    }
                    .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                }

                Button {
                    AppHaptics.lightTap()
                    if speech.isRecording {
                        speech.stopRecordingAndEvaluate()
                    } else if !speech.isTranscribing {
                        Task {
                            await speech.startPracticeRecording(
                                target: targetText,
                                phoneticTarget: phoneticTarget,
                                allowOnlineFallback: store.settings.allowOnlineSpeechFallback
                            )
                        }
                    }
                } label: {
                    if speech.isTranscribing {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                            Text("Whisper AI 離線辨識中")
                        }
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .editorialStampSurface(
                            theme: th,
                            background: th.primary.opacity(0.75),
                            foreground: .white,
                            cornerRadius: 12,
                            showShadow: false
                        )
                    } else {
                        GoogleIconLabel(
                            title: speech.isRecording ? "停止並評分" : "開始朗讀偵測",
                            icon: speech.isRecording ? "gicon_stop" : "gicon_mic",
                            size: 18
                        )
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .editorialStampSurface(
                            theme: th,
                            background: speech.isRecording ? th.danger : th.primary,
                            foreground: .white,
                            cornerRadius: 12,
                            showShadow: th.isEditorial
                        )
                    }
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial))
                .disabled(speech.isTranscribing)
            }

            if speech.isRecording {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("收音音量")
                            .font(.caption)
                            .foregroundColor(th.textSecondary)
                        Spacer()
                        if !speech.liveTranscript.isEmpty {
                            Text("辨識中：\(speech.liveTranscript)")
                                .font(.caption.weight(.medium))
                                .foregroundColor(th.primary)
                        }
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(th.chipBackground)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(th.danger)
                                .frame(width: max(8, geo.size.width * CGFloat(speech.micLevel)))
                                .animation(.linear(duration: 0.08), value: speech.micLevel)
                        }
                    }
                    .frame(height: 8)
                }
            }

            if let status = speech.statusMessage {
                Text(status)
                    .font(.caption)
                    .foregroundColor(th.textSecondary)
            }

            if let err = speech.errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundColor(th.danger)
            }

            if speech.hasOwnRecording {
                Button {
                    speech.playOwnRecording()
                } label: {
                    GoogleIconLabel(
                        title: speech.isPlayingOwnVoice ? "停止播放錄音" : "重聽自己的錄音",
                        icon: speech.isPlayingOwnVoice ? "gicon_stop" : "gicon_play",
                        size: 16
                    )
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .editorialCard(theme: th, cornerRadius: 10, backgroundColor: th.cardAlt, elevated: false)
                    .foregroundColor(th.textPrimary)
                }
                .buttonStyle(EditorialTactileButtonStyle(enabled: th.isEditorial, pressOffset: 1))
            }

            if let result = speech.lastResult,
               result.targetText == targetText.trimmingCharacters(in: .whitespacesAndNewlines) {
                SpeechResultCard(result: result, theme: th)
            }
        }
        .onChange(of: speech.lastResult?.id) { _ in
            if let result = speech.lastResult,
               result.targetText == targetText.trimmingCharacters(in: .whitespacesAndNewlines) {
                if result.accuracyPercent >= 85 {
                    AppHaptics.success()
                }
                onEvaluated?(result)
            }
        }
    }
}

struct SpeechResultCard: View {
    let result: SpeechComparisonResult
    let theme: AppThemePalette

    private var scoreColor: Color {
        if result.accuracyPercent >= 85 { return theme.success }
        if result.accuracyPercent >= 55 { return theme.warning }
        return theme.danger
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(theme.chipBackground, lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: CGFloat(result.accuracyPercent) / 100.0)
                        .stroke(scoreColor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(result.accuracyPercent)%")
                        .font(theme.indexTagFont(size: 14, weight: .bold))
                        .foregroundColor(scoreColor)
                }
                .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("發音比對結果")
                            .font(theme.editorialHeadingFont(size: 15, weight: .bold))
                            .foregroundColor(theme.textPrimary)
                        Text(result.engineLabel)
                            .font(theme.indexTagFont(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(theme.slateSoft)
                            .foregroundColor(theme.accent)
                            .cornerRadius(4)
                    }
                    Text("聽到的內容：\(result.recognizedText)")
                        .font(.caption)
                        .foregroundColor(theme.textPrimary)
                    if let conf = result.confidencePercent {
                        Text("辨識信心值：\(conf)%")
                            .font(.caption2)
                            .foregroundColor(theme.textSecondary)
                    }
                }
            }

            if !result.syllableDiffs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(result.syllableDiffs) { diff in
                            VStack(spacing: 2) {
                                Text(diff.targetChar)
                                    .font(.system(size: 18, weight: .bold))
                                Text(diff.note)
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(backgroundColor(for: diff.status))
                            .foregroundColor(foregroundColor(for: diff.status))
                            .cornerRadius(8)
                        }
                    }
                }
            }

            Text(result.feedback)
                .font(.caption)
                .foregroundColor(theme.textSecondary)
        }
        .padding(12)
        .editorialCard(theme: theme, cornerRadius: theme.cardCornerRadius, elevated: true)
    }

    private func backgroundColor(for status: SyllableMatchStatus) -> Color {
        switch status {
        case .exact: return theme.success.opacity(0.15)
        case .partial: return theme.warning.opacity(0.18)
        case .missing: return theme.danger.opacity(0.15)
        }
    }

    private func foregroundColor(for status: SyllableMatchStatus) -> Color {
        switch status {
        case .exact: return theme.success
        case .partial: return theme.warning
        case .missing: return theme.danger
        }
    }
}
