import SwiftUI

struct SpeechCheckPanel: View {
    let targetText: String
    let showStandardButton: Bool
    let onEvaluated: ((SpeechComparisonResult) -> Void)?

    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService

    init(
        targetText: String,
        showStandardButton: Bool = true,
        onEvaluated: ((SpeechComparisonResult) -> Void)? = nil
    ) {
        self.targetText = targetText
        self.showStandardButton = showStandardButton
        self.onEvaluated = onEvaluated
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if showStandardButton {
                    Button {
                        speech.speak(targetText, rate: store.settings.ttsRate)
                    } label: {
                        Label("聽標準音", systemImage: speech.isSpeaking ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    if speech.isRecording {
                        speech.stopRecordingAndEvaluate()
                    } else {
                        Task {
                            await speech.startPracticeRecording(
                                target: targetText,
                                allowOnlineFallback: store.settings.allowOnlineSpeechFallback
                            )
                        }
                    }
                } label: {
                    Label(
                        speech.isRecording ? "停止並評分" : "朗讀偵測",
                        systemImage: speech.isRecording ? "stop.circle.fill" : "mic.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(speech.isRecording ? .red : .accentColor)
            }

            if speech.isRecording {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("收音音量")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        if !speech.liveTranscript.isEmpty {
                            Text("即時辨識：\(speech.liveTranscript)")
                                .font(.caption.weight(.medium))
                                .foregroundColor(.accentColor)
                        }
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color(.tertiarySystemFill))
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.red.opacity(0.85))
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
                    .foregroundColor(.secondary)
            }

            if let err = speech.errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            if speech.hasOwnRecording {
                Button {
                    speech.playOwnRecording()
                } label: {
                    Label(
                        speech.isPlayingOwnVoice ? "停止播放錄音" : "重聽自己的發音（對比標準音）",
                        systemImage: speech.isPlayingOwnVoice ? "stop.fill" : "play.circle"
                    )
                    .font(.caption.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
            }

            if let result = speech.lastResult, result.targetText == targetText.trimmingCharacters(in: .whitespacesAndNewlines) {
                SpeechResultCard(result: result)
            }
        }
        .onChange(of: speech.lastResult?.id) { _ in
            if let result = speech.lastResult,
               result.targetText == targetText.trimmingCharacters(in: .whitespacesAndNewlines) {
                onEvaluated?(result)
            }
        }
    }
}

struct SpeechResultCard: View {
    let result: SpeechComparisonResult

    private var scoreColor: Color {
        if result.accuracyPercent >= 85 { return .green }
        if result.accuracyPercent >= 55 { return .orange }
        return .red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .stroke(Color(.tertiarySystemFill), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: CGFloat(result.accuracyPercent) / 100.0)
                        .stroke(scoreColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(result.accuracyPercent)%")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(scoreColor)
                }
                .frame(width: 60, height: 60)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("朗讀正確度")
                            .font(.subheadline.weight(.semibold))
                        Text(result.usedOnDeviceEngine ? "裝置離線" : "連線辨識")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color(.tertiarySystemFill))
                            .cornerRadius(4)
                    }
                    Text("聽到的內容：\(result.recognizedText)")
                        .font(.caption)
                        .foregroundColor(.primary)
                    if let conf = result.confidencePercent {
                        Text("語音模型信心值：\(conf)%")
                            .font(.caption2)
                            .foregroundColor(.secondary)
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
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }

    private func backgroundColor(for status: SyllableMatchStatus) -> Color {
        switch status {
        case .exact: return Color.green.opacity(0.15)
        case .partial: return Color.orange.opacity(0.18)
        case .missing: return Color.red.opacity(0.15)
        }
    }

    private func foregroundColor(for status: SyllableMatchStatus) -> Color {
        switch status {
        case .exact: return .green
        case .partial: return .orange
        case .missing: return .red
        }
    }
}
