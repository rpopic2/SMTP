import SwiftUI

@main struct MyApp: App {
    @State private var store = CommuteStore(defaults: .standard)

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
