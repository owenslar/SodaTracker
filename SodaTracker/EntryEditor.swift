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
    @State private var place: String
    @State private var note: String
    @State private var saveError: String?

    init(container: ContainerType, onSave: @escaping () -> Void) {
        entry = nil
        self.onSave = onSave
        timeZone = .current
        _container = State(initialValue: container)
        _ouncesText = State(initialValue: container.defaultOunces.map(Self.text) ?? "")
        _quantity = State(initialValue: 1)
        _date = State(initialValue: .now)
        _place = State(initialValue: "")
        _note = State(initialValue: "")
    }

    init(entry: DrinkEntry) {
        self.entry = entry
        onSave = {}
        timeZone = TimeZone(identifier: entry.timeZoneID) ?? .current
        _container = State(initialValue: entry.container)
        _ouncesText = State(initialValue: Self.text(entry.ouncesEach))
        _quantity = State(initialValue: entry.quantity)
        _date = State(initialValue: entry.date)
        _place = State(initialValue: entry.place ?? "")
        _note = State(initialValue: entry.note ?? "")
    }

    private static func text(_ ounces: Double) -> String {
        ounces.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
    }

    private var ounces: Double? {
        // The second parse handles keyboards with non-Latin digits.
        guard let value = Double(ouncesText.replacingOccurrences(of: ",", with: "."))
                ?? (try? Double(ouncesText, format: .number)),
              value > 0, value <= 256 else { return nil }
        return value
    }

    private var recentPlaces: [String] {
        var seen = Set<String>()
        return Array(placeEntries.compactMap(\.place).filter { seen.insert($0.lowercased()).inserted }.prefix(6))
    }

    var body: some View {
        NavigationStack {
            Form {
                if entry != nil {
                    Picker("Type", selection: $container) {
                        ForEach(ContainerType.allCases) { Text($0.name).tag($0) }
                    }
                    .onChange(of: container) { _, new in ouncesText = new.defaultOunces.map(Self.text) ?? "" }
                }
                if container == .fountain { fountainSection } else if container.sizes.count > 1 { sizePicker }
                Section {
                    Stepper("Quantity: \(quantity)", value: $quantity, in: 1...24)
                    DatePicker("When", selection: $date, in: ...max(date, .now))
                        .environment(\.timeZone, timeZone)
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
            ForEach(container.sizes, id: \.self) { Text("\($0.ounceText) oz").tag(Self.text($0)) }
        }
        .pickerStyle(.segmented)
    }

    private var fountainSection: some View {
        Section {
            HStack {
                TextField("Ounces", text: $ouncesText)
                    .keyboardType(.decimalPad)
                    .accessibilityIdentifier("ouncesField")
                Text("oz").foregroundStyle(.secondary)
            }
            chips(container.sizes.map(Self.text), selection: $ouncesText)
            TextField("Where from? (optional)", text: $place)
                .textInputAutocapitalization(.words)
                .accessibilityIdentifier("placeField")
            if !recentPlaces.isEmpty { chips(recentPlaces, selection: $place) }
        }
    }

    private func chips(_ options: [String], selection: Binding<String>) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(options, id: \.self) { option in
                    Button(option) { selection.wrappedValue = option }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(selection.wrappedValue == option ? Theme.red : .secondary)
                }
            }
        }
    }

    private func save() {
        guard let ounces else { return }
        let cleanPlace = place.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = entry ?? DrinkEntry(container: container, ouncesEach: ounces)
        target.container = container
        target.ouncesEach = ounces
        target.quantity = quantity
        target.date = date
        target.place = container == .fountain && !cleanPlace.isEmpty ? cleanPlace : nil
        target.note = cleanNote.isEmpty ? nil : cleanNote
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
