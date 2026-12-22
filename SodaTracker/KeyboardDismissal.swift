import SwiftUI
import UIKit

extension View {
    /// Closes the keyboard on a tap outside the text fields, or a scroll.
    /// Apply once to a whole form, not to each field, and pair it with `SaveBar`.
    func easyKeyboardDismissal() -> some View {
        scrollDismissesKeyboard(.immediately).gesture(TapOutsideTextFields())
    }
}

/// The main button at the bottom of a form, joined by a hide-keyboard button while typing.
/// The system keyboard toolbar isn't used because it floats over the main button.
struct SaveBar: View {
    let title: String
    let identifier: String
    let isEnabled: Bool
    let action: () -> Void
    @State private var keyboardShown = false

    var body: some View {
        HStack(spacing: 12) {
            Button(action: action) {
                Text(title).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!isEnabled)
            .accessibilityIdentifier(identifier)
            if keyboardShown {
                Button(action: Keyboard.dismiss) {
                    Image(systemName: "keyboard.chevron.compact.down")
                        .font(.title3)
                        .foregroundStyle(Color.primary)
                        .frame(width: 52, height: 48)
                        .background(Color(.secondarySystemGroupedBackground), in: .capsule)
                        .overlay { Capsule().strokeBorder(Color(.separator)) }
                }
                .accessibilityLabel("Hide Keyboard")
                .accessibilityIdentifier("dismissKeyboard")
            }
        }
        .padding()
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            keyboardShown = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardShown = false
        }
    }
}

@MainActor
private enum Keyboard {
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Notices taps without taking them, so buttons and switches still respond to the same tap.
private struct TapOutsideTextFields: UIGestureRecognizerRepresentable {
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UITapGestureRecognizer {
        let tap = UITapGestureRecognizer()
        tap.cancelsTouchesInView = false
        tap.delegate = context.coordinator
        return tap
    }

    func handleUIGestureRecognizerAction(_ recognizer: UITapGestureRecognizer, context: Context) {
        if recognizer.state == .ended { Keyboard.dismiss() }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        /// Moving from one text field to another should keep the keyboard open.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var view = touch.view
            while let current = view {
                if current is UITextInput { return false }
                view = current.superview
            }
            return true
        }
    }
}
