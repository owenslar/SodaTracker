import SwiftData
import SwiftUI

struct LogView: View {
    @Query(sort: \DrinkEntry.date, order: .reverse) private var entries: [DrinkEntry]
    @Binding var editorOpen: Bool
    @State private var logging: ContainerType?
    @State private var addingPastDays = false
    @State private var savedCount = 0

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    // Keeps "time since" and the day rollover current while the app stays open.
                    TimelineView(.everyMinute) { _ in summary(now: .now) }
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(ContainerType.allCases.filter { $0 != .fountain }) { tile($0) }
                    }
                    fountainTile
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Diet Coke")
            .toolbar {
                Button("Add Past Days", systemImage: "calendar.badge.plus") {
                    editorOpen = true
                    addingPastDays = true
                }
            }
            .sheet(isPresented: $addingPastDays, onDismiss: { editorOpen = false }) { PastDaysView() }
            .onChange(of: logging) { if logging != nil { editorOpen = true } }
            .sheet(item: $logging, onDismiss: { editorOpen = false }) { container in
                EntryEditor(container: container) { savedCount += 1 }
            }
            .sensoryFeedback(.success, trigger: savedCount)
        }
    }

    private func summary(now: Date) -> some View {
        let today = entries.map { $0.record() }.onDay(of: now)
        let count = today.drinkCount
        return VStack(spacing: 4) {
            Text("Today").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Text("\(today.totalOunces.ounceText) oz")
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
                .accessibilityIdentifier("todayOunces")
            Text(count == 1 ? "1 drink" : "\(count) drinks")
            if let newest = entries.first, newest.hasTime {
                let last = newest.date
                Text(now.timeIntervalSince(last) < 60
                     ? "Last one just now"
                     : "Last one \(last.formatted(.relative(presentation: .numeric)))")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }

    private var fountainTile: some View {
        Button { logging = .fountain } label: {
            HStack(spacing: 16) {
                ContainerIcon(container: .fountain, height: 40)
                VStack(alignment: .leading) {
                    Text(ContainerType.fountain.name).font(.headline).foregroundStyle(Color.primary)
                    Text("Any size").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("log-fountain")
    }

    private func tile(_ container: ContainerType) -> some View {
        Button { logging = container } label: {
            VStack(spacing: 6) {
                ContainerIcon(container: container, height: 50)
                Text(container.name).font(.headline).foregroundStyle(Color.primary)
                Text(container.defaultOunces.map { "\($0.ounceText) oz" } ?? "Any size")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("log-\(container.rawValue)")
    }
}
