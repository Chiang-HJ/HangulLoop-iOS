import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var modelManager: SupertonicModelManager

    var body: some View {
        TabView(selection: $store.selectedTab) {
            AlphabetView()
                .tabItem {
                    Label("40音", systemImage: "textformat")
                }
                .tag(0)

            WordStudyView()
                .tabItem {
                    Label("單字學習", systemImage: "rectangle.stack.fill")
                }
                .tag(1)

            ReinforceView()
                .tabItem {
                    Label("強化記憶", systemImage: "mic.circle.fill")
                }
                .tag(2)

            WordBankView()
                .tabItem {
                    Label("單字庫", systemImage: "list.bullet.rectangle")
                }
                .tag(3)

            SettingsView()
                .tabItem {
                    Label("設定", systemImage: "gearshape.fill")
                }
                .tag(4)
        }
        .onAppear {
            syncSpeechSettings()
            SupertonicPlaybackController.shared.preloadIfReady(modelManager: modelManager)
        }
        .onChange(of: store.settings.preferredVoiceIdentifier) { _ in
            syncSpeechSettings()
        }
        .onChange(of: store.settings.preferSupertonicTTS) { _ in
            syncSpeechSettings()
        }
        .onChange(of: store.settings.supertonicVoiceStyle) { _ in
            syncSpeechSettings()
        }
        .onChange(of: store.settings.supertonicSpeed) { _ in
            syncSpeechSettings()
        }
    }

    private func syncSpeechSettings() {
        speech.preferredVoiceIdentifier = store.settings.preferredVoiceIdentifier
        let controller = SupertonicPlaybackController.shared
        controller.preferSupertonic = store.settings.preferSupertonicTTS
        controller.voiceStyle = store.settings.supertonicVoiceStyle
        controller.speed = store.settings.supertonicSpeed
    }
}
