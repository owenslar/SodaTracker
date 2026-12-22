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
    @State private var editorOpen = false
    @State private var period = StatsPeriod.month

    var body: some View {
        TabView(selection: $screen) {
            Tab("Log", systemImage: "plus.circle.fill", value: Screen.log) { LogView(editorOpen: $editorOpen).id(dataVersion) }
            Tab("Stats", systemImage: "chart.bar.fill", value: Screen.stats) { StatsView(period: $period).id(dataVersion) }
            Tab("History", systemImage: "list.bullet", value: Screen.history) { HistoryView(editorOpen: $editorOpen).id(dataVersion) }
        }
        .onChange(of: scenePhase) { loadWidgetDrinks() }
        .onChange(of: editorOpen) { loadWidgetDrinks() }
    }

    /// Rebuilds the queries to pick up drinks logged from the widget. That also closes any open
    /// sheet, so it waits until the user is done editing.
    private func loadWidgetDrinks() {
        if scenePhase == .active, !editorOpen, Store.consumeWidgetWrite() { dataVersion += 1 }
    }
}
