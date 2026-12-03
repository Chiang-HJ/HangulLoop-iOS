import SwiftUI

@main
struct HangulLoopApp: App {
    @StateObject private var store = LearningStore()
    @StateObject private var speech = OfflineSpeechService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(speech)
        }
    }
}
