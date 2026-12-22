#if DEBUG
import Foundation
import SwiftData

/// In-memory stores for UI tests and screenshots. Never touches the real database.
enum SampleData {
    static var container: ModelContainer? {
        let defaults = UserDefaults.standard
        let sample = defaults.bool(forKey: "sampleData")
        guard sample || defaults.bool(forKey: "inMemoryStore") else { return nil }
        let container = try! ModelContainer(
            for: DrinkEntry.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        if sample { fill(ModelContext(container)) }
        return container
    }

    private static func fill(_ context: ModelContext) {
        var random = Seeded(state: 42)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let places = ["Swig", "McDonald's", "Costa Vida", "Maverik"]
        for daysAgo in 0..<200 where daysAgo < 3 || Int.random(in: 0..<10, using: &random) > 0 {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
            for hour in [10, 13, 16, 20].shuffled(using: &random).prefix(Int.random(in: 1...3, using: &random)) {
                let minute = Int.random(in: 0..<60, using: &random)
                let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
                guard date <= .now else { continue }
                let type = [ContainerType.can, .can, .can, .miniCan, .tallCan, .bottle, .fountain, .fountain]
                    .randomElement(using: &random)!
                context.insert(DrinkEntry(
                    container: type, ouncesEach: type.sizes.randomElement(using: &random)!, date: date, hasTime: daysAgo < 20,
                    place: type == .fountain ? places.randomElement(using: &random) : nil))
            }
        }
        try! context.save()
    }

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state ^ (state >> 29)
        }
    }
}
#endif
