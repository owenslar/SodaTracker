import Foundation
import SwiftData

@Model
final class DrinkEntry {
    var id: UUID = UUID()
    var containerRaw: String = ContainerType.can.rawValue
    var ouncesEach: Double = 12
    var quantity: Int = 1
    /// Noon of the day when `hasTime` is false.
    var date: Date = Date.now
    /// False when only the day is known, such as drinks copied from a written log.
    var hasTime: Bool = true
    /// Where the drink was logged, so "8 PM" stays 8 PM after travelling.
    var timeZoneID: String = TimeZone.current.identifier
    var place: String?
    var note: String?

    init(
        container: ContainerType,
        ouncesEach: Double,
        quantity: Int = 1,
        date: Date = .now,
        hasTime: Bool = true,
        timeZoneID: String = TimeZone.current.identifier,
        place: String? = nil,
        note: String? = nil
    ) {
        self.containerRaw = container.rawValue
        self.ouncesEach = ouncesEach
        self.quantity = quantity
        self.date = date
        self.hasTime = hasTime
        self.timeZoneID = timeZoneID
        self.place = place
        self.note = note
    }

    var container: ContainerType {
        get { ContainerType(rawValue: containerRaw) ?? .can }
        set { containerRaw = newValue.rawValue }
    }

    func record(calendar: Calendar = .current) -> DrinkRecord {
        DrinkRecord(
            container: container, ouncesEach: ouncesEach, quantity: quantity, date: date,
            hasTime: hasTime, timeZoneID: timeZoneID, place: place, note: note, calendar: calendar
        )
    }

    /// The stored date for a drink whose time isn't known.
    static func untimedDate(on day: Date, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }
}
