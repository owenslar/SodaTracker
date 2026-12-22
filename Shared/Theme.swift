import SwiftUI

enum Theme {
    static let red = Color(red: 0.85, green: 0.11, blue: 0.17)
    static let silver = Color(red: 0.62, green: 0.64, blue: 0.67)
}

extension Double {
    /// "12", "7.5", "1,204"
    var ounceText: String { formatted(.number.precision(.fractionLength(0...1))) }
}

/// A plain drawing of each container, so sizes are recognizable at a glance.
struct ContainerIcon: View {
    let container: ContainerType
    var height: CGFloat = 48

    var body: some View {
        Group {
            switch container {
            case .miniCan: can(width: 0.40, height: 0.68)
            case .can: can(width: 0.50, height: 0.84)
            case .tallCan: can(width: 0.50, height: 1)
            case .bottle: symbol("waterbottle.fill")
            case .fountain: symbol("takeoutbag.and.cup.and.straw.fill")
            }
        }
        .frame(height: height, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).resizable().scaledToFit().foregroundStyle(Theme.red)
    }

    private func can(width: CGFloat, height scale: CGFloat) -> some View {
        let w = height * width, h = height * scale
        return VStack(spacing: 0) {
            Capsule().fill(Theme.silver).frame(width: w * 0.78, height: h * 0.07)
            RoundedRectangle(cornerRadius: w * 0.16)
                .fill(LinearGradient(colors: [Theme.silver, Color(white: 0.88), Theme.silver],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay { Rectangle().fill(Theme.red).frame(height: h * 0.34) }
                .clipShape(RoundedRectangle(cornerRadius: w * 0.16))
                .frame(width: w, height: h * 0.87)
            Capsule().fill(Theme.silver).frame(width: w * 0.78, height: h * 0.06)
        }
    }
}
