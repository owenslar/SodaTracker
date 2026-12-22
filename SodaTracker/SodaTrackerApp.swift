import SwiftData
import SwiftUI

@main
struct SodaTrackerApp: App {
    var body: some Scene {
        WindowGroup {
            Text("SodaTracker")
        }
        .modelContainer(Store.container)
    }
}
