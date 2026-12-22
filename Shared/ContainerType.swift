import Foundation

/// The ways a Diet Coke can be served. Raw values are persisted: never rename them.
enum ContainerType: String, CaseIterable, Identifiable, Codable, Sendable {
    case can, miniCan, tallCan, bottle, fountain

    var id: String { rawValue }

    var name: String {
        switch self {
        case .can: "Can"
        case .miniCan: "Mini Can"
        case .tallCan: "Tall Can"
        case .bottle: "Bottle"
        case .fountain: "Fountain"
        }
    }

    /// Selectable sizes, default first. Fountain sizes are only shortcuts; any amount is allowed.
    var sizes: [Double] {
        switch self {
        case .can: [12]
        case .miniCan: [7.5]
        case .tallCan: [16]
        case .bottle: [20, 16.9]
        case .fountain: [16, 20, 32, 44]
        }
    }

    /// `nil` when the user has to say how much they had.
    var defaultOunces: Double? {
        self == .fountain ? nil : sizes[0]
    }
}

enum Nutrition {
    /// Diet Coke has about 46 mg of caffeine per 12 fl oz.
    static let caffeinePerOunce = 46.0 / 12.0
    static let ouncesPerGallon = 128.0
}
