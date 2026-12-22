import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \DrinkEntry.date, order: .reverse) private var entries: [DrinkEntry]
    @Binding var editorOpen: Bool
    @State private var editing: DrinkEntry?
    @State private var deleteError: String?

    private struct Row: Identifiable {
        let entry: DrinkEntry
        let record: DrinkRecord
        var id: PersistentIdentifier { entry.persistentModelID }
    }

    var body: some View {
        let rows = entries.map { Row(entry: $0, record: $0.record()) }
        let days = Dictionary(grouping: rows) { Calendar.current.startOfDay(for: $0.record.wallDate) }
            .sorted { $0.key > $1.key }
        NavigationStack {
            List {
                ForEach(days, id: \.key) { day, rows in
                    Section {
                        ForEach(rows) { row in
                            Button { editing = row.entry } label: { label(row.record) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("historyRow")
                        }
                        .onDelete { delete($0.map { rows[$0].entry }) }
                    } header: {
                        HStack {
                            Text(day.formatted(.dateTime.weekday(.wide).month().day().year()))
                            Spacer()
                            Text("\(rows.map(\.record).totalOunces.ounceText) oz")
                        }
                    }
                }
            }
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView("No drinks yet", systemImage: "list.bullet",
                                           description: Text("Drinks you log will show up here."))
                }
            }
            .navigationTitle("History")
            .toolbar {
                if !entries.isEmpty {
                    ShareLink(item: CSVExport(records: rows.map(\.record)),
                              preview: SharePreview("SodaTracker.csv")) {
                        Label("Export CSV", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .onChange(of: editing) { if editing != nil { editorOpen = true } }
            .sheet(item: $editing, onDismiss: { editorOpen = false }) { EntryEditor(entry: $0) }
            .alert("Couldn't delete", isPresented: .constant(deleteError != nil)) {
                Button("OK") { deleteError = nil }
            } message: { Text(deleteError ?? "") }
        }
    }

    private func label(_ record: DrinkRecord) -> some View {
        HStack(spacing: 14) {
            ContainerIcon(container: record.container, height: 32).frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.quantity > 1 ? "\(record.quantity) × \(record.container.name)" : record.container.name)
                    .font(.headline)
                Text([record.hasTime ? record.wallDate.formatted(date: .omitted, time: .shortened) : "No time", record.place, record.note]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text("\(record.ounces.ounceText) oz").monospacedDigit()
        }
        .contentShape(.rect)
    }

    private func delete(_ doomed: [DrinkEntry]) {
        doomed.forEach(context.delete)
        do { try Store.save(context) } catch {
            context.rollback()
            deleteError = error.localizedDescription
        }
    }
}
