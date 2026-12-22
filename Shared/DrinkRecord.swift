import Foundation

/// Immutable snapshot of an entry. Stats and export work on these, never on the database.
struct DrinkRecord: Sendable {
    let container: ContainerType
    let ouncesEach: Double
    let quantity: Int
    let date: Date
    /// False when only the day is known. `date` and `wallDate` are then noon: never use their hour.
    let hasTime: Bool
    let timeZoneID: String
    let place: String?
    let note: String?
    /// `date` as the clock read where the drink was logged, expressed in `calendar`'s time zone.
    /// Use it for days and hours; use `date` for elapsed time.
    let wallDate: Date

    var ounces: Double { ouncesEach * Double(quantity) }

    init(
        container: ContainerType, ouncesEach: Double, quantity: Int = 1, date: Date,
        hasTime: Bool = true, timeZoneID: String? = nil, place: String? = nil, note: String? = nil,
        calendar: Calendar = .current
    ) {
        self.container = container
        self.ouncesEach = ouncesEach
        self.quantity = quantity
        self.date = date
        self.hasTime = hasTime
        self.timeZoneID = timeZoneID ?? calendar.timeZone.identifier
        self.place = place
        self.note = note

        if let zone = TimeZone(identifier: self.timeZoneID), zone != calendar.timeZone {
            var local = calendar
            local.timeZone = zone
            let parts = local.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
            wallDate = calendar.date(from: parts) ?? date
        } else {
            wallDate = date
        }
    }
}

extension Sequence where Element == DrinkRecord {
    var totalOunces: Double { reduce(0) { $0 + $1.ounces } }
    var drinkCount: Int { reduce(0) { $0 + $1.quantity } }

    func onDay(of now: Date, calendar: Calendar = .current) -> [DrinkRecord] {
        filter { calendar.isDate($0.wallDate, inSameDayAs: now) }
    }
}
