import HangPlanCore
import SwiftUI

/// A length in the user's unit. Accepts "11 7/16", "11.5", "29.7 cm" etc.; shows the unit beside it.
struct LengthField: View {
    let title: String
    @Binding var valueMm: Double?
    let unit: LengthUnit
    var prompt: String = ""

    @State private var text = ""
    @State private var invalid = false
    @FocusState private var focused: Bool

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                TextField(title, text: $text, prompt: Text(prompt.isEmpty ? placeholder : prompt))
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numbersAndPunctuation)
                    .focused($focused)
                    .foregroundStyle(invalid ? .red : .primary)
                    .onChange(of: text) { _, t in
                        let trimmed = t.trimmingCharacters(in: .whitespaces)
                        let v = Units.parse(trimmed, defaultUnit: unit)
                        invalid = !trimmed.isEmpty && v == nil
                        valueMm = trimmed.isEmpty ? nil : v
                    }
                    .accessibilityLabel(title)
                Text(unit.symbol).foregroundStyle(.secondary)
            }
        } label: {
            Text(title)
        }
        .onAppear { text = valueMm.map { Units.formatNumber($0, unit) } ?? "" }
        .onChange(of: focused) { _, f in
            // Tidy the text (e.g. "11.4375" → "11 7/16") when leaving the field.
            if !f, let v = valueMm, !invalid { text = Units.formatNumber(v, unit) }
        }
    }

    private var placeholder: String {
        switch unit {
        case .inches: "11 7/16"
        case .centimetres: "29.7"
        case .millimetres: "297"
        }
    }
}
