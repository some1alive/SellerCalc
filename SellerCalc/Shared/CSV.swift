import Foundation
import CoreTransferable
import UniformTypeIdentifiers

enum CSV {
    static func row(_ fields: [String]) -> String {
        fields.map(escape).joined(separator: ",")
    }

    static func money(_ value: Double) -> String { String(format: "%.2f", value) }

    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private static func escape(_ field: String) -> String {
        if field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }
}

struct CSVDocument: Transferable {
    let text: String
    var fileName = "mileage-log.csv"

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { document in
            Data(document.text.utf8)
        }
        .suggestedFileName { $0.fileName }
    }
}
