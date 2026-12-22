import Foundation
import SwiftData
import WidgetKit

/// The single on-device database, shared by the app and the widget through an App Group.
enum Store {
    static let appGroup = "group.com.owenlarson.SodaTracker"
    private static let widgetWroteKey = "widgetWroteData"

    static let container: ModelContainer = {
        guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
            fatalError("App Group \(appGroup) is missing. Check Signing & Capabilities on both targets.")
        }
        do {
            let config = ModelConfiguration(url: folder.appending(path: "SodaTracker.store"))
            return try ModelContainer(for: DrinkEntry.self, configurations: config)
        } catch {
            fatalError("Could not open the database: \(error)")
        }
    }()

    /// Totals for the day containing `now`, for the widget.
    static func today(in context: ModelContext, now: Date = .now) throws -> (ounces: Double, drinks: Int) {
        // Two days back covers any time zone difference; `onDay` does the exact match.
        let cutoff = now.addingTimeInterval(-2 * 24 * 3600)
        let recent = try context.fetch(FetchDescriptor<DrinkEntry>(predicate: #Predicate { $0.date >= cutoff }))
        let today = recent.map { $0.record() }.onDay(of: now)
        return (today.totalOunces, today.drinkCount)
    }

    static func save(_ context: ModelContext) throws {
        try context.save()
        WidgetCenter.shared.reloadAllTimelines()
    }

    // The app's live queries don't notice writes from the widget's process, so the widget leaves a flag.
    static func markWidgetWrite() {
        UserDefaults(suiteName: appGroup)?.set(true, forKey: widgetWroteKey)
    }

    static func consumeWidgetWrite() -> Bool {
        guard let defaults = UserDefaults(suiteName: appGroup), defaults.bool(forKey: widgetWroteKey) else { return false }
        defaults.removeObject(forKey: widgetWroteKey)
        return true
    }
}
