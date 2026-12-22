import Foundation
import Testing
@testable import SodaTracker

struct SodaStatsTests {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Denver")!
        c.firstWeekday = 1
        return c
    }()

    /// Tuesday, December 22, 2026, 6 PM
    var now: Date { at(12, 22, 18) }

    func at(_ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func drink(_ date: Date, _ container: ContainerType = .can, oz: Double = 12, qty: Int = 1,
               timed: Bool = true, zone: String? = nil, place: String? = nil, note: String? = nil) -> DrinkRecord {
        DrinkRecord(container: container, ouncesEach: oz, quantity: qty, date: date, hasTime: timed,
                    timeZoneID: zone, place: place, note: note, calendar: calendar)
    }

    func stats(_ records: [DrinkRecord], _ period: StatsPeriod = .all) -> SodaStats {
        SodaStats(records: records, period: period, now: now, calendar: calendar)
    }

    @Test func emptyDataIsSafe() {
        for period in StatsPeriod.allCases {
            let s = stats([], period)
            #expect(s.totalOunces == 0)
            #expect(s.ouncesPerDay == 0)
            #expect(s.longestStreak == 0 && s.currentStreak == 0 && s.longestBreak == 0)
            #expect(s.peakHour == nil && s.averageGap == nil && s.biggestDay == nil && s.changeFromPrevious == nil)
        }
    }

    @Test func totalsCountQuantity() {
        let s = stats([drink(at(12, 22), qty: 2), drink(at(12, 21), .bottle, oz: 20)])
        #expect(s.totalOunces == 44)
        #expect(s.drinkCount == 3)
        #expect(s.trackedDays == 2)
        #expect(s.ouncesPerDay == 22)
        #expect(abs(s.caffeine - 44 * 46 / 12) < 0.001)
    }

    @Test func weekIncludesExactlySevenDays() {
        let s = stats([drink(at(12, 16, 0)), drink(at(12, 15, 23, 59)), drink(at(12, 22))], .week)
        #expect(s.totalOunces == 24)
        #expect(s.trackedDays == 7)
        #expect(s.buckets.count == 7)
    }

    @Test func averagesIgnoreDaysBeforeTrackingBegan() {
        #expect(stats([drink(at(12, 21)), drink(at(12, 22))], .month).ouncesPerDay == 12)
    }

    @Test func changeNeedsAFullPreviousPeriod() {
        let recent = [drink(at(12, 20), oz: 21)]
        #expect(stats(recent + [drink(at(12, 12))], .week).changeFromPrevious == nil)
        // Previous week 14 oz, this week 21 oz.
        let change = stats(recent + [drink(at(12, 9), oz: 14)], .week).changeFromPrevious
        #expect(abs((change ?? 0) - 0.5) < 0.0001)
    }

    @Test func yearHasTwelveMonthlyBuckets() {
        let s = stats([drink(at(1, 1, 0)), drink(at(12, 31, year: 2025)), drink(at(12, 1))], .year)
        #expect(s.buckets.count == 12)
        #expect(s.buckets.first?.ounces == 12)
        #expect(s.totalOunces == 24)
    }

    @Test func dailyBucketsSurviveDaylightSaving() {
        let spring = at(3, 20)
        let s = SodaStats(records: [drink(at(3, 1)), drink(at(3, 8)), drink(at(3, 20))],
                          period: .all, now: spring, calendar: calendar)
        #expect(s.buckets.count == 20)
        #expect(s.buckets.reduce(0) { $0 + $1.ounces } == 36)
        #expect(s.trackedDays == 20)
    }

    @Test func streaksAndBreaks() {
        let days = [1, 2, 3, 8, 9, 20, 21]
        let s = stats(days.map { drink(at(12, $0)) })
        #expect(s.longestStreak == 3)
        #expect(s.currentStreak == 2) // Nothing yet today, but yesterday counts.
        #expect(s.longestBreak == 10)
    }

    @Test func ongoingBreakCounts() {
        let s = stats([drink(at(12, 1))])
        #expect(s.currentStreak == 0)
        #expect(s.longestBreak == 20)
    }

    @Test func patterns() {
        // Saturday the 19th and Monday the 21st.
        let s = stats([drink(at(12, 19, 9)), drink(at(12, 21, 14), oz: 30), drink(at(12, 21, 8, 30))])
        #expect(s.peakHour == 14)
        #expect(s.peakWeekday == 2)
        #expect(s.weekendAverage == 6)
        #expect(s.weekdayAverage == 21)
        #expect(s.typicalFirstDrink == 8 * 60 + 45) // Median of 9:00 and 8:30
        #expect(s.activeDays == 2)
    }

    @Test func placesMergeIgnoringCase() {
        let s = stats([drink(at(12, 20), .fountain, oz: 44, place: "swig"),
                       drink(at(12, 21), .fountain, oz: 32, place: "Swig"),
                       drink(at(12, 22), .fountain, oz: 32, place: "Costa Vida")])
        #expect(s.places.map(\.name) == ["Swig", "Costa Vida"])
        #expect(s.places.first?.ounces == 76)
        #expect(s.containers.first?.count == 3)
    }

    @Test func averageGap() {
        let s = stats([drink(at(12, 22, 8)), drink(at(12, 22, 10)), drink(at(12, 22, 14))])
        #expect(s.averageGap == 10_800.0)
    }

    @Test func drinksKeepTheirLocalTime() {
        // 11 PM in New York on the 20th is 9 PM in Denver; 1 AM on the 21st is still the 20th in Denver.
        var ny = calendar
        ny.timeZone = TimeZone(identifier: "America/New_York")!
        let date = ny.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 1))!
        let s = stats([drink(date, zone: "America/New_York")])
        #expect(s.peakHour == 1)
        #expect(s.biggestDay?.date == at(12, 21, 0))
    }

    @Test func streakSurvivesMidnightDaylightSaving() {
        // Chile's clocks skip midnight on Sunday, September 6, 2026.
        var chile = calendar
        chile.timeZone = TimeZone(identifier: "America/Santiago")!
        let days = (5...7).map { chile.date(from: DateComponents(year: 2026, month: 9, day: $0, hour: 15))! }
        let records = days.map { DrinkRecord(container: .can, ouncesEach: 12, date: $0, calendar: chile) }
        let s = SodaStats(records: records, period: .all, now: days[2], calendar: chile)
        #expect(s.longestStreak == 3)
        #expect(s.trackedDays == 3)
    }

    @Test func drinksDatedTomorrowStayConsistent() {
        // 12:15 AM on the 23rd in Tokyo is still the 22nd in Denver.
        var tokyo = calendar
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let date = tokyo.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 0, minute: 15))!
        let s = stats([drink(at(12, 22, 1)), drink(date, zone: "Asia/Tokyo")])
        #expect(s.activeDays == 2 && s.trackedDays == 2)
        #expect(s.buckets.reduce(0) { $0 + $1.ounces } == s.totalOunces)
    }

    @Test func unknownTimesOnlyAffectTimeStats() {
        let s = stats([drink(at(12, 10), qty: 3, timed: false),
                       drink(at(12, 20), timed: false), drink(at(12, 20, 8)),
                       drink(at(12, 21, 15))])
        #expect(s.totalOunces == 72 && s.drinkCount == 6 && s.activeDays == 3)
        #expect(s.timedDrinkCount == 2)
        #expect(s.hours[12].ounces == 0 && s.hours[8].ounces == 12 && s.hours[15].ounces == 12)
        #expect(s.typicalFirstDrink == 15 * 60) // The 20th is skipped: its first drink is uncertain.
        #expect(s.averageGap != nil)
    }

    @Test func allUnknownTimes() {
        let s = stats([drink(at(12, 20), timed: false), drink(at(12, 21), timed: false)])
        #expect(s.peakHour == nil && s.typicalFirstDrink == nil && s.averageGap == nil)
        #expect(s.longestStreak == 2 && s.peakWeekday != nil)
    }

    @Test func pastDayBuildsUntimedEntries() {
        var day = PastDay()
        #expect(day.isEmpty)
        day.counts[.init(container: .can, ounces: 12)] = 2
        day.counts[.init(container: .bottle, ounces: 16.9)] = 1
        day.counts[.init(container: .tallCan, ounces: 16)] = 0
        day.fountains = [.init(ouncesText: "", place: " Swig ")]
        #expect(!day.isValid)
        day.fountains[0].ouncesText = "32"
        #expect(day.isValid && day.drinkCount == 4)
        let entries = day.entries(on: at(12, 1, 23), calendar: calendar)
        #expect(entries.count == 3)
        #expect(entries.allSatisfy { !$0.hasTime && $0.date == at(12, 1, 12) })
        #expect(entries.map { $0.record(calendar: calendar) }.totalOunces == 72.9)
        #expect(entries.last?.place == "Swig")
    }

    @Test func csvMarksUnknownTimes() {
        let row = CSVExport(records: [drink(at(12, 1), timed: false)]).text().components(separatedBy: "\r\n")[1]
        #expect(row == "2026-12-01,no,America/Denver,Can,1,12.0,12.0,46,,")
    }

    @Test func csvEscapesAndKeepsOffset() {
        let csv = CSVExport(records: [drink(at(12, 22, 9), .fountain, oz: 32, zone: "America/Denver",
                                            place: "Joe's, \"Main\"", note: "extra ice")]).text()
        let row = csv.components(separatedBy: "\r\n")[1]
        #expect(row == "2026-12-22T09:00:00-07:00,yes,America/Denver,Fountain,1,32.0,32.0,123,\"Joe's, \"\"Main\"\"\",extra ice")
    }
}
