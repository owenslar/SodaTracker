import Charts
import SwiftData
import SwiftUI

struct StatsView: View {
    @Query private var entries: [DrinkEntry]
    @Environment(\.scenePhase) private var scenePhase
    @Binding var period: StatsPeriod
    @State private var now = Date.now
    @State private var selectedDate: Date?

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView("No stats yet", systemImage: "chart.bar.fill",
                                           description: Text("Log a drink to start seeing your habits."))
                } else {
                    content(SodaStats(records: entries.map { $0.record() }, period: period, now: now))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Stats")
            .onAppear { now = .now }
            .onChange(of: entries.count) { now = .now }
            .onChange(of: scenePhase) { if scenePhase == .active { now = .now } }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
                now = .now
            }
        }
    }

    private func content(_ stats: SodaStats) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Period", selection: $period) {
                    ForEach(StatsPeriod.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: period) { selectedDate = nil }

                summary(stats)
                if stats.drinkCount > 0 {
                    trend(stats)
                    timeOfDay(stats)
                    dayOfWeek(stats)
                    types(stats)
                    if !stats.places.isEmpty { places(stats) }
                    habits(stats)
                }
                records(stats)
            }
            .padding()
        }
    }

    // MARK: Cards

    private func summary(_ stats: SodaStats) -> some View {
        Card(title: period.title) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(stats.totalOunces.ounceText) oz")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6).lineLimit(1)
                    .accessibilityIdentifier("totalOunces")
                if let change = stats.changeFromPrevious {
                    Label("\(abs(change).formatted(.percent.precision(.fractionLength(0)))) \(change < 0 ? "less" : "more") per day than the previous \(previousName)",
                          systemImage: change < 0 ? "arrow.down.right" : "arrow.up.right")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: 3),
                      alignment: .leading, spacing: 16) {
                Tile(value: stats.ouncesPerDay.ounceText, label: "oz per day")
                Tile(value: stats.drinkCount.formatted(), label: "drinks")
                Tile(value: stats.drinksPerDay.ounceText, label: "drinks per day")
                Tile(value: "\(Int(stats.caffeine.rounded()).formatted()) mg", label: "caffeine")
                Tile(value: "\(Int(stats.caffeinePerDay.rounded()).formatted()) mg", label: "caffeine per day")
                Tile(value: stats.gallons.ounceText, label: "gallons")
            }
        }
    }

    private var previousName: String {
        switch period {
        case .week: "7 days"
        case .month: "30 days"
        case .year, .all: "12 months"
        }
    }

    private func trend(_ stats: SodaStats) -> some View {
        let selected = selectedDate.flatMap { date in stats.buckets.last { $0.start <= date } }
        let unitName = switch stats.bucketUnit {
        case .month: "month"
        case .weekOfYear: "week"
        default: "day"
        }
        return Card(title: "Ounces by \(unitName)",
                    detail: selected.map { "\(bucketName($0.start, stats.bucketUnit)): \($0.ounces.ounceText) oz" }
                        ?? "Touch the chart for details") {
            Chart(stats.buckets) { bucket in
                BarMark(x: .value("Date", bucket.start, unit: stats.bucketUnit), y: .value("Ounces", bucket.ounces))
                    .foregroundStyle(Theme.red)
                    .opacity(selected == nil || selected?.id == bucket.id ? 1 : 0.35)
                    .cornerRadius(3)
            }
            .chartXSelection(value: $selectedDate)
            .frame(height: 180)
        }
    }

    private func bucketName(_ date: Date, _ unit: Calendar.Component) -> String {
        switch unit {
        case .month: date.formatted(.dateTime.month(.wide).year())
        case .weekOfYear: "Week of \(date.formatted(.dateTime.month().day()))"
        default: date.formatted(.dateTime.weekday().month().day())
        }
    }

    private func timeOfDay(_ stats: SodaStats) -> some View {
        Card(title: "Time of day", detail: timeOfDayDetail(stats)) {
            if stats.timedDrinkCount > 0 { hourChart(stats) }
        }
    }

    private func timeOfDayDetail(_ stats: SodaStats) -> String? {
        guard let peak = stats.peakHour else { return "None of these drinks have a time." }
        let most = "Most between \(hourName(peak)) and \(hourName(peak + 1))"
        return stats.timedDrinkCount == stats.drinkCount ? most : "\(most). \(basis(stats))."
    }

    private func basis(_ stats: SodaStats) -> String {
        "Based on \(stats.timedDrinkCount.formatted()) of \(stats.drinkCount.formatted()) drinks"
    }

    private func hourChart(_ stats: SodaStats) -> some View {
        Chart(stats.hours) { hour in
            hourBar(hour)
        }
        .chartXScale(domain: 0...24)
        .chartXAxis {
            AxisMarks(values: [0, 6, 12, 18]) { value in
                AxisGridLine()
                AxisValueLabel { if let hour = value.as(Int.self) { Text(hourName(hour)) } }
            }
        }
        .frame(height: 150)
    }

    private func hourBar(_ hour: SodaStats.Hour) -> some ChartContent {
        let start = Double(hour.hour) + 0.1
        return RectangleMark(xStart: .value("From", start), xEnd: .value("To", start + 0.8),
                             yStart: .value("Zero", 0.0), yEnd: .value("Ounces", hour.ounces))
            .foregroundStyle(Theme.red)
            .cornerRadius(3)
            .accessibilityLabel(hourName(hour.hour))
            .accessibilityValue("\(hour.ounces.ounceText) ounces")
    }

    private func hourName(_ hour: Int) -> String {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: hour % 24)) ?? .now
        return date.formatted(.dateTime.hour())
    }

    private func dayOfWeek(_ stats: SodaStats) -> some View {
        Card(title: "Day of the week",
             detail: stats.peakWeekday.map { "Most on \(Calendar.current.weekdaySymbols[$0 - 1])s. Average oz per day." }) {
            Chart(stats.weekdays) { day in
                BarMark(x: .value("Day", Calendar.current.shortWeekdaySymbols[day.weekday - 1]),
                        y: .value("Average ounces", day.averageOunces), width: .ratio(0.7))
                    .foregroundStyle(Theme.red)
                    .cornerRadius(4)
                    .annotation(position: .top) {
                        Text(Int(day.averageOunces.rounded()).formatted()).font(.caption2).foregroundStyle(.secondary)
                    }
            }
            .chartYAxis(.hidden)
            .frame(height: 150)
            if let weekday = stats.weekdayAverage { Row(label: "Weekday average", value: "\(weekday.ounceText) oz") }
            if let weekend = stats.weekendAverage { Row(label: "Weekend average", value: "\(weekend.ounceText) oz") }
        }
    }

    private func types(_ stats: SodaStats) -> some View {
        let most = stats.containers.map(\.ounces).max() ?? 1
        return Card(title: "How you drink it") {
            ForEach(stats.containers) { item in
                let share = (item.ounces / stats.totalOunces).formatted(.percent.precision(.fractionLength(0)))
                let count = item.count == 1 ? "1 drink" : "\(item.count) drinks"
                BarRow(label: item.container.name, value: "\(item.ounces.ounceText) oz",
                       detail: "\(count), \(share)", fraction: item.ounces / most)
            }
            Row(label: "Average drink size", value: "\(stats.ouncesPerDrink.ounceText) oz")
        }
    }

    private func places(_ stats: SodaStats) -> some View {
        let most = stats.places.map(\.count).max() ?? 1
        return Card(title: "Top fountain spots") {
            ForEach(stats.places.prefix(5)) { place in
                BarRow(label: place.name, value: place.count == 1 ? "1 drink" : "\(place.count) drinks",
                       detail: "\(place.ounces.ounceText) oz", fraction: Double(place.count) / Double(most))
            }
        }
    }

    private func habits(_ stats: SodaStats) -> some View {
        Card(title: "Habits") {
            Row(label: "Days with a Diet Coke", value: "\(stats.activeDays) of \(stats.trackedDays)")
            if let minutes = stats.typicalFirstDrink {
                Row(label: "Typical first drink", value: timeName(minutes))
            }
            if let gap = stats.averageGap {
                Row(label: "Average time between drinks", value: duration(gap))
            }
            if stats.typicalFirstDrink != nil, stats.timedDrinkCount < stats.drinkCount {
                Text("Typical first drink only uses days where every time is known.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func records(_ stats: SodaStats) -> some View {
        Card(title: "All-time records") {
            if let day = stats.biggestDay {
                Row(label: "Biggest day",
                    value: "\(day.ounces.ounceText) oz, \(day.date.formatted(.dateTime.month().day().year()))")
            }
            Row(label: "Current streak", value: days(stats.currentStreak))
            Row(label: "Longest streak", value: days(stats.longestStreak))
            Row(label: "Longest break", value: days(stats.longestBreak))
        }
    }

    private func timeName(_ minutes: Int) -> String {
        let parts = DateComponents(year: 2026, month: 1, day: 1, hour: minutes / 60, minute: minutes % 60)
        return (Calendar.current.date(from: parts) ?? .now).formatted(date: .omitted, time: .shortened)
    }

    private func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 2))
    }

    private func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }
}

// MARK: Pieces

private struct Card<Content: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).accessibilityAddTraits(.isHeader)
                if let detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}

private struct Tile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title3.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Row: View {
    let label: String
    let value: String

    var body: some View {
        LabeledContent(label) { Text(value).fontWeight(.medium).foregroundStyle(Color.primary) }
            .font(.subheadline)
    }
}

private struct BarRow: View {
    let label: String
    let value: String
    let detail: String
    let fraction: Double

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(label)
                Spacer()
                Text(detail).foregroundStyle(.secondary)
                Text(value).fontWeight(.medium)
            }
            .font(.subheadline)
            GeometryReader { space in
                RoundedRectangle(cornerRadius: 4).fill(Theme.red).frame(width: max(4, space.size.width * fraction))
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}
