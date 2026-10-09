import SwiftUI

/// How a ``NumberField`` shows and speaks its unit.
public struct NumberUnit {
    /// The short unit shown after the number, such as "g".
    let symbol: Text
    /// What VoiceOver reads for a value, such as "12.5 grams".
    let spokenValue: (Double) -> Text

    /// Creates a unit from its visible symbol and its spoken form.
    public init(symbol: Text, spokenValue: @escaping (Double) -> Text) {
        self.symbol = symbol
        self.spokenValue = spokenValue
    }
}

/// Decimal entry with a unit, in the user's locale ("12,5" in German, "12.5" in English).
///
/// The value updates as the user types, so totals elsewhere stay live. Input outside
/// `range` is clamped, and the text is tidied when the field loses focus. An empty field
/// means "no value", which is different from zero.
public struct NumberField: View {
    private let label: Text
    private let prompt: Text?
    @Binding private var value: Double?
    private let unit: NumberUnit
    private let range: ClosedRange<Double>
    private let fractionDigits: Int

    @Environment(\.locale) private var locale
    @State private var text = ""
    @FocusState private var isFocused: Bool

    /// Creates a field.
    /// - Parameters:
    ///   - label: What the number is, read by VoiceOver and shown as the placeholder.
    ///   - prompt: A placeholder to show instead of `label`, for fields labelled beside them.
    ///   - value: The number, or `nil` for no value.
    ///   - unit: The unit shown after the number and spoken with it.
    ///   - range: Allowed values; input outside is clamped.
    ///   - fractionDigits: The most decimal places kept.
    public init(
        _ label: Text,
        prompt: Text? = nil,
        value: Binding<Double?>,
        unit: NumberUnit,
        range: ClosedRange<Double>,
        fractionDigits: Int = 1
    ) {
        self.label = label
        self.prompt = prompt
        self._value = value
        self.unit = unit
        self.range = range
        self.fractionDigits = fractionDigits
    }

    /// The field's view hierarchy.
    public var body: some View {
        HStack(spacing: BiteSpacing.xxSmall) {
            TextField(text: $text, prompt: prompt ?? label) {
                label
            }
            .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .focused($isFocused)
            .accessibilityLabel(label)
            .accessibilityValue(value.map(unit.spokenValue) ?? Text(verbatim: ""))

            unit.symbol
                .foregroundStyle(.biteTextSecondary)
                .fixedSize()
                .accessibilityHidden(true)
        }
        .font(.biteBody)
        .foregroundStyle(.biteTextPrimary)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .onAppear { text = formatted(value) }
        .onChange(of: text) { _, newText in
            let edited = NumberFieldParsing.value(
                afterEditing: newText, current: value, locale: locale, range: range, fractionDigits: fractionDigits)
            if edited != value {
                value = edited
            }
        }
        .onChange(of: value) { _, newValue in
            if !isFocused {
                text = formatted(newValue)
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused {
                text = formatted(value)
            }
        }
    }

    private func formatted(_ value: Double?) -> String {
        NumberFieldParsing.text(for: value, locale: locale, fractionDigits: fractionDigits)
    }
}

/// Text-to-number rules for ``NumberField``, separate so they can be tested.
enum NumberFieldParsing {
    /// `value` as the field shows it, rounded to `fractionDigits`; empty for no value.
    static func text(for value: Double?, locale: Locale, fractionDigits: Int) -> String {
        value.map { $0.formatted(.number.precision(.fractionLength(0...fractionDigits)).locale(locale)) } ?? ""
    }

    /// The value after the field's text became `text`.
    ///
    /// Text that is just `current` as displayed keeps `current`, so showing a rounded value
    /// never changes the stored one or turns a label value into the user's.
    static func value(
        afterEditing text: String,
        current: Double?,
        locale: Locale,
        range: ClosedRange<Double>,
        fractionDigits: Int
    ) -> Double? {
        guard text != self.text(for: current, locale: locale, fractionDigits: fractionDigits) else { return current }
        return value(from: text, locale: locale, range: range)
    }

    /// The number in `text` for `locale`, clamped to `range`; `nil` when empty or unreadable.
    static func value(from text: String, locale: Locale, range: ClosedRange<Double>) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
            let number = try? FloatingPointFormatStyle<Double>.number.locale(locale).parseStrategy.parse(trimmed),
            number.isFinite
        else { return nil }
        return min(max(number, range.lowerBound), range.upperBound)
    }
}

#Preview("Light") {
    NumberFieldPreview()
}

#Preview("Dark") {
    NumberFieldPreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5") {
    NumberFieldPreview()
        .dynamicTypeSize(.accessibility5)
}

private struct NumberFieldPreview: View {
    @State private var calories: Double? = 250
    @State private var protein: Double?

    private let kilocalories = NumberUnit(symbol: Text(verbatim: "kcal")) { Text(verbatim: "\($0) kilocalories") }
    private let grams = NumberUnit(symbol: Text(verbatim: "g")) { Text(verbatim: "\($0) grams") }

    var body: some View {
        VStack(spacing: BiteSpacing.small) {
            NumberField(
                Text(verbatim: "Calories"), value: $calories, unit: kilocalories, range: 0...5000, fractionDigits: 0)
            NumberField(Text(verbatim: "Protein"), value: $protein, unit: grams, range: 0...500)
        }
        .biteCard()
        .padding(BiteSpacing.medium)
        .frame(maxHeight: .infinity)
        .background(.biteBackground)
    }
}
