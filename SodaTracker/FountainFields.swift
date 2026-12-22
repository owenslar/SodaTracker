import SwiftUI

enum OuncesInput {
    static func text(_ ounces: Double) -> String {
        ounces.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
    }

    static func parse(_ text: String) -> Double? {
        // The second parse handles keyboards with non-Latin digits.
        guard let value = Double(text.replacingOccurrences(of: ",", with: "."))
                ?? (try? Double(text, format: .number)),
              value > 0, value <= 256 else { return nil }
        return value
    }
}

extension String {
    /// Trimmed, or `nil` if nothing is left.
    var nonBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// Form rows for a fountain drink's size and place.
struct FountainFields: View {
    @Binding var ouncesText: String
    @Binding var place: String
    let recentPlaces: [String]

    var body: some View {
        HStack {
            TextField("Ounces", text: $ouncesText)
                .keyboardType(.decimalPad)
                .accessibilityIdentifier("ouncesField")
            Text("oz").foregroundStyle(.secondary)
        }
        chips(ContainerType.fountain.sizes.map(OuncesInput.text), selection: $ouncesText)
        TextField("Where from? (optional)", text: $place)
            .textInputAutocapitalization(.words)
            .submitLabel(.done)
            .accessibilityIdentifier("placeField")
        if !recentPlaces.isEmpty { chips(recentPlaces, selection: $place) }
    }

    /// The latest distinct places, given entries sorted newest first.
    static func recentPlaces(in entries: [DrinkEntry]) -> [String] {
        var seen = Set<String>()
        return Array(entries.compactMap(\.place).filter { seen.insert($0.lowercased()).inserted }.prefix(6))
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
}
