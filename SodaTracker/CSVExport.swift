import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// Shares every entry as a CSV file. The file is only written when the user shares it.
struct CSVExport: Transferable {
    let records: [DrinkRecord]

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { export in
            let url = FileManager.default.temporaryDirectory.appending(path: "SodaTracker.csv")
            try export.text().write(to: url, atomically: true, encoding: .utf8)
            return SentTransferredFile(url)
        }
    }

    func text() -> String {
        var lines = ["timestamp,time_known,time_zone,container,quantity,ounces_each,total_ounces,caffeine_mg,place,note"]
        for record in records.sorted(by: { $0.date < $1.date }) {
            let zone = TimeZone(identifier: record.timeZoneID) ?? .current
            let fields = [
                record.hasTime
                    ? record.date.formatted(Date.ISO8601FormatStyle(timeZone: zone).year().month().day()
                        .time(includingFractionalSeconds: false).timeZone(separator: .colon))
                    : record.date.formatted(Date.ISO8601FormatStyle(timeZone: zone).year().month().day()),
                record.hasTime ? "yes" : "no",
                record.timeZoneID,
                record.container.name,
                String(record.quantity),
                String(record.ouncesEach),
                String(record.ounces),
                String(Int((record.ounces * Nutrition.caffeinePerOunce).rounded())),
                record.place ?? "",
                record.note ?? "",
            ]
            lines.append(fields.map(Self.escape).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    private static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
