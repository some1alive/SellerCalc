import SwiftUI
import UIKit

func dismissKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// A labeled decimal field that updates its binding on every keystroke,
/// so results recalculate live while typing.
struct NumberField: View {
    let title: String
    @Binding var value: Double
    var prefix: String? = nil
    var suffix: String? = nil
    var placeholder: String = "0"

    @State private var text: String = ""

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            HStack(spacing: 2) {
                if let prefix {
                    Text(prefix).foregroundStyle(.secondary)
                }
                TextField(placeholder, text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(minWidth: 60, maxWidth: 140)
                if let suffix {
                    Text(suffix).foregroundStyle(.secondary)
                }
            }
        }
        .onAppear {
            text = Self.format(value)
        }
        .onChange(of: text) { _, newValue in
            let parsed = Self.parse(newValue)
            if parsed != value { value = parsed }
        }
        .onChange(of: value) { _, newValue in
            if Self.parse(text) != newValue { text = Self.format(newValue) }
        }
    }

    static func parse(_ string: String) -> Double {
        let cleaned = string
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: "%", with: "")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned) ?? 0
    }

    static func format(_ value: Double) -> String {
        guard value != 0 else { return "" }
        if value.rounded() == value, abs(value) < 1e12 {
            return String(Int(value))
        }
        var string = String(format: "%.3f", value)
        while string.hasSuffix("0") { string.removeLast() }
        if string.hasSuffix(".") { string.removeLast() }
        return string
    }
}

/// A whole-number field with − / + buttons. Updates its binding on every keystroke.
struct QuantityField: View {
    let title: String
    @Binding var value: Int
    var range: ClosedRange<Int> = 1...99_999

    @State private var text = ""

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: 12)
            TextField("1", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(minWidth: 40, maxWidth: 80)
            Stepper(title, value: $value, in: range)
                .labelsHidden()
        }
        .onAppear { text = String(value) }
        .onChange(of: text) { _, newValue in
            let parsed = Int(newValue.filter(\.isNumber)) ?? 0
            if parsed != value { value = parsed }
        }
        .onChange(of: value) { _, newValue in
            if (Int(text) ?? 0) != newValue { text = String(newValue) }
        }
    }
}
