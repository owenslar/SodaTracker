import Foundation

enum StatsPeriod: String, CaseIterable, Identifiable {
    case week = "Week", month = "Month", year = "Year", all = "All"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: "Last 7 days"
        case .month: "Last 30 days"
        case .year: "Last 12 months"
        case .all: "All time"
        }
    }

    /// First day of the period that contains `today`, or `nil` for all time.
    func start(today: Date, calendar: Calendar) -> Date? {
        switch self {
        case .week: calendar.date(byAdding: .day, value: -6, to: today)
        case .month: calendar.date(byAdding: .day, value: -29, to: today)
        case .year: calendar.dateInterval(of: .month, for: today)
            .flatMap { calendar.date(byAdding: .month, value: -11, to: $0.start) }
        case .all: nil
        }
    }

    func previousStart(before start: Date, calendar: Calendar) -> Date? {
        switch self {
        case .week: calendar.date(byAdding: .day, value: -7, to: start)
        case .month: calendar.date(byAdding: .day, value: -30, to: start)
        case .year: calendar.date(byAdding: .month, value: -12, to: start)
        case .all: nil
        }
    }
}

/// Every number on the Stats tab. Pure: same records, period and `now` always give the same result.
struct SodaStats {
    struct Bucket: Identifiable { let start: Date; var ounces: Double; var id: Date { start } }
    struct Hour: Identifiable { let hour: Int; var ounces: Double; var id: Int { hour } }
    struct Weekday: Identifiable { let weekday: Int; let averageOunces: Double; var id: Int { weekday } }
    struct ContainerTotal: Identifiable {
        let container: ContainerType; let ounces: Double; let count: Int
        var id: ContainerType { container }
    }
    struct PlaceTotal: Identifiable { let name: String; let ounces: Double; let count: Int; var id: String { name } }
    struct Day { let date: Date; let ounces: Double }

    // Selected period
    let totalOunces: Double
    let drinkCount: Int
    /// How many of the drinks have a known time. Time-of-day stats use only these.
    let timedDrinkCount: Int
    /// Days averaged over: from the period's start, or the first ever entry if later, through today.
    let trackedDays: Int
    let activeDays: Int
    /// Change in ounces per day from the previous period. `nil` until that whole period was tracked.
    let changeFromPrevious: Double?
    let buckets: [Bucket]
    let bucketUnit: Calendar.Component
    let hours: [Hour]
    let weekdays: [Weekday]
    let weekdayAverage: Double?
    let weekendAverage: Double?
    let containers: [ContainerTotal]
    let places: [PlaceTotal]
    let averageGap: TimeInterval?
    /// Median time of the first drink of the day, in minutes after midnight.
    let typicalFirstDrink: Int?

    // All-time records
    let biggestDay: Day?
    let longestStreak: Int
    let currentStreak: Int
    let longestBreak: Int

    var caffeine: Double { totalOunces * Nutrition.caffeinePerOunce }
    var gallons: Double { totalOunces / Nutrition.ouncesPerGallon }
    var ouncesPerDay: Double { totalOunces / Double(trackedDays) }
    var drinksPerDay: Double { Double(drinkCount) / Double(trackedDays) }
    var caffeinePerDay: Double { caffeine / Double(trackedDays) }
    var ouncesPerDrink: Double { drinkCount == 0 ? 0 : totalOunces / Double(drinkCount) }
    var peakHour: Int? { hours.filter { $0.ounces > 0 }.max { $0.ounces < $1.ounces }?.hour }
    var peakWeekday: Int? {
        weekdays.filter { $0.averageOunces > 0 }.max { $0.averageOunces < $1.averageOunces }?.weekday
    }

