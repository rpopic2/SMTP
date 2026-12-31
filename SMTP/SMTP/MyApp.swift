import SwiftUI

@main struct MyApp: App {
    @State private var store = CommuteStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
