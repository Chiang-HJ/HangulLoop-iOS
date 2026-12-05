import SwiftUI

@main
struct HangulLoopApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = LearningStore()
    @StateObject private var speech = OfflineSpeechService()
    @StateObject private var modelManager = SupertonicModelManager.shared
    @StateObject private var whisperManager = WhisperModelManager.shared
    @StateObject private var audioBook = WordAudioBookPlayer.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(speech)
                .environmentObject(modelManager)
                .environmentObject(whisperManager)
                .environmentObject(audioBook)
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        store.handleAppBecameActive()
                    }
                }
        }
    }
}
