import SwiftData
import SwiftUI

/// Confirms a new drink, or edits an existing one.
struct EntryEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<DrinkEntry> { $0.place != nil }, sort: \DrinkEntry.date, order: .reverse)
    private var placeEntries: [DrinkEntry]

    private let entry: DrinkEntry?
    private let onSave: () -> Void
    private let timeZone: TimeZone

    @State private var container: ContainerType
    @State private var ouncesText: String
    @State private var quantity: Int
    @State private var date: Date
    @State private var timeUnknown: Bool
    @State private var place: String
    @State private var note: String
    @State private var saveError: String?

    init(container: ContainerType, onSave: @escaping () -> Void) {
        entry = nil
        self.onSave = onSave
        timeZone = .current
        _container = State(initialValue: container)
        _ouncesText = State(initialValue: container.defaultOunces.map(OuncesInput.text) ?? "")
        _quantity = State(initialValue: 1)
        _date = State(initialValue: .now)
        _timeUnknown = State(initialValue: false)
        _place = State(initialValue: "")
        _note = State(initialValue: "")
    }

    init(entry: DrinkEntry) {
        self.entry = entry
        onSave = {}
        timeZone = TimeZone(identifier: entry.timeZoneID) ?? .current
        _container = State(initialValue: entry.container)
        _ouncesText = State(initialValue: OuncesInput.text(entry.ouncesEach))
        _quantity = State(initialValue: entry.quantity)
        _date = State(initialValue: entry.date)
        _timeUnknown = State(initialValue: !entry.hasTime)
        _place = State(initialValue: entry.place ?? "")
        _note = State(initialValue: entry.note ?? "")
    }

    private var ounces: Double? { OuncesInput.parse(ouncesText) }

    var body: some View {
        NavigationStack {
            Form {
                if entry != nil {
                    Picker("Type", selection: $container) {
                        ForEach(ContainerType.allCases) { Text($0.name).tag($0) }
                    }
                    .onChange(of: container) { _, new in ouncesText = new.defaultOunces.map(OuncesInput.text) ?? "" }
                }
                if container == .fountain {
                    Section {
                        FountainFields(ouncesText: $ouncesText, place: $place,
                                       recentPlaces: FountainFields.recentPlaces(in: placeEntries))
                    }
                } else if container.sizes.count > 1 {
                    sizePicker
                }
                Section {
                    Stepper("Quantity: \(quantity)", value: $quantity, in: 1...24)
                    DatePicker("When", selection: $date, in: ...max(date, .now),
                               displayedComponents: timeUnknown ? .date : [.date, .hourAndMinute])
                        .environment(\.timeZone, timeZone)
                    Toggle("I don't know the time", isOn: $timeUnknown)
                    TextField("Note (optional)", text: $note)
                }
            }
            .navigationTitle(entry == nil ? container.name : "Edit Drink")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", role: .cancel) { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: save) {
                    Text(saveTitle).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(ounces == nil)
                .padding()
                .accessibilityIdentifier("saveDrink")
            }
            .alert("Couldn't save", isPresented: .constant(saveError != nil)) {
                Button("OK") { saveError = nil }
            } message: { Text(saveError ?? "") }
        }
        .presentationBackground(Color(.systemGroupedBackground))
        .presentationDetents(entry == nil && container != .fountain ? [.medium, .large] : [.large])
    }

    private var saveTitle: String {
        guard let ounces else { return "Enter ounces" }
        return "\(entry == nil ? "Log" : "Save") \((ounces * Double(quantity)).ounceText) oz"
    }

    private var sizePicker: some View {
        Picker("Size", selection: $ouncesText) {
            ForEach(container.sizes, id: \.self) { Text("\($0.ounceText) oz").tag(OuncesInput.text($0)) }
        }
        .pickerStyle(.segmented)
    }

    private func save() {
        guard let ounces else { return }
        let target = entry ?? DrinkEntry(container: container, ouncesEach: ounces)
        target.container = container
        target.ouncesEach = ounces
        target.quantity = quantity
        target.hasTime = !timeUnknown
        if timeUnknown {
            var calendar = Calendar.current
            calendar.timeZone = timeZone
            target.date = DrinkEntry.untimedDate(on: date, calendar: calendar)
        } else {
            target.date = min(date, .now)
        }
        target.place = container == .fountain ? place.nonBlank : nil
        target.note = note.nonBlank
        if entry == nil { context.insert(target) }
        do {
            try Store.save(context)
            onSave()
            dismiss()
        } catch {
            context.rollback()
            saveError = error.localizedDescription
        }
    }
}
