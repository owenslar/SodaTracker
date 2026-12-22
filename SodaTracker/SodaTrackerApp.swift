import SwiftData
import SwiftUI

@main
struct SodaTrackerApp: App {
    private let container: ModelContainer

    init() {
        #if DEBUG
        container = SampleData.container ?? Store.container
        #else
        container = Store.container
        #endif
    }

    var body: some Scene {
        WindowGroup { RootView() }
            .modelContainer(container)
    }
}

struct RootView: View {
    private enum Screen { case log, stats, history }

    @Environment(\.scenePhase) private var scenePhase
    @State private var screen = Screen.log
    @State private var dataVersion = 0

    var body: some View {
        TabView(selection: $screen) {
            Tab("Log", systemImage: "plus.circle.fill", value: Screen.log) { LogView().id(dataVersion) }
            Tab("Stats", systemImage: "chart.bar.fill", value: Screen.stats) { StatsView().id(dataVersion) }
            Tab("History", systemImage: "list.bullet", value: Screen.history) { HistoryView().id(dataVersion) }
        }
        .onChange(of: scenePhase) { _, phase in
            // Rebuild the queries to pick up drinks logged from the widget.
            if phase == .active, Store.consumeWidgetWrite() { dataVersion += 1 }
        }
    }
}
