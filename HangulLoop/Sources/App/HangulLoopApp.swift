import SwiftUI

@main
struct HangulLoopApp: App {
    @StateObject private var store = LearningStore()
    @StateObject private var speech = OfflineSpeechService()
    @StateObject private var modelManager = SupertonicModelManager.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(speech)
                .environmentObject(modelManager)
        }
    }
}
