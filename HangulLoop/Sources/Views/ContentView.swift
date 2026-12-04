import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var store: LearningStore
    @EnvironmentObject private var speech: OfflineSpeechService
    @EnvironmentObject private var modelManager: SupertonicModelManager
    @EnvironmentObject private var whisperManager: WhisperModelManager
    @EnvironmentObject private var audioBook: WordAudioBookPlayer

    var body: some View {
        let palette = store.theme

        TabView(selection: $store.selectedTab) {
            WordStudyView()
                .tabItem {
                    Label("單字練習", image: "gicon_style")
                }
                .tag(LearningStore.Tab.study.rawValue)

            ReinforceView()
                .tabItem {
                    Label("強化記憶", image: "gicon_mic")
                }
                .tag(LearningStore.Tab.reinforce.rawValue)

            WordBankView()
                .tabItem {
                    Label("單字庫", image: "gicon_menu_book")
                }
                .tag(LearningStore.Tab.wordBank.rawValue)

            AlphabetView()
                .tabItem {
                    Label("基礎學習", image: "gicon_translate")
                }
                .tag(LearningStore.Tab.alphabet.rawValue)

            SettingsView()
                .tabItem {
                    Label("設定", image: "gicon_settings")
                }
                .tag(LearningStore.Tab.settings.rawValue)
        }
        .accentColor(palette.primary)
        .preferredColorScheme(palette.preferredColorScheme)
        .onAppear {
            store.refreshDailyRollover()
            syncSpeechSettings()
            applyUIKitTheme(palette)
            SupertonicPlaybackController.shared.preloadIfReady(modelManager: modelManager)
        }
        .onChange(of: store.settings) { _ in
            syncSpeechSettings()
        }
        .onChange(of: store.settings.appTheme) { _ in
            applyUIKitTheme(store.theme)
        }
        .onChange(of: audioBook.currentEpisodeIndex) { newEp in
            if store.settings.audioBookEpisodeIndex != newEp {
                store.settings.audioBookEpisodeIndex = newEp
            }
        }
    }

    private func syncSpeechSettings() {
        speech.preferredVoiceIdentifier = store.settings.preferredVoiceIdentifier
        speech.preferredChineseVoiceIdentifier = store.settings.preferredChineseVoiceIdentifier
        speech.preferWhisperASR = store.settings.preferWhisperASR
        let controller = SupertonicPlaybackController.shared
        controller.preferSupertonic = store.settings.preferSupertonicTTS
        controller.useSystemTTSForShortWords = store.settings.useSystemTTSForShortWords
        controller.voiceStyle = store.settings.supertonicVoiceStyle
        controller.speed = store.settings.supertonicSpeed
        audioBook.applySettings(store.settings)
    }

    private func applyUIKitTheme(_ palette: AppThemePalette) {
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = palette.uiCard
        tabAppearance.shadowColor = palette.isEditorial ? UIColor(palette.inkBorder) : palette.uiBorder

        UITabBar.appearance().standardAppearance = tabAppearance
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = tabAppearance
        }
        UITabBar.appearance().tintColor = palette.uiPrimary
        UITabBar.appearance().unselectedItemTintColor = palette.uiTextSecondary

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = palette.uiBackground
        navAppearance.shadowColor = UIColor(palette.subtleRule)
        var titleAttrs: [NSAttributedString.Key: Any] = [.foregroundColor: UIColor(palette.textPrimary)]
        if palette.isEditorial,
           let serifDescriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .headline).withDesign(.serif) {
            let boldDescriptor = serifDescriptor.withSymbolicTraits(.traitBold) ?? serifDescriptor
            titleAttrs[.font] = UIFont(descriptor: boldDescriptor, size: 17)
        }
        navAppearance.titleTextAttributes = titleAttrs

        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().tintColor = palette.uiPrimary

        let seg = UISegmentedControl.appearance()
        seg.backgroundColor = UIColor(palette.cardAlt)
        seg.selectedSegmentTintColor = palette.isEditorial ? palette.uiPrimary : palette.uiCard
        seg.setTitleTextAttributes(
            [
                .foregroundColor: palette.isEditorial ? UIColor.white : UIColor(palette.textPrimary),
                .font: UIFont.systemFont(ofSize: 12, weight: .bold)
            ],
            for: .selected
        )
        seg.setTitleTextAttributes(
            [
                .foregroundColor: UIColor(palette.textSecondary),
                .font: UIFont.systemFont(ofSize: 12, weight: .semibold)
            ],
            for: .normal
        )
    }
}