    init(records all: [DrinkRecord], period: StatsPeriod, now: Date = .now, calendar: Calendar = .current) {
        func day(_ date: Date) -> Date { calendar.startOfDay(for: date) }
        // Noon to noon, because in some time zones daylight saving skips midnight itself.
        func noon(_ date: Date) -> Date { calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date }
        func daysBetween(_ a: Date, _ b: Date) -> Int {
            calendar.dateComponents([.day], from: noon(a), to: noon(b)).day ?? 0
        }

        let today = day(now)
        let ouncesByDay = Dictionary(grouping: all) { day($0.wallDate) }.mapValues(\.totalOunces)
        let allDays = ouncesByDay.keys.sorted()
        let firstDay = min(allDays.first ?? today, today)
        // Flying west across the date line can leave drinks dated "tomorrow".
        let lastDay = max(allDays.last ?? today, today)

        // Selected period
        let start = period.start(today: today, calendar: calendar) ?? firstDay
        let trackedStart = max(start, firstDay)
        let records = all.filter { $0.wallDate >= start }.sorted { $0.date < $1.date }
        let total = records.totalOunces
        let count = records.drinkCount
        let dayCount = max(1, daysBetween(trackedStart, lastDay) + 1)
        totalOunces = total
        drinkCount = count
        let timed = records.filter(\.hasTime)
        timedDrinkCount = timed.drinkCount
        trackedDays = dayCount
        activeDays = allDays.filter { $0 >= start }.count

        if let previousStart = period.previousStart(before: start, calendar: calendar), firstDay <= previousStart {
            let previous = all.filter { $0.wallDate >= previousStart && $0.wallDate < start }.totalOunces
                / Double(max(1, daysBetween(previousStart, start)))
            changeFromPrevious = previous > 0 ? (total / Double(dayCount) - previous) / previous : nil
        } else {
            changeFromPrevious = nil
        }

        // Trend chart, including empty buckets
        let unit: Calendar.Component = switch period {
        case .week, .month: .day
        case .year: .month
        case .all: dayCount <= 31 ? .day : dayCount <= 182 ? .weekOfYear : .month
        }
        func bucketStart(_ date: Date) -> Date { calendar.dateInterval(of: unit, for: date)?.start ?? day(date) }
        let byBucket = Dictionary(grouping: records) { bucketStart($0.wallDate) }.mapValues(\.totalOunces)
        var trend: [Bucket] = []
        var cursor = bucketStart(start)
        while cursor <= lastDay {
            trend.append(Bucket(start: cursor, ounces: byBucket[cursor] ?? 0))
            guard let next = calendar.date(byAdding: unit, value: 1, to: cursor) else { break }
            cursor = bucketStart(next)
        }
        buckets = trend
        bucketUnit = unit

        // Patterns
        let byHour = Dictionary(grouping: timed) { calendar.component(.hour, from: $0.wallDate) }
        hours = (0..<24).map { Hour(hour: $0, ounces: byHour[$0]?.totalOunces ?? 0) }

        var occurrences: [Int: Int] = [:]
        var weekendDays = 0
        for offset in 0..<dayCount {
            guard let date = calendar.date(byAdding: .day, value: offset, to: trackedStart) else { continue }
            occurrences[calendar.component(.weekday, from: date), default: 0] += 1
            if calendar.isDateInWeekend(date) { weekendDays += 1 }
        }
        let byWeekday = Dictionary(grouping: records) { calendar.component(.weekday, from: $0.wallDate) }
        weekdays = (0..<7).map { offset in
            let weekday = (calendar.firstWeekday - 1 + offset) % 7 + 1
            let ounces = byWeekday[weekday]?.totalOunces ?? 0
            return Weekday(weekday: weekday, averageOunces: ounces / Double(max(1, occurrences[weekday] ?? 0)))
        }
        let weekendOunces = records.filter { calendar.isDateInWeekend($0.wallDate) }.totalOunces
        weekendAverage = weekendDays > 0 ? weekendOunces / Double(weekendDays) : nil
        weekdayAverage = dayCount > weekendDays ? (total - weekendOunces) / Double(dayCount - weekendDays) : nil

        // Breakdown
        containers = Dictionary(grouping: records, by: \.container)
            .map { ContainerTotal(container: $0.key, ounces: $0.value.totalOunces, count: $0.value.drinkCount) }
            .sorted { ($0.ounces, $1.container.rawValue) > ($1.ounces, $0.container.rawValue) }
        places = Dictionary(grouping: records.filter { $0.place?.isEmpty == false }) { $0.place!.lowercased() }
            .values
            .map { PlaceTotal(name: $0.last!.place!, ounces: $0.totalOunces, count: $0.drinkCount) }
            .sorted { ($0.count, $0.ounces, $1.name) > ($1.count, $1.ounces, $0.name) }

        if let first = records.first, let last = records.last, last.date > first.date,
           // An unknown time can be off by half a day, which only a longer span averages out.
           (first.hasTime && last.hasTime) || daysBetween(first.wallDate, last.wallDate) >= 7 {
            averageGap = last.date.timeIntervalSince(first.date) / Double(count - 1)
        } else {
            averageGap = nil
        }

        // Skip days with any unknown time: the first drink might be the one without it.
        let firstDrinks = Dictionary(grouping: records) { day($0.wallDate) }.values
            .filter { $0.allSatisfy(\.hasTime) }
            .compactMap { $0.map(\.wallDate).min() }
            .map { calendar.component(.hour, from: $0) * 60 + calendar.component(.minute, from: $0) }
            .sorted()
        typicalFirstDrink = firstDrinks.isEmpty ? nil
            : (firstDrinks[(firstDrinks.count - 1) / 2] + firstDrinks[firstDrinks.count / 2]) / 2

        // All-time records
        biggestDay = ouncesByDay.max { ($0.value, $1.key) < ($1.value, $0.key) }.map { Day(date: $0.key, ounces: $0.value) }
        var streak = 0, best = 0, longestGap = 0
        var previousDay: Date?
        for date in allDays {
            let gap = previousDay.map { daysBetween($0, date) }
            streak = gap == 1 ? streak + 1 : 1
            best = max(best, streak)
            longestGap = max(longestGap, (gap ?? 1) - 1)
            previousDay = date
        }
        let sinceLast = previousDay.map { daysBetween($0, today) } ?? 0
        longestStreak = best
        // Today isn't over yet, so a streak through yesterday is still alive.
        currentStreak = sinceLast <= 1 ? streak : 0
        longestBreak = max(longestGap, sinceLast - 1)
    }
}
