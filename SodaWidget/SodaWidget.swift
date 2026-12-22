import AppIntents
import SwiftData
import SwiftUI
import WidgetKit

@main
struct SodaWidgetBundle: WidgetBundle {
    var body: some Widget { TodayWidget() }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayWidget", provider: TodayProvider()) { TodayWidgetView(entry: $0) }
            .configurationDisplayName("Today's Diet Coke")
            .description("See today's ounces and log a can with one tap.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// Logs one 12 oz can right away, without opening the app.
struct LogCanIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a Can of Diet Coke"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        let context = ModelContext(Store.container)
        context.insert(DrinkEntry(container: .can, ouncesEach: 12))
        try Store.save(context)
        Store.markWidgetWrite()
        return .result()
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    /// `nil` when the database couldn't be read.
    let ounces: Double?
    let drinks: Int
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { TodayEntry(date: .now, ounces: 24, drinks: 2) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
        // The second entry resets the total at midnight. The app and the button reload everything else.
        completion(Timeline(entries: [entry(at: now), entry(at: midnight)], policy: .atEnd))
    }

    private func entry(at date: Date) -> TodayEntry {
        let today = try? Store.today(in: ModelContext(Store.container), now: date)
        return TodayEntry(date: date, ounces: today?.ounces, drinks: today?.drinks ?? 0)
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        Group {
            if family == .systemMedium {
                HStack { total; Spacer(); logButton.frame(width: 130) }
            } else {
                VStack(alignment: .leading) { total; Spacer(minLength: 8); logButton }
            }
        }
        .containerBackground(Color(.systemBackground), for: .widget)
    }

    private var total: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Today").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(entry.ounces.map { "\($0.ounceText) oz" } ?? "–")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.5)
                .contentTransition(.numericText())
            Text(entry.drinks == 1 ? "1 drink" : "\(entry.drinks) drinks").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var logButton: some View {
        Button(intent: LogCanIntent()) {
            Label("Can", systemImage: "plus").font(.headline).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.red)
        .accessibilityLabel("Log a can")
    }
}
