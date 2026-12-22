import Foundation
import SwiftData
import Testing
@testable import SodaTracker

struct StoreTests {
    @Test func todayCountsOnlyToday() throws {
        let container = try ModelContainer(for: DrinkEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let noon = Calendar.current.startOfDay(for: .now).addingTimeInterval(12 * 3600)
        context.insert(DrinkEntry(container: .can, ouncesEach: 12, quantity: 2, date: noon))
        context.insert(DrinkEntry(container: .bottle, ouncesEach: 20, date: noon.addingTimeInterval(-24 * 3600)))
        try context.save()

        let today = try Store.today(in: context, now: noon)
        #expect(today.ounces == 24)
        #expect(today.drinks == 2)
        #expect(try Store.today(in: context, now: noon.addingTimeInterval(24 * 3600)).ounces == 0)
    }
}
