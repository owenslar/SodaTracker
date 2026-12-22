import SwiftData
import SwiftUI

/// One day copied from a written log. Its drinks are saved without a time.
struct PastDay {
    struct Size: Hashable { let container: ContainerType; let ounces: Double }
    struct Fountain: Identifiable {
        let id = UUID()
        var ouncesText = ""
        var place = ""
    }

    static let sizes = ContainerType.allCases.filter { $0 != .fountain }.flatMap { type in
        type.sizes.map { Size(container: type, ounces: $0) }
    }

    var counts: [Size: Int] = [:]
    var fountains: [Fountain] = []

    var isEmpty: Bool { fountains.isEmpty && counts.values.allSatisfy { $0 == 0 } }
    var isValid: Bool { fountains.allSatisfy { OuncesInput.parse($0.ouncesText) != nil } }
    var drinkCount: Int { counts.values.reduce(0, +) + fountains.count }

    func entries(on date: Date, calendar: Calendar = .current) -> [DrinkEntry] {
        let day = DrinkEntry.untimedDate(on: date, calendar: calendar)
        let zone = calendar.timeZone.identifier
        let packaged = Self.sizes.compactMap { size -> DrinkEntry? in
            guard let count = counts[size], count > 0 else { return nil }
            return DrinkEntry(container: size.container, ouncesEach: size.ounces, quantity: count,
                              date: day, hasTime: false, timeZoneID: zone)
        }
        return packaged + fountains.compactMap { fountain in
            OuncesInput.parse(fountain.ouncesText).map {
                DrinkEntry(container: .fountain, ouncesEach: $0, date: day, hasTime: false,
                           timeZoneID: zone, place: fountain.place.nonBlank)
            }
        }
    }
}

/// Fast entry of many earlier days, one after another.
struct PastDaysView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \DrinkEntry.date, order: .reverse) private var entries: [DrinkEntry]
    @State private var date = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
    @State private var day = PastDay()
    @State private var savedMessage: String?
    @State private var saveCount = 0
    @State private var confirmDiscard = false
    @State private var saveError: String?

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        let logged = entries.map { $0.record() }.onDay(of: date)
        NavigationStack {
            Form {
                Section {
                    DatePicker("Day", selection: $date, in: ...Date.now, displayedComponents: .date)
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if !logged.isEmpty {
                            Label("Already logged this day: \(drinks(logged.drinkCount)), \(logged.totalOunces.ounceText) oz",
                                  systemImage: "exclamationmark.circle")
                        }
                        if let savedMessage { Label(savedMessage, systemImage: "checkmark.circle") }
                    }
                }
                Section {
                    ForEach(PastDay.sizes, id: \.self) { size in
                        let count = day.counts[size, default: 0]
                        Stepper(value: Binding { count } set: { day.counts[size] = $0 }, in: 0...24) {
                            HStack {
                                Text(size.container.name)
                                Text("\(size.ounces.ounceText) oz").foregroundStyle(.secondary)
                                Spacer()
                                Text("\(count)").monospacedDigit().fontWeight(count > 0 ? .bold : .regular)
                            }
                        }
                    }
                }
                ForEach($day.fountains) { $fountain in
                    Section {
                        FountainFields(ouncesText: $fountain.ouncesText, place: $fountain.place,
                                       recentPlaces: FountainFields.recentPlaces(in: entries))
                        Button("Remove", role: .destructive) { day.fountains.removeAll { $0.id == fountain.id } }
                    } header: { Text("Fountain") }
                }
                Section {
                    Button("Add Fountain Drink", systemImage: "plus") { day.fountains.append(.init()) }
                } footer: {
                    Text("These drinks are saved without a time, so they don't affect time-of-day stats.")
                }
            }
            .navigationTitle("Add Past Days")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { if day.isEmpty { dismiss() } else { confirmDiscard = true } }
                        .confirmationDialog("Discard this day's drinks?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                            Button("Discard", role: .destructive) { dismiss() }
                        } message: { Text("Days you already saved are kept.") }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: save) {
                    Text(buttonTitle).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!day.isValid || (day.isEmpty && isToday))
                .padding()
                .accessibilityIdentifier("savePastDay")
            }
            .alert("Couldn't save", isPresented: .constant(saveError != nil)) {
                Button("OK") { saveError = nil }
            } message: { Text(saveError ?? "") }
        }
        .interactiveDismissDisabled(!day.isEmpty)
        .sensoryFeedback(.success, trigger: saveCount)
    }

    private var buttonTitle: String {
        if !day.isValid { return "Enter ounces" }
        if day.isEmpty { return isToday ? "No drinks added" : "Skip to Next Day" }
        return isToday ? "Save" : "Save & Next Day"
    }

    private func drinks(_ count: Int) -> String { count == 1 ? "1 drink" : "\(count) drinks" }

    private func save() {
        if !day.isEmpty {
            day.entries(on: date).forEach(context.insert)
            do { try Store.save(context) } catch {
                context.rollback()
                saveError = error.localizedDescription
                return
            }
            savedMessage = "Saved \(drinks(day.drinkCount)) for \(date.formatted(.dateTime.weekday().month().day()))"
            saveCount += 1
            day = PastDay()
        }
        if !isToday { date = Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date }
    }
}
